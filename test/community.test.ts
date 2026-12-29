import assert from "node:assert/strict";
import { createHash, generateKeyPairSync, verify } from "node:crypto";
import { mkdir, mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { after, describe, it } from "node:test";
import * as tar from "tar";
import { readCommunityRepository } from "../src/community.ts";
import { GitHubError, type FoundRelease, type FoundRepository, type GitHubApi } from "../src/github.ts";
import { buildIndexV2, parseBlocked, type Block, type CachedRepository, type SkillIndexV2 } from "../src/index-v2.ts";
import { unpack } from "../src/network.ts";
import { signingKey, skillReleaseMessageV2, type SignedSkillReleaseV2 } from "../src/signing.ts";

const skillFile = (name: string, extra = "", body = "Do it.") => `---\nname: ${name}\ndescription: ${name} does a thing.\n${extra}---\n${body}\n`;
const PNG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

const roots: string[] = [];
after(() => Promise.all(roots.map((root) => rm(root, { recursive: true, force: true }))));
async function folder(files: Record<string, string | Buffer>): Promise<string> {
  const root = await mkdtemp(path.join(tmpdir(), "ohmygame-community-"));
  roots.push(root);
  for (const [file, content] of Object.entries(files)) {
    await mkdir(path.dirname(path.join(root, file)), { recursive: true });
    await writeFile(path.join(root, file), content);
  }
  return root;
}

describe("readCommunityRepository", () => {
  it("reads a repository that is one Skill by its frontmatter's name, leaving hidden files and dependencies out", async () => {
    const root = await folder({
      "pixel-art-main/SKILL.md": skillFile("pixel-art", "metadata:\n  ohmygame-categories: assets nope\n"),
      "pixel-art-main/README.md": "# Pixel art\n\n![cover](cover.png)\n",
      "pixel-art-main/cover.png": PNG,
      "pixel-art-main/.github/workflows/ci.yml": "on: push\n",
      "pixel-art-main/node_modules/x/index.js": "",
    });
    const read = await readCommunityRepository(root, "pixel-art-main", { repo: "pixel-art" });
    assert.deepEqual(read.problems, []);
    assert.equal(read.collection, undefined);
    assert.deepEqual(read.skills.map(({ name, cover, declaredCategories, files }) => ({ name, cover, declaredCategories, files: files.map((file) => file.path) })), [
      { name: "pixel-art", cover: "cover.png", declaredCategories: ["assets", "nope"], files: ["README.md", "SKILL.md", "cover.png"] },
    ]);
  });

  it("reads Skills in folders as a collection under the README's title, linking only to the Skills beside them", async () => {
    const root = await folder({
      "kit-abc/README.md": "# Fighting kit\n\nHit feel and combos.\n",
      "kit-abc/README.zh-CN.md": "# 格斗套件\n\n打击感与连段。\n",
      "kit-abc/cover.png": PNG,
      "kit-abc/skills/hit-feel/SKILL.md": skillFile("hit-feel", "metadata:\n  ohmygame-title-zh-CN: 打击感\n  ohmygame-description-zh-CN: 让命中更有份量。\n", "See `../combos/SKILL.md`."),
      "kit-abc/skills/combos/SKILL.md": skillFile("combos"),
      "kit-abc/docs/notes.md": "not a Skill",
    });
    const read = await readCommunityRepository(root, "kit-abc", { repo: "kit" });
    assert.deepEqual(read.problems, []);
    assert.deepEqual(read.collection, {
      title: "Fighting kit",
      displayName: { en: "Fighting kit", "zh-CN": "格斗套件" },
      description: "Hit feel and combos.",
      summary: { en: "Hit feel and combos.", "zh-CN": "打击感与连段。" },
      cover: "kit-abc/cover.png",
      readme: "kit-abc/README.md",
      readmes: { "zh-CN": "kit-abc/README.zh-CN.md" },
    });
    assert.deepEqual(read.skills.map(({ name, folder, links, displayName, summary }) => ({ name, folder, links, displayName, summary })), [
      { name: "combos", folder: "kit-abc/skills/combos", links: [], displayName: undefined, summary: undefined },
      { name: "hit-feel", folder: "kit-abc/skills/hit-feel", links: ["combos"], displayName: { "zh-CN": "打击感" }, summary: { "zh-CN": "让命中更有份量。" } },
    ]);
  });

  it("leaves out the Skills with problems and those linking to them, naming each from the repository's root", async () => {
    const root = await folder({
      "repo-1/one/SKILL.md": skillFile("one", "", "See `../docs/notes.md`."),
      "repo-1/docs/notes.md": "notes",
      "repo-1/a/twin/SKILL.md": skillFile("twin"),
      "repo-1/b/twin/SKILL.md": skillFile("twin"),
      "repo-1/c/Bad_Name/SKILL.md": skillFile("bad-name"),
      "repo-1/c/fine/SKILL.md": skillFile("fine"),
      "repo-1/c/needs-bad/SKILL.md": skillFile("needs-bad", "", "See `../Bad_Name/SKILL.md`."),
    });
    const read = await readCommunityRepository(root, "repo-1", { repo: "repo" });
    assert.deepEqual(read.problems, []);
    assert.deepEqual(read.skills.map(({ name }) => name), ["fine"]);
    assert.deepEqual(read.leftOut, [
      "c/Bad_Name: a Skill's folder is its name: lower-case words joined by single hyphens, at most 64 characters",
      "c/Bad_Name/SKILL.md: name is \"bad-name\"; it must be the folder's name, Bad_Name",
      "a/twin, b/twin: they're all named twin; a repository's Skills have different names",
      "c/needs-bad: it links into ../Bad_Name/, which isn't a listed Skill beside it; only Skills' files are installed, side by side",
      "one: it links into ../docs/, which isn't a listed Skill beside it; only Skills' files are installed, side by side",
    ]);
    assert.deepEqual((await readCommunityRepository(await folder({ "empty-1/README.md": "# Empty\n" }), "empty-1", { repo: "empty" })).problems,
      ["the repository: there is no SKILL.md, at the top or in a folder"]);
  });
});

/** A GitHub that serves releases of fixture repositories as tar.gz sources. */
function fakeGitHub(repositories: Array<FoundRepository & { releases: FoundRelease[]; files?: Record<string, string | Buffer> }>) {
  const downloads: string[] = [];
  const github: GitHubApi = {
    repositories: async () => repositories,
    releases: async (owner, repo) => {
      const found = repositories.find((item) => item.owner === owner && item.repo === repo);
      if (!found) throw new GitHubError(404, `${owner}/${repo}`);
      return found.releases;
    },
    commit: async (owner, repo, tag) => createHash("sha1").update(`${owner}/${repo}@${tag}`).digest("hex"),
  };
  const download = async (url: string, file: string) => {
    downloads.push(url);
    const found = repositories.find((item) => url.includes(`/${item.owner}/${item.repo}/`))!;
    const source = await folder(Object.fromEntries(Object.entries(found.files ?? {}).map(([name, content]) => [`${found.repo}-src/${name}`, content])));
    await tar.c({ gzip: true, file, cwd: source }, [`${found.repo}-src`]);
  };
  return { github, download, downloads };
}

const release = (id: number, publishedAt: string, extra: Partial<FoundRelease> = {}): FoundRelease => ({ id, tag: `v${id}`, draft: false, prerelease: false, publishedAt, ...extra });

async function official(): Promise<string> {
  return folder({
    "skills/pixel-art/SKILL.md": skillFile("pixel-art"),
    "skills/pixel-art/README.md": "# Pixel Art\n\nOfficial guide.\n",
    "skills/pixel-art/README.zh-CN.md": "# 像素美术\n\n官方中文指南。\n",
    "categories.json": JSON.stringify({ categories: [{ id: "assets", name: { en: "Assets", "zh-CN": "资产制作" } }], skills: { "pixel-art": ["assets"] } }),
  });
}

describe("buildIndexV2", () => {
  const { privateKey, publicKey } = generateKeyPairSync("ed25519");
  const key = signingKey("test-1", privateKey.export({ type: "pkcs8", format: "pem" }).toString());

  async function build(fake: ReturnType<typeof fakeGitHub>, cache: Record<string, CachedRepository> = {}, blocked: Block[] = [], assets?: string) {
    const root = await official();
    const work = await folder({});
    const { index } = await buildIndexV2({
      root, out: path.join(work, "out"), archives: path.join(work, "archives"), mirror: "https://mirror.example/skills", key,
      community: { github: fake.github, download: fake.download, unpack, cache, assets: assets ?? path.join(work, "keep"), blocked },
    });
    return { index, work };
  }

  it("lists every publisher's Skill of one name, each under its own id and signature", async () => {
    const fake = fakeGitHub([
      { owner: "Alice", repo: "pixel-art", avatar: "https://avatars.githubusercontent.com/u/1?v=4", releases: [release(2, "2026-12-02T00:00:00Z"), release(1, "2026-12-01T00:00:00Z")],
        files: { "SKILL.md": skillFile("pixel-art", "metadata:\n  ohmygame-categories: assets\n  ohmygame-title: Pixel Art\n  ohmygame-title-zh-CN: 像素美术\n  ohmygame-description-zh-CN: 绘制像素精灵。\n") } },
      { owner: "bob", repo: "fight-kit", releases: [release(3, "2026-12-03T00:00:00Z")],
        files: { "README.md": "# Fight kit\n\nHits.\n", "README.zh-CN.md": "# 格斗套件\n\n命中反馈。\n", "hit/SKILL.md": skillFile("hit", "", "See `../pixel-art/SKILL.md`."), "pixel-art/SKILL.md": skillFile("pixel-art") } },
    ]);
    const { index, work } = await build(fake);
    assert.deepEqual(index.skills.map(({ id, name, publisher, repository, collection, links, categories, displayName, summary }) => ({ id, name, publisher, repository, collection, links, categories, displayName, summary })), [
      { id: "alice/pixel-art", name: "pixel-art", publisher: "alice", repository: "Alice/pixel-art", collection: undefined, links: undefined, categories: ["assets"], displayName: { en: "Pixel Art", "zh-CN": "像素美术" }, summary: { "zh-CN": "绘制像素精灵。" } },
      { id: "bob/hit", name: "hit", publisher: "bob", repository: "bob/fight-kit", collection: "bob/fight-kit", links: ["bob/pixel-art"], categories: [], displayName: undefined, summary: undefined },
      { id: "bob/pixel-art", name: "pixel-art", publisher: "bob", repository: "bob/fight-kit", collection: "bob/fight-kit", links: undefined, categories: [], displayName: undefined, summary: undefined },
      { id: "ohmygame/pixel-art", name: "pixel-art", publisher: "ohmygame", repository: "WhiteTowerAI/ohmygame-skills", collection: undefined, links: undefined, categories: ["assets"], displayName: undefined, summary: undefined },
    ]);
    assert.deepEqual(index.collections.map(({ id, title, displayName, summary, skills }) => ({ id, title, displayName, summary, skills })), [
      { id: "bob/fight-kit", title: "Fight kit", displayName: { en: "Fight kit", "zh-CN": "格斗套件" }, summary: { en: "Hits.", "zh-CN": "命中反馈。" }, skills: ["bob/hit", "bob/pixel-art"] },
    ]);
    // Official Skill and community collection READMEs (default + localized) are emitted to `assets/<sha256>.md`.
    const officialSkill = index.skills.find(({ id }) => id === "ohmygame/pixel-art")!;
    assert.match(officialSkill.readme ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.match(officialSkill.readmes?.["zh-CN"] ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.equal(await readFile(path.join(work, "out", officialSkill.readme!), "utf8"), "# Pixel Art\n\nOfficial guide.\n");
    assert.equal(await readFile(path.join(work, "out", officialSkill.readmes!["zh-CN"]!), "utf8"), "# 像素美术\n\n官方中文指南。\n");
    const fightKit = index.collections.find(({ id }) => id === "bob/fight-kit")!;
    assert.match(fightKit.readme ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.match(fightKit.readmes?.["zh-CN"] ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.equal(await readFile(path.join(work, "out", fightKit.readme!), "utf8"), "# Fight kit\n\nHits.\n");
    assert.equal(await readFile(path.join(work, "out", fightKit.readmes!["zh-CN"]!), "utf8"), "# 格斗套件\n\n命中反馈。\n");
    assert.deepEqual(index.publishers, { ohmygame: {}, alice: { avatar: "https://avatars.githubusercontent.com/u/1?v=4" }, bob: {} });
    for (const skill of index.skills) {
      const signed = skill.release as SignedSkillReleaseV2;
      assert.ok(verify(null, skillReleaseMessageV2(signed), publicKey, Buffer.from(signed.signature, "base64")), skill.id);
      const archive = await readFile(path.join(work, "archives", `packages/${skill.id}/${signed.version}-${signed.sha256}.zip`));
      assert.equal(createHash("sha256").update(archive).digest("hex"), signed.sha256);
    }
    // Alice's newest release is the one read.
    assert.ok(fake.downloads.some((url) => url.endsWith(createHash("sha1").update("Alice/pixel-art@v2").digest("hex"))));
  });

  it("says why a release isn't listed, keeps one owner's name with the repository released first, and blocks", async () => {
    const fake = fakeGitHub([
      { owner: "carol", repo: "old", releases: [release(1, "2026-11-01T00:00:00Z")], files: { "SKILL.md": skillFile("tool") } },
      { owner: "carol", repo: "new", releases: [release(2, "2026-12-01T00:00:00Z")], files: { "SKILL.md": skillFile("tool") } },
      { owner: "dave", repo: "draft", releases: [release(3, "2026-12-01T00:00:00Z", { draft: true }), release(4, "2026-12-01T00:00:00Z", { prerelease: true })] },
      { owner: "erin", repo: "broken", releases: [release(5, "2026-12-01T00:00:00Z")], files: { "SKILL.md": "no frontmatter" } },
      { owner: "frank", repo: "spam", releases: [release(6, "2026-12-01T00:00:00Z")], files: { "SKILL.md": skillFile("spam") } },
      { owner: "OhMyGame", repo: "fake", releases: [release(7, "2026-12-01T00:00:00Z")], files: { "SKILL.md": skillFile("fake") } },
      { owner: "hana", repo: "half", releases: [release(9, "2026-12-01T00:00:00Z")], files: { "good/SKILL.md": skillFile("good"), "bad/SKILL.md": skillFile("bad", "", "![x](https://example.com/x.png)") } },
    ]);
    const { index } = await build(fake, {}, [{ repository: "frank/spam", reason: "spam" }]);
    assert.deepEqual(index.skills.map(({ id, repository }) => `${id} ${repository}`), ["carol/tool carol/old", "hana/good hana/half", "ohmygame/pixel-art WhiteTowerAI/ohmygame-skills"]);
    assert.deepEqual(index.rejected, [
      { repository: "carol/new", tag: "v2", reasons: ["carol/tool is already published from carol/old"] },
      { repository: "dave/draft", reasons: ["it has no release yet that isn't a draft or a pre-release"] },
      { repository: "erin/broken", tag: "v5", reasons: ["SKILL.md: it starts with YAML frontmatter between --- lines, with name and description"] },
      { repository: "hana/half", tag: "v9", reasons: ["bad/SKILL.md: https://example.com/x.png is on the web; the Skill page shows only pictures in the Skill's folder"] },
      { repository: "OhMyGame/fake", reasons: ["the publisher ohmygame is OhMyGame's own"] },
    ]);
  });

  it("reads a release once, and leaves out a blocked Skill and the Skills that link to it", async () => {
    const files = { "README.md": "# Kit\n", "a/SKILL.md": skillFile("a", "", "See `../b/SKILL.md`."), "b/SKILL.md": skillFile("b"), "c/SKILL.md": skillFile("c") };
    const fake = fakeGitHub([{ owner: "gus", repo: "kit", releases: [release(8, "2026-12-01T00:00:00Z")], files }]);
    const cache: Record<string, CachedRepository> = {};
    const keep = await folder({});
    const first = await build(fake, cache, [], keep);
    assert.deepEqual(first.index.skills.filter(({ publisher }) => publisher === "gus").map(({ id }) => id), ["gus/a", "gus/b", "gus/c"]);
    assert.equal(fake.downloads.length, 1);

    // The archives are kept between runs, as the workflow's cache keeps them.
    const archives = path.join(first.work, "archives");
    const root = await official();
    const { index } = await buildIndexV2({
      root, out: path.join(first.work, "out2"), archives, mirror: "https://mirror.example/skills", key,
      community: { github: fake.github, download: fake.download, unpack, cache, assets: keep, blocked: [{ repository: "gus/kit", skill: "gus/b", reason: "broken" }] },
    });
    assert.equal(fake.downloads.length, 1);
    assert.deepEqual(index.skills.filter(({ publisher }) => publisher === "gus").map(({ id }) => id), ["gus/c"]);
    assert.deepEqual((index as SkillIndexV2).collections.find(({ id }) => id === "gus/kit")?.skills, ["gus/c"]);

    // Deleting a cached README from `keep/` invalidates `allKept` and triggers a clean re-judge.
    const kitReadme = cache["gus/kit"]?.collection?.readme;
    assert.ok(kitReadme);
    await rm(path.join(keep, path.basename(kitReadme)));
    await buildIndexV2({
      root, out: path.join(first.work, "out3"), archives, mirror: "https://mirror.example/skills", key,
      community: { github: fake.github, download: fake.download, unpack, cache, assets: keep, blocked: [] },
    });
    assert.equal(fake.downloads.length, 2);
  });

  it("emits community single-skill READMEs and skips oversized or binary READMEs", async () => {
    const fake = fakeGitHub([
      {
        owner: "ida",
        repo: "guide",
        releases: [release(10, "2026-12-04T00:00:00Z")],
        files: {
          "SKILL.md": skillFile("guide"),
          "README.md": "# Guide\n\nCommunity single-skill guide.\n",
          "README.zh-CN.md": "# 指南\n\n社区单技能指南。\n",
          "README.fr.md": "x".repeat(300 * 1024),
        },
      },
    ]);
    const { index, work } = await build(fake);
    const guide = index.skills.find(({ id }) => id === "ida/guide")!;
    assert.match(guide.readme ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.match(guide.readmes?.["zh-CN"] ?? "", /^assets\/[0-9a-f]{64}\.md$/);
    assert.equal(guide.readmes?.fr, undefined);
    assert.equal(await readFile(path.join(work, "out", guide.readme!), "utf8"), "# Guide\n\nCommunity single-skill guide.\n");
  });

  it("emits metadata.ohmygame-repository on official curated Skills and collections while keeping community repositories bound to their GitHub release source", async () => {
    const root = await folder({
      "skills/own-skill/SKILL.md": skillFile("own-skill"),
      "collections/forge/README.md": "# Forge\n\nUpstream collection.\n",
      "collections/forge/cover.png": PNG,
      "collections/forge/forge-a/SKILL.md": skillFile("forge-a", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "collections/forge/forge-b/SKILL.md": skillFile("forge-b", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "categories.json": JSON.stringify({
        categories: [{ id: "assets", name: { en: "Assets", "zh-CN": "资产制作" } }],
        skills: { "own-skill": ["assets"], "forge-a": ["assets"], "forge-b": ["assets"] },
      }),
    });
    const fake = fakeGitHub([
      {
        owner: "mallory",
        repo: "real-repo",
        releases: [release(11, "2026-12-05T00:00:00Z")],
        files: { "SKILL.md": skillFile("spoof", "metadata:\n  ohmygame-repository: someone/else\n") },
      },
    ]);
    const work = await folder({});
    const { index } = await buildIndexV2({
      root,
      out: path.join(work, "out"),
      archives: path.join(work, "archives"),
      mirror: "https://mirror.example/skills",
      key,
      community: { github: fake.github, download: fake.download, unpack, cache: {}, assets: path.join(work, "keep"), blocked: [] },
    });
    assert.deepEqual(
      index.skills.map(({ id, publisher, repository }) => ({ id, publisher, repository })),
      [
        { id: "mallory/spoof", publisher: "mallory", repository: "mallory/real-repo" },
        { id: "ohmygame/forge-a", publisher: "ohmygame", repository: "0x0funky/agent-sprite-forge" },
        { id: "ohmygame/forge-b", publisher: "ohmygame", repository: "0x0funky/agent-sprite-forge" },
        { id: "ohmygame/own-skill", publisher: "ohmygame", repository: "WhiteTowerAI/ohmygame-skills" },
      ],
    );
    assert.deepEqual(
      index.collections.map(({ id, publisher, repository }) => ({ id, publisher, repository })),
      [{ id: "ohmygame/forge", publisher: "ohmygame", repository: "0x0funky/agent-sprite-forge" }],
    );
  });
});

describe("parseBlocked", () => {
  it("takes a repository, or a Skill in it, or a version of that, each with a reason", () => {
    assert.deepEqual(parseBlocked(JSON.stringify([{ repository: "a/b", reason: "x" }, { repository: "a/b", skill: "a/c", version: "0123456789abcdef", reason: "y" }])), [
      { repository: "a/b", reason: "x" },
      { repository: "a/b", reason: "y", skill: "a/c", version: "0123456789abcdef" },
    ]);
    assert.throws(() => parseBlocked(JSON.stringify([{ repository: "a/b" }])), /entry 0/);
    assert.throws(() => parseBlocked(JSON.stringify([{ repository: "a/b", version: "0123456789abcdef", reason: "x" }])), /entry 0/);
  });
});
