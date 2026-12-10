# Skills

Skills internes BL Informatique : un depot, une installation, toutes les mises a jour.

- Principal (app Claude, Claude Code, OMP, npx) : `https://github.com/KabyKun/Skills` (public)
- Secondaire (npx, Claude Code, OMP seulement) : `https://git.pandem.fr/outage.sh/Skills.git`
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
│   ├── odoo-assistance-tickets/SKILL.md   tickets d'assistance
│   └── odoo-facturation/
│       ├── SKILL.md                     facturation de fin de mois
│       └── references/odoo-base.md
├── template/
│   ├── SKILL.md.template       gabarit d'un nouveau skill
│   └── references/odoo-base.md   socle commun (identifiants, protocole, questions)
├── scripts/new-skill.sh      cree skills/<nom>/ depuis le gabarit
├── scripts/release.sh        bump de version + rappel git
├── scripts/make-plugin-zip.sh    zip a uploader dans l'app Claude
├── scripts/mirror-to-github.sh   pousse un miroir (Forgejo -> GitHub)
├── docs/FORGEJO.md           ce que Forgejo ne peut pas faire
├── docs/INSTALL-PROMPT.md    prompts d'installation (Code, OMP, chat, Cowork)
├── docs/ROADMAP.md           un skill par action (facturation, planning, deplacement)
├── LICENSE
└── README.md
```

## Plusieurs skills, une seule installation

Un skill = une action Odoo. Les tickets sont en production ; la suite (facturation,
planning, deplacement...) aura son propre dossier `skills/<nom>/`, jamais un skill
fourre-tout. `docs/ROADMAP.md` liste les skills prevus et ce qu'il reste a definir.

Creer un skill : `./scripts/new-skill.sh facturation` copie `template/SKILL.md.template` et le
socle `template/references/odoo-base.md`. Le socle est copie dans chaque skill pour qu'un
skill installe seul (`npx skills add <repo> --skill facturation`) reste complet. Le gabarit
s'appelle `.template` pour ne pas etre decouvert comme un skill par `npx skills`.

Passerelles : chaque skill cite les skills voisins et les declenche lui-meme quand la demande
sort de son perimetre (`odoo-assistance-tickets` <-> `odoo-facturation`). Pour que ca marche,
il faut installer **le plugin complet** : un skill installe seul (`--skill ...`) previent qu'il
ne peut pas appeler son voisin et demande de l'installer.

Remarque : l'entree du plugin est en `source: "./"` + `strict: true`, et les skills
sont decouverts en scannant `skills/`. Ne pas remettre de liste `skills: [...]` dans
l'entree tant que `plugin.json` existe : Claude Code refuse alors le plugin
(`conflicting manifests`).

## Installer

### Claude Desktop / chat / Cowork

1. Customize → Plugins → Add → **Add marketplace**
2. Coller `KabyKun/Skills`
3. Installer le plugin `skills` : tous les skills arrivent d'un coup.

Mise a jour : page du marketplace → `Check for updates`, ou `Sync automatically`.
Depot prive : connecter GitHub puis donner au **Claude GitHub App** l'acces au depot.

Important : cette fenetre refuse tout hote qui n'est pas github.com, gitlab.com,
bitbucket.org, ou une instance GitHub Enterprise / GitLab configuree par
l'organisation. Forgejo, Codeberg, Gitea : impossible, meme en public.

### Claude Code

```
/plugin marketplace add KabyKun/Skills
/plugin install skills@bli-skills
```

Mise a jour : `/plugin` → Marketplaces → auto-update, ou `/plugin marketplace update bli-skills`.
Depot Forgejo : `/plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git`.

### OMP (Oh My Pi)

```
/marketplace add https://github.com/KabyKun/Skills.git
/marketplace install skills@bli-skills
```

Mise a jour : `marketplace.autoUpdate: auto` dans la config, ou `/marketplace upgrade skills@bli-skills`.
Depot Forgejo : `/marketplace add https://git.pandem.fr/outage.sh/Skills.git`.

### Autres agents (Cursor, Codex, Gemini CLI, OpenCode, Copilot, Pi, Zed...)

```
npx skills add KabyKun/Skills -g -y
```

Tous les skills, tous les agents detectes, en une commande. Node >= 22.20.
Depot Forgejo : `npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y`.
Mise a jour : `npx skills update -g -y` (ou `npx skills check`).

Sans telemetrie (entreprise) : `DISABLE_TELEMETRY=1 npx skills add KabyKun/Skills -g -y`.

## Deux depots, un contenu

- GitHub : le seul que l'app Claude accepte, et il sert aussi a `npx`, Claude Code et OMP.
- Forgejo : garde-le pour `npx`, Claude Code et OMP (URL complete, privé ou non).
- Pour garder les deux identiques : `./scripts/mirror-to-github.sh` (Forgejo -> GitHub),
  ou pousser sur les deux remotes.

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
- Le contenu cite des URL, logins et procedures internes : passer le depot en prive
  quand l'essai est fini (cote app Claude : GitHub App).
- skills.sh (annuaire, audits, badge) ne concerne que les depots GitHub publics.
- Telemetrie du CLI `skills` : elle envoie noms de skills, fichiers et horodatage a
  skills.sh ; la desactiver avec `DISABLE_TELEMETRY=1`.
