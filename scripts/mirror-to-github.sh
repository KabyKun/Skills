#!/usr/bin/env bash
# Miroir en lecture seule vers GitHub, pour que le chat / Cowork de l'app Claude
# puisse ajouter le marketplace (Forgejo n'est pas accepte par cette fenetre).
#
# Usage :
#   GITHUB_REMOTE=git@github.com:outage.sh/Skills.git ./scripts/mirror-to-github.sh
#
# A mettre dans un cron (ex. toutes les 15 min) ou dans un hook Forgejo post-receive.
set -euo pipefail

: "${GITHUB_REMOTE:?definir GITHUB_REMOTE, ex. GITHUB_REMOTE=git@github.com:outage.sh/Skills.git}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "pas un depot git : $ROOT" >&2
  exit 1
fi

if ! git remote get-url mirror >/dev/null 2>&1; then
  git remote add mirror "$GITHUB_REMOTE"
fi

echo "miroir -> $(git remote get-url mirror)"
git push --mirror mirror

echo "ok : le depot GitHub reflete $ROOT"
