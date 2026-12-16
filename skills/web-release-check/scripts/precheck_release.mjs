#!/usr/bin/env node
/**
 * OhMyGame Cloud & Web H5 Pre-Launch Release Gate.
 * Mirrors OhMyGame's pack.ts rules (100 MB max, 65,535 files max, dist/build/out index.html)
 * and scans for Linux CDN case-sensitive path mismatches, localhost leaks, WebKit ctx.filter traps,
 * and missing iOS AudioContext unlock / viewport meta tags.
 */
import fs from "node:fs";
import path from "node:path";

const rootArg = process.argv[2] ?? ".";
const projectRoot = path.resolve(process.cwd(), rootArg);

if (!fs.existsSync(projectRoot)) {
  console.error(`ERROR: Project directory not found: ${projectRoot}`);
  process.exit(2);
}

const MAX_SHARE_BYTES = 100 * 1024 * 1024;
const MAX_FILES = 65535;
const BUILD_FOLDERS = ["dist", "build", "out"];
const AGENT_FILES = new Set(["AGENTS.md", "CLAUDE.md", "ohmygame.json"]);

const errors = [];
const warnings = [];

// 1. Determine deployable folder per OhMyGame pack.ts rules
let deployFolder = projectRoot;
let sourceMode = "files";
const pkgPath = path.join(projectRoot, "package.json");

if (fs.existsSync(pkgPath)) {
  let pkg;
  try {
    pkg = JSON.parse(fs.readFileSync(pkgPath, "utf8"));
  } catch (e) {
    errors.push(`package.json is invalid JSON: ${e.message}`);
  }
  const hasBuild = typeof pkg?.scripts?.build === "string" && pkg.scripts.build.trim().length > 0;
  if (!hasBuild) {
    errors.push(`Project has package.json without scripts.build (OhMyGame share requires scripts.build or no package.json).`);
  } else {
    const found = BUILD_FOLDERS.map((d) => path.join(projectRoot, d)).find((d) => fs.existsSync(path.join(d, "index.html")));
    if (!found) {
      errors.push(`Unbuilt project: none of dist/, build/, or out/ contains index.html. Run your build script first.`);
    } else {
      deployFolder = found;
      sourceMode = "build";
    }
  }
} else if (!fs.existsSync(path.join(projectRoot, "index.html"))) {
  errors.push(`Static project is missing root index.html.`);
}

// 2. Walk deployable files & build exact case-sensitive directory listing cache
const dirEntriesCache = new Map();
function exactListDir(dir) {
  if (!dirEntriesCache.has(dir)) {
    try {
      dirEntriesCache.set(dir, new Set(fs.readdirSync(dir)));
    } catch {
      dirEntriesCache.set(dir, new Set());
    }
  }
  return dirEntriesCache.get(dir);
}

function existsExactCase(baseDir, relPath) {
  const clean = relPath.split(/[?#]/)[0].replace(/^\.\//, "").replace(/^\//, "");
  if (!clean) return true;
  const parts = clean.split("/").filter(Boolean);
  let cur = baseDir;
  for (const part of parts) {
    if (part === ".") continue;
    if (part === "..") {
      cur = path.dirname(cur);
      continue;
    }
    const entries = exactListDir(cur);
    if (!entries.has(part)) return false;
    cur = path.join(cur, part);
  }
  return true;
}

const packFiles = [];
let totalBytes = 0;

function walkDeploy(dir, rel = "", isRoot = false) {
  for (const name of fs.readdirSync(dir).sort()) {
    if (name.startsWith(".") || name === "node_modules") continue;
    if (isRoot && !rel && AGENT_FILES.has(name)) continue;
    const full = path.join(dir, name);
    const childRel = rel ? `${rel}/${name}` : name;
    const st = fs.lstatSync(full);
    if (st.isSymbolicLink()) {
      errors.push(`Symlink not allowed in shared package: ${childRel}`);
      continue;
    }
    if (st.isDirectory()) {
      walkDeploy(full, childRel, false);
    } else if (st.isFile()) {
      totalBytes += st.size;
      packFiles.push({ rel: childRel, full, bytes: st.size });
    }
  }
}

if (fs.existsSync(deployFolder)) {
  walkDeploy(deployFolder, "", deployFolder === projectRoot);
}

if (packFiles.length > MAX_FILES) {
  errors.push(`File count ${packFiles.length} exceeds OhMyGame 65,535 file limit.`);
}
if (totalBytes > MAX_SHARE_BYTES) {
  errors.push(`Total size ${(totalBytes / 1024 / 1024).toFixed(2)} MB exceeds OhMyGame 100 MB limit.`);
}

// 3. Check index.html viewport & scan code/HTML for case-mismatch 404s, localhost leaks, WebKit traps
const indexHtmlPath = path.join(deployFolder, "index.html");
if (fs.existsSync(indexHtmlPath)) {
  const html = fs.readFileSync(indexHtmlPath, "utf8");
  if (!/<meta[^>]+name=["']viewport["']/i.test(html)) {
    warnings.push(`index.html is missing <meta name="viewport"> for mobile devices.`);
  }
}

const ASSET_REF_RE = /["'`]((?:\.\/|assets\/|images\/|audio\/|sounds\/|models\/|sprites\/|fonts\/|levels\/)[A-Za-z0-9_./-]+\.(?:png|webp|jpg|jpeg|gif|svg|glb|gltf|mp3|ogg|wav|m4a|woff2|ttf|tmj|tsj))["'`]/g;
let usesAudioContext = false;
let hasAudioResume = false;

const scanRoots = [deployFolder];
if (sourceMode === "build" && fs.existsSync(path.join(projectRoot, "src"))) {
  scanRoots.push(path.join(projectRoot, "src"));
}

function collectTextFiles(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name.startsWith(".") || entry.name === "node_modules") continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (dir === projectRoot && BUILD_FOLDERS.includes(entry.name)) continue;
      collectTextFiles(full, out);
    } else if (/\.(html|js|mjs|ts|tsx|css|json)$/i.test(entry.name) && fs.statSync(full).size < 3 * 1024 * 1024) {
      out.push(full);
    }
  }
  return out;
}

const seenFiles = new Set();
for (const sr of scanRoots) {
  for (const tf of collectTextFiles(sr)) {
    if (seenFiles.has(tf)) continue;
    seenFiles.add(tf);
    const content = fs.readFileSync(tf, "utf8");
    const relFile = path.relative(projectRoot, tf);
    const isBuiltAsset = tf.startsWith(deployFolder);

    if (isBuiltAsset && /https?:\/\/(?:localhost|127\.0\.0\.1)(?::\d+)?/i.test(content)) {
      errors.push(`${relFile}: contains hardcoded localhost/127.0.0.1 URL in deployable bundle.`);
    }
    if (/\.filter\s*=\s*["'`][^"'`]*blur\(/i.test(content)) {
      warnings.push(`${relFile}: Canvas2D ctx.filter blur() triggers severe CPU lag in Safari/iOS WebKit; pre-render glow offscreen.`);
    }
    if (/\b(?:AudioContext|webkitAudioContext)\b/.test(content)) usesAudioContext = true;
    if (/\.resume\s*\(/.test(content)) hasAudioResume = true;

    if (isBuiltAsset) {
      for (const match of content.matchAll(ASSET_REF_RE)) {
        const ref = match[1];
        const fromFileDir = existsExactCase(path.dirname(tf), ref);
        const fromDeployRoot = existsExactCase(deployFolder, ref);
        if (!fromFileDir && !fromDeployRoot) {
          errors.push(`${relFile}: broken or wrong-case asset reference "${ref}" (will 404 on Linux CDN).`);
        }
      }
    }
  }
}

if (usesAudioContext && !hasAudioResume) {
  warnings.push(`WebAudio AudioContext detected without .resume() unlock handler — iOS Safari & mobile browsers will stay silent.`);
}

const report = {
  projectRoot,
  sourceMode,
  deployFolder: path.relative(projectRoot, deployFolder) || ".",
  fileCount: packFiles.length,
  totalMB: Number((totalBytes / 1024 / 1024).toFixed(2)),
  passed: errors.length === 0,
  errors,
  warnings,
};

console.log(JSON.stringify(report, null, 2));
process.exit(report.passed ? 0 : 1);
