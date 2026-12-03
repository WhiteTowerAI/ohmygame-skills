// The market's signed record of one Skill's archive, as the app will read it:
// it vouches for the name, version and archive digest, so any copy of the
// archive, from the mirror or a proxy, is checked the same way. The key is
// the Skills market's own (`ohmygame-skills-1`, `SKILL_RELEASE_KEYS` in the
// app's `src/daemon/skill-market.ts`), apart from the plugin market's; the
// message starts with its own label besides, so a Skill's signature can never
// pass for a plugin release's, or the reverse.

import { createPrivateKey, createPublicKey, sign, type KeyObject } from "node:crypto";

export interface SkillRelease {
  name: string;
  version: string;
  url: string;
  size: number;
  sha256: string;
}

export interface SignedSkillRelease extends SkillRelease {
  key: string;
  signature: string;
}

/** The bytes a Skill release's signature covers. */
export function skillReleaseMessage(release: Pick<SkillRelease, "name" | "version" | "sha256">): Buffer {
  return Buffer.from(`ohmygame-skill-release:1\n${release.name}\n${release.version}\n${release.sha256}`);
}

/** The market's key: an Ed25519 private key (PKCS#8 PEM) and its id. */
export interface SigningKey {
  id: string;
  key: KeyObject;
}

export function signingKey(id: string, pem: string): SigningKey {
  if (!/^[a-z0-9-]{1,64}$/.test(id)) throw new Error(`${id} isn't a key id`);
  const key = createPrivateKey(pem);
  if (key.asymmetricKeyType !== "ed25519") throw new Error("The signing key must be Ed25519");
  return { id, key };
}

/** The public keys the app checks Skills with (`SKILL_RELEASE_KEYS` in its `src/daemon/skill-market.ts`), as base64 SPKI DER. */
export const MARKET_PUBLIC_KEYS: Readonly<Record<string, string>> = {
  "ohmygame-skills-1": "MCowBQYDK2VwAyEAUpEcRV7qtO5SMuLibqxMY/c/qpEzswqXmmk75EJhKDs=",
};

/** Fails unless the app holds `key`'s public half under its id, so a wrong key never publishes Skills the app won't list. */
export function checkMarketKey(key: SigningKey, known: Readonly<Record<string, string>> = MARKET_PUBLIC_KEYS): void {
  const expected = known[key.id];
  if (!expected) throw new Error(`The app has no key named ${key.id}`);
  const actual = createPublicKey(key.key).export({ type: "spki", format: "der" }).toString("base64");
  if (actual !== expected) throw new Error(`MARKET_RELEASE_KEY isn't the private half of ${key.id}; the app would reject every Skill it signs`);
}

export function signSkillRelease(key: SigningKey, release: SkillRelease): SignedSkillRelease {
  return { ...release, key: key.id, signature: sign(null, skillReleaseMessage(release), key.key).toString("base64") };
}

/** Where the mirror keeps an archive, below its base: named by version and digest, so it never changes. */
export function mirrorPath(name: string, version: string, sha256: string): string {
  return `packages/${name}/${version}-${sha256}.zip`;
}
