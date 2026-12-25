import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { describe, it } from "node:test";
import { packageKeyFromUrl, planGc, type R2Object } from "../src/gc.ts";
import { parseArgs, parseStrictInt } from "../src/gc-r2.ts";
import { sameIndexContent, validPublishedPointer } from "../src/publish-diff.ts";
import { mirrorPath, mirrorPathV2 } from "../src/signing.ts";

const NOW = new Date("2026-12-25T12:00:00Z");
const daysAgo = (days: number) => new Date(NOW.getTime() - days * 24 * 60 * 60 * 1000);
const sha = (fill: string) => fill.repeat(64).slice(0, 64);
const ver = (fill: string) => fill.repeat(16).slice(0, 16);
const obj = (key: string, ageDays: number, size = 100): R2Object => ({ key, size, lastModified: daysAgo(ageDays) });

function makeSnapshot(version: "v1" | "v2", data: unknown, ageDays: number): { filename: string; key: string; raw: string; object: R2Object } {
  const raw = `${JSON.stringify(data, null, 2)}\n`;
  const digest = createHash("sha256").update(raw, "utf8").digest("hex");
  const filename = `index.${digest}.json`;
  const key = `${version}/${filename}`;
  return { filename, key, raw, object: obj(key, ageDays, Buffer.byteLength(raw)) };
}

describe("sameIndexContent & validPublishedPointer", () => {
  it("ignores generatedAt, commit, and collection ordering while detecting real content changes", () => {
    const a = {
      schemaVersion: 2,
      generatedAt: "2026-12-25T00:00:00.000Z",
      commit: "1111111",
      categories: [{ id: "assets", name: { en: "Assets", "zh-CN": "资产制作" } }],
      publishers: { ohmygame: {} },
      collections: [
        { id: "bob/z", skills: ["bob/s"] },
        { id: "alice/a", skills: ["alice/s"] },
      ],
      skills: [{ id: "ohmygame/a", name: "a", description: "A", categories: ["assets"], release: { version: ver("1"), sha256: sha("a") } }],
    };
    const b = { ...a, generatedAt: "2026-12-25T00:15:00.000Z", commit: "2222222", collections: [...a.collections].reverse() };
    assert.equal(sameIndexContent(a, b), true);

    const changed = { ...b, skills: [{ ...a.skills[0]!, description: "Updated A" }] };
    assert.equal(sameIndexContent(a, changed), false);
    assert.equal(sameIndexContent(a, null), false);
    assert.equal(sameIndexContent({}, b), false);
  });

  it("verifies remote pointer digest and rejects unsigned or tampered snapshots", () => {
    const raw = Buffer.from(JSON.stringify({ schemaVersion: 2, skills: [] }));
    const digest = createHash("sha256").update(raw).digest("hex");
    assert.equal(validPublishedPointer({ schemaVersion: 1, latest: `index.${digest}.json`, sha256: digest }, raw), true);
    assert.equal(validPublishedPointer({ schemaVersion: 1, latest: `index.${digest}.json`, sha256: digest, unsigned: true }, raw), false);
    assert.equal(validPublishedPointer({ schemaVersion: 1, latest: `index.${digest}.json`, sha256: digest }, Buffer.from("tampered")), false);
    assert.equal(validPublishedPointer({ schemaVersion: 1, latest: `index.${sha("0")}.json`, sha256: digest }, raw), false);
  });
});

describe("packageKeyFromUrl", () => {
  it("handles real mirrorPath/mirrorPathV2 formats, publisher/skill named packages, and underscores/dots", () => {
    const v2Normal = mirrorPathV2("ohmygame/pixelcore", ver("1"), sha("a"));
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v2Normal}`, "v2"), v2Normal);

    const v2SkillNamedPackages = mirrorPathV2("bob/packages", ver("2"), sha("b"));
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v2SkillNamedPackages}`, "v2"), v2SkillNamedPackages);

    const v2OwnerNamedPackages = mirrorPathV2("packages/hero", ver("3"), sha("c"));
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v2OwnerNamedPackages}`, "v2"), v2OwnerNamedPackages);

    const v2DotUnderscore = mirrorPathV2("alice_dev.1/hero", ver("4"), sha("d"));
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v2DotUnderscore}`, "v2"), v2DotUnderscore);

    const v1Normal = mirrorPath("pixelcore", ver("1"), sha("a"));
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v1Normal}`, "v1"), v1Normal);
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v1Normal}`, "v2"), undefined);
    assert.equal(packageKeyFromUrl(`https://skills.ohmygame.ai/skills/${v2Normal}`, "v1"), undefined);
    assert.equal(packageKeyFromUrl("https://skills.ohmygame.ai/skills/v2/assets/abc.webp", "v2"), undefined);
  });
});

describe("parseStrictInt & parseArgs", () => {
  it("rejects empty/whitespace strings so --max-delete cannot silently become 0", () => {
    assert.equal(parseStrictInt("500", "--max-delete", 1), 500);
    assert.throws(() => parseStrictInt("", "--max-delete", 1), /base-10 integer/);
    assert.throws(() => parseStrictInt(" ", "--max-delete", 1), /base-10 integer/);
    assert.throws(() => parseStrictInt("0", "--max-delete", 1), />= 1/);
    assert.throws(() => parseStrictInt("1.5", "--max-delete", 1), /base-10 integer/);
    assert.throws(
      () => parseArgs(["--bucket", "b", "--prefix", "skills", "--endpoint", "https://r2.example", "--max-delete", ""]),
      /base-10 integer/,
    );
    assert.throws(
      () => parseArgs(["--bucket", "b", "--prefix", "skills", "--endpoint", "http://r2.example"]),
      /https:\/\//,
    );
    const unlimited = parseArgs(["--bucket", "b", "--prefix", "skills", "--endpoint", "https://r2.example", "--apply", "--unlimited-delete"]);
    assert.equal(unlimited.apply, true);
    assert.equal(unlimited.unlimitedDelete, true);
  });
});

describe("planGc", () => {
  it("retains live pointers, newest indexes, latest 3 versions per active Skill (including packages/packages), grace window, and Mark & Sweep digest assets while leaving unknown files untouched", async () => {
    const pkg1 = mirrorPathV2("ohmygame/hero", ver("1"), sha("a"));
    const pkg2 = mirrorPathV2("ohmygame/hero", ver("2"), sha("b"));
    const pkg3 = mirrorPathV2("ohmygame/hero", ver("3"), sha("c"));
    const pkg4 = mirrorPathV2("ohmygame/hero", ver("4"), sha("d"));
    const pkgFreshUnref = mirrorPathV2("ohmygame/hero", ver("5"), sha("e"));

    const pkgNamedPackages = mirrorPathV2("bob/packages", ver("1"), sha("1"));
    const pkgOwnerPackages = mirrorPathV2("packages/hero", ver("1"), sha("2"));
    const pkgDotOwner = mirrorPathV2("alice_dev.1/tool", ver("1"), sha("3"));

    const removedPkgOld = mirrorPathV2("bob/gone", ver("1"), sha("f"));
    const removedPkgGrace = mirrorPathV2("bob/gone", ver("2"), sha("9"));

    const v1PkgLive = mirrorPath("hero", ver("1"), sha("a"));
    const v1Pkg2 = mirrorPath("hero", ver("2"), sha("b"));
    const v1Pkg3 = mirrorPath("hero", ver("3"), sha("c"));
    const v1PkgOld4 = mirrorPath("hero", ver("4"), sha("d"));

    const coverLive = `assets/${sha("a")}.webp`;
    const readmeLive = `assets/${sha("b")}.md`;
    const readmeZhLive = `assets/${sha("c")}.md`;
    const motionKeptOld = `assets/${sha("d")}.gif`;
    const orphanFresh = `assets/${sha("e")}.webp`;
    const orphanOld = `assets/${sha("f")}.webp`;

    const liveV2 = makeSnapshot(
      "v2",
      {
        schemaVersion: 2,
        skills: [
          {
            id: "ohmygame/hero",
            cover: coverLive,
            readme: readmeLive,
            readmes: { "zh-CN": readmeZhLive },
            release: { url: `https://skills.ohmygame.ai/skills/${pkg1}` },
          },
          { id: "bob/packages", release: { url: `https://skills.ohmygame.ai/skills/${pkgNamedPackages}` } },
          { id: "packages/hero", release: { url: `https://skills.ohmygame.ai/skills/${pkgOwnerPackages}` } },
          { id: "alice_dev.1/tool", release: { url: `https://skills.ohmygame.ai/skills/${pkgDotOwner}` } },
        ],
        collections: [],
      },
      1,
    );
    const keptOldV2 = makeSnapshot(
      "v2",
      {
        schemaVersion: 2,
        skills: [
          {
            id: "ohmygame/hero",
            motion: motionKeptOld,
            release: { url: `https://skills.ohmygame.ai/skills/${pkg2}` },
          },
        ],
        collections: [],
      },
      10,
    );
    const expiredV2 = makeSnapshot(
      "v2",
      {
        schemaVersion: 2,
        skills: [{ id: "bob/gone", release: { url: `https://skills.ohmygame.ai/skills/${removedPkgOld}` } }],
        collections: [],
      },
      45,
    );
    const liveV1 = makeSnapshot(
      "v1",
      {
        schemaVersion: 1,
        skills: [{ name: "hero", release: { url: `https://skills.ohmygame.ai/skills/${v1PkgLive}` } }],
        collections: [],
      },
      1,
    );

    const objects: R2Object[] = [
      obj("v2/index.json", 0),
      liveV2.object,
      keptOldV2.object,
      expiredV2.object,
      obj("v1/index.json", 0),
      liveV1.object,
      // Digest assets + unknown unmanaged file under v2/assets
      obj(`v2/${coverLive}`, 60),
      obj(`v2/${readmeLive}`, 60),
      obj(`v2/${readmeZhLive}`, 60),
      obj(`v2/${motionKeptOld}`, 60),
      obj(`v2/${orphanFresh}`, 5),
      obj(`v2/${orphanOld}`, 30),
      obj("v2/assets/private.txt", 90),
      // v2 packages
      obj(pkg1, 1, 1000),
      obj(pkgFreshUnref, 5, 1000),
      obj(pkg2, 20, 1000),
      obj(pkg3, 25, 1000),
      obj(pkg4, 60, 1000),
      obj(pkgNamedPackages, 90, 1000),
      obj(pkgOwnerPackages, 90, 1000),
      obj(pkgDotOwner, 90, 1000),
      obj(removedPkgOld, 40, 2000),
      obj(removedPkgGrace, 5, 2000),
      // v1 packages (real mirrorPath format)
      obj(v1PkgLive, 1, 500),
      obj(v1Pkg2, 20, 500),
      obj(v1Pkg3, 25, 500),
      obj(v1PkgOld4, 60, 500),
      // Unmanaged future object — must never be deleted.
      obj("v3/experimental.json", 120, 50),
    ];

    const snapshots = new Map<string, string>([
      [liveV2.key, liveV2.raw],
      [keptOldV2.key, keptOldV2.raw],
      [liveV1.key, liveV1.raw],
    ]);

    const plan = await planGc({
      objects,
      livePointers: { v1: liveV1.filename, v2: liveV2.filename },
      readIndex: async (key) => {
        const raw = snapshots.get(key);
        if (!raw) throw new Error(`Unexpected read of ${key}`);
        return raw;
      },
      options: { now: NOW, keepIndexes: 2, indexGraceDays: 30, keepVersions: 3, graceDays: 14 },
    });

    assert.deepEqual(
      plan.toDelete.map((o) => o.key),
      [
        removedPkgOld,
        v1PkgOld4,
        pkg3,
        pkg4,
        `v2/${orphanOld}`,
        expiredV2.key,
      ].sort(),
    );
    // Unmanaged objects (including non-digest files under assets/) are never deleted.
    assert.ok(plan.unmanaged.some((o) => o.key === "v2/assets/private.txt"));
    assert.ok(plan.unmanaged.some((o) => o.key === "v3/experimental.json"));
    // Edge-case skill/owner names (`bob/packages`, `packages/hero`, `alice_dev.1/tool`) are kept.
    assert.ok(plan.kept.some((o) => o.key === pkgNamedPackages));
    assert.ok(plan.kept.some((o) => o.key === pkgOwnerPackages));
    assert.ok(plan.kept.some((o) => o.key === pkgDotOwner));
  });

  it("fails closed on missing single pointer, SHA-256 mismatch, invalid schema/skill shape, or partial listing", async () => {
    const v1Pkg = mirrorPath("hero", ver("1"), sha("a"));
    const liveV1 = makeSnapshot("v1", { schemaVersion: 1, skills: [{ name: "hero", release: { url: `https://m.example/skills/${v1Pkg}` } }] }, 1);
    const strayV2 = makeSnapshot("v2", { schemaVersion: 2, skills: [] }, 60);

    // 1. Missing v2/index.json while v2 objects exist (even when v1/index.json is valid) -> MUST fail closed.
    await assert.rejects(
      planGc({
        objects: [obj("v1/index.json", 0), liveV1.object, obj(v1Pkg, 1), strayV2.object],
        livePointers: { v1: liveV1.filename },
        readIndex: async () => liveV1.raw,
        options: { now: NOW },
      }),
      /v2 objects exist under prefix but v2\/index\.json is missing/,
    );

    // 2. Tampered SHA-256 on kept index -> MUST fail closed.
    await assert.rejects(
      planGc({
        objects: [obj("v1/index.json", 0), liveV1.object, obj(v1Pkg, 1)],
        livePointers: { v1: liveV1.filename },
        readIndex: async () => JSON.stringify({ schemaVersion: 1, skills: [] }),
        options: { now: NOW },
      }),
      /SHA-256 mismatch/,
    );

    // 3. Invalid skill entry `{ skills: [{}] }` -> MUST fail closed.
    const badSkillIdx = makeSnapshot("v2", { schemaVersion: 2, skills: [{}] }, 1);
    await assert.rejects(
      planGc({
        objects: [obj("v2/index.json", 0), badSkillIdx.object],
        livePointers: { v2: badSkillIdx.filename },
        readIndex: async () => badSkillIdx.raw,
        options: { now: NOW },
      }),
      /unparseable v2 release\.url/,
    );

    // 4. Live index references a package missing from the bucket listing (partial listing guard) -> MUST fail closed.
    await assert.rejects(
      planGc({
        objects: [obj("v1/index.json", 0), liveV1.object],
        livePointers: { v1: liveV1.filename },
        readIndex: async () => liveV1.raw,
        options: { now: NOW },
      }),
      /references missing package/,
    );
  });
});
