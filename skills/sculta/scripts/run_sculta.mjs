#!/usr/bin/env node
/**
 * Zero-dependency Sculta runner & preflight validator for OhMyGame projects.
 *
 * - Preflights `.sculta` scripts for common LLM syntax pitfalls (`//` comments, bare `bevel(number)` missing edge selector,
 *   unbalanced delimiters) before invoking the modeling engine.
 * - Resolves local `sculta` (`SCULTA_BIN`, `PATH`, `~/.local/bin/sculta`) or falls back to zero-install `npx -y -p sculta-3d sculta`.
 *
 * Usage:
 *   node scripts/run_sculta.mjs validate <script.sculta>
 *   node scripts/run_sculta.mjs build <script.sculta> --out public/models/prop.glb [--preview .ohmygame/previews/prop.png] [--draw blueprint.svg] [--lint] [--no-strict]
 *   node scripts/run_sculta.mjs spec
 */
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

function usage() {
  console.error(
    [
      "Usage:",
      "  node scripts/run_sculta.mjs validate <script.sculta>",
      "  node scripts/run_sculta.mjs build <script.sculta> --out <file.glb|step|stl|3mf> [--preview <quad.png>] [--draw <blueprint.svg>] [--lint] [--no-strict]",
      "  node scripts/run_sculta.mjs spec",
    ].join("\n"),
  );
}

export function validateScultaSyntax(sourceText, label = "script.sculta") {
  const issues = [];
  const lines = sourceText.split(/\r?\n/);
  let depth = 0;

  for (let idx = 0; idx < lines.length; idx++) {
    const lineNo = idx + 1;
    const raw = lines[idx];
    let inStr = false;
    let quoteChar = "";

    for (let i = 0; i < raw.length; i++) {
      const ch = raw[i];
      const next = raw[i + 1];
      if (inStr) {
        if (ch === "\\" && i + 1 < raw.length) {
          i++;
          continue;
        }
        if (ch === quoteChar) inStr = false;
        continue;
      }
      if (ch === "#") break;
      if (ch === '"' || ch === "'") {
        inStr = true;
        quoteChar = ch;
        continue;
      }
      if (ch === "/" && (next === "/" || next === "*")) {
        issues.push(`${label}:${lineNo}: Sculta-Pipe uses '#' for comments, not '//' or '/* */'.`);
        break;
      }
      if (ch === "(" || ch === "[") depth++;
      else if (ch === ")" || ch === "]") depth--;
    }

    if (inStr) {
      issues.push(`${label}:${lineNo}: Unclosed string literal.`);
    }

    const stripped = raw.replace(/#.*$/, "");
    if (/\bbevel\s*\(\s*[0-9.]/.test(stripped)) {
      issues.push(
        `${label}:${lineNo}: bevel() requires an edge selector string first, e.g. bevel("vertical", 4, segs=3) or bevel("all", 0.04).`,
      );
    }
  }

  if (depth !== 0) {
    issues.push(`${label}: Unbalanced parentheses or brackets (net depth ${depth}).`);
  }
  if (!/[A-Za-z_][A-Za-z0-9_]*\s*=/.test(sourceText)) {
    issues.push(`${label}: No named part assignment found (expected e.g. 'part = box(1, 1, 1)').`);
  }
  return issues;
}

function findCachedNpxSculta() {
  const npxRoot = path.join(os.homedir(), ".npm", "_npx");
  if (!fs.existsSync(npxRoot)) return undefined;
  try {
    for (const entry of fs.readdirSync(npxRoot)) {
      const bin = path.join(npxRoot, entry, "node_modules", ".bin", "sculta");
      if (fs.existsSync(bin)) return bin;
    }
  } catch {
    // ignore unreadable cache dirs
  }
  return undefined;
}

function resolveScultaCommand() {
  const candidates = [
    process.env.SCULTA_BIN,
    "sculta",
    path.join(os.homedir(), ".local", "bin", "sculta"),
    findCachedNpxSculta(),
  ].filter(Boolean);

  for (const bin of candidates) {
    const probe = spawnSync(bin, ["--version"], { encoding: "utf8" });
    if (probe.status === 0) {
      return { cmd: bin, prefixArgs: [], mode: "local-or-cached" };
    }
  }
  return { cmd: "npx", prefixArgs: ["-y", "-p", "sculta-3d", "sculta"], mode: "npx-wasm" };
}

function getFlag(args, flag) {
  const idx = args.indexOf(flag);
  return idx >= 0 && idx + 1 < args.length ? args[idx + 1] : undefined;
}

export function runCli(argv = process.argv.slice(2)) {
  const sub = argv[0];

  if (!sub || sub === "--help" || sub === "-h") {
    usage();
    process.exit(sub ? 0 : 1);
  }

  if (sub === "validate") {
    const file = argv[1];
    if (!file || !fs.existsSync(file)) {
      console.error(`Missing script file: ${file ?? "(none)"}`);
      process.exit(1);
    }
    const issues = validateScultaSyntax(fs.readFileSync(file, "utf8"), file);
    if (issues.length) {
      for (const msg of issues) console.error(msg);
      process.exit(2);
    }
    console.log(JSON.stringify({ ok: true, file, validated: "syntax" }));
    process.exit(0);
  }

  if (sub === "spec") {
    const runner = resolveScultaCommand();
    const res = spawnSync(runner.cmd, [...runner.prefixArgs, "spec"], { stdio: "inherit" });
    process.exit(res.status ?? 1);
  }

  if (sub === "build") {
    const file = argv[1];
    if (!file || !fs.existsSync(file)) {
      console.error(`Missing script file: ${file ?? "(none)"}`);
      process.exit(1);
    }
    const issues = validateScultaSyntax(fs.readFileSync(file, "utf8"), file);
    if (issues.length) {
      for (const msg of issues) console.error(msg);
      process.exit(2);
    }

    const outFile = getFlag(argv, "--out");
    const previewFile = getFlag(argv, "--preview") ?? getFlag(argv, "--render");
    const drawFile = getFlag(argv, "--draw");
    const unit = getFlag(argv, "--unit");
    const strict = !argv.includes("--no-strict");
    const critique = argv.includes("--lint") || argv.includes("--critique");

    for (const target of [outFile, previewFile, drawFile]) {
      if (target) fs.mkdirSync(path.dirname(path.resolve(target)), { recursive: true });
    }

    const evalArgs = ["eval"];
    if (strict) evalArgs.push("--strict");
    else evalArgs.push("--no-strict");
    if (critique) evalArgs.push("--critique");
    if (!argv.includes("--last-only")) evalArgs.push("--scene");
    if (unit) evalArgs.push("--unit", unit);
    if (outFile) evalArgs.push("--out", outFile);
    if (previewFile) evalArgs.push("--render", previewFile);
    if (drawFile) evalArgs.push("--draw", drawFile);
    evalArgs.push(file);

    const runner = resolveScultaCommand();
    const res = spawnSync(runner.cmd, [...runner.prefixArgs, ...evalArgs], { stdio: "inherit" });
    if (res.status !== 0) {
      process.exit(res.status ?? 1);
    }
    console.log(
      JSON.stringify({
        ok: true,
        mode: runner.mode,
        script: file,
        ...(outFile ? { out: outFile } : {}),
        ...(previewFile ? { preview: previewFile } : {}),
        ...(drawFile ? { draw: drawFile } : {}),
      }),
    );
    process.exit(0);
  }

  usage();
  process.exit(1);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  runCli();
}
