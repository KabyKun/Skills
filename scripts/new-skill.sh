#!/usr/bin/env bash
# Cree un skill Odoo a partir du gabarit : ./scripts/new-skill.sh facturation
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -eq 1 ] || { echo "usage: $0 <nom-du-skill>  (minuscules, tirets)"; exit 1; }
N="$1"

case "$N" in
  *[!a-z0-9-]*) echo "nom invalide : minuscules, chiffres et tirets uniquement" >&2; exit 1 ;;
esac
case "$N" in
  -* | *- | *--*) echo "nom invalide : pas de tiret au debut, a la fin, ni deux de suite" >&2; exit 1 ;;
esac

DST="$ROOT/skills/$N"
if [ -e "$DST" ]; then
  echo "existe deja : $DST" >&2
  exit 1
fi

TITRE="$(printf '%s' "$N" | tr '-' ' ')"
mkdir -p "$DST/references"
sed -e "s/<nom>/$N/g" -e "s/<Titre lisible>/$TITRE/g" "$ROOT/template/SKILL.md.template" > "$DST/SKILL.md"
cp "$ROOT/template/references/odoo-base.md" "$DST/references/odoo-base.md"

echo "$DST/SKILL.md"
echo
echo "Ensuite :"
echo "  1. remplir le SKILL.md (objet, modeles, champs, questions, limites)"
echo "  2. verifier : claude plugin validate . ; npx skills add . --list"
echo "  3. publier : ./scripts/release.sh <version>"
