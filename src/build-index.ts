// Builds the Skills indexes the app reads.
//
//   tsx src/build-index.ts [--out DIR] [--archives DIR] [--mirror URL] [--commit SHA] [--unsigned]
//                          [--v2-out DIR (--cache FILE --keep DIR [--only owner/repo]... | --official-only)]
//
// Index v1 (this repository's Skills, by name) goes to --out; index v2 (these
// and the Skills published on GitHub with the `ohmygame-skill` topic, by
// `publisher/name`) to --v2-out, reading GitHub with GITHUB_TOKEN. --cache and
// --keep hold what earlier runs found, so a release is read once.
//
// The market's signing key comes from the environment: MARKET_RELEASE_KEY (an
// Ed25519 private key, PKCS#8 PEM) and MARKET_RELEASE_KEY_ID. Without them,
// --unsigned builds the indexes to look at. See src/index-builder.ts and
// src/index-v2.ts.

import { readdir, readFile, rm, writeFile } from "node:fs/promises";
import path from "node:path";
import { githubApi } from "./github.ts";
import { buildIndex } from "./index-builder.ts";
import { buildIndexV2, parseBlocked, type CachedRepository } from "./index-v2.ts";
import { download, unpack } from "./network.ts";
import { checkMarketKey, signingKey } from "./signing.ts";

const options = {
  out: "out",
  archives: "archives",
  mirror: "https://skills.ohmygame.ai/skills",
  commit: undefined as string | undefined,
  unsigned: false,
  v2Out: undefined as string | undefined,
  cache: undefined as string | undefined,
  keep: undefined as string | undefined,
  only: [] as string[],
  officialOnly: false,
};
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length; i += 1) {
  const flag = argv[i];
  if (flag === "--unsigned") {
    options.unsigned = true;
    continue;
  }
  if (flag === "--official-only") {
    options.officialOnly = true;
    continue;
  }
  const value = argv[++i];
  if (value === undefined) throw new Error(`${flag} needs a value`);
  if (flag === "--out") options.out = value;
  else if (flag === "--archives") options.archives = value;
  else if (flag === "--mirror") options.mirror = value.replace(/\/+$/, "");
  else if (flag === "--commit") options.commit = value;
  else if (flag === "--v2-out") options.v2Out = value;
  else if (flag === "--cache") options.cache = value;
  else if (flag === "--keep") options.keep = value;
  else if (flag === "--only") options.only.push(value);
  else throw new Error(`Unknown flag ${flag}`);
}
if (!options.mirror.startsWith("https://")) throw new Error("--mirror must be an https:// address");
if (options.v2Out && !options.officialOnly && (!options.cache || !options.keep)) throw new Error("--v2-out needs --cache and --keep, or --official-only");

const pem = process.env.MARKET_RELEASE_KEY;
const keyId = process.env.MARKET_RELEASE_KEY_ID;
if ((!pem || !keyId) && !options.unsigned) throw new Error("Set MARKET_RELEASE_KEY and MARKET_RELEASE_KEY_ID to sign the index, or pass --unsigned");
const key = pem && keyId ? signingKey(keyId, pem) : undefined;
if (key) checkMarketKey(key);
const signed = {
  mirror: options.mirror,
  ...(key ? { key } : {}),
  ...(options.commit ? { commit: options.commit } : {}),
  log: (line: string) => console.log(line),
};

const { pointer, index } = await buildIndex({ root: ".", out: options.out, archives: options.archives, ...signed });
console.log(`${pointer.latest}: ${index.skills.length} Skills${pointer.unsigned ? ", unsigned" : ""}`);

if (options.v2Out) {
  const cache: Record<string, CachedRepository> = options.cache
    ? await readFile(options.cache, "utf8").then((text) => JSON.parse(text) as Record<string, CachedRepository>, () => ({}))
    : {};
  const community = options.officialOnly ? undefined : {
    github: githubApi(fetch),
    download,
    unpack,
    cache,
    assets: options.keep!,
    blocked: parseBlocked(await readFile("blocked.json", "utf8")),
    ...(options.only.length ? { only: options.only } : {}),
  };
  const v2 = await buildIndexV2({ root: ".", out: options.v2Out, archives: options.archives, ...signed, ...(community ? { community } : {}) });
  if (options.cache) await writeFile(options.cache, `${JSON.stringify(cache)}\n`);
  console.log(`v2 ${v2.pointer.latest}: ${v2.index.skills.length} Skills${v2.pointer.unsigned ? ", unsigned" : ""}`);

  // What runs keep between them is only what these indexes name, and the pictures of releases
  // a download failure left listed from the cache; the mirror keeps every older file.
  if (!options.only.length) {
    const named = (url: string) => url.slice(options.mirror.length + 1);
    await prune(options.archives, new Set([...index.skills, ...v2.index.skills].map(({ release }) => named(release.url))));
    if (options.keep) {
      const keptAssets = Object.values(cache).flatMap((item) => [
        item.collection?.cover,
        item.collection?.readme,
        ...Object.values(item.collection?.readmes ?? {}),
        ...(item.skills ?? []).flatMap((skill) => [skill.cover, skill.motion, skill.readme, ...Object.values(skill.readmes ?? {})]),
      ]);
      await prune(options.keep, new Set(keptAssets.filter((file): file is string => Boolean(file)).map((file) => path.basename(file))));
    }
  }
}

/** Removes every file below `folder` whose path from it isn't in `keep`. */
async function prune(folder: string, keep: ReadonlySet<string>): Promise<void> {
  for (const entry of await readdir(folder, { recursive: true, withFileTypes: true }).catch(() => [])) {
    if (!entry.isFile()) continue;
    const file = path.join(entry.parentPath, entry.name);
    if (!keep.has(path.relative(folder, file).split(path.sep).join("/"))) await rm(file);
  }
}
