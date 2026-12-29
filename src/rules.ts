// What a Skill here must be. The app's own rules are the source; each
// constant names where it comes from in OhMyGame, so a change there is
// copied here.

/** `src/shared/skills.ts` `SKILL_NAME_PATTERN`: lower-case words joined by single hyphens, as Agent Skills require. */
export const SKILL_NAME = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
export const SKILL_NAME_MAX_LENGTH = 64;

/** Agent Skills' limit on `description`. */
export const DESCRIPTION_MAX_LENGTH = 1024;

/** `packages/engine/src/skills/library.ts`: optional UI localization bounds. */
export const LOCALE_TAG = /^[A-Za-z]{2,3}(?:-[A-Za-z0-9]{2,8})*$/;
export const DISPLAY_NAME_MAX_LENGTH = 120;
export const SUMMARY_MAX_LENGTH = 500;
export const LOCALIZED_README = /^README\.([A-Za-z]{2,3}(?:-[A-Za-z0-9]{2,8})*)\.md$/;

/** `apps/web/src/pages/skill-discover.tsx` `GITHUB_REPO_SLUG`: `owner/repo` on GitHub. */
export const GITHUB_REPO_SLUG = /^[A-Za-z0-9-]+\/[A-Za-z0-9._-]+$/;

/** A Skill's files, together: the market keeps them small enough to download quickly. */
export const SKILL_MAX_BYTES = 20 * 1024 * 1024;
/** `src/shared/skills.ts` `SKILL_ARCHIVE_MAX_ENTRIES`. */
export const SKILL_MAX_FILES = 5_000;

/** `src/shared/skills.ts` `SKILL_COVER_FILE`. */
export const COVER_FILE = /^cover\.(?:png|jpe?g|gif|webp|avif|svg)$/i;
/** `packages/engine/src/skills/publish.ts` `COVER_MAX_BYTES`. */
export const COVER_MAX_BYTES = 5 * 1024 * 1024;

/** `src/shared/media-files.ts` `MEDIA_FILE_TYPES`: what the Skill page shows. */
export const MEDIA_TYPES: Record<string, "image" | "audio" | "video" | "model"> = {
  ".avif": "image",
  ".gif": "image",
  ".jpeg": "image",
  ".jpg": "image",
  ".png": "image",
  ".svg": "image",
  ".webp": "image",
  ".m4a": "audio",
  ".mp3": "audio",
  ".ogg": "audio",
  ".wav": "audio",
  ".mp4": "video",
  ".mov": "video",
  ".webm": "video",
  ".glb": "model",
};

/** `src/shared/contracts.ts` `PROJECT_TYPE_IDS`: what `metadata.ohmygame-project-types` may name. */
export const PROJECT_TYPES = ["general", "web-game", "asset-canvas", "godot-game"] as const;

/** A preview that moves, played on the Discover page when a card is hovered: kept small. */
export const MOTION_MAX_BYTES = 4 * 1024 * 1024;

/** Maximum size of a top-level README published to the market index's `assets/` folder. */
export const README_MAX_BYTES = 256 * 1024;

/** The file macOS leaves in folders; never part of a Skill. */
export const IGNORED_FILES = new Set([".DS_Store"]);

/** Folders the app leaves out when it installs a Skill (ZIP extraction, `copySkills`). */
export const DROPPED_FOLDERS = new Set(["__MACOSX", "node_modules"]);

/**
 * `src/daemon/projects.ts` `workspaceEntryName` and `src/daemon/plugin-files.ts`
 * `readablePath`: a name the app's file routes open on every system.
 */
export function fileNameProblem(name: string): string | undefined {
  if (/[\\/<>:"|?*\x00-\x1f]/.test(name)) return "has a character Windows or the app refuses (\\ / < > : \" | ? * or a control character)";
  if (name !== name.trim() || name.endsWith(".")) return "starts or ends with a space, or ends with a dot";
  if (/~\d/.test(name)) return "looks like a Windows short name (~1)";
  return undefined;
}

/** What a cover's first bytes are for each format, so a cover is the picture its name says. */
export function isPicture(file: string, bytes: Buffer): boolean {
  const extension = file.slice(file.lastIndexOf(".")).toLowerCase();
  const starts = (...values: number[]) => values.every((value, index) => bytes[index] === value);
  const ascii = (at: number, text: string) => bytes.subarray(at, at + text.length).toString("latin1") === text;
  if (extension === ".png") return starts(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a);
  if (extension === ".jpg" || extension === ".jpeg") return starts(0xff, 0xd8, 0xff);
  if (extension === ".gif") return ascii(0, "GIF87a") || ascii(0, "GIF89a");
  if (extension === ".webp") return ascii(0, "RIFF") && ascii(8, "WEBP");
  if (extension === ".avif") return ascii(4, "ftyp") && (ascii(8, "avif") || ascii(8, "avis"));
  if (extension === ".svg") return /^\s*(?:<\?xml[^>]*>\s*)?(?:<!--[\s\S]*?-->\s*|<!DOCTYPE[^>]*>\s*)*<svg[\s>]/.test(bytes.toString("utf8").replace(/^\uFEFF/, ""));
  return false;
}

export function mediaType(file: string): "image" | "audio" | "video" | "model" | undefined {
  const base = file.slice(file.lastIndexOf("/") + 1);
  const dot = base.lastIndexOf(".");
  return dot > 0 ? MEDIA_TYPES[base.slice(dot).toLowerCase()] : undefined;
}
