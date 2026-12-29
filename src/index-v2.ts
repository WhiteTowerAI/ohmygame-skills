// Builds index v2: this repository's Skills, as OhMyGame's (publisher
// `ohmygame`), and the Skills people publish on GitHub, from the newest
// release of each public repository with the topic. Each Skill is known by
// its id, `publisher/name`, where the publisher is the repository's owner,
// so two publishers' Skills of one name are both listed; the app settles a
// clash where it installs them. Writes, in `out`:
//
//   index.<sha256>.json   the index
//   index.json            which names it, cached briefly
//   assets/               covers and moving previews, named by digest
//
// and the archives under `archives`, as the mirror keeps them. A release is
// read once: `cache` keeps what was found in it, by the checks that found
// it, with its archives and pictures kept between runs. blocked.json and
// signatures apply every run. Index v1 (src/index-builder.ts) stays as it
// is for apps that read it.

import { createHash } from "node:crypto";
import { access, copyFile, mkdir, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { readCommunityRepository } from "./community.ts";
import { currentRelease, firstReleased, GitHubError, sourceArchive, type FoundRepository, type GitHubApi } from "./github.ts";
import type { IndexPointer } from "./index-builder.ts";
import { DownloadError, TooLarge } from "./network.ts";
import { packSkill } from "./pack.ts";
import { readRepository, type Category, type Skill } from "./repository.ts";
import { GITHUB_REPO_SLUG, MOTION_MAX_BYTES, README_MAX_BYTES, mediaType } from "./rules.ts";
import { mirrorPathV2, signSkillReleaseV2, type SignedSkillReleaseV2, type SigningKey, type SkillReleaseV2 } from "./signing.ts";

/** OhMyGame's own Skills: this repository's. No one else publishes as `ohmygame`. */
export const OFFICIAL_PUBLISHER = "ohmygame";
export const OFFICIAL_REPOSITORY = "WhiteTowerAI/ohmygame-skills";
export const TOPIC = "ohmygame-skill";
/** A release's source is at most this large, packed. */
export const SOURCE_MAX_BYTES = 100 * 1024 * 1024;

export interface IndexedSkillV2 {
  /** `publisher/name`. */
  id: string;
  /** The name it installs under, unless one of that name is there already. */
  name: string;
  /** Optional localized UI title (`name` stays the canonical slug). */
  displayName?: Record<string, string>;
  publisher: string;
  /** `owner/repo` on GitHub. */
  repository: string;
  description: string;
  /** Optional localized UI summary (`description` stays for agents). */
  summary?: Record<string, string>;
  categories: string[];
  /** Its collection's id. */
  collection?: string;
  projectTypes?: string[];
  /** Ids of the Skills it links to, installed with it. */
  links?: string[];
  cover?: string;
  motion?: string;
  readme?: string;
  readmes?: Record<string, string>;
  scripts: boolean;
  size: number;
  release: SkillReleaseV2 | SignedSkillReleaseV2;
}

export interface IndexedCollectionV2 {
  /** `publisher/slug`: this repository's folder name, or the other repository's name. */
  id: string;
  publisher: string;
  repository: string;
  title: string;
  displayName?: Record<string, string>;
  description: string;
  summary?: Record<string, string>;
  cover?: string;
  readme?: string;
  readmes?: Record<string, string>;
  /** Its Skills' ids. */
  skills: string[];
}

export interface SkillIndexV2 {
  schemaVersion: 2;
  generatedAt: string;
  commit?: string;
  categories: Category[];
  /** Each publisher's GitHub avatar, when there is one. */
  publishers: Record<string, { avatar?: string }>;
  collections: IndexedCollectionV2[];
  skills: IndexedSkillV2[];
  /** Releases that aren't listed, and why, so their publishers can see. */
  rejected: { repository: string; tag?: string; reasons: string[] }[];
}

/** What a release was found to hold, kept between runs. */
export interface CachedRepository {
  release: number;
  tag: string;
  commit: string;
  /** The checks that found it: this indexer's source. */
  checks: string;
  rejected?: string[];
  /** Why some of its Skills aren't listed, while the rest are. */
  leftOut?: string[];
  collection?: { title: string; displayName?: Record<string, string>; description: string; summary?: Record<string, string>; cover?: string; readme?: string; readmes?: Record<string, string> };
  skills?: CachedSkill[];
}

interface CachedSkill {
  name: string;
  displayName?: Record<string, string>;
  description: string;
  summary?: Record<string, string>;
  declaredCategories?: string[];
  projectTypes?: string[];
  links: string[];
  /** `assets/<sha256>.<ext>`, kept in `options.assets`. */
  cover?: string;
  motion?: string;
  readme?: string;
  readmes?: Record<string, string>;
  scripts: boolean;
  size: number;
  version: string;
  sha256: string;
  archiveSize: number;
}

/** A block in blocked.json: a repository, or one Skill in it, or one version of that. */
export interface Block {
  repository: string;
  skill?: string;
  version?: string;
  reason: string;
}

export interface CommunityOptions {
  github: GitHubApi;
  /** Saves a URL to a file, at most `limit` bytes; throws `DownloadError` when it can't for now. */
  download(url: string, file: string, limit: number): Promise<void>;
  /** Unpacks a source tar.gz into an empty folder and gives its top folder. */
  unpack(file: string, into: string): Promise<string>;
  cache: Record<string, CachedRepository>;
  /** Pictures of community Skills, kept between runs as their archives are. */
  assets: string;
  blocked: Block[];
  /** Only these repositories (`owner/repo`), for a local run. */
  only?: string[];
}

export interface BuildOptionsV2 {
  root: string;
  out: string;
  archives: string;
  mirror: string;
  key?: SigningKey;
  commit?: string;
  now?: Date;
  /** Without it, the index holds only this repository's Skills. */
  community?: CommunityOptions;
  log?: (line: string) => void;
}

const REPOSITORY = GITHUB_REPO_SLUG;
const SKILL_ID = /^[a-z0-9]+(?:-[a-z0-9]+)*\/[a-z0-9]+(?:-[a-z0-9]+)*$/;

export function parseBlocked(text: string): Block[] {
  const list: unknown = JSON.parse(text);
  if (!Array.isArray(list)) throw new Error("blocked.json must be a list");
  return list.map((item, index) => {
    const { repository, skill, version, reason, ...rest } = (item ?? {}) as Record<string, unknown>;
    if (
      typeof repository !== "string" || !REPOSITORY.test(repository)
      || typeof reason !== "string" || !reason.trim()
      || (skill !== undefined && (typeof skill !== "string" || !SKILL_ID.test(skill)))
      || (version !== undefined && (skill === undefined || typeof version !== "string" || !/^[0-9a-f]{16}$/.test(version)))
      || Object.keys(rest).length
    ) throw new Error(`blocked.json entry ${index} must have repository and reason, and optionally skill (publisher/name) and, with it, version`);
    return { repository, reason, ...(skill !== undefined ? { skill: skill as string } : {}), ...(version !== undefined ? { version: version as string } : {}) };
  });
}

/** This indexer's source and the checks it runs: a cached verdict holds while they do. */
export async function checksVersion(): Promise<string> {
  const hash = createHash("sha256");
  const here = path.dirname(fileURLToPath(import.meta.url));
  for (const file of ["community.ts", "repository.ts", "rules.ts", "pack.ts", "index-v2.ts"]) hash.update(await readFile(path.join(here, file))).update("\0");
  return hash.digest("hex");
}

const exists = (file: string) => access(file).then(() => true, () => false);
const digestName = (bytes: Buffer, file: string) => `${createHash("sha256").update(bytes).digest("hex")}${path.extname(file).toLowerCase()}`;
/** A repository's name as a collection's id: lower-case words joined by hyphens. */
const slug = (repo: string) => repo.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 64).replace(/-+$/, "") || "skills";

/** The GIF or video of at most 4 MB in a Skill's preview/, played when its card is hovered. */
function motionOf(skill: Skill): string | undefined {
  return skill.files.find((file) => file.path.startsWith("preview/") && file.size <= MOTION_MAX_BYTES
    && (mediaType(file.path) === "video" || /\.gif$/i.test(file.path)))?.path;
}

export async function buildIndexV2(options: BuildOptionsV2): Promise<{ pointer: IndexPointer; index: SkillIndexV2 }> {
  const log = options.log ?? (() => {});
  await mkdir(path.join(options.out, "assets"), { recursive: true });
  const skills: IndexedSkillV2[] = [];
  const collections: IndexedCollectionV2[] = [];
  const publishers: SkillIndexV2["publishers"] = { [OFFICIAL_PUBLISHER]: {} };
  const rejected: SkillIndexV2["rejected"] = [];

  const saveArchive = async (id: string, archive: Buffer, version: string, sha256: string): Promise<string> => {
    const location = mirrorPathV2(id, version, sha256);
    await mkdir(path.dirname(path.join(options.archives, location)), { recursive: true });
    await writeFile(path.join(options.archives, location), archive);
    return location;
  };
  const release = (id: string, version: string, sha256: string, size: number): SkillReleaseV2 | SignedSkillReleaseV2 => {
    const unsigned: SkillReleaseV2 = { id, version, url: `${options.mirror}/${mirrorPathV2(id, version, sha256)}`, size, sha256 };
    return options.key ? signSkillReleaseV2(options.key, unsigned) : unsigned;
  };

  // OhMyGame's own, from this repository, as index v1 lists them.
  const repository = await readRepository(options.root);
  if (repository.problems.length) throw new Error(`The repository has problems:\n${repository.problems.map((line) => `- ${line}`).join("\n")}`);
  const official = (name: string) => `${OFFICIAL_PUBLISHER}/${name}`;
  const ownAsset = async (file: string) => {
    const bytes = await readFile(path.join(options.root, ...file.split("/")));
    const name = digestName(bytes, file);
    await writeFile(path.join(options.out, "assets", name), bytes);
    return `assets/${name}`;
  };
  const ownReadme = async (file: string): Promise<string | undefined> => {
    const bytes = await readFile(path.join(options.root, ...file.split("/")));
    if (!bytes.length || bytes.length > README_MAX_BYTES || bytes.includes(0)) return undefined;
    const name = digestName(bytes, file);
    await writeFile(path.join(options.out, "assets", name), bytes);
    return `assets/${name}`;
  };
  const ownReadmes = async (folder: string, map: Record<string, string> | undefined): Promise<Record<string, string> | undefined> => {
    if (!map) return undefined;
    const out: Record<string, string> = {};
    for (const [locale, file] of Object.entries(map)) {
      const saved = await ownReadme(`${folder}/${file}`);
      if (saved) out[locale] = saved;
    }
    return Object.keys(out).length ? out : undefined;
  };
  for (const skill of repository.skills) {
    const id = official(skill.name);
    const packed = await packSkill(options.root, skill);
    await saveArchive(id, packed.archive, packed.version, packed.sha256);
    const motion = motionOf(skill);
    const readme = skill.readme ? await ownReadme(`${skill.folder}/${skill.readme}`) : undefined;
    const readmes = await ownReadmes(skill.folder, skill.readmes);
    skills.push({
      id,
      name: skill.name,
      ...(skill.displayName ? { displayName: skill.displayName } : {}),
      publisher: OFFICIAL_PUBLISHER,
      repository: skill.repository ?? OFFICIAL_REPOSITORY,
      description: skill.description,
      ...(skill.summary ? { summary: skill.summary } : {}),
      categories: skill.categories,
      ...(skill.collection ? { collection: official(skill.collection) } : {}),
      ...(skill.projectTypes ? { projectTypes: skill.projectTypes } : {}),
      ...(skill.links.length ? { links: skill.links.map(official) } : {}),
      ...(skill.cover ? { cover: await ownAsset(`${skill.folder}/${skill.cover}`) } : {}),
      ...(motion ? { motion: await ownAsset(`${skill.folder}/${motion}`) } : {}),
      ...(readme ? { readme } : {}),
      ...(readmes ? { readmes } : {}),
      scripts: skill.files.some((file) => file.path.startsWith("scripts/")),
      size: skill.files.reduce((sum, file) => sum + file.size, 0),
      release: release(id, packed.version, packed.sha256, packed.archive.length),
    });
  }
  for (const collection of repository.collections) {
    const readme = collection.readme ? await ownReadme(`${collection.folder}/${collection.readme}`) : undefined;
    const readmes = await ownReadmes(collection.folder, collection.readmes);
    collections.push({
      id: official(collection.id),
      publisher: OFFICIAL_PUBLISHER,
      repository: collection.repository ?? OFFICIAL_REPOSITORY,
      title: collection.title,
      ...(collection.displayName ? { displayName: collection.displayName } : {}),
      description: collection.description,
      ...(collection.summary ? { summary: collection.summary } : {}),
      ...(collection.cover ? { cover: await ownAsset(`${collection.folder}/${collection.cover}`) } : {}),
      ...(readme ? { readme } : {}),
      ...(readmes ? { readmes } : {}),
      skills: collection.skills.map(official),
    });
  }

  if (options.community) {
    const found = await readCommunity(options.community, options, saveArchive, log);
    const categoryIds = new Set(repository.categories.map(({ id }) => id));
    for (const item of found) {
      if (item.rejected) {
        rejected.push({ repository: item.repository, ...(item.tag ? { tag: item.tag } : {}), reasons: item.rejected });
        continue;
      }
      if (item.cached.leftOut) rejected.push({ repository: item.repository, tag: item.tag!, reasons: item.cached.leftOut });
      const publisher = item.owner.toLowerCase();
      publishers[publisher] = item.avatar ? { avatar: item.avatar } : {};
      const id = (name: string) => `${publisher}/${name}`;
      const collection = item.cached.collection ? `${publisher}/${slug(item.repo)}` : undefined;
      const copyAsset = async (asset: string | undefined) => {
        if (!asset) return undefined;
        await copyFile(path.join(options.community!.assets, path.basename(asset)), path.join(options.out, "assets", path.basename(asset)));
        return asset;
      };
      const copyAssetMap = async (assets: Record<string, string> | undefined): Promise<Record<string, string> | undefined> => {
        if (!assets) return undefined;
        const out: Record<string, string> = {};
        for (const [locale, asset] of Object.entries(assets)) {
          const copied = await copyAsset(asset);
          if (copied) out[locale] = copied;
        }
        return Object.keys(out).length ? out : undefined;
      };
      const listed: string[] = [];
      for (const skill of item.cached.skills ?? []) {
        if (item.blocked.has(skill.name) || item.blocked.has(`${skill.name}@${skill.version}`)) continue;
        const cover = await copyAsset(skill.cover);
        const motion = await copyAsset(skill.motion);
        const readme = await copyAsset(skill.readme);
        const readmes = await copyAssetMap(skill.readmes);
        const categories = (skill.declaredCategories ?? []).filter((category) => categoryIds.has(category));
        skills.push({
          id: id(skill.name),
          name: skill.name,
          ...(skill.displayName ? { displayName: skill.displayName } : {}),
          publisher,
          repository: item.repository,
          description: skill.description,
          ...(skill.summary ? { summary: skill.summary } : {}),
          categories,
          ...(collection ? { collection } : {}),
          ...(skill.projectTypes ? { projectTypes: skill.projectTypes } : {}),
          ...(skill.links.length ? { links: skill.links.map(id) } : {}),
          ...(cover ? { cover } : {}),
          ...(motion ? { motion } : {}),
          ...(readme ? { readme } : {}),
          ...(readmes ? { readmes } : {}),
          scripts: skill.scripts,
          size: skill.size,
          release: release(id(skill.name), skill.version, skill.sha256, skill.archiveSize),
        });
        listed.push(id(skill.name));
      }
      if (collection && listed.length) {
        const cover = await copyAsset(item.cached.collection!.cover);
        const readme = await copyAsset(item.cached.collection!.readme);
        const readmes = await copyAssetMap(item.cached.collection!.readmes);
        collections.push({
          id: collection,
          publisher,
          repository: item.repository,
          title: item.cached.collection!.title,
          ...(item.cached.collection!.displayName ? { displayName: item.cached.collection!.displayName } : {}),
          description: item.cached.collection!.description,
          ...(item.cached.collection!.summary ? { summary: item.cached.collection!.summary } : {}),
          ...(cover ? { cover } : {}),
          ...(readme ? { readme } : {}),
          ...(readmes ? { readmes } : {}),
          skills: listed,
        });
      }
    }
    // A link to a blocked Skill can't install: the Skill that links to it goes too.
    const ids = new Set(skills.map(({ id }) => id));
    for (let changed = true; changed;) {
      changed = false;
      for (const skill of [...skills]) {
        if (skill.links?.some((link) => !ids.has(link))) {
          skills.splice(skills.indexOf(skill), 1);
          ids.delete(skill.id);
          changed = true;
          log(`left out ${skill.id}: a Skill it links to isn't listed`);
        }
      }
    }
    for (const collection of collections) collection.skills = collection.skills.filter((skill) => ids.has(skill));
  }

  const generatedAt = (options.now ?? new Date()).toISOString();
  const sortedPublishers = Object.fromEntries(Object.entries(publishers).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));
  const index: SkillIndexV2 = {
    schemaVersion: 2,
    generatedAt,
    ...(options.commit ? { commit: options.commit } : {}),
    categories: repository.categories,
    publishers: sortedPublishers,
    collections: collections
      .filter((collection) => collection.skills.length)
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0)),
    skills: skills.sort((a, b) => a.id.localeCompare(b.id)),
    rejected: rejected.sort((a, b) => a.repository.localeCompare(b.repository)),
  };
  const text = `${JSON.stringify(index, null, 2)}\n`;
  const digest = createHash("sha256").update(text).digest("hex");
  const pointer: IndexPointer = {
    schemaVersion: 1,
    latest: `index.${digest}.json`,
    sha256: digest,
    generatedAt,
    ...(options.key ? {} : { unsigned: true as const }),
  };
  await writeFile(path.join(options.out, pointer.latest), text);
  await writeFile(path.join(options.out, "index.json"), `${JSON.stringify(pointer)}\n`);
  log(`index v2: ${index.skills.length} Skills from ${Object.keys(publishers).length} publishers, ${rejected.length} releases not listed`);
  return { pointer, index };
}

/** A community repository as this run found it. */
interface Found {
  owner: string;
  repo: string;
  repository: string;
  avatar?: string;
  tag?: string;
  rejected?: string[];
  cached: CachedRepository;
  /** Blocked names and `name@version`s in it. */
  blocked: Set<string>;
}

async function readCommunity(
  community: CommunityOptions,
  options: BuildOptionsV2,
  saveArchive: (id: string, archive: Buffer, version: string, sha256: string) => Promise<string>,
  log: (line: string) => void,
): Promise<Found[]> {
  const checks = await checksVersion();
  await mkdir(community.assets, { recursive: true });
  const only = community.only?.map((item) => item.toLowerCase());
  const repositories = (await community.github.repositories(TOPIC))
    .filter((item) => !only || only.includes(`${item.owner}/${item.repo}`.toLowerCase()));
  const found: Found[] = [];
  const claimedAt = new Map<string, string>();
  const seen = new Set<string>();

  for (const repository of repositories) {
    const full = `${repository.owner}/${repository.repo}`;
    const key = full.toLowerCase();
    // Search pages can shift while they are read, and give one repository twice.
    if (seen.has(key) || key === OFFICIAL_REPOSITORY.toLowerCase()) continue;
    seen.add(key);
    const base = { owner: repository.owner, repo: repository.repo, repository: full, ...(repository.avatar ? { avatar: repository.avatar } : {}) };
    const blocks = community.blocked.filter((block) => block.repository.toLowerCase() === key);
    const whole = blocks.find((block) => !block.skill);
    if (whole) {
      log(`blocked ${full}: ${whole.reason}`);
      continue;
    }
    if (repository.owner.toLowerCase() === OFFICIAL_PUBLISHER) {
      found.push({ ...base, rejected: [`the publisher ${OFFICIAL_PUBLISHER} is OhMyGame's own`], cached: noCache(), blocked: new Set() });
      continue;
    }
    let releases;
    try {
      releases = await community.github.releases(repository.owner, repository.repo);
    } catch (error) {
      // Search still lists a repository deleted or made private for a while; that one is left out.
      if (error instanceof GitHubError && error.status === 404) continue;
      throw error;
    }
    const current = currentRelease(releases);
    if (!current) {
      found.push({ ...base, rejected: ["it has no release yet that isn't a draft or a pre-release"], cached: noCache(), blocked: new Set() });
      continue;
    }
    claimedAt.set(key, firstReleased(releases) ?? "￿");
    let cached = community.cache[key];
    const kept = cached && cached.release === current.id && cached.checks === checks
      && await allKept(cached, repository.owner.toLowerCase(), options.archives, community.assets);
    if (!kept) {
      try {
        cached = await judge(community, repository, current.id, current.tag, checks, saveArchive);
      } catch (error) {
        // Not answering now isn't a verdict: an earlier one stands, or it waits for the next run.
        if (!(error instanceof DownloadError)) throw error;
        log(`left out ${full} for now: ${error.message}`);
        if (!cached || !await allKept(cached, repository.owner.toLowerCase(), options.archives, community.assets)) continue;
      }
      community.cache[key] = cached!;
    }
    found.push({
      ...base,
      tag: cached!.tag,
      ...(cached!.rejected ? { rejected: cached!.rejected } : {}),
      cached: cached!,
      blocked: new Set(blocks.map((block) => block.version ? `${block.skill!.split("/")[1]}@${block.version}` : block.skill!.split("/")[1]!)),
    });
    log(`${cached!.rejected ? "rejected" : "ok      "} ${full} ${cached!.tag}${cached!.rejected ? `: ${cached!.rejected.join("; ")}` : ` -> ${(cached!.skills ?? []).map(({ name }) => name).join(", ")}`}`);
  }
  // Repositories gone from the search are let go of.
  for (const key of Object.keys(community.cache)) if (!seen.has(key) && !only) delete community.cache[key];

  // One owner's two repositories with a Skill of one name: the one released first keeps it.
  const holders = new Map<string, string>();
  const earlier = (a: string, b: string) => (claimedAt.get(a)! < claimedAt.get(b)! || (claimedAt.get(a) === claimedAt.get(b) && a < b));
  for (const item of found) {
    if (item.rejected) continue;
    for (const skill of item.cached.skills ?? []) {
      const id = `${item.owner.toLowerCase()}/${skill.name}`;
      const holder = holders.get(id);
      if (!holder || earlier(item.repository.toLowerCase(), holder)) holders.set(id, item.repository.toLowerCase());
    }
  }
  return found.map((item) => {
    if (item.rejected) return item;
    const taken = (item.cached.skills ?? []).flatMap((skill) => {
      const holder = holders.get(`${item.owner.toLowerCase()}/${skill.name}`);
      return holder && holder !== item.repository.toLowerCase() ? [`${item.owner.toLowerCase()}/${skill.name} is already published from ${holder}`] : [];
    });
    return taken.length ? { ...item, rejected: taken } : item;
  });
}

const noCache = (): CachedRepository => ({ release: 0, tag: "", commit: "", checks: "" });

/** Whether every archive, picture, and README a cached verdict names is still kept. */
async function allKept(cached: CachedRepository, publisher: string, archives: string, assets: string): Promise<boolean> {
  for (const skill of cached.skills ?? []) {
    if (!await exists(path.join(archives, mirrorPathV2(`${publisher}/${skill.name}`, skill.version, skill.sha256)))) return false;
    for (const asset of [skill.cover, skill.motion, skill.readme, ...Object.values(skill.readmes ?? {})])
      if (asset && !await exists(path.join(assets, path.basename(asset)))) return false;
  }
  for (const asset of [cached.collection?.cover, cached.collection?.readme, ...Object.values(cached.collection?.readmes ?? {})])
    if (asset && !await exists(path.join(assets, path.basename(asset)))) return false;
  return true;
}

/** Reads one release: downloads its source, checks it, and packs each Skill. */
async function judge(
  community: CommunityOptions,
  repository: FoundRepository,
  release: number,
  tag: string,
  checks: string,
  saveArchive: (id: string, archive: Buffer, version: string, sha256: string) => Promise<string>,
): Promise<CachedRepository> {
  const base = { release, tag, checks };
  let commit: string;
  try {
    commit = await community.github.commit(repository.owner, repository.repo, tag);
  } catch (error) {
    if (error instanceof GitHubError && (error.status === 404 || error.status === 422)) return { ...base, commit: "", rejected: [`tag ${tag} doesn't point to a commit`] };
    throw error;
  }
  const work = await mkdtemp(path.join(tmpdir(), "ohmygame-skill-source-"));
  try {
    const file = path.join(work, "source.tar.gz");
    try {
      await community.download(sourceArchive(repository.owner, repository.repo, commit), file, SOURCE_MAX_BYTES);
    } catch (error) {
      if (error instanceof TooLarge) return { ...base, commit, rejected: [`its source is larger than ${SOURCE_MAX_BYTES / 1024 / 1024} MB, packed`] };
      throw error;
    }
    const root = path.join(work, "source");
    let top: string;
    try {
      top = await community.unpack(file, root);
    } catch (error) {
      return { ...base, commit, rejected: [`its source can't be unpacked: ${(error as Error).message}`] };
    }
    const read = await readCommunityRepository(root, top, { repo: repository.repo, ...(repository.description ? { description: repository.description } : {}) });
    if (read.problems.length) return { ...base, commit, rejected: [...read.problems, ...read.leftOut] };

    const publisher = repository.owner.toLowerCase();
    const asset = async (file: string) => {
      const bytes = await readFile(path.join(root, ...file.split("/")));
      const name = digestName(bytes, file);
      await writeFile(path.join(community.assets, name), bytes);
      return `assets/${name}`;
    };
    const readmeAsset = async (file: string): Promise<string | undefined> => {
      const bytes = await readFile(path.join(root, ...file.split("/")));
      if (!bytes.length || bytes.length > README_MAX_BYTES || bytes.includes(0)) return undefined;
      const name = digestName(bytes, file);
      await writeFile(path.join(community.assets, name), bytes);
      return `assets/${name}`;
    };
    const readmeAssetMap = async (map: Record<string, string> | undefined, prefix = ""): Promise<Record<string, string> | undefined> => {
      if (!map) return undefined;
      const out: Record<string, string> = {};
      for (const [locale, file] of Object.entries(map)) {
        const saved = await readmeAsset(prefix ? `${prefix}/${file}` : file);
        if (saved) out[locale] = saved;
      }
      return Object.keys(out).length ? out : undefined;
    };
    const skills: CachedSkill[] = [];
    for (const skill of read.skills) {
      const packed = await packSkill(root, skill);
      await saveArchive(`${publisher}/${skill.name}`, packed.archive, packed.version, packed.sha256);
      const motion = motionOf(skill);
      const readme = skill.readme ? await readmeAsset(`${skill.folder}/${skill.readme}`) : undefined;
      const readmes = await readmeAssetMap(skill.readmes, skill.folder);
      skills.push({
        name: skill.name,
        ...(skill.displayName ? { displayName: skill.displayName } : {}),
        description: skill.description,
        ...(skill.summary ? { summary: skill.summary } : {}),
        ...(skill.declaredCategories ? { declaredCategories: skill.declaredCategories } : {}),
        ...(skill.projectTypes ? { projectTypes: skill.projectTypes } : {}),
        links: skill.links,
        ...(skill.cover ? { cover: await asset(`${skill.folder}/${skill.cover}`) } : {}),
        ...(motion ? { motion: await asset(`${skill.folder}/${motion}`) } : {}),
        ...(readme ? { readme } : {}),
        ...(readmes ? { readmes } : {}),
        scripts: skill.files.some((item) => item.path.startsWith("scripts/")),
        size: skill.files.reduce((sum, item) => sum + item.size, 0),
        version: packed.version,
        sha256: packed.sha256,
        archiveSize: packed.archive.length,
      });
    }
    const collectionReadme = read.collection?.readme ? await readmeAsset(read.collection.readme) : undefined;
    const collectionReadmes = await readmeAssetMap(read.collection?.readmes);
    const collection = read.collection
      ? {
          title: read.collection.title,
          ...(read.collection.displayName ? { displayName: read.collection.displayName } : {}),
          description: read.collection.description,
          ...(read.collection.summary ? { summary: read.collection.summary } : {}),
          ...(read.collection.cover ? { cover: await asset(read.collection.cover) } : {}),
          ...(collectionReadme ? { readme: collectionReadme } : {}),
          ...(collectionReadmes ? { readmes: collectionReadmes } : {}),
        }
      : undefined;
    return { ...base, commit, ...(read.leftOut.length ? { leftOut: read.leftOut } : {}), ...(collection ? { collection } : {}), skills };
  } finally {
    await rm(work, { recursive: true, force: true });
  }
}
