import assert from "node:assert/strict";
import { mkdir, mkdtemp, rm, symlink, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { after, before, describe, it } from "node:test";
import { pageSummary, readRepository } from "../src/repository.ts";

const skillFile = (name: string, extra = "", body = "Do it.") => `---\nname: ${name}\ndescription: ${name} does a thing.\n${extra}---\n${body}\n`;
const categories = (skills: Record<string, string[]>) => JSON.stringify({
  categories: [{ id: "assets", name: { en: "Assets", "zh-CN": "资产制作" } }, { id: "testing", name: { en: "Testing", "zh-CN": "测试" } }],
  skills,
});

// The first bytes of each format, which is all a cover is checked for.
const PNG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const WEBP = Buffer.from("RIFF\0\0\0\0WEBPVP8 ", "latin1");

async function repository(files: Record<string, string | Buffer>): Promise<string> {
  const root = await mkdtemp(path.join(tmpdir(), "ohmygame-skills-"));
  for (const [file, content] of Object.entries(files)) {
    await mkdir(path.dirname(path.join(root, file)), { recursive: true });
    await writeFile(path.join(root, file), content);
  }
  return root;
}

describe("readRepository", () => {
  const roots: string[] = [];
  const make = async (files: Record<string, string | Buffer>) => {
    const root = await repository(files);
    roots.push(root);
    return root;
  };
  after(() => Promise.all(roots.map((root) => rm(root, { recursive: true, force: true }))));

  it("reads Skills and collections, with their pictures, categories and the siblings they link to", async () => {
    const root = await make({
      "skills/pixel-16/SKILL.md": skillFile("pixel-16", "metadata:\n  ohmygame-project-types: web-game general\n  ohmygame-title: Pixel 16\n  ohmygame-title-zh-CN: 16 像素\n  ohmygame-description-zh-CN: 用 16x16 网格绘制精灵。\n"),
      "skills/pixel-16/README.md": "# Pixel 16\n\n![walk](preview/walk.png)\n\nSee [the palette](palette.txt).\n",
      "skills/pixel-16/palette.txt": "#000",
      "skills/pixel-16/cover.webp": WEBP,
      "skills/pixel-16/preview/walk.png": PNG,
      // Without a cover.*, the README's first picture from its folder.
      "skills/hit-feel/SKILL.md": skillFile("hit-feel"),
      "skills/hit-feel/README.md": "# Hit Feel\n\n<img src=\"preview/shake.png\">\n",
      "skills/hit-feel/preview/shake.png": PNG,
      "collections/kit/README.md": "# Kit\n\n![cover](cover.png)\n\nTwo Skills that **work** together.\n\n- a list\n",
      "collections/kit/README.zh-CN.md": "# 套件\n\n![封面](cover.png)\n\n互相配合的技能包。\n",
      "collections/kit/cover.png": PNG,
      "collections/kit/lead/SKILL.md": skillFile("lead", "", "Read `../helper/SKILL.md`."),
      // A reference definition links too.
      "collections/kit/helper/SKILL.md": skillFile("helper", "", "See [the third][third].\n\n[third]: ../third/SKILL.md"),
      "collections/kit/third/SKILL.md": skillFile("third"),
      "categories.json": categories({ "pixel-16": ["assets"], "hit-feel": ["testing"], lead: ["testing"], helper: ["testing", "assets"], third: ["assets"] }),
    });
    const { skills, collections, problems } = await readRepository(root);
    assert.deepEqual(problems, []);
    assert.deepEqual(skills.map(({ name, folder, collection, categories, cover, readme, links, projectTypes, displayName, summary }) => ({ name, folder, collection, categories, cover, readme, links, projectTypes, displayName, summary })), [
      { name: "helper", folder: "collections/kit/helper", collection: "kit", categories: ["testing", "assets"], cover: undefined, readme: undefined, links: ["third"], projectTypes: undefined, displayName: undefined, summary: undefined },
      { name: "hit-feel", folder: "skills/hit-feel", collection: undefined, categories: ["testing"], cover: "preview/shake.png", readme: "README.md", links: [], projectTypes: undefined, displayName: undefined, summary: undefined },
      { name: "lead", folder: "collections/kit/lead", collection: "kit", categories: ["testing"], cover: undefined, readme: undefined, links: ["helper"], projectTypes: undefined, displayName: undefined, summary: undefined },
      { name: "pixel-16", folder: "skills/pixel-16", collection: undefined, categories: ["assets"], cover: "cover.webp", readme: "README.md", links: [], projectTypes: ["web-game", "general"], displayName: { en: "Pixel 16", "zh-CN": "16 像素" }, summary: { "zh-CN": "用 16x16 网格绘制精灵。" } },
      { name: "third", folder: "collections/kit/third", collection: "kit", categories: ["assets"], cover: undefined, readme: undefined, links: [], projectTypes: undefined, displayName: undefined, summary: undefined },
    ]);
    assert.deepEqual(collections, [{ id: "kit", title: "Kit", displayName: { en: "Kit", "zh-CN": "套件" }, description: "Two Skills that work together.", summary: { en: "Two Skills that work together.", "zh-CN": "互相配合的技能包。" }, folder: "collections/kit", cover: "cover.png", readme: "README.md", readmes: { "zh-CN": "README.zh-CN.md" }, skills: ["helper", "lead", "third"] }]);
  });

  it("names every problem the app would trip on, with its file", async () => {
    const root = await make({
      "skills/Bad_Name/SKILL.md": skillFile("Bad_Name"),
      "skills/mismatch/SKILL.md": skillFile("other"),
      "skills/no-description/SKILL.md": "---\nname: no-description\n---\nHi.\n",
      "skills/no-frontmatter/SKILL.md": "Just text.\n",
      "skills/empty/README.md": "# Empty\n",
      "skills/types/SKILL.md": skillFile("types", `metadata:\n  ohmygame-project-types: unity\n  ohmygame-title-zh_CN: bad\n  ohmygame-title: "${"a".repeat(121)}"\n  level: 3\n`),
      "skills/links/SKILL.md": skillFile("links", "", "Use [gone](gone.md), [web](https://example.com), `../mismatch/SKILL.md` and [root](/etc/hosts).\n\n[ref]: missing.md"),
      "skills/links/README.md": "# Links\n\n![doc](notes.txt)\n\n![web](https://example.com/a.png)\n\n```\n![in code](nowhere.png)\n```\n",
      "skills/links/cover.png": "not a png",
      "skills/links/notes.txt": "text",
      "skills/links/preview/notes.txt": "text",
      "skills/links/.env": "SECRET=1",
      "skills/big/SKILL.md": skillFile("big"),
      "skills/big/data.bin": "x".repeat(2048),
      "skills/names/SKILL.md": skillFile("names"),
      "skills/names/frame:1.png": PNG,
      "skills/names/examples/stub/SKILL.md": skillFile("stub"),
      "skills/names/node_modules/x/index.js": "",
      "skills/names/preview/__MACOSX/demo.png": PNG,
      "collections/kit/README.md": "# Kit\n",
      "collections/kit/cover.png": PNG,
      "collections/kit/lead/SKILL.md": skillFile("lead", "", "Read [the page](../README.md)."),
      "collections/kit/lead/README.md": "# Lead\n\n![theirs](../helper/shot.png)\n",
      "collections/kit/helper/SKILL.md": skillFile("helper"),
      "collections/kit/helper/shot.png": PNG,
      "collections/bare/one/SKILL.md": skillFile("one"),
      "collections/bare/stray.txt": "?",
      "collections/twice/mismatch/SKILL.md": skillFile("mismatch"),
      "collections/twice/README.md": "No title\n",
      "collections/twice/README.zh-CN.md": "没有标题\n",
      "collections/twice/cover.png": "png",
      "categories.json": categories({ mismatch: ["assets"], links: ["genres"], ghost: ["assets"], names: ["assets"], lead: ["assets"], helper: ["assets"] }),
    });
    await symlink("/etc/hosts", path.join(root, "skills/big/hosts"));
    await symlink(path.join(root, "skills/big"), path.join(root, "collections/kit/linked"));
    await writeFile(path.join(root, "skills/notes.txt"), "?");
    const { problems } = await readRepository(root, { maxBytes: 1024, maxFiles: 5_000 });
    const expected = [
      "skills/Bad_Name: a Skill's folder is its name",
      'skills/mismatch/SKILL.md: name is "other"; it must be the folder\'s name, mismatch',
      "skills/no-description/SKILL.md: description is missing",
      "skills/no-frontmatter/SKILL.md: it starts with YAML frontmatter",
      "skills/empty: there is no SKILL.md",
      "skills/types/SKILL.md: metadata.level is a string",
      "skills/types/SKILL.md: metadata.ohmygame-project-types names unity",
      "skills/types/SKILL.md: metadata.ohmygame-title-zh_CN must end with a BCP-47 locale tag",
      "skills/types/SKILL.md: metadata.ohmygame-title is longer than 120 characters",
      "skills/links/SKILL.md: gone.md doesn't exist",
      "skills/links/SKILL.md: ../mismatch/SKILL.md is outside the Skill's folder",
      "skills/links/SKILL.md: /etc/hosts starts at the disk's root",
      "skills/links/README.md: notes.txt isn't a picture",
      "skills/links/README.md: https://example.com/a.png is on the web",
      "skills/links/SKILL.md: missing.md doesn't exist",
      "skills/links/cover.png: it isn't the picture its name says",
      "skills/names/frame:1.png: the name has a character",
      "skills/names/examples/stub/SKILL.md: a SKILL.md inside a Skill installs as another Skill",
      "skills/names/node_modules: node_modules isn't installed",
      "skills/names/preview/__MACOSX: __MACOSX isn't installed",
      "skills/notes.txt: skills/ holds only folders",
      "collections/kit/linked: symbolic links aren't installed",
      "collections/kit/lead/SKILL.md: ../README.md is the collection's",
      "collections/kit/lead/README.md: ../helper/shot.png is in another folder",
      "skills/links/preview/notes.txt: preview/ holds pictures",
      "skills/links/.env: hidden files aren't installed",
      "skills/big: its files come to",
      "skills/big/hosts: symbolic links aren't installed",
      "collections/bare: a collection needs a README.md",
      "collections/bare: a collection needs a cover image",
      "collections/bare/stray.txt: a collection holds its README.md",
      'collections/twice/README.md: start it with a "# Title"',
      'collections/twice/README.zh-CN.md: start it with a "# Title"',
      "collections/twice/mismatch: skills/mismatch already has the name mismatch",
      "categories.json: there is no Skill named ghost",
      "categories.json: links names genres, which aren't categories",
      "categories.json: give one at least one category",
    ];
    for (const start of expected) assert.ok(problems.some((problem) => problem.startsWith(start)), `${start}\n\nnot in\n\n${problems.join("\n")}`);
    // Links to the web and fenced code aren't checked; only a picture from the web is refused.
    assert.ok(!problems.some((problem) => /example\.com(?!\/a\.png)/.test(problem) || problem.includes("nowhere.png")), problems.join("\n"));
  });

  it("allows covers up to COVER_MAX_BYTES and refuses larger ones", async () => {
    const exactPng = Buffer.concat([PNG, Buffer.alloc(5 * 1024 * 1024 - PNG.length)]);
    const overPng = Buffer.concat([PNG, Buffer.alloc(5 * 1024 * 1024 - PNG.length + 1)]);
    const root = await make({
      "skills/ok-cover/SKILL.md": skillFile("ok-cover"),
      "skills/ok-cover/cover.png": exactPng,
      "skills/huge-cover/SKILL.md": skillFile("huge-cover"),
      "skills/huge-cover/cover.png": overPng,
      "categories.json": categories({ "ok-cover": ["assets"], "huge-cover": ["assets"] }),
    });
    const { problems } = await readRepository(root);
    assert.ok(!problems.some((p) => p.includes("ok-cover")), problems.join("\n"));
    assert.ok(problems.some((p) => p.includes("skills/huge-cover/cover.png: cover is 5.1 MB; a cover is at most 5.0 MB")), problems.join("\n"));
  });

  it("reads optional metadata.ohmygame-repository slugs, propagates shared collection repos, and rejects invalid slugs", async () => {
    const root = await make({
      "skills/curated/SKILL.md": skillFile("curated", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "skills/bad-repo/SKILL.md": skillFile("bad-repo", "metadata:\n  ohmygame-repository: \"0x0funky/agent-sprite-forge, WhiteTowerAI/ohmygame-skills\"\n"),
      "collections/forge/README.md": "# Forge\n\nTwo upstream Skills.\n",
      "collections/forge/cover.png": PNG,
      "collections/forge/s1/SKILL.md": skillFile("s1", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "collections/forge/s2/SKILL.md": skillFile("s2", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "collections/mixed/README.md": "# Mixed\n\nMixed sources.\n",
      "collections/mixed/cover.png": PNG,
      "collections/mixed/m1/SKILL.md": skillFile("m1", "metadata:\n  ohmygame-repository: 0x0funky/agent-sprite-forge\n"),
      "collections/mixed/m2/SKILL.md": skillFile("m2"),
      "categories.json": categories({ curated: ["assets"], "bad-repo": ["assets"], s1: ["assets"], s2: ["assets"], m1: ["assets"], m2: ["assets"] }),
    });
    const { skills, collections, problems } = await readRepository(root);
    assert.deepEqual(problems, ["skills/bad-repo/SKILL.md: metadata.ohmygame-repository must be a GitHub owner/repo slug"]);
    assert.equal(skills.find(({ name }) => name === "curated")?.repository, "0x0funky/agent-sprite-forge");
    assert.equal(skills.find(({ name }) => name === "bad-repo")?.repository, undefined);
    assert.equal(collections.find(({ id }) => id === "forge")?.repository, "0x0funky/agent-sprite-forge");
    assert.equal(collections.find(({ id }) => id === "mixed")?.repository, undefined);
  });
});

describe("this repository", () => {
  let problems: string[] = [];
  before(async () => {
    ({ problems } = await readRepository(path.resolve(import.meta.dirname, "..")));
  });
  it("has nothing CI would refuse", () => assert.deepEqual(problems, []));
});

describe("pageSummary", () => {
  it("takes the title and the first paragraph, without pictures, lists or links' addresses", () => {
    assert.deepEqual(pageSummary("Intro\n\n# Kit\n\n![x](cover.png)\n\nMakes [games](https://x) `fast`\nand well.\n\nMore.\n"), { title: "Kit", description: "Makes games fast and well." });
    assert.deepEqual(pageSummary("No title"), {});
  });
});
