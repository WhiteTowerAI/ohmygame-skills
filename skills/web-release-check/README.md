# Web Release Check

![Web Release Check](cover.webp)

Pre-launch verifier for OhMyGame's 100 MB / 65,535-file share limits, dist/index.html presence, Linux case-sensitive 404s, WebKit traps and audio unlock.

## What it needs

Node.js for `scripts/precheck_release.mjs` and `omg play --engine webkit` for Safari/iOS rendering checks.

## Try it

> Run the full pre-release check on our web game before `omg share publish` to verify bundle size, case-sensitive asset paths, WebKit performance and mobile audio unlock.
