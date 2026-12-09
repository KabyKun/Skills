#!/usr/bin/env bash
# Bump la version du catalogue (marketplace.json + plugin.json) en un seul endroit.
# Usage : ./scripts/release.sh 0.2.0
set -euo pipefail

[ $# -eq 1 ] || { echo "usage: $0 <version>  (ex. 0.2.0)"; exit 1; }
V="$1"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

python3 - "$V" "$ROOT" <<'PY'
import json, sys
from pathlib import Path

v = sys.argv[1]
root = Path(sys.argv[2])

for rel in (".claude-plugin/marketplace.json", ".claude-plugin/plugin.json"):
    p = root / rel
    if not p.exists():
        continue
    d = json.loads(p.read_text(encoding="utf-8"))
    if p.name == "marketplace.json":
        d.setdefault("metadata", {})["version"] = v
        for entry in d.get("plugins", []):
            entry["version"] = v
    else:
        d["version"] = v
    p.write_text(json.dumps(d, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{rel} -> {v}")
PY

cat <<EOF

Ensuite :
  git add -A
  git commit -m "release v$V"
  git tag v$V
  git push && git push --tags
EOF
