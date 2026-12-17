#!/usr/bin/env node
/**
 * Deterministic Story Graph Validator for Novel-to-Game & Branching Narrative Games.
 * Checks:
 *  1. Start node exists
 *  2. Missing jump/choice targets
 *  3. Unreachable nodes (BFS from start)
 *  4. Dead-end nodes not marked `ending: true`
 *  5. Cycles without state mutation or exit choice (softlock loops)
 *  6. Undeclared variables referenced in `if` or `set`
 *  7. Non-idempotent resource deltas placed on revisitable nodes instead of choice transitions
 *
 * Expected JSON format:
 * {
 *   "start": "ch1_arrival",
 *   "vars": { "silver": 10, "trust_lin": 0, "clue_seal": false },
 *   "nodes": {
 *     "ch1_arrival": {
 *       "speaker": "Narrator",
 *       "text": "...",
 *       "to": "ch1_gate" // or "ending": true, or "choices": [{ "text": "...", "to": "...", "if": "silver >= 5", "set": { "silver": "-5" } }]
 *     }
 *   }
 * }
 */
import fs from "node:fs";
import path from "node:path";

const file = process.argv[2];
if (!file) {
  console.error("Usage: node validate_story_graph.mjs <story-graph.json>");
  process.exit(2);
}

const fullPath = path.resolve(process.cwd(), file);
if (!fs.existsSync(fullPath)) {
  console.error(`ERROR: File not found: ${fullPath}`);
  process.exit(2);
}

let graph;
try {
  graph = JSON.parse(fs.readFileSync(fullPath, "utf8"));
} catch (err) {
  console.error(`ERROR: Invalid JSON in ${file}: ${err.message}`);
  process.exit(1);
}

const errors = [];
const warnings = [];
const nodes = graph?.nodes ?? {};
const nodeIds = Object.keys(nodes);
const declaredVars = new Set(Object.keys(graph?.vars ?? {}));

if (!graph?.start || !nodes[graph.start]) {
  errors.push(`Missing or invalid "start" node: ${JSON.stringify(graph?.start)}`);
}
if (nodeIds.length === 0) {
  errors.push(`"nodes" map is empty.`);
}

const IDENT_RE = /\b[A-Za-z_][A-Za-z0-9_]*\b/g;
const RESERVED = new Set(["true", "false", "null", "and", "or", "not", "Math"]);

function checkExpressionVars(expr, context) {
  if (typeof expr !== "string") return;
  const stripped = expr.replace(/'[^']*'|"[^"]*"/g, " ");
  for (const match of stripped.matchAll(IDENT_RE)) {
    const token = match[0];
    if (!RESERVED.has(token) && declaredVars.size > 0 && !declaredVars.has(token)) {
      errors.push(`${context}: references undeclared variable "${token}" (declare it in top-level "vars")`);
    }
  }
}

function checkMutations(setMap, context) {
  if (!setMap || typeof setMap !== "object") return;
  for (const [key, val] of Object.entries(setMap)) {
    if (declaredVars.size > 0 && !declaredVars.has(key)) {
      errors.push(`${context}: mutates undeclared variable "${key}"`);
    }
    if (typeof val === "string") checkExpressionVars(val, `${context}.set.${key}`);
  }
}

const adj = new Map();
for (const [id, node] of Object.entries(nodes)) {
  const edges = [];
  const isEnding = Boolean(node.ending);
  const choices = Array.isArray(node.choices) ? node.choices : [];

  if (!isEnding && !node.to && choices.length === 0) {
    errors.push(`Node "${id}" has no "to", no "choices", and is not marked "ending": true (dead end).`);
  }
  if (isEnding && (node.to || choices.length > 0)) {
    warnings.push(`Ending node "${id}" also defines outgoing transitions.`);
  }

  checkMutations(node.set, `Node "${id}"`);

  if (node.to) {
    if (!nodes[node.to]) errors.push(`Node "${id}" jumps to missing target "${node.to}".`);
    else edges.push(node.to);
  }
  choices.forEach((choice, idx) => {
    const ctx = `Node "${id}" choice[${idx}]`;
    if (!choice.to) errors.push(`${ctx} is missing "to" target.`);
    else if (!nodes[choice.to]) errors.push(`${ctx} points to missing target "${choice.to}".`);
    else edges.push(choice.to);
    if (choice.if) checkExpressionVars(choice.if, `${ctx}.if`);
    checkMutations(choice.set, ctx);
  });

  adj.set(id, edges);
}

// Reachability & Ending Reachability
const reachable = new Set();
if (graph?.start && nodes[graph.start]) {
  const queue = [graph.start];
  reachable.add(graph.start);
  while (queue.length > 0) {
    const cur = queue.shift();
    for (const next of adj.get(cur) ?? []) {
      if (!reachable.has(next)) {
        reachable.add(next);
        queue.push(next);
      }
    }
  }
}

for (const id of nodeIds) {
  if (!reachable.has(id)) {
    errors.push(`Unreachable node "${id}" cannot be reached from "${graph.start}".`);
  }
}

// Reverse BFS from all endings to detect inescapable softlock traps
const endings = nodeIds.filter((id) => Boolean(nodes[id]?.ending) && reachable.has(id));
if (nodeIds.length > 0 && endings.length === 0) {
  errors.push(`Story graph has 0 reachable ending nodes ("ending": true).`);
} else {
  const rev = new Map(nodeIds.map((id) => [id, []]));
  for (const [from, targets] of adj.entries()) {
    for (const to of targets) rev.get(to)?.push(from);
  }
  const canReachEnding = new Set(endings);
  const q = [...endings];
  while (q.length > 0) {
    const cur = q.shift();
    for (const prev of rev.get(cur) ?? []) {
      if (!canReachEnding.has(prev)) {
        canReachEnding.add(prev);
        q.push(prev);
      }
    }
  }
  for (const id of reachable) {
    if (!canReachEnding.has(id)) {
      errors.push(`Softlock trap at node "${id}": reachable from start, but no path from it can ever reach an ending.`);
    }
  }

  // Warn if a node inside a cycle applies numeric +/- delta directly on the node
  for (const id of reachable) {
    const node = nodes[id];
    if (!node?.set) continue;
    // Check if id can reach itself
    const seen = new Set();
    const stack = [...(adj.get(id) ?? [])];
    let inCycle = false;
    while (stack.length > 0) {
      const nxt = stack.pop();
      if (nxt === id) {
        inCycle = true;
        break;
      }
      if (!seen.has(nxt)) {
        seen.add(nxt);
        stack.push(...(adj.get(nxt) ?? []));
      }
    }
    if (inCycle) {
      warnings.push(`Revisitable node "${id}" mutates state directly in node.set; move costs/rewards onto choice transitions to prevent infinite farming.`);
    }
  }
}

const summary = {
  file: path.basename(fullPath),
  totalNodes: nodeIds.length,
  reachableNodes: reachable.size,
  reachableEndings: endings.length,
  variables: declaredVars.size,
  errors,
  warnings,
};

console.log(JSON.stringify(summary, null, 2));
process.exit(errors.length > 0 ? 1 : 0);
