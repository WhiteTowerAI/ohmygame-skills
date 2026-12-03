// Builds the Skills index the app reads.
//
//   tsx src/build-index.ts [--out DIR] [--archives DIR] [--mirror URL] [--commit SHA] [--unsigned]
//
// The market's signing key comes from the environment: MARKET_RELEASE_KEY (an
// Ed25519 private key, PKCS#8 PEM) and MARKET_RELEASE_KEY_ID. Without them,
// --unsigned builds the index to look at. See src/index-builder.ts.

import { buildIndex } from "./index-builder.ts";
import { checkMarketKey, signingKey } from "./signing.ts";

const options = { out: "out", archives: "archives", mirror: "https://skills.ohmygame.ai/skills", commit: undefined as string | undefined, unsigned: false };
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length; i += 1) {
  const flag = argv[i];
  if (flag === "--unsigned") {
    options.unsigned = true;
    continue;
  }
  const value = argv[++i];
  if (value === undefined) throw new Error(`${flag} needs a value`);
  if (flag === "--out") options.out = value;
  else if (flag === "--archives") options.archives = value;
  else if (flag === "--mirror") options.mirror = value.replace(/\/+$/, "");
  else if (flag === "--commit") options.commit = value;
  else throw new Error(`Unknown flag ${flag}`);
}
if (!options.mirror.startsWith("https://")) throw new Error("--mirror must be an https:// address");

const pem = process.env.MARKET_RELEASE_KEY;
const keyId = process.env.MARKET_RELEASE_KEY_ID;
if ((!pem || !keyId) && !options.unsigned) throw new Error("Set MARKET_RELEASE_KEY and MARKET_RELEASE_KEY_ID to sign the index, or pass --unsigned");
const key = pem && keyId ? signingKey(keyId, pem) : undefined;
if (key) checkMarketKey(key);
const { pointer, index } = await buildIndex({
  root: ".",
  out: options.out,
  archives: options.archives,
  mirror: options.mirror,
  ...(key ? { key } : {}),
  ...(options.commit ? { commit: options.commit } : {}),
  log: (line) => console.log(line),
});
console.log(`${pointer.latest}: ${index.skills.length} Skills${pointer.unsigned ? ", unsigned" : ""}`);
