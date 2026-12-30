// Checks upstream GitHub repositories listed in `upstream.json` for newer
// releases or branch commits, and maintains a single rolling tracking Issue
// that @mentions configured maintainers only when newly detected updates appear.

import { access } from "node:fs/promises";
import path from "node:path";

export type UpstreamMode = "vendored" | "adapted" | "reference";
export type TrackKind = "release" | "branch";

export interface UpstreamSource {
  /** `owner/repo` on GitHub. */
  repo: string;
  /** `release` checks the newest non-draft, non-prerelease GitHub Release; `branch` checks commits on a branch. */
  track: TrackKind;
  /** Branch name for `track: "branch"` (falls back to repository default branch if omitted). */
  branch?: string;
  /** Optional subdirectory filter for `track: "branch"` commits. */
  path?: string;
  /** Tag name (for `release`) or 40-char commit SHA (for `branch`) currently synced. */
  syncedRef: string;
  /** Optional YYYY-MM-DD date of the last sync. */
  syncedAt?: string;
  /** Set true to temporarily silence update alerts for this upstream. */
  pinned?: boolean;
  /** Why this upstream is pinned. */
  pinReason?: string;
}

export interface UpstreamEntry {
  /** Local skill or collection path (e.g. `skills/pixelcore`, `collections/agent-sprite-forge`), or `reference/<slug>` for watch-only references. */
  target: string;
  mode: UpstreamMode;
  /** Local OhMyGame-specific files that must be preserved when syncing. */
  localOverrides?: string[];
  notes?: string;
  upstreams: UpstreamSource[];
}

export interface UpstreamManifest {
  schemaVersion: 1;
  /** GitHub usernames to @mention when a new upstream version is first detected. */
  notify: string[];
  issueTitle: string;
  issueLabel: string;
  entries: UpstreamEntry[];
}

export interface ReleaseInfo {
  tag: string;
  name?: string;
  publishedAt?: string;
  url: string;
}

export interface CommitInfo {
  sha: string;
  date?: string;
  message: string;
  url: string;
}

export interface TrackingIssue {
  number: number;
  title: string;
  body: string;
  url: string;
}

export interface UpstreamGitHubClient {
  latestRelease(repo: string): Promise<ReleaseInfo | undefined>;
  defaultBranch(repo: string): Promise<string>;
  latestCommit(repo: string, branch: string, subPath?: string): Promise<CommitInfo | undefined>;
  ensureLabel(repo: string, label: string): Promise<void>;
  findTrackingIssue(repo: string, label: string, title: string): Promise<TrackingIssue | undefined>;
  createIssue(repo: string, title: string, body: string, labels: string[]): Promise<TrackingIssue>;
  updateIssue(repo: string, number: number, patch: { body?: string; state?: "open" | "closed" }): Promise<TrackingIssue>;
  createIssueComment(repo: string, number: number, body: string): Promise<void>;
}

export type CheckStatus = "up-to-date" | "outdated" | "pinned" | "error";

export interface UpstreamCheckItem {
  key: string;
  target: string;
  mode: UpstreamMode;
  localOverrides: string[];
  notes?: string;
  repo: string;
  track: TrackKind;
  branch?: string;
  path?: string;
  syncedRef: string;
  syncedAt?: string;
  status: CheckStatus;
  latestRef?: string;
  latestDate?: string;
  latestSummary?: string;
  latestUrl?: string;
  compareUrl?: string;
  pinReason?: string;
  error?: string;
}

export interface UpstreamCheckReport {
  checkedAt: string;
  items: UpstreamCheckItem[];
  outdated: UpstreamCheckItem[];
  upToDate: UpstreamCheckItem[];
  pinned: UpstreamCheckItem[];
  errors: UpstreamCheckItem[];
}

const REPO_RE = /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/;
const USERNAME_RE = /^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?$/;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const STATE_MARKER_RE = /<!--\s*upstream-sync-state:(\{[\s\S]*?\})\s*-->/;
const API = "https://api.github.com";

export function upstreamKey(target: string, source: Pick<UpstreamSource, "repo" | "path">): string {
  return `${target}|${source.repo}${source.path ? `:${source.path}` : ""}`;
}

export function shortRef(ref: string): string {
  return /^[0-9a-f]{40}$/i.test(ref) ? ref.slice(0, 7) : ref;
}

export function parseUpstreamManifest(text: string): UpstreamManifest {
  const raw: unknown = JSON.parse(text);
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) throw new Error("upstream.json must be an object");
  const obj = raw as Record<string, unknown>;
  if (obj.schemaVersion !== 1) throw new Error("upstream.json schemaVersion must be 1");
  if (!Array.isArray(obj.notify) || obj.notify.some((u) => typeof u !== "string" || !USERNAME_RE.test(u))) {
    throw new Error("upstream.json notify must be a list of valid GitHub usernames");
  }
  if (typeof obj.issueTitle !== "string" || !obj.issueTitle.trim()) {
    throw new Error("upstream.json issueTitle must be a non-empty string");
  }
  if (typeof obj.issueLabel !== "string" || !obj.issueLabel.trim()) {
    throw new Error("upstream.json issueLabel must be a non-empty string");
  }
  if (!Array.isArray(obj.entries) || !obj.entries.length) {
    throw new Error("upstream.json entries must be a non-empty list");
  }

  const seenKeys = new Set<string>();
  const entries: UpstreamEntry[] = obj.entries.map((item, idx) => {
    if (!item || typeof item !== "object" || Array.isArray(item)) throw new Error(`entries[${idx}] must be an object`);
    const e = item as Record<string, unknown>;
    if (typeof e.target !== "string" || !e.target.trim() || e.target.includes("..")) {
      throw new Error(`entries[${idx}].target must be a valid relative path`);
    }
    if (e.mode !== "vendored" && e.mode !== "adapted" && e.mode !== "reference") {
      throw new Error(`entries[${idx}].mode must be vendored, adapted, or reference`);
    }
    if (e.localOverrides !== undefined && (!Array.isArray(e.localOverrides) || e.localOverrides.some((v) => typeof v !== "string" || !v.trim()))) {
      throw new Error(`entries[${idx}].localOverrides must be a list of non-empty strings`);
    }
    if (e.notes !== undefined && typeof e.notes !== "string") {
      throw new Error(`entries[${idx}].notes must be a string`);
    }
    if (!Array.isArray(e.upstreams) || !e.upstreams.length) {
      throw new Error(`entries[${idx}].upstreams must be a non-empty list`);
    }
    const upstreams: UpstreamSource[] = e.upstreams.map((u, uIdx) => {
      if (!u || typeof u !== "object" || Array.isArray(u)) throw new Error(`entries[${idx}].upstreams[${uIdx}] must be an object`);
      const s = u as Record<string, unknown>;
      if (typeof s.repo !== "string" || !REPO_RE.test(s.repo)) {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].repo must be owner/repo`);
      }
      if (s.track !== "release" && s.track !== "branch") {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].track must be release or branch`);
      }
      if (s.branch !== undefined && (typeof s.branch !== "string" || !s.branch.trim())) {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].branch must be a non-empty string`);
      }
      if (s.path !== undefined && (typeof s.path !== "string" || !s.path.trim() || s.path.startsWith("/") || s.path.includes(".."))) {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].path must be a clean relative path`);
      }
      if (typeof s.syncedRef !== "string" || !s.syncedRef.trim()) {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].syncedRef must be a non-empty string`);
      }
      if (s.syncedAt !== undefined && (typeof s.syncedAt !== "string" || !DATE_RE.test(s.syncedAt))) {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].syncedAt must be YYYY-MM-DD`);
      }
      if (s.pinned !== undefined && typeof s.pinned !== "boolean") {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].pinned must be a boolean`);
      }
      if (s.pinReason !== undefined && typeof s.pinReason !== "string") {
        throw new Error(`entries[${idx}].upstreams[${uIdx}].pinReason must be a string`);
      }
      const key = upstreamKey(e.target as string, { repo: s.repo, ...(s.path ? { path: s.path as string } : {}) });
      if (seenKeys.has(key)) throw new Error(`Duplicate upstream entry: ${key}`);
      seenKeys.add(key);
      return {
        repo: s.repo,
        track: s.track,
        ...(s.branch ? { branch: s.branch } : {}),
        ...(s.path ? { path: s.path } : {}),
        syncedRef: s.syncedRef,
        ...(s.syncedAt ? { syncedAt: s.syncedAt } : {}),
        ...(s.pinned ? { pinned: true } : {}),
        ...(s.pinReason ? { pinReason: s.pinReason } : {}),
      };
    });
    return {
      target: e.target,
      mode: e.mode,
      ...(e.localOverrides ? { localOverrides: e.localOverrides as string[] } : {}),
      ...(e.notes ? { notes: e.notes } : {}),
      upstreams,
    };
  });

  return {
    schemaVersion: 1,
    notify: obj.notify as string[],
    issueTitle: obj.issueTitle.trim(),
    issueLabel: obj.issueLabel.trim(),
    entries,
  };
}

/** Verifies every non-reference target path in `manifest` exists under `root`. */
export async function verifyManifestTargets(root: string, manifest: UpstreamManifest): Promise<string[]> {
  const missing: string[] = [];
  for (const entry of manifest.entries) {
    if (entry.mode === "reference") continue;
    const full = path.join(root, ...entry.target.split("/"));
    const ok = await access(full).then(() => true, () => false);
    if (!ok) missing.push(entry.target);
  }
  return missing;
}

export function extractNotifiedState(body: string): Record<string, string> {
  const match = STATE_MARKER_RE.exec(body);
  if (!match) return {};
  try {
    const parsed: unknown = JSON.parse(match[1]!);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return {};
    const out: Record<string, string> = {};
    for (const [k, v] of Object.entries(parsed as Record<string, unknown>)) {
      if (typeof v === "string") out[k] = v;
    }
    return out;
  } catch {
    return {};
  }
}

export function findNewlyDetected(outdated: readonly UpstreamCheckItem[], previousState: Readonly<Record<string, string>>): UpstreamCheckItem[] {
  return outdated.filter((item) => Boolean(item.latestRef) && previousState[item.key] !== item.latestRef);
}

export async function checkUpstreams(
  manifest: UpstreamManifest,
  github: Pick<UpstreamGitHubClient, "latestRelease" | "defaultBranch" | "latestCommit">,
  now: Date = new Date(),
): Promise<UpstreamCheckReport> {
  const items: UpstreamCheckItem[] = [];
  const defaultBranchCache = new Map<string, string>();

  const getDefaultBranch = async (repo: string): Promise<string> => {
    const cached = defaultBranchCache.get(repo);
    if (cached) return cached;
    const branch = await github.defaultBranch(repo);
    defaultBranchCache.set(repo, branch);
    return branch;
  };

  for (const entry of manifest.entries) {
    for (const source of entry.upstreams) {
      const key = upstreamKey(entry.target, source);
      const base = {
        key,
        target: entry.target,
        mode: entry.mode,
        localOverrides: entry.localOverrides ?? [],
        ...(entry.notes ? { notes: entry.notes } : {}),
        repo: source.repo,
        track: source.track,
        ...(source.branch ? { branch: source.branch } : {}),
        ...(source.path ? { path: source.path } : {}),
        syncedRef: source.syncedRef,
        ...(source.syncedAt ? { syncedAt: source.syncedAt } : {}),
      };

      if (source.pinned) {
        items.push({ ...base, status: "pinned", ...(source.pinReason ? { pinReason: source.pinReason } : {}) });
        continue;
      }

      try {
        if (source.track === "release") {
          const release = await github.latestRelease(source.repo);
          if (!release) {
            items.push({ ...base, status: "error", error: "No published non-draft release found" });
            continue;
          }
          const isOutdated = release.tag !== source.syncedRef;
          items.push({
            ...base,
            status: isOutdated ? "outdated" : "up-to-date",
            latestRef: release.tag,
            ...(release.publishedAt ? { latestDate: release.publishedAt.slice(0, 10) } : {}),
            ...(release.name ? { latestSummary: release.name } : {}),
            latestUrl: release.url,
            ...(isOutdated ? { compareUrl: `https://github.com/${source.repo}/compare/${encodeURIComponent(source.syncedRef)}...${encodeURIComponent(release.tag)}` } : {}),
          });
        } else {
          const branch = source.branch ?? await getDefaultBranch(source.repo);
          const commit = await github.latestCommit(source.repo, branch, source.path);
          if (!commit) {
            items.push({ ...base, branch, status: "error", error: `No commits found on ${branch}${source.path ? ` (${source.path})` : ""}` });
            continue;
          }
          const isOutdated = commit.sha !== source.syncedRef && !commit.sha.startsWith(source.syncedRef);
          items.push({
            ...base,
            branch,
            status: isOutdated ? "outdated" : "up-to-date",
            latestRef: commit.sha,
            ...(commit.date ? { latestDate: commit.date.slice(0, 10) } : {}),
            latestSummary: commit.message.split(/\r?\n/, 1)[0]!.slice(0, 100),
            latestUrl: commit.url,
            ...(isOutdated ? { compareUrl: `https://github.com/${source.repo}/compare/${encodeURIComponent(source.syncedRef)}...${encodeURIComponent(commit.sha)}` } : {}),
          });
        }
      } catch (err) {
        items.push({ ...base, status: "error", error: err instanceof Error ? err.message : String(err) });
      }
    }
  }

  return {
    checkedAt: now.toISOString(),
    items,
    outdated: items.filter((i) => i.status === "outdated"),
    upToDate: items.filter((i) => i.status === "up-to-date"),
    pinned: items.filter((i) => i.status === "pinned"),
    errors: items.filter((i) => i.status === "error"),
  };
}

function escapeCell(text: string): string {
  return text.replace(/\|/g, "\\|").replace(/\r?\n/g, " ");
}

const MODE_LABEL: Record<UpstreamMode, string> = {
  vendored: "照搬收录",
  adapted: "改造适配",
  reference: "思路参考",
};

export function renderTrackingIssueBody(report: UpstreamCheckReport): string {
  const state: Record<string, string> = {};
  for (const item of report.outdated) {
    if (item.latestRef) state[item.key] = item.latestRef;
  }

  const lines: string[] = [
    `自动巡检时间：\`${report.checkedAt}\``,
    "",
    `总计检查 **${report.items.length}** 个上游源：待同步 **${report.outdated.length}** · 已最新 **${report.upToDate.length}** · 已锁定 **${report.pinned.length}** · 异常 **${report.errors.length}**`,
    "",
  ];

  if (report.outdated.length) {
    lines.push("## 待同步更新", "");
    lines.push("| 本地路径 | 类型 | 上游仓库 | 已同步 → 最新 | 差异对比 | 本地保留文件 |");
    lines.push("| --- | --- | --- | --- | --- | --- |");
    for (const item of report.outdated) {
      const repoLabel = item.path ? `[${item.repo}](https://github.com/${item.repo}) (\`${item.path}\`)` : `[${item.repo}](https://github.com/${item.repo})`;
      const latestLink = item.latestUrl ? `[${shortRef(item.latestRef!)}](${item.latestUrl})` : `\`${shortRef(item.latestRef!)}\``;
      const versionCol = `\`${shortRef(item.syncedRef)}\` → ${latestLink}${item.latestDate ? ` (${item.latestDate})` : ""}`;
      const diffCol = item.compareUrl ? `[Compare](${item.compareUrl})` : "-";
      const overridesCol = item.localOverrides.length ? item.localOverrides.map((p) => `\`${escapeCell(p)}\``).join(", ") : "-";
      lines.push(`| \`${escapeCell(item.target)}\` | ${MODE_LABEL[item.mode]} | ${repoLabel} | ${versionCol} | ${diffCol} | ${overridesCol} |`);
    }
    lines.push("");
    lines.push("> 同步某项后，请更新 `upstream.json` 中的 `syncedRef`（及 `NOTICE` 版本号），合并到 `main` 后下次巡检会自动将其移出此表。");
    lines.push("");
  } else {
    lines.push("所有受监控的第三方 Skill 上游均已是最新状态。", "");
  }

  if (report.errors.length) {
    lines.push("<details>", `<summary>检查异常 (${report.errors.length})</summary>`, "");
    for (const item of report.errors) {
      lines.push(`- \`${item.target}\` ← \`${item.repo}\`: ${item.error ?? "unknown error"}`);
    }
    lines.push("", "</details>", "");
  }

  if (report.pinned.length) {
    lines.push("<details>", `<summary>已锁定跳过 (${report.pinned.length})</summary>`, "");
    for (const item of report.pinned) {
      lines.push(`- \`${item.target}\` ← \`${item.repo}\` (\`${shortRef(item.syncedRef)}\`)${item.pinReason ? `: ${item.pinReason}` : ""}`);
    }
    lines.push("", "</details>", "");
  }

  lines.push(`<!-- upstream-sync-state:${JSON.stringify(state)} -->`);
  return `${lines.join("\n")}\n`;
}

export function renderNotificationComment(newlyDetected: readonly UpstreamCheckItem[], notify: readonly string[]): string {
  const mentions = notify.map((u) => `@${u}`).join(" ");
  const lines: string[] = [
    mentions ? `${mentions} 检测到 **${newlyDetected.length}** 个新的 Skill 上游更新：` : `检测到 **${newlyDetected.length}** 个新的 Skill 上游更新：`,
    "",
  ];
  for (const item of newlyDetected) {
    const repoPart = item.path ? `${item.repo} (${item.path})` : item.repo;
    const comparePart = item.compareUrl ? ` · [Compare](${item.compareUrl})` : "";
    const summaryPart = item.latestSummary ? ` — ${item.latestSummary}` : "";
    lines.push(`- \`${item.target}\`（${MODE_LABEL[item.mode]}）：\`${repoPart}\` \`${shortRef(item.syncedRef)}\` → \`${shortRef(item.latestRef!)}\`${comparePart}${summaryPart}`);
  }
  lines.push("", "详情与本地保留文件列表见主贴看板；同步并合并 PR 到 `main` 后，现有 `index.yml` 会自动打包并发布到 R2。");
  return `${lines.join("\n")}\n`;
}

export interface SyncIssueResult {
  action: "noop" | "created" | "updated" | "closed";
  issueNumber?: number;
  issueUrl?: string;
  notifiedCount: number;
}

export async function syncTrackingIssue(
  repo: string,
  manifest: UpstreamManifest,
  report: UpstreamCheckReport,
  github: Pick<UpstreamGitHubClient, "ensureLabel" | "findTrackingIssue" | "createIssue" | "updateIssue" | "createIssueComment">,
): Promise<SyncIssueResult> {
  const existing = await github.findTrackingIssue(repo, manifest.issueLabel, manifest.issueTitle);
  const hasAlerts = report.outdated.length > 0 || report.errors.length > 0;

  if (!hasAlerts) {
    if (!existing) return { action: "noop", notifiedCount: 0 };
    const closed = await github.updateIssue(repo, existing.number, {
      body: renderTrackingIssueBody(report),
      state: "closed",
    });
    return { action: "closed", issueNumber: closed.number, issueUrl: closed.url, notifiedCount: 0 };
  }

  const previousState = existing ? extractNotifiedState(existing.body) : {};
  const newlyDetected = findNewlyDetected(report.outdated, previousState);
  const body = renderTrackingIssueBody(report);

  let issue: TrackingIssue;
  let action: "created" | "updated";
  if (existing) {
    issue = await github.updateIssue(repo, existing.number, { body });
    action = "updated";
  } else {
    await github.ensureLabel(repo, manifest.issueLabel);
    issue = await github.createIssue(repo, manifest.issueTitle, body, [manifest.issueLabel]);
    action = "created";
  }

  if (newlyDetected.length > 0) {
    await github.createIssueComment(repo, issue.number, renderNotificationComment(newlyDetected, manifest.notify));
  }

  return {
    action,
    issueNumber: issue.number,
    issueUrl: issue.url,
    notifiedCount: newlyDetected.length,
  };
}

type Fetch = (url: string, init?: RequestInit) => Promise<Response>;

export function createUpstreamGitHubClient(fetchFn: Fetch, token = process.env.GITHUB_TOKEN): UpstreamGitHubClient {
  const request = async (url: string, init: RequestInit = {}): Promise<Response> => {
    const headers: Record<string, string> = {
      accept: "application/vnd.github+json",
      "x-github-api-version": "2022-11-28",
      "user-agent": "ohmygame-skills-upstream-check",
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(init.body ? { "content-type": "application/json" } : {}),
    };
    return fetchFn(url, { ...init, signal: AbortSignal.timeout(30_000), headers });
  };

  const getJson = async (url: string): Promise<any> => {
    const res = await request(url);
    if (!res.ok) throw new Error(`${url}: HTTP ${res.status}`);
    return res.json();
  };

  return {
    async latestRelease(repo) {
      const res = await request(`${API}/repos/${repo}/releases/latest`);
      if (res.status === 404) return undefined;
      if (!res.ok) throw new Error(`${repo} releases/latest: HTTP ${res.status}`);
      const data: any = await res.json();
      if (typeof data.tag_name !== "string" || !data.tag_name) return undefined;
      return {
        tag: data.tag_name,
        ...(typeof data.name === "string" && data.name.trim() ? { name: data.name.trim() } : {}),
        ...(typeof data.published_at === "string" ? { publishedAt: data.published_at } : {}),
        url: typeof data.html_url === "string" ? data.html_url : `https://github.com/${repo}/releases/tag/${encodeURIComponent(data.tag_name)}`,
      };
    },

    async defaultBranch(repo) {
      const data = await getJson(`${API}/repos/${repo}`);
      if (typeof data.default_branch !== "string" || !data.default_branch) {
        throw new Error(`${repo}: missing default_branch`);
      }
      return data.default_branch;
    },

    async latestCommit(repo, branch, subPath) {
      const params = new URLSearchParams({ sha: branch, per_page: "1" });
      if (subPath) params.set("path", subPath);
      const data: any = await getJson(`${API}/repos/${repo}/commits?${params.toString()}`);
      if (!Array.isArray(data) || !data.length) return undefined;
      const item = data[0];
      if (typeof item.sha !== "string" || !item.sha) return undefined;
      return {
        sha: item.sha,
        ...(typeof item.commit?.committer?.date === "string" ? { date: item.commit.committer.date } : {}),
        message: typeof item.commit?.message === "string" ? item.commit.message : "",
        url: typeof item.html_url === "string" ? item.html_url : `https://github.com/${repo}/commit/${item.sha}`,
      };
    },

    async ensureLabel(repo, label) {
      const res = await request(`${API}/repos/${repo}/labels`, {
        method: "POST",
        body: JSON.stringify({
          name: label,
          color: "1d76db",
          description: "Automated upstream Skill update tracking",
        }),
      });
      if (!res.ok && res.status !== 422) {
        throw new Error(`Failed to ensure label ${label} on ${repo}: HTTP ${res.status}`);
      }
    },

    async findTrackingIssue(repo, label, title) {
      const params = new URLSearchParams({ state: "open", labels: label, per_page: "20" });
      const list: any = await getJson(`${API}/repos/${repo}/issues?${params.toString()}`);
      if (!Array.isArray(list)) return undefined;
      const found = list.find((item) => !item.pull_request && item.title === title) ?? list.find((item) => !item.pull_request);
      if (!found) return undefined;
      return {
        number: Number(found.number),
        title: String(found.title ?? ""),
        body: String(found.body ?? ""),
        url: String(found.html_url ?? ""),
      };
    },

    async createIssue(repo, title, body, labels) {
      const res = await request(`${API}/repos/${repo}/issues`, {
        method: "POST",
        body: JSON.stringify({ title, body, labels }),
      });
      if (!res.ok) throw new Error(`Failed to create issue on ${repo}: HTTP ${res.status}`);
      const data: any = await res.json();
      return {
        number: Number(data.number),
        title: String(data.title ?? ""),
        body: String(data.body ?? ""),
        url: String(data.html_url ?? ""),
      };
    },

    async updateIssue(repo, number, patch) {
      const res = await request(`${API}/repos/${repo}/issues/${number}`, {
        method: "PATCH",
        body: JSON.stringify(patch),
      });
      if (!res.ok) throw new Error(`Failed to update issue #${number} on ${repo}: HTTP ${res.status}`);
      const data: any = await res.json();
      return {
        number: Number(data.number),
        title: String(data.title ?? ""),
        body: String(data.body ?? ""),
        url: String(data.html_url ?? ""),
      };
    },

    async createIssueComment(repo, number, body) {
      const res = await request(`${API}/repos/${repo}/issues/${number}/comments`, {
        method: "POST",
        body: JSON.stringify({ body }),
      });
      if (!res.ok) throw new Error(`Failed to comment on issue #${number} on ${repo}: HTTP ${res.status}`);
    },
  };
}
