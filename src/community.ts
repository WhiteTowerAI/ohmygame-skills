// Reads a Skill repository someone published on GitHub (its release's
// source, unpacked), with the same checks as this repository's Skills:
//
//   SKILL.md at the top         the repository is one Skill, named by its frontmatter
//   <folders>/<name>/SKILL.md   otherwise each is a Skill, and two or more are a
//                               collection: README.md's "# Title" and first
//                               paragraph, and an optional cover.* beside it
//
// A Skill may link to files in the Skills next to it, which are installed
// with it, side by side. See README.md.

import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { checkPicture, pageSummary, readLocalizedReadmes, readSkill, type Limits, type Skill } from "./repository.ts";
import { COVER_FILE, DROPPED_FOLDERS, SKILL_MAX_BYTES, SKILL_MAX_FILES } from "./rules.ts";

/** How deep a Skill's folder may be in a repository, and how many folders are looked through. */
const SEARCH_DEPTH = 6;
const SEARCH_FOLDERS = 5_000;

export interface CommunityCollection {
  title: string;
  displayName?: Record<string, string>;
  description: string;
  summary?: Record<string, string>;
  /** Beside its README at the top, from the repository's root. */
  cover?: string;
  /** Top-level `README.md`, from the repository's root. */
  readme?: string;
  /** Top-level localized `README.<locale>.md` files, from the repository's root. */
  readmes?: Record<string, string>;
}

export interface CommunityRepository {
  skills: Skill[];
  /** Present when it holds two or more Skills. */
  collection?: CommunityCollection;
  /** What keeps the whole repository off the market. */
  problems: string[];
  /** What keeps some of its Skills off it; the rest are listed. */
  leftOut: string[];
}

/**
 * `top` is the repository's folder inside `root`; `description` is the
 * repository's description on GitHub, for a collection whose README has no
 * paragraph. A Skill with problems is left out with the Skills that link to
 * it; the others are listed.
 */
export async function readCommunityRepository(root: string, top: string, { repo, description }: { repo: string; description?: string },
  limits: Limits = { maxBytes: SKILL_MAX_BYTES, maxFiles: SKILL_MAX_FILES }): Promise<CommunityRepository> {
  const problems: string[] = [];
  const entries = await readdir(path.join(root, top), { withFileTypes: true });
  if (entries.some((entry) => entry.isFile() && entry.name === "SKILL.md")) {
    const skill = await readSkill(root, top, undefined, limits, problems, { named: true, leaveOut: true });
    return { skills: skill && !problems.length ? [skill] : [], problems: relative(problems, top), leftOut: [] };
  }

  const folders = await skillFolders(root, top, problems);
  if (!folders.length) problems.push(`${top}: there is no SKILL.md, at the top or in a folder`);
  const leftOut: string[] = [];
  let skills: Skill[] = [];
  for (const folder of folders) {
    const own: string[] = [];
    const skill = await readSkill(root, folder, undefined, limits, own, { linkRoot: top, leaveOut: true });
    if (skill && !own.length) skills.push(skill);
    else leftOut.push(...own);
  }
  // Two Skills of one name: neither is the one meant.
  const counts = new Map<string, Skill[]>();
  for (const skill of skills) counts.set(skill.name, [...counts.get(skill.name) ?? [], skill]);
  for (const [name, same] of counts) {
    if (same.length < 2) continue;
    leftOut.push(`${same.map(({ folder }) => folder).join(", ")}: they're all named ${name}; a repository's Skills have different names`);
    skills = skills.filter((skill) => skill.name !== name);
  }
  // A link out of a Skill's folder must reach a listed Skill beside it, which installs next to it.
  for (let changed = true; changed;) {
    changed = false;
    const named = new Map(skills.map((skill) => [skill.name, skill]));
    for (const skill of skills) {
      const broken = skill.links.filter((link) => {
        const sibling = named.get(link);
        return link !== skill.name && (!sibling || path.posix.dirname(sibling.folder) !== path.posix.dirname(skill.folder));
      });
      if (!broken.length) continue;
      leftOut.push(`${skill.folder}: it links into ${broken.map((link) => `../${link}/`).join(", ")}, which isn't a listed Skill beside it; only Skills' files are installed, side by side`);
      skills = skills.filter((other) => other !== skill);
      changed = true;
      break;
    }
  }
  for (const skill of skills) skill.links = skill.links.filter((link) => link !== skill.name);

  let collection: CommunityCollection | undefined;
  if (folders.length > 1) {
    const readme = entries.find((entry) => entry.isFile() && entry.name === "README.md");
    const summary = readme ? pageSummary(await readFile(path.join(root, top, readme.name), "utf8")) : {};
    const title = summary.title ?? repo;
    const summaryText = summary.description ?? description ?? "";
    const localized = await readLocalizedReadmes(root, top, entries, { title, description: summaryText });
    const cover = entries.find((entry) => entry.isFile() && COVER_FILE.test(entry.name))?.name;
    if (cover) await checkPicture(root, `${top}/${cover}`, problems);
    const localizedFiles = localized.files
      ? Object.fromEntries(Object.entries(localized.files).map(([locale, file]) => [locale, `${top}/${file}`]))
      : undefined;
    collection = {
      title,
      ...(localized.displayName ? { displayName: localized.displayName } : {}),
      description: summaryText,
      ...(localized.summary ? { summary: localized.summary } : {}),
      ...(cover ? { cover: `${top}/${cover}` } : {}),
      ...(readme ? { readme: `${top}/${readme.name}` } : {}),
      ...(localizedFiles ? { readmes: localizedFiles } : {}),
    };
  }
  if (folders.length && !skills.length && !problems.length) problems.push(`${top}: none of its Skills can be listed`);
  return { skills, ...(collection ? { collection } : {}), problems: relative(problems, top), leftOut: relative(leftOut, top) };
}

/** Each folder below `top` with a SKILL.md, not looking inside one: a Skill's own folders are its files. */
async function skillFolders(root: string, top: string, problems: string[]): Promise<string[]> {
  const found: string[] = [];
  let looked = 0;
  const walk = async (folder: string, depth: number): Promise<void> => {
    if (++looked > SEARCH_FOLDERS) return;
    const entries = await readdir(path.join(root, folder), { withFileTypes: true });
    if (folder !== top && entries.some((entry) => entry.isFile() && entry.name === "SKILL.md")) {
      found.push(folder);
      return;
    }
    if (depth === SEARCH_DEPTH) return;
    for (const entry of entries.sort((a, b) => (a.name < b.name ? -1 : 1))) {
      if (entry.isDirectory() && !entry.name.startsWith(".") && !DROPPED_FOLDERS.has(entry.name)) await walk(`${folder}/${entry.name}`, depth + 1);
    }
  };
  await walk(top, 0);
  if (looked > SEARCH_FOLDERS) problems.push(`${top}: it has more than ${SEARCH_FOLDERS} folders to look through for Skills`);
  return found;
}

/** Problems name files from the repository's root, not the folder it was unpacked into. */
function relative(problems: string[], top: string): string[] {
  return problems.map((problem) => (problem.startsWith(`${top}:`) ? `the repository${problem.slice(top.length)}` : problem).replaceAll(`${top}/`, ""));
}
