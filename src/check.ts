// Checks the repository as CI does: every problem, each naming its file.
//
//   tsx src/check.ts [ROOT]

import { readRepository } from "./repository.ts";

const { skills, collections, problems } = await readRepository(process.argv[2] ?? ".");
if (problems.length) {
  for (const problem of problems) console.error(`✗ ${problem}`);
  console.error(`\n${problems.length} problem${problems.length === 1 ? "" : "s"}.`);
  process.exit(1);
}
console.log(`${skills.length} Skills, ${collections.length} collections: all good.`);
