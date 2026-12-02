// What a Skill here must be. The app's own rules are the source; each
// constant names where it comes from in OhMyGame, so a change there is
// copied here.

/** `src/shared/skills.ts` `SKILL_NAME_PATTERN`: lower-case words joined by single hyphens, as Agent Skills require. */
export const SKILL_NAME = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
export const SKILL_NAME_MAX_LENGTH = 64;

/** Agent Skills' limit on `description`. */
export const DESCRIPTION_MAX_LENGTH = 1024;

/** A Skill's files, together: the market keeps them small enough to download quickly. */
export const SKILL_MAX_BYTES = 20 * 1024 * 1024;
/** `src/shared/skills.ts` `SKILL_ARCHIVE_MAX_ENTRIES`. */
export const SKILL_MAX_FILES = 5_000;

/** `src/shared/skills.ts` `SKILL_COVER_FILE`. */
export const COVER_FILE = /^cover\.(?:png|jpe?g|gif|webp|avif|svg)$/i;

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

/** The file macOS leaves in folders; never part of a Skill. */
export const IGNORED_FILES = new Set([".DS_Store"]);

export function mediaType(file: string): "image" | "audio" | "video" | "model" | undefined {
  const base = file.slice(file.lastIndexOf("/") + 1);
  const dot = base.lastIndexOf(".");
  return dot > 0 ? MEDIA_TYPES[base.slice(dot).toLowerCase()] : undefined;
}
