// Reads this repository's Skills and collections and checks each one, so CI
// refuses a pull request the app couldn't install or show:
//
//   skills/<name>/                 one Skill
//   collections/<id>/README.md     a collection's page, with its cover.*
//   collections/<id>/<name>/       a Skill in it; it may link to the others
//   categories.json                every Skill's categories
//
// A Skill is an Agent Skills folder: SKILL.md with `name` and `description`,
// and, for people, an optional README.md, cover.* and preview/.

import type { Dirent } from "node:fs";
import { lstat, readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { parse as parseYaml } from "yaml";
import {
  COVER_FILE,
  COVER_MAX_BYTES,
  DESCRIPTION_MAX_LENGTH,
  DISPLAY_NAME_MAX_LENGTH,
  DROPPED_FOLDERS,
  fileNameProblem,
  GITHUB_REPO_SLUG,
  IGNORED_FILES,
  isPicture,
  LOCALE_TAG,
  LOCALIZED_README,
  mediaType,
  PROJECT_TYPES,
  SKILL_MAX_BYTES,
  SKILL_MAX_FILES,
  SKILL_NAME,
  SKILL_NAME_MAX_LENGTH,
  SUMMARY_MAX_LENGTH,
} from "./rules.ts";

export interface SkillFile {
  /** Inside the Skill's folder, with `/`. */
  path: string;
  size: number;
  executable: boolean;
}

export interface Skill {
  name: string;
  description: string;
  /** Optional localized UI title from `metadata.ohmygame-title*`; `name` stays the slug. */
  displayName?: Record<string, string>;
  /** Optional localized UI summary from `metadata.ohmygame-description*`; `description` stays for agents. */
  summary?: Record<string, string>;
  /** Its folder, from the repository's root, with `/`. */
  folder: string;
  collection?: string;
  /** `metadata.ohmygame-project-types`: the project types it is for; all of them when absent. */
  projectTypes?: string[];
  categories: string[];
  files: SkillFile[];
  readme?: string;
  /** Optional localized top-level `README.<locale>.md` files inside the Skill's folder. */
  readmes?: Record<string, string>;
  cover?: string;
  /** Other Skills in its collection that it links to, which must be installed with it. */
  links: string[];
  /** `metadata.ohmygame-categories`: the categories a Skill from another repository names for itself. */
  declaredCategories?: string[];
  /** `metadata.ohmygame-repository`: optional upstream `owner/repo` source attribution for curated Skills. */
  repository?: string;
}

/** How a Skill outside skills/ and collections/ is read: another repository's. */
export interface SkillReading {
  /** The folder its links may reach: its own, or the repository's when it holds several Skills. */
  linkRoot?: string;
  /** Its name comes from its frontmatter, not its folder: a repository that is one Skill. */
  named?: boolean;
  /** Hidden files and installed dependencies are left out, as the app's install does, rather than refused. */
  leaveOut?: boolean;
}

export interface Collection {
  id: string;
  title: string;
  displayName?: Record<string, string>;
  description: string;
  summary?: Record<string, string>;
  folder: string;
  cover?: string;
  readme?: string;
  readmes?: Record<string, string>;
  skills: string[];
  /** Shared upstream `owner/repo` when every Skill in the collection declares the same `ohmygame-repository`. */
  repository?: string;
}

export interface Category {
  id: string;
  name: { en: string; "zh-CN": string };
}

export interface Repository {
  skills: Skill[];
  collections: Collection[];
  categories: Category[];
  /** What is wrong, each naming its file; empty when the repository can be published. */
  problems: string[];
}

export interface Limits {
  maxBytes: number;
  maxFiles: number;
}

const DEFAULT_LIMITS: Limits = { maxBytes: SKILL_MAX_BYTES, maxFiles: SKILL_MAX_FILES };

export async function readRepository(root: string, limits: Limits = DEFAULT_LIMITS): Promise<Repository> {
  const problems: string[] = [];
  const skills: Skill[] = [];
  const collections: Collection[] = [];

  for (const top of ["skills", "collections"]) await strays(root, top, problems);
  for (const name of await folders(path.join(root, "skills"))) {
    const skill = await readSkill(root, `skills/${name}`, undefined, limits, problems);
    if (skill) skills.push(skill);
  }
  for (const id of await folders(path.join(root, "collections"))) {
    const folder = `collections/${id}`;
    if (!isName(id)) problems.push(`${folder}: a collection's folder is named like a Skill: lower-case words joined by hyphens`);
    const entries = await readdir(path.join(root, folder), { withFileTypes: true });
    const readme = entries.find((entry) => entry.isFile() && entry.name === "README.md");
    const cover = entries.find((entry) => entry.isFile() && COVER_FILE.test(entry.name))?.name;
    if (cover) await checkPicture(root, `${folder}/${cover}`, problems);
    const page = readme ? await readFile(path.join(root, folder, readme.name), "utf8") : "";
    const { title, description } = pageSummary(page);
    if (!readme) problems.push(`${folder}: a collection needs a README.md, its page`);
    else if (!title) problems.push(`${folder}/README.md: start it with a "# Title"`);
    if (!cover) problems.push(`${folder}: a collection needs a cover image (cover.png, cover.webp, …)`);
    if (readme) await checkLinks(root, folder, folder, "README.md", page, problems);
    const localized = await readLocalizedReadmes(root, folder, entries, { title: title ?? id, description: description ?? "" }, { problems, checkLinksWithin: folder });
    for (const entry of entries) {
      if (entry.isSymbolicLink()) problems.push(`${folder}/${entry.name}: symbolic links aren't installed; put the file itself here`);
      else if (entry.isFile() && entry.name !== "README.md" && !LOCALIZED_README.test(entry.name) && entry.name !== cover && !IGNORED_FILES.has(entry.name))
        problems.push(`${folder}/${entry.name}: a collection holds its README.md, localized README.<locale>.md files, its cover and its Skills' folders`);
    }
    const inside: string[] = [];
    const insideSkills: Skill[] = [];
    for (const name of await folders(path.join(root, folder))) {
      const skill = await readSkill(root, `${folder}/${name}`, id, limits, problems);
      if (skill) {
        skills.push(skill);
        inside.push(skill.name);
        insideSkills.push(skill);
      }
    }
    if (!inside.length) problems.push(`${folder}: a collection holds at least one Skill`);
    const declaredRepos = new Set(insideSkills.map((skill) => skill.repository));
    const collectionRepo = insideSkills.length > 0 && declaredRepos.size === 1 ? [...declaredRepos][0] : undefined;
    collections.push({
      id,
      title: title ?? id,
      ...(localized.displayName ? { displayName: localized.displayName } : {}),
      description: description ?? "",
      ...(localized.summary ? { summary: localized.summary } : {}),
      folder,
      ...(cover ? { cover } : {}),
      ...(readme ? { readme: readme.name } : {}),
      ...(localized.files ? { readmes: localized.files } : {}),
      skills: inside,
      ...(collectionRepo ? { repository: collectionRepo } : {}),
    });
  }

  const seen = new Map<string, string>();
  for (const skill of skills) {
    const other = seen.get(skill.name);
    if (other) problems.push(`${skill.folder}: ${other} already has the name ${skill.name}; names are unique across skills/ and collections/`);
    seen.set(skill.name, skill.folder);
  }

  // A link out of a collection's Skill counts only when it names another Skill there.
  for (const skill of skills) {
    const siblings = collections.find(({ id }) => id === skill.collection)?.skills ?? [];
    skill.links = skill.links.filter((name) => name !== skill.name && siblings.includes(name));
  }

  const categories = await readCategories(root, skills, problems);
  return { skills: skills.sort((a, b) => a.name.localeCompare(b.name)), collections, categories, problems };
}

export async function readSkill(root: string, folder: string, collection: string | undefined, limits: Limits, problems: string[], reading: SkillReading = {}): Promise<Skill | undefined> {
  const folderName = folder.slice(folder.lastIndexOf("/") + 1);
  if (!reading.named && !isName(folderName)) problems.push(`${folder}: a Skill's folder is its name: lower-case words joined by single hyphens, at most ${SKILL_NAME_MAX_LENGTH} characters`);
  const files = await listFiles(root, folder, problems, reading.leaveOut);
  const at = (file: string) => path.join(root, folder, ...file.split("/"));
  if (!files.some((file) => file.path === "SKILL.md")) {
    problems.push(`${folder}: there is no SKILL.md`);
    return undefined;
  }
  const text = await readFile(at("SKILL.md"), "utf8");
  const metadata = frontmatter(text, `${folder}/SKILL.md`, problems);
  if (!metadata) return undefined;
  const name = reading.named ? (typeof metadata.name === "string" ? metadata.name : "") : folderName;
  if (!reading.named && metadata.name !== name) problems.push(`${folder}/SKILL.md: name is ${JSON.stringify(metadata.name)}; it must be the folder's name, ${name}`);
  else if (reading.named && !isName(name)) problems.push(`${folder}/SKILL.md: name is ${JSON.stringify(metadata.name)}; a Skill's name is lower-case words joined by single hyphens, at most ${SKILL_NAME_MAX_LENGTH} characters`);
  const description = typeof metadata.description === "string" ? metadata.description.trim() : "";
  if (!description) problems.push(`${folder}/SKILL.md: description is missing; agents skip a Skill without one`);
  else if (description.length > DESCRIPTION_MAX_LENGTH) problems.push(`${folder}/SKILL.md: description is longer than ${DESCRIPTION_MAX_LENGTH} characters`);
  const projectTypes = readProjectTypes(metadata.metadata, `${folder}/SKILL.md`, problems);
  const displayName = readLocalizedMetadata(metadata.metadata, "ohmygame-title", DISPLAY_NAME_MAX_LENGTH, `${folder}/SKILL.md`, problems);
  const summary = readLocalizedMetadata(metadata.metadata, "ohmygame-description", SUMMARY_MAX_LENGTH, `${folder}/SKILL.md`, problems);
  const repository = readDeclaredRepository(metadata.metadata, `${folder}/SKILL.md`, problems);
  const declared = metadata.metadata && typeof metadata.metadata === "object" ? (metadata.metadata as Record<string, unknown>)["ohmygame-categories"] : undefined;
  const declaredCategories = typeof declared === "string" ? declared.split(/\s+/).filter(Boolean) : [];

  const bytes = files.reduce((sum, file) => sum + file.size, 0);
  if (bytes > limits.maxBytes) problems.push(`${folder}: its files come to ${megabytes(bytes)}; a Skill is at most ${megabytes(limits.maxBytes)}`);
  if (files.length > limits.maxFiles) problems.push(`${folder}: it has ${files.length} files; a Skill has at most ${limits.maxFiles}`);
  for (const file of files) {
    if (file.path.startsWith("preview/") && !mediaType(file.path))
      problems.push(`${folder}/${file.path}: preview/ holds pictures, video, sound or .glb models the Skill page can show`);
  }
  const readme = files.find((file) => file.path === "README.md")?.path;
  const localizedReadmes: Record<string, string> = {};
  for (const file of files) {
    if (file.path.includes("/")) continue;
    const match = LOCALIZED_README.exec(file.path);
    if (match) localizedReadmes[match[1]!] = file.path;
  }
  // As the app picks it: cover.*, or else the first picture the README shows from the Skill's folder.
  const cover = files.find((file) => !file.path.includes("/") && COVER_FILE.test(file.path))?.path
    ?? (readme ? readmeImage(await readFile(at(readme), "utf8"), files) : undefined);
  if (cover) await checkPicture(root, `${folder}/${cover}`, problems);

  const linkRoot = reading.linkRoot ?? (collection ? `collections/${collection}` : folder);
  const links = new Set<string>();
  for (const file of ["SKILL.md", readme, ...Object.values(localizedReadmes)].filter((item): item is string => Boolean(item))) {
    const content = file === "SKILL.md" ? text : await readFile(at(file), "utf8");
    for (const target of await checkLinks(root, folder, linkRoot, file, content, problems)) {
      // A link out of the Skill's folder, which only a collection's Skill may have, is to a sibling:
      // the collection's own files aren't installed with it.
      const relative = path.posix.relative(folder, target);
      if (!relative.startsWith("../")) continue;
      const parts = relative.split("/");
      if (parts.length < 3) problems.push(`${folder}/${file}: ${relative} is the collection's, which isn't installed with a Skill; link to a file in a Skill`);
      else if (parts[1] === "..") problems.push(`${folder}/${file}: ${relative} isn't in a Skill next to this one; only Skills' files are installed, side by side`);
      else links.add(parts[1]!);
    }
  }
  return {
    name,
    description,
    ...(displayName ? { displayName } : {}),
    ...(summary ? { summary } : {}),
    folder,
    ...(collection ? { collection } : {}),
    ...(projectTypes ? { projectTypes } : {}),
    categories: [],
    files,
    ...(readme ? { readme } : {}),
    ...(Object.keys(localizedReadmes).length ? { readmes: localizedReadmes } : {}),
    ...(cover ? { cover } : {}),
    links: [...links].sort(),
    ...(declaredCategories.length ? { declaredCategories } : {}),
    ...(repository ? { repository } : {}),
  };
}

/** Every file in a Skill's folder, refusing links and hidden files: the app installs neither. */
async function listFiles(root: string, folder: string, problems: string[], leaveOut = false): Promise<SkillFile[]> {
  const files: SkillFile[] = [];
  const walk = async (relative: string) => {
    const entries = (await readdir(path.join(root, folder, relative), { withFileTypes: true })).sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
    for (const entry of entries) {
      if (IGNORED_FILES.has(entry.name)) continue;
      const file = relative ? `${relative}/${entry.name}` : entry.name;
      if (leaveOut && (entry.name.startsWith(".") || DROPPED_FOLDERS.has(entry.name))) continue;
      if (entry.name.startsWith(".")) {
        problems.push(`${folder}/${file}: hidden files aren't installed; remove it`);
        continue;
      }
      if (entry.isSymbolicLink()) {
        problems.push(`${folder}/${file}: symbolic links aren't installed; put the file itself here`);
        continue;
      }
      if (DROPPED_FOLDERS.has(entry.name)) {
        problems.push(`${folder}/${file}: ${entry.name} isn't installed; remove it`);
        continue;
      }
      const badName = fileNameProblem(entry.name);
      if (badName) {
        problems.push(`${folder}/${file}: the name ${badName}`);
        continue;
      }
      if (entry.isDirectory()) await walk(file);
      else if (entry.isFile()) {
        // The app would install a SKILL.md deeper in as a Skill of its own.
        if (relative && entry.name === "SKILL.md") problems.push(`${folder}/${file}: a SKILL.md inside a Skill installs as another Skill; rename it`);
        const info = await lstat(path.join(root, folder, ...file.split("/")));
        files.push({ path: file, size: info.size, executable: (info.mode & 0o111) !== 0 });
      }
    }
  };
  await walk("");
  // Two names that differ only in case are one file on macOS and Windows.
  const lower = new Map<string, string>();
  for (const { path: file } of files) {
    const other = lower.get(file.toLowerCase());
    if (other) problems.push(`${folder}/${file}: ${other} has the same name but for case; they'd be one file on macOS and Windows`);
    lower.set(file.toLowerCase(), file);
  }
  return files.sort((a, b) => (a.path < b.path ? -1 : a.path > b.path ? 1 : 0));
}

function frontmatter(text: string, file: string, problems: string[]): Record<string, unknown> | undefined {
  const block = /^---[ \t]*\r?\n([\s\S]*?)\r?\n---(?:[ \t]*\r?\n|$)/.exec(text)?.[1];
  if (block === undefined) {
    problems.push(`${file}: it starts with YAML frontmatter between --- lines, with name and description`);
    return undefined;
  }
  try {
    const value = parseYaml(block, { maxAliasCount: 0 });
    if (value && typeof value === "object" && !Array.isArray(value)) return value as Record<string, unknown>;
  } catch (cause) {
    problems.push(`${file}: its frontmatter isn't YAML: ${(cause as Error).message.split("\n")[0]}`);
    return undefined;
  }
  problems.push(`${file}: its frontmatter is a map with name and description`);
  return undefined;
}

function readLocalizedMetadata(
  metadata: unknown,
  prefix: string,
  maxLength: number,
  file: string,
  problems: string[],
): Record<string, string> | undefined {
  if (!metadata || typeof metadata !== "object" || Array.isArray(metadata)) return undefined;
  const out: Record<string, string> = {};
  const entries = Object.entries(metadata as Record<string, unknown>).sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  for (const [key, raw] of entries) {
    if (key !== prefix && !key.startsWith(`${prefix}-`)) continue;
    if (typeof raw !== "string") continue;
    const locale = key === prefix ? "en" : key.slice(prefix.length + 1);
    if (!LOCALE_TAG.test(locale)) {
      problems.push(`${file}: metadata.${key} must end with a BCP-47 locale tag like zh-CN`);
      continue;
    }
    const value = raw.trim();
    if (!value) {
      problems.push(`${file}: metadata.${key} is empty`);
      continue;
    }
    if (value.length > maxLength) {
      problems.push(`${file}: metadata.${key} is longer than ${maxLength} characters`);
      continue;
    }
    out[locale] = value;
  }
  return Object.keys(out).length ? out : undefined;
}

/** Reads optional `README.<locale>.md` siblings for a collection's localized title, summary, and filenames. */
export async function readLocalizedReadmes(
  root: string,
  folder: string,
  entries: readonly Dirent[],
  base: { title: string; description: string },
  strict?: { problems: string[]; checkLinksWithin: string },
): Promise<{ displayName?: Record<string, string>; summary?: Record<string, string>; files?: Record<string, string> }> {
  const titles: Record<string, string> = {};
  const summaries: Record<string, string> = {};
  const readmeFiles: Record<string, string> = {};
  const files = entries
    .filter((entry) => entry.isFile() && LOCALIZED_README.test(entry.name))
    .sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
  const seenLocales = new Map<string, string>();
  for (const entry of files) {
    const locale = LOCALIZED_README.exec(entry.name)![1]!;
    const lowerLocale = locale.toLowerCase();
    const other = seenLocales.get(lowerLocale);
    if (other && strict) {
      strict.problems.push(`${folder}/${entry.name}: ${other} has the same locale name but for case; they'd be one file on macOS and Windows`);
      continue;
    }
    seenLocales.set(lowerLocale, entry.name);
    readmeFiles[locale] = entry.name;
    const page = await readFile(path.join(root, ...folder.split("/"), entry.name), "utf8");
    if (strict) await checkLinks(root, folder, strict.checkLinksWithin, entry.name, page, strict.problems);
    const { title, description } = pageSummary(page);
    if (!title && strict) strict.problems.push(`${folder}/${entry.name}: start it with a "# Title"`);
    if (title) titles[locale] = title.slice(0, DISPLAY_NAME_MAX_LENGTH);
    if (description) summaries[locale] = description.slice(0, SUMMARY_MAX_LENGTH);
  }
  return {
    ...(Object.keys(titles).length ? { displayName: { ...(base.title ? { en: base.title.slice(0, DISPLAY_NAME_MAX_LENGTH) } : {}), ...titles } } : {}),
    ...(Object.keys(summaries).length ? { summary: { ...(base.description ? { en: base.description.slice(0, SUMMARY_MAX_LENGTH) } : {}), ...summaries } } : {}),
    ...(Object.keys(readmeFiles).length ? { files: readmeFiles } : {}),
  };
}

function readProjectTypes(metadata: unknown, file: string, problems: string[]): string[] | undefined {
  if (metadata === undefined) return undefined;
  if (!metadata || typeof metadata !== "object" || Array.isArray(metadata)) {
    problems.push(`${file}: metadata is a map of strings`);
    return undefined;
  }
  for (const [key, value] of Object.entries(metadata)) {
    if (typeof value !== "string") problems.push(`${file}: metadata.${key} is a string, as Agent Skills require`);
  }
  const value = (metadata as Record<string, unknown>)["ohmygame-project-types"];
  if (typeof value !== "string") return undefined;
  const types = value.split(/\s+/).filter(Boolean);
  const unknown = types.filter((type) => !(PROJECT_TYPES as readonly string[]).includes(type));
  if (unknown.length) problems.push(`${file}: metadata.ohmygame-project-types names ${unknown.join(", ")}; it takes ${PROJECT_TYPES.join(", ")}, separated by spaces`);
  if (!types.length) problems.push(`${file}: metadata.ohmygame-project-types is empty; leave it out to suit every project`);
  return types.length ? types : undefined;
}

function readDeclaredRepository(metadata: unknown, file: string, problems: string[]): string | undefined {
  if (!metadata || typeof metadata !== "object" || Array.isArray(metadata)) return undefined;
  const raw = (metadata as Record<string, unknown>)["ohmygame-repository"];
  if (typeof raw !== "string") return undefined;
  const value = raw.trim();
  if (!GITHUB_REPO_SLUG.test(value)) {
    problems.push(`${file}: metadata.ohmygame-repository must be a GitHub owner/repo slug`);
    return undefined;
  }
  return value;
}

/**
 * Checks a Markdown file's local links: each must name a file that exists,
 * inside `within`, and a picture must be one the Skill page shows. Paths in
 * inline code that start with ./ or ../ count, as agents follow them too. Web
 * addresses aren't checked: the Skill page never loads them. Gives the files
 * linked to, from the repository's root.
 */
async function checkLinks(root: string, folder: string, within: string, file: string, text: string, problems: string[]): Promise<string[]> {
  const prose = text.replace(/^(```|~~~)[\s\S]*?^\1/gm, "");
  const targets: { link: string; image: boolean }[] = [];
  for (const match of prose.matchAll(/(!?)\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+["'][^)]*["'])?\s*\)/g)) targets.push({ link: match[2]!, image: match[1] === "!" });
  for (const match of prose.matchAll(/<(img|video|audio|source)\b[^>]*\bsrc=["']([^"']+)["']/gi)) targets.push({ link: match[2]!, image: true });
  for (const match of prose.matchAll(/`(\.{1,2}\/[^`\s]+)`/g)) targets.push({ link: match[1]!, image: false });
  // Reference definitions: `[guide]: ../helper/SKILL.md`.
  for (const match of prose.matchAll(/^ {0,3}\[[^\]\n]+\]:[ \t]*<?([^\s<>]+)>?/gm)) targets.push({ link: match[1]!, image: false });

  const found: string[] = [];
  for (const { link, image } of targets) {
    const web = /^[a-z][a-z0-9+.-]*:/i.test(link) || link.startsWith("//");
    if (web && image) {
      problems.push(`${folder}/${file}: ${link} is on the web; the Skill page shows only pictures in the Skill's folder`);
      continue;
    }
    if (web || link.startsWith("#")) continue;
    const bare = link.split(/[?#]/)[0]!;
    if (!bare) continue;
    let decoded: string;
    try {
      decoded = decodeURIComponent(bare);
    } catch {
      problems.push(`${folder}/${file}: ${link} isn't a valid address`);
      continue;
    }
    if (decoded.startsWith("/")) {
      problems.push(`${folder}/${file}: ${link} starts at the disk's root; link relative to the file`);
      continue;
    }
    const target = path.posix.normalize(path.posix.join(folder, decoded)).replace(/\/$/, "");
    if (target !== within && !target.startsWith(`${within}/`)) {
      problems.push(`${folder}/${file}: ${link} is outside ${within === folder ? "the Skill's folder" : "its collection"}; it won't be there once installed`);
      continue;
    }
    const info = await lstat(path.join(root, ...target.split("/"))).catch(() => undefined);
    if (!info) {
      problems.push(`${folder}/${file}: ${link} doesn't exist`);
      continue;
    }
    if (image && !(info.isFile() && mediaType(target))) {
      problems.push(`${folder}/${file}: ${link} isn't a picture, video, sound or .glb model the Skill page can show`);
      continue;
    }
    if (image && target !== folder && !target.startsWith(`${folder}/`)) {
      problems.push(`${folder}/${file}: ${link} is in another folder; the Skill page shows only pictures in its own`);
      continue;
    }
    found.push(info.isDirectory() ? `${target}/SKILL.md` : target);
  }
  return found;
}

async function readCategories(root: string, skills: Skill[], problems: string[]): Promise<Category[]> {
  let value: unknown;
  try {
    value = JSON.parse(await readFile(path.join(root, "categories.json"), "utf8"));
  } catch (cause) {
    problems.push(`categories.json: ${(cause as Error).message}`);
    return [];
  }
  const file = value as { categories?: unknown; skills?: unknown };
  const categories: Category[] = [];
  if (!Array.isArray(file.categories)) problems.push("categories.json: categories is a list of { id, name: { en, zh-CN } }");
  for (const item of Array.isArray(file.categories) ? file.categories : []) {
    const category = item as Partial<Category>;
    if (typeof category.id !== "string" || !isName(category.id) || typeof category.name?.en !== "string" || typeof category.name?.["zh-CN"] !== "string") {
      problems.push(`categories.json: ${JSON.stringify(item)} needs an id like a Skill's name and a name in en and zh-CN`);
      continue;
    }
    if (categories.some(({ id }) => id === category.id)) problems.push(`categories.json: ${category.id} is listed twice`);
    categories.push({ id: category.id, name: { en: category.name.en, "zh-CN": category.name["zh-CN"] } });
  }
  const ids = new Set(categories.map(({ id }) => id));
  const assigned = file.skills && typeof file.skills === "object" && !Array.isArray(file.skills) ? file.skills as Record<string, unknown> : undefined;
  if (!assigned) problems.push("categories.json: skills maps each Skill's name to its categories");
  const names = new Set(skills.map(({ name }) => name));
  for (const name of Object.keys(assigned ?? {})) {
    if (!names.has(name)) problems.push(`categories.json: there is no Skill named ${name}`);
  }
  for (const skill of skills) {
    const listed = assigned?.[skill.name];
    if (!Array.isArray(listed) || !listed.length || listed.some((id) => typeof id !== "string")) {
      problems.push(`categories.json: give ${skill.name} at least one category`);
      continue;
    }
    const unknown = listed.filter((id) => !ids.has(id));
    if (unknown.length) problems.push(`categories.json: ${skill.name} names ${unknown.join(", ")}, which aren't categories`);
    skill.categories = listed.filter((id) => ids.has(id));
  }
  return categories;
}

/** A page's "# Title" and its first paragraph after it. */
export function pageSummary(text: string): { title?: string; description?: string } {
  const lines = text.replace(/^(```|~~~)[\s\S]*?^\1/gm, "").split(/\r?\n/);
  const heading = lines.findIndex((line) => /^#\s+\S/.test(line));
  if (heading < 0) return {};
  const title = lines[heading]!.replace(/^#\s+/, "").trim();
  const paragraph: string[] = [];
  for (const line of lines.slice(heading + 1)) {
    const trimmed = line.trim();
    if (!trimmed) {
      if (paragraph.length) break;
      continue;
    }
    // Pictures, headings and lists aren't a description.
    if (/^(?:!\[|<|#|[-*+]\s|\d+\.\s|>)/.test(trimmed)) {
      if (paragraph.length) break;
      continue;
    }
    paragraph.push(trimmed);
  }
  const description = paragraph.join(" ").replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_`]/g, "");
  return { title, ...(description ? { description } : {}) };
}

/** `src/daemon/skill-library.ts` `readmeImage`: the first picture a README shows from the Skill's folder. */
function readmeImage(text: string, files: SkillFile[]): string | undefined {
  for (const match of text.matchAll(/!\[[^\]]*\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)|<img\b[^>]*\bsrc\s*=\s*["']([^"']+)["']/gi)) {
    const link = (match[1] ?? match[2] ?? "").split(/[?#]/)[0]!;
    if (!link || /^[a-z][a-z0-9+.-]*:/i.test(link) || link.startsWith("/") || !/\.(?:png|jpe?g|gif|webp|avif|svg)$/i.test(link)) continue;
    let relative: string;
    try {
      relative = path.posix.normalize(decodeURIComponent(link).replace(/^\.\//, ""));
    } catch {
      continue;
    }
    if (files.some((file) => file.path === relative)) return relative;
  }
  return undefined;
}

export async function checkPicture(root: string, file: string, problems: string[]): Promise<void> {
  const full = path.join(root, ...file.split("/"));
  const { size } = await lstat(full);
  if (size > COVER_MAX_BYTES) {
    problems.push(`${file}: cover is ${megabytesUp(size)}; a cover is at most ${megabytes(COVER_MAX_BYTES)}`);
    return;
  }
  if (!isPicture(file, await readFile(full)))
    problems.push(`${file}: it isn't the picture its name says; save it as that format`);
}

/** Anything in skills/ or collections/ that isn't a folder, which nothing reads. */
async function strays(root: string, top: string, problems: string[]): Promise<void> {
  for (const entry of await readdir(path.join(root, top), { withFileTypes: true }).catch(() => [])) {
    if (entry.isSymbolicLink()) problems.push(`${top}/${entry.name}: symbolic links aren't installed; put the folder itself here`);
    else if (!entry.isDirectory() && !IGNORED_FILES.has(entry.name)) problems.push(`${top}/${entry.name}: ${top}/ holds only folders`);
  }
}

function isName(value: string): boolean {
  return value.length <= SKILL_NAME_MAX_LENGTH && SKILL_NAME.test(value);
}

async function folders(at: string): Promise<string[]> {
  const entries = await readdir(at, { withFileTypes: true }).catch(() => []);
  return entries.filter((entry) => entry.isDirectory()).map((entry) => entry.name).sort();
}

function megabytes(bytes: number): string {
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
}

/** Rounds up to 0.1 MB so an over-limit file never displays as equal to the limit (e.g. 5.0 MB > 5.0 MB). */
function megabytesUp(bytes: number): string {
  return `${(Math.ceil((bytes / 1024 / 1024) * 10) / 10).toFixed(1)} MB`;
}
