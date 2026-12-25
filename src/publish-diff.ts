// Compares a newly built Skills index (v1 or v2) against the currently published
// live index, ignoring volatile build metadata (`generatedAt`, `commit`), while
// also verifying the remote pointer's integrity (signed, valid digest matching
// the snapshot bytes). Scheduled CI runs skip redundant R2 writes when nothing
// visible to apps changed.
//
// CLI usage:
//   tsx src/publish-diff.ts <local-index-dir> <remote-pointer-json> <remote-index-json>
// Exit 0 when remote pointer is valid & content is identical (no-op skip);
// Exit 1 when changed, corrupt, unsigned, or unreadable (upload);
// Exit 2 on invalid CLI arguments.

import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { isDeepStrictEqual } from "node:util";

export const INDEX_FILENAME = /^index\.([0-9a-f]{64})\.json$/;

/** Strips top-level build timestamps/commit SHAs and normalizes collection order for content comparison. */
export function stripVolatileIndexFields(index: unknown): Record<string, unknown> | undefined {
  if (!index || typeof index !== "object" || Array.isArray(index)) return undefined;
  const record = index as Record<string, unknown>;
  if (!Array.isArray(record.skills)) return undefined;
  const { generatedAt: _generatedAt, commit: _commit, collections, ...stable } = record;
  if (Array.isArray(collections)) {
    stable.collections = [...collections].sort((a, b) => {
      const idA = a && typeof a === "object" ? String((a as { id?: unknown }).id ?? "") : "";
      const idB = b && typeof b === "object" ? String((b as { id?: unknown }).id ?? "") : "";
      return idA < idB ? -1 : idA > idB ? 1 : 0;
    });
  }
  return stable;
}

/** True when two parsed Skills indexes have identical app-visible content. */
export function sameIndexContent(local: unknown, remote: unknown): boolean {
  const a = stripVolatileIndexFields(local);
  const b = stripVolatileIndexFields(remote);
  if (!a || !b) return false;
  return isDeepStrictEqual(a, b);
}

/** Validates that a live remote pointer is signed, well-formed, and matches the remote index bytes. */
export function validPublishedPointer(pointer: unknown, remoteIndexBytes: Buffer): boolean {
  if (!pointer || typeof pointer !== "object" || Array.isArray(pointer)) return false;
  const record = pointer as { schemaVersion?: unknown; latest?: unknown; sha256?: unknown; unsigned?: unknown };
  if (record.schemaVersion !== 1 || record.unsigned === true) return false;
  if (typeof record.latest !== "string" || typeof record.sha256 !== "string") return false;
  const match = INDEX_FILENAME.exec(record.latest);
  if (!match || match[1] !== record.sha256) return false;
  const actual = createHash("sha256").update(remoteIndexBytes).digest("hex");
  return actual === record.sha256;
}

/** Reads `index.json` in `dir` and returns the validated `latest` index filename. */
export async function readPointerLatest(pointerFile: string): Promise<string | undefined> {
  try {
    const raw = JSON.parse(await readFile(pointerFile, "utf8")) as { latest?: unknown };
    return typeof raw.latest === "string" && INDEX_FILENAME.test(raw.latest) ? raw.latest : undefined;
  } catch {
    return undefined;
  }
}

async function main(): Promise<void> {
  const [localDir, remotePointerFile, remoteIndexFile] = process.argv.slice(2);
  if (!localDir || !remotePointerFile || !remoteIndexFile) {
    console.error("Usage: tsx src/publish-diff.ts <local-index-dir> <remote-pointer-json> <remote-index-json>");
    process.exit(2);
  }
  const latest = await readPointerLatest(path.join(localDir, "index.json"));
  if (!latest) process.exit(1);
  try {
    const [localBytes, remotePointerText, remoteIndexBytes] = await Promise.all([
      readFile(path.join(localDir, latest)),
      readFile(remotePointerFile, "utf8"),
      readFile(remoteIndexFile),
    ]);
    const remotePointer = JSON.parse(remotePointerText);
    if (!validPublishedPointer(remotePointer, remoteIndexBytes)) process.exit(1);
    const local = JSON.parse(localBytes.toString("utf8"));
    const remote = JSON.parse(remoteIndexBytes.toString("utf8"));
    process.exit(sameIndexContent(local, remote) ? 0 : 1);
  } catch {
    process.exit(1);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  await main();
}
