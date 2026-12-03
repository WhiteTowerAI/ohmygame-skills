import assert from "node:assert/strict";
import { createHash, createPublicKey, generateKeyPairSync, verify, type KeyObject } from "node:crypto";
import { chmod, mkdir, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { after, describe, it } from "node:test";
import { buildIndex, type IndexPointer, type SkillIndex } from "../src/index-builder.ts";
import { packSkill } from "../src/pack.ts";
import { readRepository } from "../src/repository.ts";
import { checkMarketKey, signingKey, skillReleaseMessage, type SignedSkillRelease } from "../src/signing.ts";

const roots: string[] = [];
async function repository(): Promise<string> {
  const root = await mkdtemp(path.join(tmpdir(), "ohmygame-skills-"));
  roots.push(root);
  const files: Record<string, string | Buffer> = {
    "skills/pixel-16/SKILL.md": "---\nname: pixel-16\ndescription: Draw on a 16x16 grid.\nmetadata:\n  ohmygame-project-types: web-game\n---\nDraw.\n",
    "skills/pixel-16/cover.png": Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1]),
    "skills/pixel-16/preview/walk.webm": "webm",
    "skills/pixel-16/scripts/export.sh": "#!/bin/sh\n",
    "collections/kit/README.md": "# Kit\n\nTwo Skills.\n",
    "collections/kit/cover.webp": Buffer.from("RIFF\0\0\0\0WEBPVP8 kit", "latin1"),
    "collections/kit/lead/SKILL.md": "---\nname: lead\ndescription: Leads.\n---\nRead `../helper/SKILL.md`.\n",
    "collections/kit/helper/SKILL.md": "---\nname: helper\ndescription: Helps.\n---\nHelp.\n",
    "categories.json": JSON.stringify({ categories: [{ id: "assets", name: { en: "Assets", "zh-CN": "资产制作" } }], skills: { "pixel-16": ["assets"], lead: ["assets"], helper: ["assets"] } }),
  };
  for (const [file, content] of Object.entries(files)) {
    await mkdir(path.dirname(path.join(root, file)), { recursive: true });
    await writeFile(path.join(root, file), content);
  }
  await chmod(path.join(root, "skills/pixel-16/scripts/export.sh"), 0o755);
  return root;
}
after(() => Promise.all(roots.map((root) => rm(root, { recursive: true, force: true }))));

describe("packSkill", () => {
  it("packs the same files into the same archive, and versions a Skill by its contents", async () => {
    const root = await repository();
    const read = async () => (await readRepository(root)).skills.find(({ name }) => name === "pixel-16")!;
    const first = await packSkill(root, await read());
    const again = await packSkill(root, await read());
    assert.equal(again.sha256, first.sha256);
    assert.equal(again.version, first.version);
    assert.match(first.version, /^[0-9a-f]{16}$/);

    await chmod(path.join(root, "skills/pixel-16/scripts/export.sh"), 0o644);
    const notRunnable = await packSkill(root, await read());
    assert.notEqual(notRunnable.version, first.version);
    await writeFile(path.join(root, "skills/pixel-16/SKILL.md"), "---\nname: pixel-16\ndescription: Draw on a 16x16 grid.\n---\nDraw better.\n");
    assert.notEqual((await packSkill(root, await read())).version, notRunnable.version);
  });
});

describe("buildIndex", () => {
  it("signs each Skill's archive, lists collections and covers, and names the index by its digest", async () => {
    const root = await repository();
    const out = path.join(root, "out");
    const archives = path.join(root, "archives");
    const { privateKey, publicKey } = generateKeyPairSync("ed25519");
    const key = signingKey("test-1", privateKey.export({ type: "pkcs8", format: "pem" }).toString());
    const { pointer } = await buildIndex({ root, out, archives, mirror: "https://mirror.example/skills", key, commit: "abc", now: new Date("2026-12-03T00:00:00Z") });

    const written = JSON.parse(await readFile(path.join(out, "index.json"), "utf8")) as IndexPointer;
    assert.deepEqual(written, pointer);
    assert.equal(written.unsigned, undefined);
    const text = await readFile(path.join(out, written.latest), "utf8");
    assert.equal(createHash("sha256").update(text).digest("hex"), written.sha256);
    const index = JSON.parse(text) as SkillIndex;
    assert.equal(index.commit, "abc");
    assert.deepEqual(index.collections.map(({ id, title, description, skills }) => ({ id, title, description, skills })), [{ id: "kit", title: "Kit", description: "Two Skills.", skills: ["helper", "lead"] }]);
    assert.deepEqual(index.skills.map(({ name, collection, links, projectTypes, scripts }) => ({ name, collection, links, projectTypes, scripts })), [
      { name: "helper", collection: "kit", links: undefined, projectTypes: undefined, scripts: false },
      { name: "lead", collection: "kit", links: ["helper"], projectTypes: undefined, scripts: false },
      { name: "pixel-16", collection: undefined, links: undefined, projectTypes: ["web-game"], scripts: true },
    ]);

    const pixel = index.skills.find(({ name }) => name === "pixel-16")!;
    assert.deepEqual(await readFile(path.join(out, pixel.cover!)), Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1]));
    assert.equal(await readFile(path.join(out, pixel.motion!), "utf8"), "webm");
    const release = pixel.release as SignedSkillRelease;
    assert.equal(release.key, "test-1");
    assert.ok(release.url.startsWith(`https://mirror.example/skills/packages/pixel-16/${release.version}-${release.sha256}.zip`));
    const archive = await readFile(path.join(archives, `packages/pixel-16/${release.version}-${release.sha256}.zip`));
    assert.equal(archive.length, release.size);
    assert.equal(createHash("sha256").update(archive).digest("hex"), release.sha256);
    const der = publicKey.export({ type: "spki", format: "der" });
    assert.ok(verify(null, skillReleaseMessage(release), createPublicKey({ key: der, format: "der", type: "spki" }), Buffer.from(release.signature, "base64")));
    // A Skill's signature never passes for a plugin release's.
    const plugin = Buffer.from(`ohmygame-plugin-release:1\npixel-16\n${release.version}\n${release.sha256}`);
    assert.ok(!verify(null, plugin, publicKey, Buffer.from(release.signature, "base64")));
  });

  it("builds an unsigned index to look at without the key, and refuses a repository with problems", async () => {
    const root = await repository();
    const { pointer, index } = await buildIndex({ root, out: path.join(root, "out"), archives: path.join(root, "archives"), mirror: "https://mirror.example/skills" });
    assert.equal(pointer.unsigned, true);
    assert.ok(index.skills.every(({ release }) => !("signature" in release)));

    await writeFile(path.join(root, "skills/pixel-16/SKILL.md"), "---\nname: pixel\ndescription: x\n---\n");
    await assert.rejects(buildIndex({ root, out: path.join(root, "out2"), archives: path.join(root, "archives"), mirror: "https://mirror.example/skills" }), /name is "pixel"/);
  });
});

describe("checkMarketKey", () => {
  it("accepts only the private half of a key the app holds under that id", () => {
    const pem = (key: KeyObject) => key.export({ type: "pkcs8", format: "pem" }).toString();
    const { privateKey, publicKey } = generateKeyPairSync("ed25519");
    const known = { "market-1": publicKey.export({ type: "spki", format: "der" }).toString("base64") };
    checkMarketKey(signingKey("market-1", pem(privateKey)), known);
    assert.throws(() => checkMarketKey(signingKey("market-1", pem(generateKeyPairSync("ed25519").privateKey)), known), /isn't the private half of market-1/);
    assert.throws(() => checkMarketKey(signingKey("market-2", pem(privateKey)), known), /no key named market-2/);
  });
});
