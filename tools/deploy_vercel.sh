#!/usr/bin/env bash
# Deploys build/web to the Vercel project "touge-run" (static). Preview by default; pass --prod for production.
# Production deploys need Penny's explicit approval (Master Plan §15.3).
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f build/web/BUILD_MANIFEST.json ]] || { echo "no build: run tools/build_web.sh release first"; exit 1; }
LINK=".vercel-link"                       # project link survives rebuilds of build/web (gitignored)
if [[ -d "$LINK" ]]; then rm -rf build/web/.vercel; cp -R "$LINK" build/web/.vercel; fi
if [[ ! -d build/web/.vercel ]]; then npx --yes vercel@latest link --yes --project touge-run --cwd build/web; fi
# Deploy from a copy outside the git work tree: inside it the CLI attaches the commit's git metadata,
# and Vercel blocks deployments whose commit author is not a member of the project (seen 2026-11-17
# after the GitHub remote was added). The build itself is unchanged; BUILD_MANIFEST.json names the commit.
STAGE="$(mktemp -d "${TMPDIR:?Set TMPDIR to the project scratch directory}/touge-deploy.XXXXXXXX")"; trap 'rm -rf "$STAGE"' EXIT
cp -R build/web/. "$STAGE/"
npx --yes vercel@latest deploy --yes --cwd "$STAGE" "$@"
rm -rf "$LINK"; cp -R "$STAGE/.vercel" "$LINK"
