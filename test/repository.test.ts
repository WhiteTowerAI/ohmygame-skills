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

async function repository(files: Record<string, string>): Promise<string> {
  const root = await mkdtemp(path.join(tmpdir(), "ohmygame-skills-"));
  for (const [file, content] of Object.entries(files)) {
    await mkdir(path.dirname(path.join(root, file)), { recursive: true });
    await writeFile(path.join(root, file), content);
  }
  return root;
}

describe("readRepository", () => {
  const roots: string[] = [];
  const make = async (files: Record<string, string>) => {
    const root = await repository(files);
    roots.push(root);
    return root;
  };
  after(() => Promise.all(roots.map((root) => rm(root, { recursive: true, force: true }))));

  it("reads Skills and collections, with their pictures, categories and the siblings they link to", async () => {
    const root = await make({
      "skills/pixel-16/SKILL.md": skillFile("pixel-16", "metadata:\n  ohmygame-project-types: web-game general\n"),
      "skills/pixel-16/README.md": "# Pixel 16\n\n![walk](preview/walk.png)\n\nSee [the palette](palette.txt).\n",
      "skills/pixel-16/palette.txt": "#000",
      "skills/pixel-16/cover.webp": "webp",
      "skills/pixel-16/preview/walk.png": "png",
      "collections/kit/README.md": "# Kit\n\n![cover](cover.png)\n\nTwo Skills that **work** together.\n\n- a list\n",
      "collections/kit/cover.png": "png",
      "collections/kit/lead/SKILL.md": skillFile("lead", "", "Read `../helper/SKILL.md` and [the page](../README.md)."),
      "collections/kit/helper/SKILL.md": skillFile("helper"),
      "categories.json": categories({ "pixel-16": ["assets"], lead: ["testing"], helper: ["testing", "assets"] }),
    });
    const { skills, collections, problems } = await readRepository(root);
    assert.deepEqual(problems, []);
    assert.deepEqual(skills.map(({ name, folder, collection, categories, cover, readme, links, projectTypes }) => ({ name, folder, collection, categories, cover, readme, links, projectTypes })), [
      { name: "helper", folder: "collections/kit/helper", collection: "kit", categories: ["testing", "assets"], cover: undefined, readme: undefined, links: [], projectTypes: undefined },
      // The collection's README isn't a Skill to install with it.
      { name: "lead", folder: "collections/kit/lead", collection: "kit", categories: ["testing"], cover: undefined, readme: undefined, links: ["helper"], projectTypes: undefined },
      { name: "pixel-16", folder: "skills/pixel-16", collection: undefined, categories: ["assets"], cover: "cover.webp", readme: "README.md", links: [], projectTypes: ["web-game", "general"] },
    ]);
    assert.deepEqual(collections, [{ id: "kit", title: "Kit", description: "Two Skills that work together.", folder: "collections/kit", cover: "cover.png", skills: ["helper", "lead"] }]);
  });

  it("names every problem the app would trip on, with its file", async () => {
    const root = await make({
      "skills/Bad_Name/SKILL.md": skillFile("Bad_Name"),
      "skills/mismatch/SKILL.md": skillFile("other"),
      "skills/no-description/SKILL.md": "---\nname: no-description\n---\nHi.\n",
      "skills/no-frontmatter/SKILL.md": "Just text.\n",
      "skills/empty/README.md": "# Empty\n",
      "skills/types/SKILL.md": skillFile("types", "metadata:\n  ohmygame-project-types: unity\n  level: 3\n"),
      "skills/links/SKILL.md": skillFile("links", "", "Use [gone](gone.md), [web](https://example.com), `../mismatch/SKILL.md` and [root](/etc/hosts)."),
      "skills/links/README.md": "# Links\n\n![doc](notes.txt)\n\n```\n![in code](nowhere.png)\n```\n",
      "skills/links/notes.txt": "text",
      "skills/links/preview/notes.txt": "text",
      "skills/links/.env": "SECRET=1",
      "skills/big/SKILL.md": skillFile("big"),
      "skills/big/data.bin": "x".repeat(2048),
      "collections/bare/one/SKILL.md": skillFile("one"),
      "collections/bare/stray.txt": "?",
      "collections/twice/mismatch/SKILL.md": skillFile("mismatch"),
      "collections/twice/README.md": "No title\n",
      "collections/twice/cover.png": "png",
      "categories.json": categories({ mismatch: ["assets"], links: ["genres"], ghost: ["assets"] }),
    });
    await symlink("/etc/hosts", path.join(root, "skills/big/hosts"));
    const { problems } = await readRepository(root, { maxBytes: 1024, maxFiles: 5_000 });
    const expected = [
      "skills/Bad_Name: a Skill's folder is its name",
      'skills/mismatch/SKILL.md: name is "other"; it must be the folder\'s name, mismatch',
      "skills/no-description/SKILL.md: description is missing",
      "skills/no-frontmatter/SKILL.md: it starts with YAML frontmatter",
      "skills/empty: there is no SKILL.md",
      "skills/types/SKILL.md: metadata.level is a string",
      "skills/types/SKILL.md: metadata.ohmygame-project-types names unity",
      "skills/links/SKILL.md: gone.md doesn't exist",
      "skills/links/SKILL.md: ../mismatch/SKILL.md is outside the Skill's folder",
      "skills/links/SKILL.md: /etc/hosts starts at the disk's root",
      "skills/links/README.md: notes.txt isn't a picture",
      "skills/links/preview/notes.txt: preview/ holds pictures",
      "skills/links/.env: hidden files aren't installed",
      "skills/big: its files come to",
      "skills/big/hosts: symbolic links aren't installed",
      "collections/bare: a collection needs a README.md",
      "collections/bare: a collection needs a cover image",
      "collections/bare/stray.txt: a collection holds its README.md",
      'collections/twice/README.md: start it with a "# Title"',
      "collections/twice/mismatch: skills/mismatch already has the name mismatch",
      "categories.json: there is no Skill named ghost",
      "categories.json: links names genres, which aren't categories",
      "categories.json: give one at least one category",
    ];
    for (const start of expected) assert.ok(problems.some((problem) => problem.startsWith(start)), `${start}\n\nnot in\n\n${problems.join("\n")}`);
    // Web addresses and fenced code aren't checked.
    assert.ok(!problems.some((problem) => problem.includes("example.com") || problem.includes("nowhere.png")), problems.join("\n"));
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
