// Downloading and unpacking a release's source for the index job.

import { createWriteStream } from "node:fs";
import { mkdir, readdir, rm } from "node:fs/promises";
import { Readable } from "node:stream";
import { pipeline } from "node:stream/promises";
import * as tar from "tar";

/** A download that failed for now; the repository is tried again next run. */
export class DownloadError extends Error {}

/** Larger than the limit it was downloaded with. */
export class TooLarge extends Error {}

/** A fetch that tries again on a network error or a 5xx/429 answer. */
async function fetchWithRetry(url: string): Promise<Response> {
  for (let attempt = 1; ; attempt++) {
    try {
      const response = await fetch(url, { signal: AbortSignal.timeout(5 * 60_000) });
      if (response.ok || attempt >= 3 || (response.status < 500 && response.status !== 429)) return response;
      await response.body?.cancel();
    } catch (error) {
      if (attempt >= 3) throw new DownloadError(`${url}: ${(error as Error).message}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 1000 * attempt));
  }
}

/** Saves `url` to `file`, at most `limit` bytes. */
export async function download(url: string, file: string, limit: number): Promise<void> {
  const response = await fetchWithRetry(url);
  if (!response.ok || !response.body) throw new DownloadError(`${url}: HTTP ${response.status}`);
  let size = 0;
  const counted = Readable.fromWeb(response.body as import("node:stream/web").ReadableStream).on("data", (chunk: Buffer) => {
    size += chunk.length;
    if (size > limit) counted.destroy(new TooLarge(`${url} is larger than ${Math.round(limit / 1024 / 1024)} MB`));
  });
  await pipeline(counted, createWriteStream(file));
}

/** At most this many files and folders are unpacked from one source. */
const MAX_ENTRIES = 50_000;

/**
 * Unpacks a source tar.gz into the empty folder `into`, files and folders
 * only: links, devices and the like aren't installed by the app either.
 * Gives the one folder at its top, as GitHub packs a commit.
 */
export async function unpack(file: string, into: string): Promise<string> {
  await rm(into, { recursive: true, force: true });
  await mkdir(into, { recursive: true });
  let entries = 0;
  await tar.x({
    file,
    cwd: into,
    // Paths that would leave `into` are refused by tar itself (no preservePaths).
    filter: (_, entry) => {
      if (++entries > MAX_ENTRIES) return false;
      const type = "type" in entry ? entry.type : undefined;
      return type === "File" || type === "Directory";
    },
  });
  if (entries > MAX_ENTRIES) throw new TooLarge(`the source has more than ${MAX_ENTRIES} files and folders`);
  const top = (await readdir(into, { withFileTypes: true })).filter((entry) => entry.isDirectory());
  if (top.length !== 1) throw new Error("the source isn't one folder, as GitHub packs a commit");
  return top[0]!.name;
}
