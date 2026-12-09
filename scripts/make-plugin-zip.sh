#!/usr/bin/env bash
# Construit le zip du plugin, a uploader dans l'app Claude
# (Customize -> Plugins -> Add -> Upload plugin) quand le depot n'est pas sur
# GitHub. Le zip contient .claude-plugin/plugin.json, comme demande par l'app.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

V="$(python3 -c 'import json;print(json.load(open(".claude-plugin/marketplace.json"))["metadata"]["version"])')"
mkdir -p dist
OUT="dist/bli-skills-$V.zip"
rm -f "$OUT"

zip -r -q "$OUT" . \
  -x '.git/*' 'dist/*' '.DS_Store' '*/__pycache__/*' '*/node_modules/*'

echo "$OUT"
