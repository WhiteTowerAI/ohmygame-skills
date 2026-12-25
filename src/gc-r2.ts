// CLI entrypoint for R2 Skills market garbage collection.
// Defaults to dry-run; pass `--apply` to execute deletions in S3 batch calls.
//
//   tsx src/gc-r2.ts --bucket <name> --prefix <prefix> --endpoint <url>
//                    [--apply] [--keep-versions 3] [--keep-indexes 20]
//                    [--grace-days 14] [--index-grace-days 30]
//                    [--max-delete 500 | --unlimited-delete]

import { execFile } from "node:child_process";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { promisify } from "node:util";
import { planGc, type GcCategory, type R2Object } from "./gc.ts";
import { INDEX_FILENAME } from "./publish-diff.ts";

const execFileAsync = promisify(execFile);
const AWS_TIMEOUT_MS = 60_000;

export interface CliOptions {
  bucket: string;
  prefix: string;
  endpoint: string;
  apply: boolean;
  keepVersions: number;
  keepIndexes: number;
  graceDays: number;
  indexGraceDays: number;
  maxDelete: number;
  unlimitedDelete: boolean;
}

/** Parses a strict base-10 integer string (rejecting empty/whitespace strings that `Number("")` turns into `0`). */
export function parseStrictInt(raw: string, flag: string, min: number): number {
  if (!/^\d+$/.test(raw)) throw new Error(`${flag} must be a base-10 integer (got ${JSON.stringify(raw)})`);
  const parsed = Number(raw);
  if (!Number.isSafeInteger(parsed) || parsed < min) throw new Error(`${flag} must be >= ${min} (got ${JSON.stringify(raw)})`);
  return parsed;
}

export function parseArgs(argv: readonly string[]): CliOptions {
  const opts: CliOptions = {
    bucket: process.env.R2_BUCKET ?? "",
    prefix: process.env.R2_SKILL_INDEX_PREFIX ?? "",
    endpoint: process.env.R2_ACCOUNT_ID ? `https://${process.env.R2_ACCOUNT_ID}.r2.cloudflarestorage.com` : "",
    apply: false,
    keepVersions: 3,
    keepIndexes: 20,
    graceDays: 14,
    indexGraceDays: 30,
    maxDelete: 500,
    unlimitedDelete: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const flag = argv[i];
    if (flag === "--apply") {
      opts.apply = true;
      continue;
    }
    if (flag === "--dry-run") {
      opts.apply = false;
      continue;
    }
    if (flag === "--unlimited-delete") {
      opts.unlimitedDelete = true;
      continue;
    }
    const value = argv[++i];
    if (value === undefined) throw new Error(`${flag} needs a value`);
    if (flag === "--bucket") opts.bucket = value;
    else if (flag === "--prefix") opts.prefix = value;
    else if (flag === "--endpoint") opts.endpoint = value;
    else if (flag === "--keep-versions") opts.keepVersions = parseStrictInt(value, flag, 1);
    else if (flag === "--keep-indexes") opts.keepIndexes = parseStrictInt(value, flag, 1);
    else if (flag === "--grace-days") opts.graceDays = parseStrictInt(value, flag, 0);
    else if (flag === "--index-grace-days") opts.indexGraceDays = parseStrictInt(value, flag, 0);
    else if (flag === "--max-delete") opts.maxDelete = parseStrictInt(value, flag, 1);
    else throw new Error(`Unknown flag ${flag}`);
  }
  if (!opts.bucket || !opts.prefix || !opts.endpoint) {
    throw new Error("Specify --bucket, --prefix, and --endpoint (or R2_BUCKET, R2_SKILL_INDEX_PREFIX, R2_ACCOUNT_ID)");
  }
  if (opts.prefix.startsWith("/") || opts.prefix.endsWith("/") || opts.prefix.includes("//") || opts.prefix.split("/").includes("..")) {
    throw new Error("--prefix must be a clean relative S3 prefix without leading/trailing slashes or traversal");
  }
  let parsedEndpoint: URL;
  try {
    parsedEndpoint = new URL(opts.endpoint);
  } catch {
    throw new Error(`--endpoint is not a valid URL: ${opts.endpoint}`);
  }
  if (parsedEndpoint.protocol !== "https:") {
    throw new Error(`--endpoint must use https:// (got ${opts.endpoint})`);
  }
  return opts;
}

async function aws(args: string[], endpoint: string): Promise<string> {
  const { stdout } = await execFileAsync("aws", [...args, "--endpoint-url", endpoint], {
    maxBuffer: 64 * 1024 * 1024,
    timeout: AWS_TIMEOUT_MS,
    env: {
      AWS_REQUEST_CHECKSUM_CALCULATION: "when_required",
      AWS_RESPONSE_CHECKSUM_VALIDATION: "when_required",
      ...process.env,
    },
  });
  return stdout;
}

async function listObjects(bucket: string, prefix: string, endpoint: string): Promise<R2Object[]> {
  const fullPrefix = `${prefix}/`;
  const objects: R2Object[] = [];
  let token: string | undefined;
  for (;;) {
    const args = ["s3api", "list-objects-v2", "--no-paginate", "--max-keys", "1000", "--bucket", bucket, "--prefix", fullPrefix, "--output", "json"];
    if (token) args.push("--continuation-token", token);
    const stdout = (await aws(args, endpoint)).trim();
    if (!stdout) break;
    const raw = JSON.parse(stdout) as {
      Contents?: { Key?: string; Size?: number; LastModified?: string }[];
      IsTruncated?: boolean;
      NextContinuationToken?: string;
    };
    for (const item of raw.Contents ?? []) {
      if (!item.Key || !item.Key.startsWith(fullPrefix) || !item.LastModified) continue;
      const relative = item.Key.slice(fullPrefix.length);
      if (!relative) continue;
      const lastModified = new Date(item.LastModified);
      if (Number.isNaN(lastModified.getTime())) throw new Error(`Unparseable LastModified for ${item.Key}: ${item.LastModified}`);
      objects.push({ key: relative, size: item.Size ?? 0, lastModified });
    }
    if (raw.IsTruncated) {
      if (!raw.NextContinuationToken) throw new Error("R2 list-objects-v2 returned IsTruncated=true without NextContinuationToken");
      token = raw.NextContinuationToken;
    } else {
      break;
    }
  }
  return objects;
}

async function readTextObject(bucket: string, prefix: string, relativeKey: string, endpoint: string): Promise<string> {
  return aws(["s3", "cp", `s3://${bucket}/${prefix}/${relativeKey}`, "-", "--only-show-errors"], endpoint);
}

async function readLiveLatest(bucket: string, prefix: string, version: "v1" | "v2", endpoint: string): Promise<string | undefined> {
  const raw = JSON.parse(await readTextObject(bucket, prefix, `${version}/index.json`, endpoint)) as { latest?: unknown };
  return typeof raw?.latest === "string" && INDEX_FILENAME.test(raw.latest) ? raw.latest : undefined;
}

async function deleteBatch(bucket: string, prefix: string, keys: readonly string[], endpoint: string): Promise<void> {
  const work = await mkdtemp(path.join(tmpdir(), "ohmygame-r2-gc-"));
  try {
    const chunkSize = 1000;
    for (let i = 0; i < keys.length; i += chunkSize) {
      const chunk = keys.slice(i, i + chunkSize);
      const payloadFile = path.join(work, `delete-${i}.json`);
      await writeFile(
        payloadFile,
        JSON.stringify({
          Objects: chunk.map((key) => ({ Key: `${prefix}/${key}` })),
          Quiet: true,
        }),
      );
      // Pass payload via file:// to avoid Linux MAX_ARG_STRLEN (128 KiB) E2BIG crashes on 1,000-key batches.
      const out = await aws(["s3api", "delete-objects", "--bucket", bucket, "--delete", `file://${payloadFile}`, "--output", "json"], endpoint);
      if (out.trim()) {
        const parsed = JSON.parse(out) as { Errors?: { Key?: string; Message?: string }[] };
        if (parsed.Errors?.length) {
          throw new Error(`R2 delete errors: ${parsed.Errors.map((e) => `${e.Key}: ${e.Message}`).join("; ")}`);
        }
      }
    }
  } finally {
    await rm(work, { recursive: true, force: true });
  }
}

const mb = (bytes: number) => `${(bytes / 1024 / 1024).toFixed(2)} MB`;

async function main(): Promise<void> {
  const opts = parseArgs(process.argv.slice(2));
  const objects = await listObjects(opts.bucket, opts.prefix, opts.endpoint);
  const keySet = new Set(objects.map((o) => o.key));
  const livePointers = {
    ...(keySet.has("v1/index.json") ? { v1: await readLiveLatest(opts.bucket, opts.prefix, "v1", opts.endpoint) } : {}),
    ...(keySet.has("v2/index.json") ? { v2: await readLiveLatest(opts.bucket, opts.prefix, "v2", opts.endpoint) } : {}),
  };

  const plan = await planGc({
    objects,
    livePointers,
    readIndex: (relativeKey) => readTextObject(opts.bucket, opts.prefix, relativeKey, opts.endpoint),
    options: {
      now: new Date(),
      keepIndexes: opts.keepIndexes,
      indexGraceDays: opts.indexGraceDays,
      keepVersions: opts.keepVersions,
      graceDays: opts.graceDays,
    },
  });

  const totalKeptBytes = plan.kept.reduce((s, o) => s + o.size, 0);
  const totalDeleteBytes = plan.toDelete.reduce((s, o) => s + o.size, 0);
  console.log(`R2 GC (${opts.apply ? "APPLY" : "DRY-RUN"}) for s3://${opts.bucket}/${opts.prefix}`);
  console.log(`Retention: keepIndexes=${opts.keepIndexes} (${opts.indexGraceDays}d grace), keepVersions=${opts.keepVersions}, asset/pkg grace=${opts.graceDays}d`);
  const categories: GcCategory[] = ["v2-index", "v2-asset", "v2-package", "v1-index", "v1-asset", "v1-package", "unmanaged"];
  for (const cat of categories) {
    const row = plan.summary[cat];
    if (row.keptCount === 0 && row.deleteCount === 0) continue;
    console.log(`  ${cat.padEnd(11)} keep ${String(row.keptCount).padStart(4)} (${mb(row.keptBytes).padStart(9)}) | delete ${String(row.deleteCount).padStart(4)} (${mb(row.deleteBytes).padStart(9)})`);
  }
  console.log(`Total: keep ${plan.kept.length} (${mb(totalKeptBytes)}), delete ${plan.toDelete.length} (${mb(totalDeleteBytes)})`);

  if (!plan.toDelete.length) {
    console.log("Nothing to delete.");
    return;
  }
  if (!opts.apply) {
    for (const obj of plan.toDelete.slice(0, 50)) {
      console.log(`  [dry-run delete] ${obj.key} (${obj.size} B, ${obj.lastModified.toISOString()})`);
    }
    if (plan.toDelete.length > 50) console.log(`  ... and ${plan.toDelete.length - 50} more`);
    return;
  }
  if (!opts.unlimitedDelete && plan.toDelete.length > opts.maxDelete) {
    throw new Error(`Refusing to delete ${plan.toDelete.length} objects (exceeds --max-delete ${opts.maxDelete}); inspect with --dry-run and raise --max-delete (or pass --unlimited-delete) explicitly if expected`);
  }
  // TOCTOU guard: verify live pointers did not change while planning before executing deletes.
  const latestAfter = {
    ...(livePointers.v1 !== undefined ? { v1: await readLiveLatest(opts.bucket, opts.prefix, "v1", opts.endpoint) } : {}),
    ...(livePointers.v2 !== undefined ? { v2: await readLiveLatest(opts.bucket, opts.prefix, "v2", opts.endpoint) } : {}),
  };
  if (latestAfter.v1 !== livePointers.v1 || latestAfter.v2 !== livePointers.v2) {
    throw new Error("Refusing to delete: live index pointers changed while GC was planning; re-run GC");
  }
  await deleteBatch(opts.bucket, opts.prefix, plan.toDelete.map((o) => o.key), opts.endpoint);
  console.log(`Deleted ${plan.toDelete.length} objects (${mb(totalDeleteBytes)}).`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  await main();
}
