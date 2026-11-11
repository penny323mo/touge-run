#!/usr/bin/env bash
# Deploys build/web to the Vercel project "touge-run" (static). Preview by default; pass --prod for production.
# Production deploys need Penny's explicit approval (Master Plan §15.3).
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f build/web/BUILD_MANIFEST.json ]] || { echo "no build: run tools/build_web.sh release first"; exit 1; }
LINK=".vercel-link"                       # project link survives rebuilds of build/web (gitignored)
if [[ -d "$LINK" ]]; then rm -rf build/web/.vercel; cp -R "$LINK" build/web/.vercel; fi
if [[ ! -d build/web/.vercel ]]; then npx --yes vercel@latest link --yes --project touge-run --cwd build/web; fi
npx --yes vercel@latest deploy --yes --cwd build/web "$@"
rm -rf "$LINK"; cp -R build/web/.vercel "$LINK"
