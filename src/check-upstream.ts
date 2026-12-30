// CLI entrypoint for checking upstream Skill repositories listed in upstream.json.
//
//   tsx src/check-upstream.ts [--manifest upstream.json] [--sync-issue] [--repo owner/repo] [--json]
//
// Without --sync-issue, prints the Markdown report to stdout (read-only).
// With --sync-issue, creates/updates/closes the rolling tracking Issue and
// posts an @mention comment only when newly detected upstream updates appear.

import { readFile } from "node:fs/promises";
import path from "node:path";
import {
  checkUpstreams,
  createUpstreamGitHubClient,
  parseUpstreamManifest,
  renderTrackingIssueBody,
  syncTrackingIssue,
  verifyManifestTargets,
} from "./upstream.ts";

export interface CliOptions {
  manifest: string;
  syncIssue: boolean;
  repo?: string;
  json: boolean;
}

export function parseCliArgs(argv: readonly string[]): CliOptions {
  const options: CliOptions = {
    manifest: "upstream.json",
    syncIssue: false,
    json: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const flag = argv[i];
    if (flag === "--sync-issue") {
      options.syncIssue = true;
      continue;
    }
    if (flag === "--json") {
      options.json = true;
      continue;
    }
    if (flag === "--manifest" || flag === "--repo") {
      const value = argv[++i];
      if (value === undefined) throw new Error(`${flag} needs a value`);
      if (flag === "--manifest") options.manifest = value;
      else options.repo = value;
      continue;
    }
    throw new Error(`Unknown flag ${flag}`);
  }
  return options;
}

async function main(): Promise<void> {
  const options = parseCliArgs(process.argv.slice(2));
  const manifestPath = path.resolve(options.manifest);
  const root = path.dirname(manifestPath);
  const manifest = parseUpstreamManifest(await readFile(manifestPath, "utf8"));
  const missing = await verifyManifestTargets(root, manifest);
  if (missing.length) {
    throw new Error(`upstream.json references missing target paths: ${missing.join(", ")}`);
  }

  const github = createUpstreamGitHubClient(fetch);
  const report = await checkUpstreams(manifest, github);

  if (options.syncIssue) {
    const repo = options.repo ?? process.env.GITHUB_REPOSITORY;
    if (!repo) throw new Error("--sync-issue requires --repo owner/repo or GITHUB_REPOSITORY");
    const result = await syncTrackingIssue(repo, manifest, report, github);
    console.log(
      `Upstream sync (${repo}): ${result.action}`
      + `${result.issueNumber ? ` #${result.issueNumber}` : ""}`
      + ` — outdated=${report.outdated.length}, newlyNotified=${result.notifiedCount}, errors=${report.errors.length}`,
    );
    if (result.issueUrl) console.log(result.issueUrl);
    return;
  }

  if (options.json) {
    console.log(JSON.stringify(report, null, 2));
  } else {
    console.log(renderTrackingIssueBody(report));
  }
}

if (import.meta.url === `file://${process.argv[1]}`) {
  main().catch((err) => {
    console.error(err instanceof Error ? err.message : String(err));
    process.exit(1);
  });
}
