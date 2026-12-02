// Packs a Skill as the archive the app installs: its files under a folder
// named after it, written the same way every time, so the same files give the
// same archive and digest. Its version is a hash of its contents: a Skill
// changes version exactly when a file in it changes.

import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import path from "node:path";
import yazl from "yazl";
import type { Skill } from "./repository.ts";

export interface PackedSkill {
  archive: Buffer;
  sha256: string;
  version: string;
}

/**
 * A fixed date, so packing the same files gives the same archive. ZIP keeps
 * local time, so the date is local too, and only that field is written
 * (`forceDosTimestamp`): the archive is the same in every time zone.
 */
const MTIME = new Date(2026, 0, 1);

export async function packSkill(root: string, skill: Skill): Promise<PackedSkill> {
  const zip = new yazl.ZipFile();
  const content = createHash("sha256");
  for (const file of skill.files) {
    const bytes = await readFile(path.join(root, skill.folder, ...file.path.split("/")));
    content.update(`${file.path}\0${file.executable ? "x" : "-"}\0${createHash("sha256").update(bytes).digest("hex")}\n`);
    zip.addBuffer(bytes, `${skill.name}/${file.path}`, { mtime: MTIME, forceDosTimestamp: true, mode: file.executable ? 0o100755 : 0o100644 });
  }
  zip.end();
  const chunks: Buffer[] = [];
  for await (const chunk of zip.outputStream as AsyncIterable<Buffer>) chunks.push(chunk);
  const archive = Buffer.concat(chunks);
  return {
    archive,
    sha256: createHash("sha256").update(archive).digest("hex"),
    version: content.digest("hex").slice(0, 16),
  };
}
