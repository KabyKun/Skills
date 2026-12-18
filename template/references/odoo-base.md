# Socle commun Odoo (BL Informatique)

À copier tel quel dans chaque skill Odoo (`references/odoo-base.md`). Il ne décrit aucune action métier : seulement l'accès, les règles communes et les outils.

## 1. Où le skill fonctionne (à vérifier avant tout)

Le skill a besoin de deux choses : **un shell** (outil `Bash`) et **l'accès aux identifiants Odoo**. Il fonctionne donc dans :

- **Claude Code** : le terminal (`claude`, y compris `claude -p`) et l'onglet **Code** de l'application Desktop ;
- **les autres agents de code** qui tournent sur le PC : Codex CLI, OMP (Oh My Pi), Cursor, Gemini CLI, Copilot CLI, etc. Ces agents ne reprennent pas les variables d'environnement de Claude Code : les identifiants doivent venir du **shell de la machine** ou d'un **fichier `.env`**.

Il **ne fonctionne pas** dans le chat de Claude Desktop, sur le web, dans Cowork, sur mobile : pas de shell, pas de variables d'environnement, pas d'accès réseau direct à Odoo. Le skill y est visible et se déclenche, mais les appels échouent : n'essaie pas de contourner.

Si tu n'as pas de shell (pas d'outil `Bash`) ou aucun identifiant Odoo accessible, tu t'arrêtes et tu réponds :

> Ce skill a besoin d'un shell et des identifiants Odoo. Dans l'application Desktop, ouvre l'onglet **Code** (ou lance `claude` dans un terminal), puis redemande-moi.

## 2. Identifiants (dans cet ordre : session → shell → fichier → question)

| Nom | Contenu |
|---|---|
| `ODOO_URL` | `https://gestion.bli.cloud` |
| `ODOO_API_KEY` | clé API de l'utilisateur (scope `RPC`) |
| `ODOO_LOGIN` | identifiant de connexion (ex. `commun@bli.cloud`) |
| `ODOO_DB` | nom de la base (seulement si le serveur en héberge plusieurs) |

1. **Session de l'agent** : variables déjà présentes dans les outils (Bash). Vérifie sans afficher : `echo ${ODOO_API_KEY:+ok}` → `ok` (PowerShell : `if ($env:ODOO_API_KEY) { "ok" }`).
2. **Shell de la machine** : variables exportées dans le profil du shell de l'utilisateur. Attention : le shell de l'outil `Bash` n'est pas forcément celui de l'utilisateur (macOS : zsh ou fish souvent, bash parfois) : une variable peut être définie dans un shell et pas dans l'autre. Même vérification, sans afficher.
3. **Fichier** (le plus fiable, indépendant du shell) : `.env`, `.env.local`, `odoo.env` à la racine du projet, puis `~/.config/bli/odoo.env`. Format `export NOM=valeur` (POSIX) ou `NOM=valeur`. Une valeur vide (`ODOO_API_KEY=`) compte comme absente.
   - Lecture directe, qui marche dans **tous** les shells (bash, zsh, sh, fish) :
     ```bash
     grep -E '^[[:space:]]*(export[[:space:]]+)?ODOO_API_KEY=' ~/.config/bli/odoo.env | tail -1 | cut -d= -f2- | tr -d "\"'"
     ```
   - Charger dans le shell courant (bash, zsh, sh) :
     ```bash
     set -a; . ~/.config/bli/odoo.env; set +a
     ```
   - **fish** : `set -a; . fichier` ne marche pas. Lire avec la commande `grep` ci-dessus, ou compter sur `~/.config/fish/config.fish` qui charge déjà le fichier :
     ```fish
     for line in (string match -v -r '^\s*(#|$)' < ~/.config/bli/odoo.env)
         set -l kv (string split -m 1 '=' -- (string replace -r '^\s*export\s+' '' -- $line))
         set -gx $kv[1] (string trim -c '"' -- $kv[2])
     end
     ```
4. **Rien trouvé** : tu t'arrêtes, tu fais créer la clé (voir plus bas), puis tu la mets en place ou tu la fais mettre en place par l'utilisateur.

Où mettre les variables, selon l'agent et le shell :

| Contexte | Où |
|---|---|
| Claude Code | réglages `env` de Claude Code, ou `~/.claude/settings.json` → `"env"` |
| macOS / Linux, zsh | `~/.zshrc` (le fichier lu par zsh) |
| macOS / Linux, bash | `~/.bashrc` et `~/.bash_profile` (bash lit l'un ou l'autre) |
| macOS / Linux, fish | `~/.config/fish/config.fish` (bloc fish ci-dessous) |
| Windows | `setx ODOO_API_KEY "..."`, puis nouveau terminal |
| Tous | `~/.config/bli/odoo.env` (fichier unique lu par les blocs) ou un `.env` non versionné à la racine du projet |

Mise en place par l'utilisateur (recommandé) ou, s'il le demande explicitement, par l'assistant :
- fichier persistant hors dépôt : `~/.config/bli/odoo.env` (dossier `700`, fichier `600`), avec `export ODOO_URL=...`, `export ODOO_API_KEY=...`, `export ODOO_LOGIN=...`, `export ODOO_DB=...` (optionnel) ;
- un bloc marqué **une seule fois** dans le profil du shell de l'utilisateur (`echo $SHELL` dit lequel ; ne pas mettre le bloc zsh dans `config.fish` ni l'inverse) :

  ```bash
  # BLI odoo env
  [ -f "$HOME/.config/bli/odoo.env" ] && { set -a; . "$HOME/.config/bli/odoo.env"; set +a; }
  ```

  ```fish
  # BLI odoo env
  if test -f "$HOME/.config/bli/odoo.env"
      for line in (string match -v -r '^\s*(#|$)' < "$HOME/.config/bli/odoo.env")
          set -l kv (string split -m 1 '=' -- (string replace -r '^\s*export\s+' '' -- $line))
          set -gx $kv[1] (string trim -c '"' -- $kv[2])
      end
  end
  ```
- au besoin, le fichier seul suffit : la lecture directe par `grep` marche dans tous les shells ;
- dans ce cas : accord avant de toucher au profil ou aux réglages, sauvegarde `.bak`, vérification sans afficher, et la clé n'est jamais écrite dans un commit, une note Odoo, un ticket, un e-mail ou un chat.

Sécurité :
- Ne demande jamais le mot de passe et ne t'authentifie pas avec : la 2FA est active, seule une clé API fonctionne.
- N'affiche jamais la clé (`echo $ODOO_API_KEY` interdit) et ne la mets jamais dans un commit, une note Odoo, un ticket, un e-mail, un chat.
- `.env` doit être dans le `.gitignore` ; sinon tu le signales avant de continuer.

Créer une clé si aucune n'existe (guide à donner à l'utilisateur) :
1. Ouvre https://gestion.bli.cloud et connecte-toi avec TON compte.
2. Avatar en haut à droite → **Mon profil / Préférences** → onglet **Sécurité**.
3. **Clés API** → **Ajouter une clé API**.
4. Nom clair, **scope `RPC`** (`MCP` ne marche pas pour ces skills), durée d'un mois, mot de passe + 2FA.
5. Copie la clé tout de suite.
6. Range-la là où le skill la lira (tableau ci-dessus).
7. Donne `ODOO_LOGIN` et, si besoin, `ODOO_DB`.

La clé a les droits de la personne qui l'a créée : les actions apparaissent sous son nom dans Odoo. Une clé `MCP` provoque des 401 sur `/json/2`.

## 3. Protocole

- **Odoo 19 et plus : JSON-2 (à privilégier).** `POST {ODOO_URL}/json/2/<modele>/<methode>`, en-tête `Authorization: bearer $ODOO_API_KEY`, `Content-Type: application/json; charset=utf-8`, `X-Odoo-Database` seulement si plusieurs bases.
- **Odoo 18 et moins : XML-RPC (repli)**, uniquement si JSON-2 répond 404.
- Test de détection : `res.users/search_read` (domaine `[["login","=",ODOO_LOGIN]]`, champs `["name","login"]`). 200 = JSON-2 ; 404 = XML-RPC ; 401 = clé invalide/expirée ; 403 = droits ou abonnement, à dire sans contourner.
- Succès = 200 + valeur JSON. Chaque appel est une transaction séparée : d'où l'obligation de relire après écriture.
- Envoie toujours `"context": {"lang": "fr_FR", "tz": "Europe/Paris"}`.

## 4. Questions : `AskUserQuestion`

- Un seul appel pour tout ce qui manque, **4 questions maximum** par appel (2 appels maximum par action).
- Chaque question : une phrase courte en français, un `header` de 12 caractères maximum, **2 à 4 options** avec `label` court et `description` d'une ligne si utile.
- `multiSelect: true` seulement quand plusieurs réponses sont possibles.
- Ne redemande jamais ce qui est déjà dans la conversation ou dans Odoo.
- Si l'outil n'est pas disponible : les mêmes questions en texte, en une fois, numérotées.

## 5. Règles communes d'écriture

- Français correct et accentué, phrases courtes, pas de jargon ni d'anglicisme.
- Un seul public par texte : ce qui est lu par le client n'est pas ce qui est lu par les collègues.
- Pas de suppression (`unlink`) : pour corriger, `write` ou une note de correction.
- Pas d'écriture en masse sur plusieurs enregistrements sans accord explicite.
- Pas de changement de périmètre (équipe, société, document validé) sans demande.
- Après écriture : relecture dans Odoo, comparaison, correction, puis compte rendu court avec ce qui a été supposé et ce qui n'a pas pu être fait.

## 6. HTML des notes (si le skill publie des notes)

- Balises autorisées : `<p>`, `<ul>`, `<ol>`, `<li>`, `<b>`, `<i>`. Rien d'autre, pas d'attributs.
- Chaque balise fermée, pas de `<br>`, pas de Markdown, pas d'entités (`&lt;` = bug).
- Vérifie le `body` après envoi : s'il contient `&lt;`, la note est échappée, republie une note propre (sans supprimer).
