// Finds Skills people publish on GitHub: public repositories with the
// `ohmygame-skill` topic, and their newest release. The network comes in
// through `GitHubApi`, so tests can stand in for it.

/** A repository the topic search found. */
export interface FoundRepository {
  /** As GitHub spells it. */
  owner: string;
  repo: string;
  description?: string;
  /** The owner's avatar, when GitHub gives one at its usual address. */
  avatar?: string;
}

/** One release, as GitHub lists it. */
export interface FoundRelease {
  id: number;
  tag: string;
  draft: boolean;
  prerelease: boolean;
  publishedAt?: string;
}

/** GitHub answered with an error. */
export class GitHubError extends Error {
  constructor(readonly status: number, url: string) {
    super(`${url}: HTTP ${status}`);
  }
}

/** What the index reads from GitHub. Each throws when GitHub can't answer. */
export interface GitHubApi {
  repositories(topic: string): Promise<FoundRepository[]>;
  /** Its newest releases, at most 100, newest first. */
  releases(owner: string, repo: string): Promise<FoundRelease[]>;
  /** The commit a tag points to. */
  commit(owner: string, repo: string, tag: string): Promise<string>;
}

const API = "https://api.github.com";
const AVATAR = /^https:\/\/avatars\.githubusercontent\.com\/u\/[0-9]{1,12}(?:\?v=[0-9]{1,4})?$/;
const SAFE_NAME = /^[A-Za-z0-9_.-]+$/;

type Fetch = (url: string, init?: RequestInit) => Promise<Response>;

/** Where GitHub serves a commit's files, as one tar.gz with the repository's folder at its top. */
export function sourceArchive(owner: string, repo: string, commit: string): string {
  return `https://codeload.github.com/${owner}/${repo}/tar.gz/${commit}`;
}

/** GitHub's API through `fetch`, with the token when there is one. */
export function githubApi(fetch: Fetch, token = process.env.GITHUB_TOKEN): GitHubApi {
  const get = async (url: string): Promise<any> => {
    const response = await fetch(url, {
      signal: AbortSignal.timeout(30_000),
      headers: {
        accept: "application/vnd.github+json",
        "x-github-api-version": "2022-11-28",
        ...(token ? { authorization: `Bearer ${token}` } : {}),
      },
    });
    if (!response.ok) throw new GitHubError(response.status, url);
    return response.json();
  };
  const name = (value: unknown) => {
    if (typeof value !== "string" || !SAFE_NAME.test(value) || /^\.+$/.test(value)) throw new Error(`GitHub gave an unexpected name ${JSON.stringify(value)}`);
    return value;
  };
  return {
    async repositories(topic) {
      const found: FoundRepository[] = [];
      // Search gives at most 1000 results, 100 a page.
      for (let page = 1; page <= 10; page++) {
        const data = await get(`${API}/search/repositories?q=${encodeURIComponent(`topic:${topic} is:public fork:false`)}&sort=updated&per_page=100&page=${page}`);
        // A search that timed out answers with what it found so far; publishing that would drop the rest.
        if (data.incomplete_results === true) throw new Error("GitHub's search timed out before finding every repository");
        const items: any[] = Array.isArray(data.items) ? data.items : [];
        for (const item of items) {
          const avatar = item.owner?.avatar_url;
          found.push({
            owner: name(item.owner?.login),
            repo: name(item.name),
            ...(typeof item.description === "string" && item.description.trim() ? { description: item.description.trim().slice(0, 2000) } : {}),
            ...(typeof avatar === "string" && AVATAR.test(avatar) ? { avatar } : {}),
          });
        }
        if (items.length < 100) break;
      }
      return found;
    },
    async releases(owner, repo) {
      // Only the newest page, so one repository can't spend the run's API budget.
      const items: any[] = await get(`${API}/repos/${owner}/${repo}/releases?per_page=100`);
      return items.map((item): FoundRelease => ({
        id: Number(item.id),
        tag: String(item.tag_name ?? ""),
        draft: item.draft === true,
        prerelease: item.prerelease === true,
        ...(typeof item.published_at === "string" ? { publishedAt: item.published_at } : {}),
      }));
    },
    async commit(owner, repo, tag) {
      const data = await get(`${API}/repos/${owner}/${repo}/commits/${encodeURIComponent(tag)}`);
      if (typeof data.sha !== "string" || !/^[0-9a-f]{40}$/.test(data.sha)) throw new Error(`${owner}/${repo} ${tag} has no commit`);
      return data.sha;
    },
  };
}

/** The release a repository's Skills are listed from: its newest one that is neither a draft nor a pre-release. */
export function currentRelease(releases: readonly FoundRelease[]): FoundRelease | undefined {
  return releases
    .filter((release) => !release.draft && !release.prerelease && release.tag)
    .sort((a, b) => (b.publishedAt ?? "").localeCompare(a.publishedAt ?? ""))[0];
}

/** When a repository first released, whatever became of that release: the date its Skills are claimed by. */
export function firstReleased(releases: readonly FoundRelease[]): string | undefined {
  return releases.filter((release) => !release.draft && release.publishedAt).map((release) => release.publishedAt!).sort()[0];
}
