# Skills

Skills internes BL Informatique : un depot, une installation, toutes les mises a jour.

- Depots : `https://git.pandem.fr/outage.sh/Skills.git` (Forgejo, public)
- Marketplace : `bli-skills` · plugin : `skills`

Teste le 2026-12-09 sur ce Mac :

- `claude plugin validate .` : passe (seul avertissement : icone absente).
- Claude Code : marketplace + plugin installes, `Status: ✔ enabled`, inventaire `Skills (1) odoo-assistance-tickets`.
- `npx skills add . --list` : `Found 1 skill`.
- OMP : plugin installe, `omp skill list` charge `odoo-assistance-tickets`.

```
Skills/
├── .claude-plugin/
│   ├── marketplace.json      catalogue (Claude Code, Claude Desktop, OMP)
│   └── plugin.json           manifeste du plugin (upload .zip)
├── skills/
│   └── odoo-assistance-tickets/SKILL.md
├── scripts/release.sh        bump de version + rappel git
├── scripts/make-plugin-zip.sh    zip a uploader dans l'app Claude
├── scripts/mirror-to-github.sh   miroir lecture seule (si besoin)
├── docs/FORGEJO.md           Forgejo : qui lit quoi, comment
├── docs/INSTALL-PROMPT.md    prompts d'installation (Code, OMP, chat, Cowork)
├── LICENSE
└── README.md
```

Remarque : l'entree du plugin est en `source: "./"` + `strict: true`, et les skills
sont decouverts en scannant `skills/`. Ne pas remettre de liste `skills: [...]` dans
l'entree tant que `plugin.json` existe : Claude Code refuse alors le plugin
(`conflicting manifests`).

## Installer

### Claude Desktop / chat / Cowork

1. Customize → Plugins → Add → **Add marketplace**
2. Coller `https://git.pandem.fr/outage.sh/Skills.git`
3. Installer le plugin `skills` : tous les skills arrivent d'un coup.

Mise a jour : page du marketplace → `Check for updates`, ou `Sync automatically`.
Si le depot est prive (ou si l'URL est refusee) : `Add → Upload plugin` avec le zip
de `scripts/make-plugin-zip.sh`, ou un miroir GitHub prive (`scripts/mirror-to-github.sh`).

### Claude Code

```
/plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git
/plugin install skills@bli-skills
```

Mise a jour : `/plugin` → Marketplaces → auto-update, ou `/plugin marketplace update bli-skills`.

### OMP (Oh My Pi)

```
/marketplace add https://git.pandem.fr/outage.sh/Skills.git
/marketplace install skills@bli-skills
```

Mise a jour : `marketplace.autoUpdate: auto` dans la config, ou `/marketplace upgrade skills@bli-skills`.

### Autres agents (Cursor, Codex, Gemini CLI, OpenCode, Copilot, Pi, Zed...)

```
npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y
```

Tous les skills, tous les agents detectes, en une commande. Node >= 22.20.
Mise a jour : `npx skills update -g -y` (ou `npx skills check`).

Sans telemetrie (entreprise) : `DISABLE_TELEMETRY=1 npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y`.

## Ajouter ou modifier un skill

1. `skills/<nom>/SKILL.md`, avec `name: <nom>` identique au dossier (minuscules, tirets).
2. `./scripts/release.sh 0.2.0`, puis commit + tag `v0.2.0`.

Aucune autre liste a tenir : le dossier `skills/` fait foi.

## Verifier avant de pousser

```
claude plugin validate .
npx skills add . --list
```

## Regles

- Aucun secret dans le depot (cle API, mot de passe, IBAN).
- La version vit dans `marketplace.json` et `plugin.json` : c'est elle qui declenche
  la mise a jour cote Claude (`release.sh` la change aux deux endroits).
- `source: "./"` exige un marketplace servi par git (pas une URL de `marketplace.json` brut).
- Depot prive recommande a terme : le contenu cite des URL, logins et procedures
  internes. En prive, Claude Desktop passe par un miroir GitHub prive ou par le zip.
- skills.sh (annuaire, audits, badge) ne concerne que les depots GitHub publics.
- Telemetrie du CLI `skills` : elle envoie noms de skills, fichiers et horodatage a
  skills.sh ; la desactiver avec `DISABLE_TELEMETRY=1`.
