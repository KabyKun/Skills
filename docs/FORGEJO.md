# Forgejo : ce que Forgejo ne peut pas faire

Teste le 2026-12-09 dans l'app Claude (18.57950.1), depot public
`https://git.pandem.fr/outage.sh/Skills.git`, fenetre `Add marketplace` :

> This host isn't supported. Use github.com, gitlab.com, bitbucket.org, or a
> GitHub Enterprise or GitLab instance configured by your organization.

Verdict : **Forgejo, Codeberg, Gitea, SourceHut ne marchent pas** dans le chat /
Cowork de l'app Claude, public ou prive. Seuls github.com, gitlab.com,
bitbucket.org, et une instance GitHub Enterprise / GitLab **configuree par
l'organisation** passent. Le texte sous le champ (« A GitHub owner/repo or a Git
repository URL ») ne dit pas la regle complete.

Ce qui continue de marcher avec Forgejo (URL complete, prive compris) :

| Client | Commande |
|---|---|
| `npx skills` | `npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y` |
| Claude Code | `/plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git` |
| OMP | `/marketplace add https://git.pandem.fr/outage.sh/Skills.git` |

Pour l'app Claude, deux options : le depot GitHub `KabyKun/Skills` (et un miroir
Forgejo -> GitHub si tu veux une seule source de verite), ou `Add > Upload plugin`
avec le zip de `scripts/make-plugin-zip.sh` (mise a jour manuelle).

La suite de ce fichier decrit la configuration Forgejo pour les agents CLI et les
options historiques ; la regle ci-dessus fait foi.

---


# Forgejo prive : ce qui marche, et comment

Le "prive" n'est jamais le probleme. Ce qui bloque, c'est **l'hote**, et seulement
pour le chat / Cowork de l'app Claude.

| Client | URL a utiliser | Depot prive |
|---|---|---|
| `npx skills` (Cursor, Codex, Gemini CLI, OpenCode, Copilot, Pi, Zed...) | `https://git.pandem.fr/outage.sh/Skills.git` ou `https://git.pandem.fr/outage.sh/Skills.git` | oui, avec les credentials git de la machine |
| Claude Code (terminal **et** onglet Code de l'app) | `/plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git` | oui, credentials git non interactifs |
| OMP | `/marketplace add https://git.pandem.fr/outage.sh/Skills.git` | oui (ssh-agent) |
| Chat / Cowork de l'app Claude | URL git quelconque acceptée à l'ajout ; dépôt **privé** non GitHub : pas de chemin d'authentification | public oui, privé non |

Rappel : `npx skills` installe dans des **dossiers de skills** lus par les agents
(`~/.claude/skills`, `~/.agents/skills`...). Le chat / Cowork de l'app Claude ne
lit pas ces dossiers : il ne lit que les skills du **compte** (marketplace ou zip).
Donc `npx` ne fait pas marcher le chat de Claude Desktop.

## 1. Un seul depot

Le depot Forgejo est la source de verite : `skills/<nom>/SKILL.md`,
`.claude-plugin/marketplace.json`, `.claude-plugin/plugin.json`.

Remplacer `git.pandem.fr` et `ORG` partout ci-dessous.

## 2. npx skills (agents CLI)

```
DISABLE_TELEMETRY=1 npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y
```

- Node >= 22.20 dans le shell (macOS, Linux, Windows).
- Windows : si les symlinks echouent, ajouter `--copy`.
- Prive : SSH (cle dans ssh-agent) ou HTTPS + credential helper (`git config credential.helper`).
- Mise a jour : `npx skills update -g -y` (ou `npx skills check`).

## 3. Claude Code (terminal + onglet Code de l'app)

```
/plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git
/plugin install skills@bli-skills
```

- URL complete obligatoire : `ORG/repo` ne veut dire GitHub que pour github.com.
- Auto-update : `/plugin` → Marketplaces → auto-update. La verification tourne en
  arriere-plan, **sans prompt** : il faut un credential deja stocke (cle SSH dans
  l'agent, ou credential helper qui repond sans demander). Sinon la verification
  echoue en silence et le plugin reste sur la derniere version synchronisee.

## 4. OMP

```
/marketplace add https://git.pandem.fr/outage.sh/Skills.git
/marketplace install skills@bli-skills
```

- Auto : `marketplace.autoUpdate: auto` dans la config OMP.
- Manuel : `/marketplace update` puis `/marketplace upgrade skills@bli-skills`.
- Verification : `omp skill list`.

## 5. Chat / Cowork de l'app Claude (le seul cas qui coince)

La fenetre `Add marketplace` n'est pas reservee a GitHub : sous le champ, l'app
ecrit « A GitHub `owner/repo` or a Git repository URL. » et accepte donc une URL
git complete, Forgejo comprise. Deux limites quand meme :

- un depot **prive** non GitHub n'a pas de chemin d'authentification : le seul
  flux prevu est « Connect GitHub » + acces du **Claude GitHub App**. L'echec
  ressemble a « Cannot access repository. Ensure the repository exists and the
  Claude GitHub App is installed. »
- le depot doit avoir `.claude-plugin/marketplace.json` a la racine, sinon
  « No marketplace manifest found at .claude-plugin/marketplace.json. »
- une politique d'organisation peut refuser le marketplace ajoute
  (`This marketplace is not allowed by policy`) — voir un Owner.

Donc : Forgejo **public** = a essayer, ca peut passer ; Forgejo **prive** = non,
sauf deux options ci-dessous.

### A. Miroir GitHub prive (recommande)

Le depot Forgejo reste la source de verite ; un cron ou un hook Forgejo pousse un
miroir en lecture seule sur GitHub, que l'app Claude sait lire.

```
GITHUB_REMOTE=git@github.com:outage.sh/Skills.git ./scripts/mirror-to-github.sh
```

Puis, une seule fois par personne : Customize → Plugins → Add → Add marketplace →
`outage.sh/Skills`, installer `skills`, et activer `Sync automatically`.
Pour un depot prive, la fenetre demande de connecter GitHub puis l'acces du
**Claude GitHub App** au depot.

`git push --mirror` ecrase l'etat du depot GitHub (branches, tags) : c'est voulu,
le miroir ne se modifie pas a la main.

### B. Zip du plugin (aucune dependance a l'hote)

```
./scripts/make-plugin-zip.sh
```

Puis `Add > Upload plugin` dans l'app. Marche quel que soit l'hote, mais la mise a
jour est manuelle : refaire le zip et le re-uploader.

## 6. Pieges

- Le nom du dossier doit egaler le `name` du frontmatter (`odoo-assistance-tickets`).
- `source: "./"` exige un marketplace servi par **git** (pas une URL de `marketplace.json` brut).
- Ne pas mettre de liste `skills: [...]` dans l'entree du marketplace tant que
  `plugin.json` existe (Claude Code : `conflicting manifests`).
- Aucun secret dans le depot ; cle API Odoo en variable d'environnement / coffre.
- skills.sh (annuaire, audits) ne concerne que GitHub public : rien a faire ici.
