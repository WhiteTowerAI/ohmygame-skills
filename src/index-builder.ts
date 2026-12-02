// Builds the Skills index the app reads (v1) from this repository: each
// Skill packed (src/pack.ts), signed with the market's key, and kept for the
// mirror under a path named by its digest. Writes:
//
//   <out>/index.<sha256>.json   the index
//   <out>/index.json            which names it, cached briefly
//   <out>/assets/               covers and moving previews, named by digest
//   <archives>/packages/...     the archives, as the mirror keeps them
//
// Without a key it writes the same files unsigned, to look at; the app
// installs nothing from an unsigned index.

import { createHash } from "node:crypto";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { packSkill } from "./pack.ts";
import { readRepository, type Category } from "./repository.ts";
import { MOTION_MAX_BYTES, mediaType } from "./rules.ts";
import { mirrorPath, signSkillRelease, type SignedSkillRelease, type SigningKey, type SkillRelease } from "./signing.ts";

export interface IndexedSkill {
  name: string;
  description: string;
  categories: string[];
  collection?: string;
  /** The project types it is for; every type when absent. */
  projectTypes?: string[];
  /** Skills in its collection it links to, installed with it. */
  links?: string[];
  /** Beside the index: `assets/<sha256>.<ext>`. */
  cover?: string;
  /** A GIF or video from its preview/, played when its card is hovered. */
  motion?: string;
  /** It has a scripts/ folder its agent may run. */
  scripts: boolean;
  /** Bytes of its files, unpacked. */
  size: number;
  release: SkillRelease | SignedSkillRelease;
}

export interface IndexedCollection {
  id: string;
  title: string;
  description: string;
  cover?: string;
  skills: string[];
}

export interface SkillIndex {
  schemaVersion: 1;
  generatedAt: string;
  /** The commit of this repository it was built from, when known. */
  commit?: string;
  categories: Category[];
  collections: IndexedCollection[];
  skills: IndexedSkill[];
}

export interface IndexPointer {
  schemaVersion: 1;
  latest: string;
  sha256: string;
  generatedAt: string;
  /** Present on an index built without the key, which the app refuses. */
  unsigned?: true;
}

export interface BuildOptions {
  root: string;
  out: string;
  archives: string;
  /** Where the mirror's base is served, such as `https://plugins.ohmygame.ai/skills`. */
  mirror: string;
  /** Absent for an unsigned build. */
  key?: SigningKey;
  commit?: string;
  now?: Date;
  log?: (line: string) => void;
}

export async function buildIndex(options: BuildOptions): Promise<{ pointer: IndexPointer; index: SkillIndex }> {
  const repository = await readRepository(options.root);
  if (repository.problems.length) throw new Error(`The repository has problems:\n${repository.problems.map((line) => `- ${line}`).join("\n")}`);
  await mkdir(path.join(options.out, "assets"), { recursive: true });

  const asset = async (file: string): Promise<string> => {
    const bytes = await readFile(path.join(options.root, ...file.split("/")));
    const name = `${createHash("sha256").update(bytes).digest("hex")}${path.extname(file).toLowerCase()}`;
    await writeFile(path.join(options.out, "assets", name), bytes);
    return `assets/${name}`;
  };

  const skills: IndexedSkill[] = [];
  for (const skill of repository.skills) {
    const packed = await packSkill(options.root, skill);
    const location = mirrorPath(skill.name, packed.version, packed.sha256);
    await mkdir(path.dirname(path.join(options.archives, location)), { recursive: true });
    await writeFile(path.join(options.archives, location), packed.archive);
    const release: SkillRelease = { name: skill.name, version: packed.version, url: `${options.mirror}/${location}`, size: packed.archive.length, sha256: packed.sha256 };
    const motion = skill.files.find((file) => file.path.startsWith("preview/") && file.size <= MOTION_MAX_BYTES
      && (mediaType(file.path) === "video" || /\.gif$/i.test(file.path)));
    skills.push({
      name: skill.name,
      description: skill.description,
      categories: skill.categories,
      ...(skill.collection ? { collection: skill.collection } : {}),
      ...(skill.projectTypes ? { projectTypes: skill.projectTypes } : {}),
      ...(skill.links.length ? { links: skill.links } : {}),
      ...(skill.cover ? { cover: await asset(`${skill.folder}/${skill.cover}`) } : {}),
      ...(motion ? { motion: await asset(`${skill.folder}/${motion.path}`) } : {}),
      scripts: skill.files.some((file) => file.path.startsWith("scripts/")),
      size: skill.files.reduce((sum, file) => sum + file.size, 0),
      release: options.key ? signSkillRelease(options.key, release) : release,
    });
    options.log?.(`${skill.name} ${packed.version} ${packed.archive.length} bytes`);
  }

  const collections: IndexedCollection[] = [];
  for (const collection of repository.collections) {
    collections.push({
      id: collection.id,
      title: collection.title,
      description: collection.description,
      ...(collection.cover ? { cover: await asset(`${collection.folder}/${collection.cover}`) } : {}),
      skills: collection.skills,
    });
  }

  const generatedAt = (options.now ?? new Date()).toISOString();
  const index: SkillIndex = {
    schemaVersion: 1,
    generatedAt,
    ...(options.commit ? { commit: options.commit } : {}),
    categories: repository.categories,
    collections,
    skills,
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
  return { pointer, index };
}
