// Pure, fail-closed garbage-collection planner for the Skills market R2 prefix.
//
// Zero-UX-impact retention policy:
//   - Live pointers (`v1/index.json`, `v2/index.json`) and unknown/unmanaged paths are NEVER deleted.
//   - Historical indexes (`v1/index.<sha>.json`, `v2/index.<sha>.json`):
//       always keep live latest + newest `keepIndexes` (20) + anything within `indexGraceDays` (30d).
//   - Packages (`packages/<pub>/<name>/<ver>-<sha>.zip` for v2 and `packages/<name>/<ver>-<sha>.zip` for v1):
//       always keep anything referenced by ANY kept index + anything within `graceDays` (14d)
//       + for Skills still in the live index, the newest `keepVersions` (3) packages per Skill.
//   - Assets (`v1/assets/<64-hex>.<ext>`, `v2/assets/<64-hex>.<ext>`):
//       Mark & Sweep from ALL kept indexes + anything within `graceDays` (14d).
//
// Fails closed (throws without proposing deletions) if:
//   - A schema version has managed objects under the prefix without a valid live pointer;
//   - Any kept index snapshot fails SHA-256 verification, schema validation, or reference parsing;
//   - Any object referenced by a live index is missing from the bucket listing (partial listing guard).

import { createHash } from "node:crypto";
import { INDEX_FILENAME } from "./publish-diff.ts";

export interface R2Object {
  /** Key relative to `R2_SKILL_INDEX_PREFIX/` (using forward slashes, no leading slash). */
  key: string;
  size: number;
  lastModified: Date;
}

export interface GcOptions {
  now: Date;
  /** Number of newest historical index snapshots to retain per schema version (default 20). */
  keepIndexes?: number;
  /** Minimum age in days before an unpinned historical index snapshot may be deleted (default 30). */
  indexGraceDays?: number;
  /** Number of newest `.zip` releases to retain per active Skill (default 3). */
  keepVersions?: number;
  /** Minimum age in days before any unreferenced package or asset may be deleted (default 14). */
  graceDays?: number;
}

export interface GcInput {
  objects: readonly R2Object[];
  /** Live `latest` filenames read from `v1/index.json` and `v2/index.json`. */
  livePointers: { v1?: string; v2?: string };
  /** Reads the raw UTF-8 bytes/text of a kept index snapshot by its relative key (`v2/index.<sha>.json`). */
  readIndex: (relativeKey: string) => Promise<string | Buffer>;
  options: GcOptions;
}

export type GcCategory = "v1-index" | "v2-index" | "v1-asset" | "v2-asset" | "v1-package" | "v2-package" | "unmanaged";

export interface GcPlan {
  kept: R2Object[];
  toDelete: R2Object[];
  unmanaged: R2Object[];
  summary: Record<GcCategory, { keptCount: number; keptBytes: number; deleteCount: number; deleteBytes: number }>;
}

const DAY_MS = 24 * 60 * 60 * 1000;
const V1_INDEX_RE = /^v1\/(index\.([0-9a-f]{64})\.json)$/;
const V2_INDEX_RE = /^v2\/(index\.([0-9a-f]{64})\.json)$/;
/** Only digest-named assets emitted by the index builders (covers, motion previews, READMEs). */
const DIGEST_ASSET_FILE = "[0-9a-f]{64}\\.(?:avif|gif|jpe?g|png|svg|webp|m4a|mp3|ogg|wav|mp4|mov|webm|glb|md)";
const V1_ASSET_RE = new RegExp(`^v1\\/assets\\/${DIGEST_ASSET_FILE}$`);
const V2_ASSET_RE = new RegExp(`^v2\\/assets\\/${DIGEST_ASSET_FILE}$`);
/** Matches `mirrorPathV2` (`packages/<publisher>/<skill>/<16-hex>-<64-hex>.zip`). */
const V2_PACKAGE_RE = /^packages\/((?!\.+$)[a-z0-9_.-]+)\/([a-z0-9]+(?:-[a-z0-9]+)*)\/[0-9a-f]{16}-[0-9a-f]{64}\.zip$/;
/** Matches `mirrorPath` (`packages/<skill>/<16-hex>-<64-hex>.zip`). */
const V1_PACKAGE_RE = /^packages\/([a-z0-9]+(?:-[a-z0-9]+)*)\/[0-9a-f]{16}-[0-9a-f]{64}\.zip$/;

const newestFirst = (a: R2Object, b: R2Object): number => {
  const diff = b.lastModified.getTime() - a.lastModified.getTime();
  return diff !== 0 ? diff : b.key.localeCompare(a.key);
};

/**
 * Extracts the `packages/...` relative key from an index release URL for a specific schema version.
 * Scans `/packages/` left-to-right against the exact schema regex so publishers or Skills named `packages`
 * (e.g. `packages/bob/packages/<ver>-<sha>.zip` or `packages/packages/hero/<ver>-<sha>.zip`) never collide.
 */
export function packageKeyFromUrl(url: unknown, version: "v1" | "v2"): string | undefined {
  if (typeof url !== "string") return undefined;
  const re = version === "v2" ? V2_PACKAGE_RE : V1_PACKAGE_RE;
  try {
    const pathname = new URL(url).pathname;
    let searchFrom = 0;
    for (;;) {
      const at = pathname.indexOf("/packages/", searchFrom);
      if (at < 0) return undefined;
      const candidate = pathname.slice(at + 1);
      if (re.test(candidate)) return candidate;
      searchFrom = at + 1;
    }
  } catch {
    return undefined;
  }
}

interface ParsedIndexLike {
  schemaVersion: 1 | 2;
  skills: {
    id?: unknown;
    name?: unknown;
    cover?: unknown;
    motion?: unknown;
    readme?: unknown;
    readmes?: unknown;
    release?: { url?: unknown };
  }[];
  collections?: {
    cover?: unknown;
    readme?: unknown;
    readmes?: unknown;
  }[];
}

function parseAndVerifyIndex(raw: string | Buffer, key: string, expectedVersion: 1 | 2): ParsedIndexLike {
  const match = (expectedVersion === 1 ? V1_INDEX_RE : V2_INDEX_RE).exec(key);
  if (!match) throw new Error(`${key}: unexpected index key`);
  const expectedDigest = match[2]!;
  const bytes = typeof raw === "string" ? Buffer.from(raw, "utf8") : raw;
  const actualDigest = createHash("sha256").update(bytes).digest("hex");
  if (actualDigest !== expectedDigest) {
    throw new Error(`${key}: SHA-256 mismatch (expected ${expectedDigest}, got ${actualDigest})`);
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(bytes.toString("utf8"));
  } catch (cause) {
    throw new Error(`${key}: invalid JSON (${cause instanceof Error ? cause.message : String(cause)})`);
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error(`${key}: index is not a JSON object`);
  const record = parsed as Partial<ParsedIndexLike>;
  if (record.schemaVersion !== expectedVersion) {
    throw new Error(`${key}: expected schemaVersion ${expectedVersion}, got ${JSON.stringify(record.schemaVersion)}`);
  }
  if (!Array.isArray(record.skills)) throw new Error(`${key}: index has no skills array`);
  if (record.collections !== undefined && !Array.isArray(record.collections)) throw new Error(`${key}: collections is not an array`);
  return record as ParsedIndexLike;
}

function normalizeAssetKey(version: "v1" | "v2", value: unknown, sourceKey: string): string | undefined {
  if (value === undefined || value === null) return undefined;
  if (typeof value !== "string") throw new Error(`${sourceKey}: non-string asset reference`);
  const trimmed = value.trim();
  if (!trimmed) return undefined;
  if (/^[a-z][a-z0-9+.-]*:/i.test(trimmed)) return undefined;
  const bare = trimmed.split(/[?#]/)[0]!.replace(/^(?:\.\/|\/)+/, "");
  if (!bare.startsWith("assets/")) throw new Error(`${sourceKey}: unexpected local asset path ${JSON.stringify(value)}`);
  return `${version}/${bare}`;
}

function collectAssets(version: "v1" | "v2", index: ParsedIndexLike, sourceKey: string, target: Set<string>): void {
  const add = (value: unknown) => {
    const key = normalizeAssetKey(version, value, sourceKey);
    if (key) target.add(key);
  };
  const addMap = (raw: unknown) => {
    if (raw === undefined || raw === null) return;
    if (typeof raw !== "object" || Array.isArray(raw)) throw new Error(`${sourceKey}: invalid readmes map`);
    for (const value of Object.values(raw as Record<string, unknown>)) add(value);
  };
  for (const skill of index.skills) {
    if (!skill || typeof skill !== "object") throw new Error(`${sourceKey}: invalid skill entry`);
    add(skill.cover);
    add(skill.motion);
    add(skill.readme);
    addMap(skill.readmes);
  }
  for (const collection of index.collections ?? []) {
    if (!collection || typeof collection !== "object") throw new Error(`${sourceKey}: invalid collection entry`);
    add(collection.cover);
    add(collection.readme);
    addMap(collection.readmes);
  }
}

function collectPackages(version: "v1" | "v2", index: ParsedIndexLike, sourceKey: string, target: Set<string>): void {
  for (const skill of index.skills) {
    if (!skill || typeof skill !== "object") throw new Error(`${sourceKey}: invalid skill entry`);
    const key = packageKeyFromUrl(skill.release?.url, version);
    if (!key) {
      throw new Error(`${sourceKey}: skill ${JSON.stringify(skill.id ?? skill.name)} has unparseable ${version} release.url (${JSON.stringify(skill.release?.url)})`);
    }
    target.add(key);
  }
}

function emptySummary(): GcPlan["summary"] {
  const slot = () => ({ keptCount: 0, keptBytes: 0, deleteCount: 0, deleteBytes: 0 });
  return {
    "v1-index": slot(),
    "v2-index": slot(),
    "v1-asset": slot(),
    "v2-asset": slot(),
    "v1-package": slot(),
    "v2-package": slot(),
    unmanaged: slot(),
  };
}

/** Plans which R2 objects under the Skills index prefix are safe to delete. */
export async function planGc(input: GcInput): Promise<GcPlan> {
  const keepIndexes = input.options.keepIndexes ?? 20;
  const indexGraceDays = input.options.indexGraceDays ?? 30;
  const keepVersions = input.options.keepVersions ?? 3;
  const graceDays = input.options.graceDays ?? 14;
  const nowMs = input.options.now.getTime();
  if (!Number.isFinite(nowMs) || keepIndexes < 1 || indexGraceDays < 0 || keepVersions < 1 || graceDays < 0) {
    throw new Error("Invalid GC options");
  }

  const byKey = new Map<string, R2Object>();
  for (const obj of input.objects) byKey.set(obj.key, obj);

  const v1Indexes: R2Object[] = [];
  const v2Indexes: R2Object[] = [];
  const v1Assets: R2Object[] = [];
  const v2Assets: R2Object[] = [];
  const v1Packages: R2Object[] = [];
  const v2Packages: R2Object[] = [];
  const unmanaged: R2Object[] = [];

  for (const obj of byKey.values()) {
    if (V1_INDEX_RE.test(obj.key)) v1Indexes.push(obj);
    else if (V2_INDEX_RE.test(obj.key)) v2Indexes.push(obj);
    else if (V1_ASSET_RE.test(obj.key)) v1Assets.push(obj);
    else if (V2_ASSET_RE.test(obj.key)) v2Assets.push(obj);
    else if (V2_PACKAGE_RE.test(obj.key)) v2Packages.push(obj);
    else if (V1_PACKAGE_RE.test(obj.key)) v1Packages.push(obj);
    else unmanaged.push(obj);
  }

  const hasV1Pointer = byKey.has("v1/index.json");
  const hasV2Pointer = byKey.has("v2/index.json");
  if (!hasV1Pointer && !hasV2Pointer) {
    throw new Error("Refusing to run GC: neither v1/index.json nor v2/index.json exists under prefix");
  }
  // Fail closed per schema version: never sweep a schema whose live pointer is missing while its objects still exist.
  if (!hasV1Pointer && (v1Indexes.length || v1Assets.length || v1Packages.length)) {
    throw new Error("Refusing to run GC: v1 objects exist under prefix but v1/index.json is missing");
  }
  if (!hasV2Pointer && (v2Indexes.length || v2Assets.length || v2Packages.length)) {
    throw new Error("Refusing to run GC: v2 objects exist under prefix but v2/index.json is missing");
  }

  const liveV1Key = hasV1Pointer ? validateLive("v1", input.livePointers.v1, byKey) : undefined;
  const liveV2Key = hasV2Pointer ? validateLive("v2", input.livePointers.v2, byKey) : undefined;

  const indexCutoffMs = nowMs - indexGraceDays * DAY_MS;
  const graceCutoffMs = nowMs - graceDays * DAY_MS;

  const selectKeptIndexes = (all: R2Object[], liveKey: string | undefined): Set<string> => {
    const keep = new Set<string>();
    if (liveKey) keep.add(liveKey);
    const sorted = [...all].sort(newestFirst);
    for (const obj of sorted.slice(0, keepIndexes)) keep.add(obj.key);
    for (const obj of sorted) {
      if (obj.lastModified.getTime() >= indexCutoffMs) keep.add(obj.key);
    }
    return keep;
  };

  const keptV1Indexes = selectKeptIndexes(v1Indexes, liveV1Key);
  const keptV2Indexes = selectKeptIndexes(v2Indexes, liveV2Key);

  const markedV1Assets = new Set<string>();
  const markedV2Assets = new Set<string>();
  const markedPackages = new Set<string>();
  const activeV1Skills = new Set<string>();
  const activeV2Skills = new Set<string>();

  const loadConcurrently = async (keys: readonly string[], version: 1 | 2): Promise<[string, ParsedIndexLike][]> => {
    const out: [string, ParsedIndexLike][] = [];
    const concurrency = 8;
    for (let i = 0; i < keys.length; i += concurrency) {
      const slice = keys.slice(i, i + concurrency);
      const batch = await Promise.all(
        slice.map(async (key): Promise<[string, ParsedIndexLike]> => [key, parseAndVerifyIndex(await input.readIndex(key), key, version)]),
      );
      out.push(...batch);
    }
    return out;
  };

  for (const [key, parsed] of await loadConcurrently([...keptV1Indexes], 1)) {
    const liveAssets = new Set<string>();
    const livePkgs = new Set<string>();
    collectAssets("v1", parsed, key, key === liveV1Key ? liveAssets : markedV1Assets);
    collectPackages("v1", parsed, key, key === liveV1Key ? livePkgs : markedPackages);
    if (key === liveV1Key) {
      for (const asset of liveAssets) {
        if (!byKey.has(asset)) throw new Error(`Refusing to run GC: live v1 index references missing asset ${asset}`);
        markedV1Assets.add(asset);
      }
      for (const pkg of livePkgs) {
        if (!byKey.has(pkg)) throw new Error(`Refusing to run GC: live v1 index references missing package ${pkg}`);
        markedPackages.add(pkg);
      }
      for (const skill of parsed.skills) {
        if (typeof skill.name !== "string" || !skill.name) throw new Error(`${key}: v1 skill is missing name`);
        activeV1Skills.add(skill.name);
      }
    }
  }
  for (const [key, parsed] of await loadConcurrently([...keptV2Indexes], 2)) {
    const liveAssets = new Set<string>();
    const livePkgs = new Set<string>();
    collectAssets("v2", parsed, key, key === liveV2Key ? liveAssets : markedV2Assets);
    collectPackages("v2", parsed, key, key === liveV2Key ? livePkgs : markedPackages);
    if (key === liveV2Key) {
      for (const asset of liveAssets) {
        if (!byKey.has(asset)) throw new Error(`Refusing to run GC: live v2 index references missing asset ${asset}`);
        markedV2Assets.add(asset);
      }
      for (const pkg of livePkgs) {
        if (!byKey.has(pkg)) throw new Error(`Refusing to run GC: live v2 index references missing package ${pkg}`);
        markedPackages.add(pkg);
      }
      for (const skill of parsed.skills) {
        if (typeof skill.id !== "string" || !skill.id) throw new Error(`${key}: v2 skill is missing id`);
        activeV2Skills.add(skill.id);
      }
    }
  }

  // Group packages by Skill so each active Skill retains at least its newest `keepVersions` releases.
  const keptByVersionLimit = new Set<string>();
  const groupV2 = new Map<string, R2Object[]>();
  for (const obj of v2Packages) {
    const match = V2_PACKAGE_RE.exec(obj.key)!;
    const skillId = `${match[1]}/${match[2]}`;
    const list = groupV2.get(skillId);
    if (list) list.push(obj);
    else groupV2.set(skillId, [obj]);
  }
  for (const [skillId, list] of groupV2) {
    if (!activeV2Skills.has(skillId)) continue;
    for (const obj of [...list].sort(newestFirst).slice(0, keepVersions)) keptByVersionLimit.add(obj.key);
  }

  const groupV1 = new Map<string, R2Object[]>();
  for (const obj of v1Packages) {
    const match = V1_PACKAGE_RE.exec(obj.key)!;
    const skillName = match[1]!;
    const list = groupV1.get(skillName);
    if (list) list.push(obj);
    else groupV1.set(skillName, [obj]);
  }
  for (const [skillName, list] of groupV1) {
    if (!activeV1Skills.has(skillName)) continue;
    for (const obj of [...list].sort(newestFirst).slice(0, keepVersions)) keptByVersionLimit.add(obj.key);
  }

  const kept: R2Object[] = [];
  const toDelete: R2Object[] = [];
  const summary = emptySummary();

  const decide = (category: GcCategory, obj: R2Object, keep: boolean) => {
    const bucket = summary[category];
    if (keep) {
      kept.push(obj);
      bucket.keptCount += 1;
      bucket.keptBytes += obj.size;
    } else {
      toDelete.push(obj);
      bucket.deleteCount += 1;
      bucket.deleteBytes += obj.size;
    }
  };

  for (const obj of v1Indexes) decide("v1-index", obj, keptV1Indexes.has(obj.key));
  for (const obj of v2Indexes) decide("v2-index", obj, keptV2Indexes.has(obj.key));
  for (const obj of v1Assets) decide("v1-asset", obj, markedV1Assets.has(obj.key) || obj.lastModified.getTime() >= graceCutoffMs);
  for (const obj of v2Assets) decide("v2-asset", obj, markedV2Assets.has(obj.key) || obj.lastModified.getTime() >= graceCutoffMs);
  for (const obj of v1Packages) decide("v1-package", obj, markedPackages.has(obj.key) || keptByVersionLimit.has(obj.key) || obj.lastModified.getTime() >= graceCutoffMs);
  for (const obj of v2Packages) decide("v2-package", obj, markedPackages.has(obj.key) || keptByVersionLimit.has(obj.key) || obj.lastModified.getTime() >= graceCutoffMs);
  for (const obj of unmanaged) decide("unmanaged", obj, true);

  toDelete.sort((a, b) => a.key.localeCompare(b.key));
  kept.sort((a, b) => a.key.localeCompare(b.key));
  return { kept, toDelete, unmanaged, summary };
}

function validateLive(version: "v1" | "v2", latest: string | undefined, byKey: ReadonlyMap<string, R2Object>): string {
  if (!latest || !INDEX_FILENAME.test(latest)) {
    throw new Error(`Refusing to run GC: ${version}/index.json has missing or invalid latest filename (${JSON.stringify(latest)})`);
  }
  const key = `${version}/${latest}`;
  if (!byKey.has(key)) {
    throw new Error(`Refusing to run GC: live ${version} index ${key} is missing from bucket listing`);
  }
  return key;
}
