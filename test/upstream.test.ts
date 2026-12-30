import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { describe, it } from "node:test";
import { parseCliArgs } from "../src/check-upstream.ts";
import {
  checkUpstreams,
  extractNotifiedState,
  findNewlyDetected,
  parseUpstreamManifest,
  renderNotificationComment,
  renderTrackingIssueBody,
  syncTrackingIssue,
  verifyManifestTargets,
  type TrackingIssue,
  type UpstreamGitHubClient,
  type UpstreamManifest,
} from "../src/upstream.ts";

const NOW = new Date("2026-12-30T02:17:00.000Z");
const SHA_A = "1111111111111111111111111111111111111111";
const SHA_B = "2222222222222222222222222222222222222222";

const SAMPLE_MANIFEST: UpstreamManifest = {
  schemaVersion: 1,
  notify: ["xinyang6879"],
  issueTitle: "[Upstream] 第三方 Skill 上游更新追踪",
  issueLabel: "upstream-sync",
  entries: [
    {
      target: "skills/pixelcore",
      mode: "vendored",
      localOverrides: ["README.md", "cover.*"],
      upstreams: [{ repo: "xikhar/pixelcore", track: "release", syncedRef: "v0.3.0", syncedAt: "2026-12-24" }],
    },
    {
      target: "skills/papercraft",
      mode: "vendored",
      upstreams: [{ repo: "xikhar/papercraft", track: "branch", branch: "main", syncedRef: SHA_A }],
    },
    {
      target: "skills/pinned-one",
      mode: "adapted",
      upstreams: [{ repo: "owner/pinned", track: "release", syncedRef: "v1.0.0", pinned: true, pinReason: "waiting for v2 migration" }],
    },
  ],
};

describe("repo upstream.json", () => {
  it("parses cleanly and every non-reference target exists on disk", async () => {
    const root = path.resolve(".");
    const text = await readFile(path.join(root, "upstream.json"), "utf8");
    const manifest = parseUpstreamManifest(text);
    assert.ok(manifest.entries.length > 0);
    assert.deepEqual(manifest.notify, ["xinyang6879"]);
    const missing = await verifyManifestTargets(root, manifest);
    assert.deepEqual(missing, []);
  });
});

describe("parseUpstreamManifest & parseCliArgs", () => {
  it("rejects malformed manifest entries and duplicate keys", () => {
    assert.throws(() => parseUpstreamManifest("{}"), /schemaVersion/);
    assert.throws(
      () => parseUpstreamManifest(JSON.stringify({ ...SAMPLE_MANIFEST, notify: ["bad user!"] })),
      /notify/,
    );
    assert.throws(
      () => parseUpstreamManifest(JSON.stringify({
        ...SAMPLE_MANIFEST,
        entries: [
          {
            target: "skills/dup",
            mode: "vendored",
            upstreams: [
              { repo: "a/b", track: "release", syncedRef: "v1.0.0" },
              { repo: "a/b", track: "release", syncedRef: "v1.0.0" },
            ],
          },
        ],
      })),
      /Duplicate upstream entry/,
    );
  });

  it("parses CLI flags accurately", () => {
    assert.deepEqual(parseCliArgs([]), { manifest: "upstream.json", syncIssue: false, json: false });
    assert.deepEqual(parseCliArgs(["--manifest", "custom.json", "--sync-issue", "--repo", "WhiteTowerAI/ohmygame-skills", "--json"]), {
      manifest: "custom.json",
      syncIssue: true,
      repo: "WhiteTowerAI/ohmygame-skills",
      json: true,
    });
    assert.throws(() => parseCliArgs(["--unknown"]), /Unknown flag/);
  });
});

describe("checkUpstreams & deduplicated issue notifications", () => {
  it("detects outdated releases/commits, skips pinned entries, and notifies only newly detected updates", async () => {
    const mockRead: Pick<UpstreamGitHubClient, "latestRelease" | "defaultBranch" | "latestCommit"> = {
      async latestRelease(repo) {
        if (repo === "xikhar/pixelcore") {
          return { tag: "v0.4.0", name: "v0.4.0", publishedAt: "2026-12-27T10:00:00Z", url: "https://example.test/pixelcore/v0.4.0" };
        }
        return undefined;
      },
      async defaultBranch() {
        return "main";
      },
      async latestCommit(repo) {
        if (repo === "xikhar/papercraft") {
          return { sha: SHA_B, date: "2026-12-28T00:00:00Z", message: "fix: fold physics", url: `https://example.test/papercraft/${SHA_B}` };
        }
        return undefined;
      },
    };

    const report = await checkUpstreams(SAMPLE_MANIFEST, mockRead, NOW);
    assert.equal(report.outdated.length, 2);
    assert.equal(report.pinned.length, 1);
    assert.equal(report.errors.length, 0);

    const body = renderTrackingIssueBody(report);
    const extracted = extractNotifiedState(body);
    assert.deepEqual(extracted, {
      "skills/pixelcore|xikhar/pixelcore": "v0.4.0",
      "skills/papercraft|xikhar/papercraft": SHA_B,
    });
    assert.equal(findNewlyDetected(report.outdated, extracted).length, 0);

    const comments: string[] = [];
    let currentIssue: TrackingIssue | undefined;
    let closedCount = 0;

    const mockIssues: Pick<UpstreamGitHubClient, "ensureLabel" | "findTrackingIssue" | "createIssue" | "updateIssue" | "createIssueComment"> = {
      async ensureLabel() {},
      async findTrackingIssue() {
        return currentIssue;
      },
      async createIssue(_repo, title, issueBody) {
        currentIssue = { number: 42, title, body: issueBody, url: "https://example.test/issues/42" };
        return currentIssue;
      },
      async updateIssue(_repo, _num, patch) {
        if (patch.body !== undefined) currentIssue = { ...currentIssue!, body: patch.body };
        if (patch.state === "closed") {
          closedCount += 1;
          currentIssue = undefined;
        }
        return { number: 42, title: SAMPLE_MANIFEST.issueTitle, body: patch.body ?? "", url: "https://example.test/issues/42" };
      },
      async createIssueComment(_repo, _num, commentBody) {
        comments.push(commentBody);
      },
    };

    // Day 1: creates tracking issue and posts 1 @xinyang6879 notification comment.
    const first = await syncTrackingIssue("WhiteTowerAI/ohmygame-skills", SAMPLE_MANIFEST, report, mockIssues);
    assert.equal(first.action, "created");
    assert.equal(first.notifiedCount, 2);
    assert.equal(comments.length, 1);
    assert.match(comments[0]!, /@xinyang6879/);
    assert.match(comments[0]!, /v0\.4\.0/);

    // Day 2 (same versions still pending): updates issue body silently, ZERO new comments / emails.
    const second = await syncTrackingIssue("WhiteTowerAI/ohmygame-skills", SAMPLE_MANIFEST, report, mockIssues);
    assert.equal(second.action, "updated");
    assert.equal(second.notifiedCount, 0);
    assert.equal(comments.length, 1);

    // Day 3 (pixelcore bumps again to v0.5.0): notifies ONLY pixelcore, not papercraft.
    const bumpedReport = await checkUpstreams(SAMPLE_MANIFEST, {
      ...mockRead,
      async latestRelease() {
        return { tag: "v0.5.0", name: "v0.5.0", publishedAt: "2026-12-30T01:00:00Z", url: "https://example.test/pixelcore/v0.5.0" };
      },
    }, NOW);
    const third = await syncTrackingIssue("WhiteTowerAI/ohmygame-skills", SAMPLE_MANIFEST, bumpedReport, mockIssues);
    assert.equal(third.action, "updated");
    assert.equal(third.notifiedCount, 1);
    assert.equal(comments.length, 2);
    assert.match(comments[1]!, /v0\.5\.0/);
    assert.doesNotMatch(comments[1]!, /papercraft/);

    // Day 4 (all synced): closes the tracking issue cleanly without notifying.
    const cleanReport = await checkUpstreams(SAMPLE_MANIFEST, {
      async latestRelease() {
        return { tag: "v0.3.0", url: "https://example.test/pixelcore/v0.3.0" };
      },
      async defaultBranch() {
        return "main";
      },
      async latestCommit() {
        return { sha: SHA_A, message: "init", url: `https://example.test/papercraft/${SHA_A}` };
      },
    }, NOW);
    const fourth = await syncTrackingIssue("WhiteTowerAI/ohmygame-skills", SAMPLE_MANIFEST, cleanReport, mockIssues);
    assert.equal(fourth.action, "closed");
    assert.equal(fourth.notifiedCount, 0);
    assert.equal(closedCount, 1);

    // Day 5 (still all synced, no open issue): noop.
    const fifth = await syncTrackingIssue("WhiteTowerAI/ohmygame-skills", SAMPLE_MANIFEST, cleanReport, mockIssues);
    assert.equal(fifth.action, "noop");
  });

  it("renders notification comment cleanly without mentions when notify is empty", () => {
    const text = renderNotificationComment([
      {
        key: "skills/pixelcore|xikhar/pixelcore",
        target: "skills/pixelcore",
        mode: "vendored",
        localOverrides: [],
        repo: "xikhar/pixelcore",
        track: "release",
        syncedRef: "v0.3.0",
        status: "outdated",
        latestRef: "v0.4.0",
        compareUrl: "https://example.test/compare/v0.3.0...v0.4.0",
      },
    ], []);
    assert.doesNotMatch(text, /^@/);
    assert.match(text, /v0\.3\.0.*v0\.4\.0/);
  });
});
