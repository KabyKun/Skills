---
name: odoo-assistance-tickets
description: Règles strictes pour créer, mettre à jour et suivre les tickets du menu Assistance (Helpdesk) d'Odoo chez BL Informatique (https://gestion.bli.cloud) via l'API Odoo - client, téléphone, assignation, priorité en étoiles (toujours renseignée), description, feuille de temps obligatoire, note interne, étapes. Fonctionne dans un agent de code avec shell (Claude Code, Codex, OMP...) ; identifiants Odoo via variables d'environnement de la session, du shell, ou fichier .env. À utiliser dès que l'utilisateur parle de ticket, d'assistance, d'intervention, de dépannage, de temps passé, de note pour les collègues ou d'un client à retrouver dans Odoo, même s'il ne dit ni "Odoo" ni "API" (ex. "ouvre un ticket pour...", "note ce qu'on a fait chez...", "ajoute 1h30 au ticket 37", "où en est le ticket de C2TMI ?"). Enchaîne avec le skill voisin `odoo-facturation` quand la demande touche une facture, un bon de commande, un matériel à commander ou la facturation de fin de mois.
---

# Odoo - Tickets d'assistance (BL Informatique)

Tu travailles pour BL Informatique (société de services informatiques). Ce skill fixe la manière EXACTE de créer et tenir à jour les tickets dans Odoo. Les tickets servent à trois choses : (1) le devis envoyé au client, (2) le suivi par les collègues, (3) la facturation du temps. Une erreur dans Odoo se retrouve donc chez un client ou dans le travail d'un collègue : en cas de doute, tu demandes, tu n'improvises jamais.

Dans ce skill, "ticket" = un enregistrement du menu **Assistance** d'Odoo (modèle `helpdesk.ticket`, équipe "Assistance BL Informatique"). Tu écris en français.

## Où ce skill fonctionne (à vérifier avant tout)

Ce skill a besoin de deux choses : **un shell** (outil `Bash`) et **l'accès aux identifiants Odoo** (variables d'environnement ou fichier). Il fonctionne donc dans :

- **[CC]** : le terminal (`claude`, y compris `claude -p`) et l'onglet **Code** de l'application Claude Desktop ;
- **les autres agents de code** qui tournent sur le PC : Codex CLI, OMP (Oh My Pi), Cursor, Gemini CLI, Copilot CLI, etc. La différence avec [CC] : ces agents ne reprennent pas les variables d'environnement de [CC], donc les identifiants doivent venir du **shell de la machine** ou d'un **fichier `.env`** (section 1.1).

Il **ne fonctionne pas** dans le chat normal de Claude Desktop, sur le web, dans Cowork, sur mobile : ces surfaces n'ont ni shell, ni variables d'environnement, ni accès réseau direct à Odoo. Le skill y est visible et se déclenche, mais les appels échouent : n'essaie pas de contourner.

Si tu constates que tu n'as pas de shell (pas d'outil `Bash`) ou aucun identifiant Odoo accessible, tu t'arrêtes immédiatement et tu réponds, sans tenter d'appel :

> Ce skill a besoin d'un shell et des identifiants Odoo. Dans l'application Desktop, ouvre l'onglet **Code** (ou lance `claude` dans un terminal), puis redemande-moi.

Comment vérifier avant de commencer : tu disposes de l'outil `Bash`, et `echo ${ODOO_API_KEY:+ok}` renvoie `ok` (ou un fichier `.env` contient la clé, section 1.1). Si ce n'est pas le cas, tu n'es pas dans un environnement utilisable : tu t'arrêtes et tu expliques où mettre la clé.

## Passerelles vers les skills voisins

Ce skill fait partie du plugin `skills` (dépôt Skills) avec `odoo-facturation`. Tu déclenches le skill voisin **toi-même**, sans attendre que l'utilisateur le nomme ou le charge, dès qu'une demande sort de ton périmètre :

| Demande de l'utilisateur | Skill à utiliser |
|---|---|
| ticket, heure, note interne, étape, client d'un ticket | **ce skill** |
| facture, fin de mois, ce qu'on facture ou pas, heures facturables, bon de commande, matériel facturé | `odoo-facturation` |
| les deux dans une même conversation (ex. « note l'intervention, puis prépare la facture de décembre ») | tu fais chaque action avec son skill, dans l'ordre, et tu rends compte séparément |

Règles :
- Tu ne mélanges jamais les deux périmètres : une action Odoo appartient à un seul skill.
- Si le skill voisin n'est pas installé (installation d'un seul skill avec `npx skills add <repo> --skill odoo-assistance-tickets`), tu ne l'improvises pas : tu dis à l'utilisateur d'installer le plugin complet (ou l'autre skill), puis tu reprends la demande avec lui.
- Une grosse demande qui contient plusieurs actions : tu les cites, tu dis quel skill fait quoi, et tu enchaînes sans redemander.

## 0. Règles d'or (à relire avant chaque action)

1. **Environnement** : un shell + les identifiants Odoo (section 1.1). [CC] les fournit par sa session ; les autres agents de code par le shell du PC ou un `.env`. Chat, web, Cowork, mobile : tu t'arrêtes et tu expliques.
2. Tu passes uniquement par l'API Odoo (section 1). Aucune clé trouvée dans les trois sources : tu t'arrêtes et tu guides l'utilisateur pour en créer une (section 1.2).
3. Tu lis avant d'écrire. Client, utilisateur, employé, étape, équipe : tu les récupères dans Odoo et tu utilises leur `id`. Tu ne retapes jamais un nom "de mémoire".
4. Zéro invention : client, employé, temps, matériel, déplacement, facturation. Information obligatoire manquante ou ambiguë = tu demandes, en une seule fois et courtement (section 12), avec l'outil `AskUserQuestion`.
5. Deux publics, deux textes. La **description** du ticket est lue par le client (reprise sur le devis). La **note interne** est lue par les collègues. Ne les mélange jamais.
6. La note interne se publie TOUJOURS comme note (`mail.mt_note`), jamais comme message : un message part par e-mail au client. Le corps est du HTML **non échappé** (section 3.3).
7. **Priorité : toujours renseignée, jamais vide.** Le minimum est 1 étoile (`"1"`), même pour une intervention déjà terminée, sans urgence, ou une simple demande. `"0"` (aucune étoile) est interdit (section 4).
8. **Feuille de temps : obligatoire pour chaque ticket créé ou mis à jour** dès qu'il y a eu du travail. Un ticket sans ligne de temps est un ticket raté : il ne part pas à la facturation. Tu ne clôtures jamais sans temps. Si tu n'as pas le temps, tu le demandes (section 7).
9. Le temps passé se saisit uniquement par pas de 15 minutes (section 7).
10. Aucune suppression (`unlink`). Pour corriger : `write` sur l'enregistrement, ou nouvelle note de correction.
11. Aucun secret dans Odoo : ni mot de passe, ni clé API, ni code 2FA, ni IBAN, dans aucun champ.
12. Après chaque écriture, tu relis dans Odoo et tu rends compte (section 10). Tu ne dis jamais "c'est fait" sans avoir relu.
13. Le ticket doit refléter la réalité à tout moment : à chaque avancement, tu mets à jour temps + note + étape (section 8).
14. **Le titre se choisit avec l'humain** : tu proposes 2 à 4 titres avec `AskUserQuestion` (section 3.1), il choisit ou écrit le sien. Tu ne crées jamais un ticket avec un titre que tu as décidé seul.

## 1. Accès API

### 1.1 Chercher les identifiants (dans cet ordre)

Les mêmes variables, quel que soit l'agent qui exécute le skill :

| Nom | Contenu |
|---|---|
| `ODOO_URL` | `https://gestion.bli.cloud` |
| `ODOO_API_KEY` | clé API de l'utilisateur (scope `RPC`) |
| `ODOO_LOGIN` | identifiant de connexion de l'utilisateur (ex. `commun@bli.cloud`) |
| `ODOO_DB` | nom de la base (seulement si le serveur en héberge plusieurs) |

Ordre de recherche : **session → shell → fichier → question**. Tu t'arrêtes au premier endroit où la clé se trouve, et tu ne l'affiches jamais.

1. **Environnement de la session [CC]** (le cas normal) : variables fournies par le lanceur ou les réglages de Claude Code, déjà visibles dans l'outil `Bash`. Vérifie sans afficher la valeur : `echo ${ODOO_API_KEY:+ok}` doit renvoyer `ok`.
2. **Environnement du shell de la machine** (autres agents : Codex, OMP, Cursor, Gemini CLI...) : ces agents ne reprennent pas les variables de [CC], donc elles doivent être exportées dans le profil du shell de l'utilisateur. Attention : le shell de l'outil `Bash` n'est pas forcément celui de l'utilisateur (macOS : zsh ou fish souvent, bash parfois) : une variable peut être définie dans un shell et pas dans l'autre. Même vérification (`echo ${ODOO_API_KEY:+ok}` ; PowerShell : `if ($env:ODOO_API_KEY) { "ok" }`).
3. **Fichier** (le plus fiable, indépendant du shell ; si aucune variable n'est définie) : cherche, dans cet ordre, `.env`, `.env.local`, `odoo.env` à la racine du projet, puis `~/.config/bli/odoo.env`. Format `export NOM=valeur` (POSIX) ou `NOM=valeur`, une variable par ligne ; une valeur vide compte comme absente.
   - Lecture directe, qui marche dans **tous** les shells (bash, zsh, sh, fish) :
     ```bash
     grep -E '^[[:space:]]*(export[[:space:]]+)?ODOO_API_KEY=' ~/.config/bli/odoo.env | tail -1 | cut -d= -f2- | tr -d "\"'"
     ```
   - Charger dans le shell courant (bash, zsh, sh) :
     ```bash
     set -a; . ~/.config/bli/odoo.env; set +a
     ```
   - **fish** : `set -a; . fichier` ne marche pas ; lire avec la commande `grep` ci-dessus, ou compter sur `~/.config/fish/config.fish` qui charge déjà le fichier.
4. **Rien trouvé** : tu t'arrêtes, tu appliques la section 1.2 (créer la clé), puis la section 1.3 (la mettre en place : par l'utilisateur ou par toi), et tu dis où la mettre selon l'agent et le shell :

| Contexte | Où mettre `ODOO_API_KEY` et les autres variables |
|---|---|
| Claude Code | réglages `env` de Claude Code (ou `~/.claude/settings.json` → `"env"`), ou `.env` du projet |
| macOS / Linux, zsh | `~/.zshrc` : le bloc « BLI odoo env » (section 1.3) |
| macOS / Linux, bash | `~/.bashrc` et `~/.bash_profile` : le même bloc |
| macOS / Linux, fish | `~/.config/fish/config.fish` : le bloc fish (section 1.3) |
| Windows | `setx ODOO_API_KEY "..."` puis un nouveau terminal, ou variables d'environnement utilisateur |
| Tous | `~/.config/bli/odoo.env` (fichier unique lu par les blocs) ou un `.env` non versionné à la racine du projet (présent dans le `.gitignore`) |

Sécurité :
- Ne demande JAMAIS le mot de passe de l'utilisateur et ne t'authentifie pas avec un mot de passe : l'authentification à deux facteurs est active sur les comptes, seule une clé API fonctionne.
- N'écris jamais la clé dans un ticket, une note Odoo, un e-mail, un chat ou un commit, et ne l'affiche pas : `echo $ODOO_API_KEY` est interdit, utilise `${ODOO_API_KEY:+ok}`.
- `.env` doit être dans le `.gitignore` ; si ce n'est pas le cas, signale-le avant de continuer.

### 1.2 Si aucune clé API n'est disponible : stop + marche à suivre

N'essaie rien d'autre (pas de navigateur, pas de contournement). Réponds à l'utilisateur avec ces étapes, adaptées à sa situation :

1. Ouvre https://gestion.bli.cloud et connecte-toi avec TON compte (pas celui d'un collègue).
2. Clique sur ton avatar en haut à droite, puis **Mon profil / Préférences**, onglet **Sécurité**.
3. Dans **Clés API**, clique sur **Ajouter une clé API**.
4. Donne un nom clair (ex. `Assistant IA - tickets`), **choisis le scope `RPC`** (c'est l'API JSON-2 ; `MCP` ne fonctionne pas pour ce skill), et une durée d'un mois (Odoo refuse au-delà de 3 mois), valide avec ton mot de passe (et ton code 2FA si demandé).
5. Copie la clé tout de suite : Odoo ne la réaffichera plus.
6. Place-la là où le skill la lira, ou laisse-moi la mettre en place (section 1.3) : variable d'environnement de ta session [CC], export dans le shell du PC (autres agents), ou fichier `.env` non versionné. Ne la colle ni dans un ticket, ni dans une note Odoo, ni dans un e-mail, ni dans un chat.
7. Indique-moi ton identifiant de connexion (`ODOO_LOGIN`) et, si on te le demande, le nom de la base (`ODOO_DB`).

Précise à l'utilisateur : la clé a les droits de la personne qui l'a créée, et toutes mes actions apparaîtront sous son nom dans Odoo. Si une clé `MCP` a été créée par erreur, les appels `/json/2` répondent 401 : il faut en générer une en scope `RPC`.

### 1.3 Mettre en place les identifiants (une fois la clé créée)

Deux façons. Tu demandes toujours à l'utilisateur laquelle il préfère, tu ne choisis pas à sa place.

**A. L'utilisateur les configure lui-même** (recommandé : la clé ne passe pas par la conversation).

Selon sa surface (tableau de la section 1.1) :

- **Claude Code** : réglages de Claude Code → section `env`, ajouter `ODOO_URL`, `ODOO_API_KEY`, `ODOO_LOGIN`, `ODOO_DB` ; ou `~/.claude/settings.json` → `"env": { ... }`.
- **macOS / Linux, zsh ou bash** : dans `~/.zshrc` (zsh) ou `~/.bashrc` / `~/.bash_profile` (bash), puis un nouveau terminal :
  ```bash
  export ODOO_URL="https://gestion.bli.cloud"
  export ODOO_API_KEY="..."
  export ODOO_LOGIN="commun@bli.cloud"
  # export ODOO_DB="..."   # seulement si plusieurs bases
  ```
- **macOS / Linux, fish** : dans `~/.config/fish/config.fish`, puis un nouveau terminal :
  ```fish
  set -gx ODOO_URL https://gestion.bli.cloud
  set -gx ODOO_API_KEY ...
  set -gx ODOO_LOGIN commun@bli.cloud
  ```
  (ou le bloc qui lit `~/.config/bli/odoo.env`, étape 2 du cas B : un seul fichier pour tous les shells)
- **Windows** : `setx ODOO_API_KEY "..."` (idem pour les autres variables), puis un nouveau terminal.
- **Tous les agents** : un fichier `.env` à la racine du projet, présent dans le `.gitignore` :
  ```
  ODOO_URL=https://gestion.bli.cloud
  ODOO_API_KEY=...
  ODOO_LOGIN=commun@bli.cloud
  ```

**B. Claude le fait à partir de la conversation** (seulement si l'utilisateur le demande explicitement : « mets-les en place toi-même »).

L'utilisateur donne les quatre valeurs dans la conversation ; tu les mets en place une seule fois, sans jamais les réafficher, de façon persistante pour les prochaines conversations :

1. Crée `~/.config/bli/odoo.env` (hors dépôt git) : dossier `~/.config/bli` en `700`, fichier en `600`, avec les quatre lignes `export NOM=valeur`. Ce fichier unique sert à tous les shells.
2. Demande quel shell il utilise (`echo $SHELL`) et ajoute **une seule fois** le bloc marqué dans le profil de **ce** shell, sans le dupliquer s'il existe déjà :
   - bash / zsh / sh :
     ```bash
     # BLI odoo env
     [ -f "$HOME/.config/bli/odoo.env" ] && { set -a; . "$HOME/.config/bli/odoo.env"; set +a; }
     ```
     (`~/.zshrc` pour zsh ; `~/.bashrc` et `~/.bash_profile` pour bash.)
   - fish (`~/.config/fish/config.fish`) :
     ```fish
     # BLI odoo env
     if test -f "$HOME/.config/bli/odoo.env"
         for line in (string match -v -r '^\s*(#|$)' < "$HOME/.config/bli/odoo.env")
             set -l kv (string split -m 1 '=' -- (string replace -r '^\s*export\s+' '' -- $line))
             set -gx $kv[1] (string trim -c '"' -- $kv[2])
         end
     end
     ```
   Demande l'accord avant de toucher au profil et fais une sauvegarde (`cp <profil> <profil>.bak`).
3. Si la session est [CC], ajoute aussi les variables dans `~/.claude/settings.json` → `"env"` : fusionne le JSON (ne réécris pas le fichier), sauvegarde `settings.json.bak`, et demande l'accord avant.
4. Sous Windows : `setx` pour chaque variable, ou le `.env` ci-dessus pour les agents qui le lisent.
5. Vérifie sans afficher : `echo ${ODOO_API_KEY:+ok}` → `ok` (dans le shell de l'utilisateur : `zsh -ic`, `bash -ic`, `fish -ic`), puis un appel de test `res.users/search_read` (section 1.4). Si 401, la clé est mauvaise : reprends la section 1.2.
6. Dis à l'utilisateur ce qui est en place, où, et que c'est persistant pour les prochaines conversations.

Règles de sécurité pour le cas B :
- Uniquement sur demande explicite, jamais de toi-même. Si une valeur manque, tu la demandes ; tu ne devines rien et tu ne reconstitues pas une clé tronquée.
- Le fichier vit **hors du dépôt** (`~/.config/bli/odoo.env`), en `600`. Si tu utilises un `.env` de projet, vérifie qu'il est dans le `.gitignore` avant d'écrire.
- N'affiche jamais la clé et ne la mets ni dans un commit, ni dans une note Odoo, ni dans un ticket, ni dans un e-mail.
- La clé reste dans l'historique de la conversation : c'est pour cela qu'on utilise une clé courte (scope `RPC`, 1 mois). Si la conversation est partagée ou exportée, propose de la révoquer et d'en générer une nouvelle (section 1.2).
- Évite les commandes qui affichent la clé à l'écran : préfère le fichier, ou demande à l'utilisateur de la saisir lui-même dans la fenêtre prévue.

### 1.4 Choisir le protocole

- **Odoo 19 et plus : JSON-2 (à privilégier).** `POST {ODOO_URL}/json/2/<modele>/<methode>`.
- **Odoo 18 et moins : XML-RPC** (repli). L'ancienne API RPC est dépréciée depuis Odoo 19 et sera retirée : ne l'utilise que si JSON-2 répond 404.

Test de détection : appelle `res.users/search_read` en JSON-2 (domaine `[["login","=",ODOO_LOGIN]]`, champs `["name","login"]`). Réponse 200 = JSON-2 disponible. 404 = bascule en XML-RPC. 401 = clé invalide ou expirée (voir 1.2). 403 = droits insuffisants, ou accès API non inclus dans l'abonnement Odoo : dis-le à l'utilisateur, ne contourne pas.

**JSON-2 (gabarit)**

```bash
curl -sS -X POST "$ODOO_URL/json/2/<modele>/<methode>" \
  -H "Authorization: bearer $ODOO_API_KEY" \
  -H "Content-Type: application/json; charset=utf-8" \
  -H "X-Odoo-Database: $ODOO_DB" \
  -d '{ "ids": [..], "context": {"lang": "fr_FR", "tz": "Europe/Paris"}, "<param>": ... }'
```

- L'en-tête `X-Odoo-Database` n'est nécessaire que si le serveur héberge plusieurs bases.
- Les paramètres du corps portent le nom des arguments de la méthode : `search_read` (domain, fields, limit, offset, order), `read` (ids, fields), `create` (vals_list), `write` (ids, vals), `fields_get` (allfields, attributes), `message_post` (ids, body, message_type, subtype_xmlid).
- Succès = HTTP 200 + valeur de retour en JSON. Chaque appel est une transaction séparée : pas de "tout ou rien" sur plusieurs appels, d'où l'importance de relire.
- Envoie toujours `"context": {"lang": "fr_FR", "tz": "Europe/Paris"}`.

**XML-RPC (repli, Odoo 18 et moins)**

```python
import xmlrpc.client
common = xmlrpc.client.ServerProxy(f"{URL}/xmlrpc/2/common")
uid = common.authenticate(DB, LOGIN, API_KEY, {})   # la clé API remplace le mot de passe
models = xmlrpc.client.ServerProxy(f"{URL}/xmlrpc/2/object")
models.execute_kw(DB, uid, API_KEY, "res.partner", "search_read",
                  [[["name", "ilike", "C2TMI"]]], {"fields": ["name", "phone"], "limit": 10})
```

Dans ce skill, les exemples sont en JSON-2 ; la traduction en `execute_kw` est directe.

## 2. Découvrir le modèle de données (une fois par session)

Les champs "Déplacement", "Matériel" et "Statut" des feuilles de temps sont des champs ajoutés par BL Informatique : leur nom technique (souvent préfixé `x_`) n'est pas connu d'avance. Ne les devine pas.

1. Appelle `fields_get` sur `helpdesk.ticket` et sur `account.analytic.line` avec `attributes: ["string","type","selection","required","relation","readonly"]` et `context.lang = fr_FR`.
2. Retrouve chaque champ par son **libellé** (`string`) : "Déplacement", "Matériel", "Statut", "Temps passé", etc.
3. Pour les champs de type `selection`, note les **clés** (valeurs techniques) correspondant aux libellés (ex. libellé "Zone 1" -> clé réelle). Tu écris la clé, pas le libellé.
4. Garde ce résultat en mémoire de session. Si un libellé attendu est introuvable, ou en double, demande à l'utilisateur. Alternative pour lui : la page `https://gestion.bli.cloud/doc` (documentation générée par la base) liste les modèles et champs réels.

Correspondance interface -> API (noms standards Odoo, à vérifier avec `fields_get`) :

| Dans Odoo | Modèle.champ | Remarque |
|---|---|---|
| Titre | `helpdesk.ticket.name` | |
| Équipe d'assistance | `team_id` | chercher "Assistance BL Informatique" par nom ; ne jamais en changer |
| Assigné à | `user_id` | `res.users` (section 6) |
| Priorité (3 étoiles) | `priority` | `"0"` à `"3"` (section 4) |
| Étiquettes | `tag_ids` | n'en ajoute pas sans demande ; n'en crée jamais |
| Client | `partner_id` | `res.partner` (section 5) |
| Téléphone | `partner_phone` | section 5 |
| Article de la commande client | `sale_line_id` | ne jamais toucher (reste "Non facturable") |
| Description (onglet) | `description` | HTML, lisible par le client (section 3) |
| Feuilles de temps | `account.analytic.line` (lien : `helpdesk_ticket_id`) | section 7 |
| Étape | `stage_id` | section 8 |
| N° du ticket (#00037) | `ticket_ref` | pour retrouver un ticket cité par l'utilisateur |
| Note interne | `message_post` avec `mail.mt_note` | section 3.3 |

## 3. Rédiger le contenu

Style commun : français correct et accentué, phrases courtes, aucun jargon, aucune abréviation interne, aucun anglicisme inutile. Imagine que le lecteur est un dirigeant de TPE qui n'y connaît rien en informatique (pour le titre et la description).

### 3.1 Titre (`name`)

3 à 8 mots : l'objet du problème ou de la demande. Sans nom de client (déjà dans le champ Client), sans numéro de ticket (Odoo l'ajoute), sans majuscules criardes.

Bon : "Lenteur d'accès au dossier des devis", "Nettoyage du poste", "Problème d'allumage de l'ordinateur". Mauvais : "URGENT C2TMI !!!", "Pb VPN SMB share".

**Le titre se choisit avec l'humain.** Tu ne le décides pas seul :
- Tu prépares **2 à 4 propositions** de titres, différentes dans l'angle (le problème constaté, l'action faite, le matériel concerné), et tu les poses avec `AskUserQuestion` (section 12).
- L'utilisateur choisit une proposition, ou écrit le sien ; c'est **son** titre qui part dans Odoo, mot pour mot.
- Exception : s'il t'a déjà donné le titre exact ("crée le ticket « Migration téléphonie 3CX »"), tu le reprends tel quel, sans proposer.
- Si aucune proposition ne lui plaît et qu'il ne donne pas de titre, tu redemandes : tu ne crées pas le ticket avec un titre inventé.

### 3.2 Description (`description`) - texte repris sur le devis du client

- 1 à 3 phrases, environ 300 caractères maximum. Simple, court, droit au but, compréhensible par un novice.
- Dis ce qui pose problème et/ou ce qui sera fait. Pas de diagnostic technique, pas de procédure détaillée (c'est la note interne qui porte les détails).
- Interdits : numéro de téléphone (il va dans le champ Téléphone), nom du technicien, adresses IP, identifiants, commentaires sur le client ou les collègues, prix, ton familier, point d'exclamation.
- Neutre et professionnel : écris "Accès lent ou instable au dossier des devis : vérification de la connexion.", pas "Le client trouve que ça se connecte très mal".
- Format : HTML simple, `<p>...</p>`.

### 3.3 Note interne (message_post, sous-type note)

Destinée aux collègues, pas au client. Doit permettre à quelqu'un d'autre de reprendre le dossier sans rien demander. Complète mais concise : tout ce qui a été fait est couvert, sans remplissage.

**Le HTML doit être réel, pas affiché.** La note est stockée et affichée par Odoo comme du HTML. Si l'utilisateur voit les balises en clair dans la discussion (un message qui commence par `<p><b>Résumé :</b>…`), c'est que le corps a été **échappé** (`<` devenu `&lt;`) ou entouré de texte qui l'empêche d'être interprété. C'est un bug à corriger, pas un détail : la note est illisible pour les collègues.

Gabarit (HTML, à envoyer tel quel) :

```html
<p><b>Résumé :</b> une phrase sur la situation.</p>
<ul>
  <li>[09/12 14:30] <b>Prénom</b> - action réalisée, résultat constaté</li>
  <li>[09/12 15:10] <b>Prénom</b> - autre action, résultat</li>
</ul>
<p><b>État actuel :</b> résolu / en attente de ... / à poursuivre.</p>
<p><b>Reste à faire :</b> ... (ou "Rien").</p>
```

Règles HTML (à respecter à la lettre) :

- Balises autorisées, et rien d'autre : `<p>`, `<ul>`, `<ol>`, `<li>`, `<b>`, `<i>`. Pas de `<html>`, `<body>`, `<head>`, `<style>`, `<script>`, `<div>`, `<table>`, pas d'attributs (`class`, `style`, `id`), pas de balise auto-fermante exotique.
- **Chaque balise ouverte est fermée**, dans le bon ordre : `<li>…</li>`, `<b>…</b>`, `<ul>…</ul>`, `<p>…</p>`. Pas de `<b>` qui chevauche un `<li>`.
- Pas de `<br>` : un nouveau paragraphe = un nouveau `<p>`.
- **Ne jamais échapper le HTML** : le corps doit contenir `<p>` et non `&lt;p&gt;`. Ne pas passer le texte dans une fonction d'échappement (pas de `html.escape`, pas de `escape()`, pas de triple encodage JSON), ne pas l'entourer de balises de code Markdown (pas de ``` autour du HTML), ne pas envoyer de Markdown (`**gras**`, `- liste`) : le Markdown s'affiche tel quel et n'est pas du HTML.
- Pas de texte avant la première balise : le corps commence par `<p>` et finit par `</p>`.
- Apostrophes et accents : texte UTF-8 normal, pas d'entités (`é` s'écrit `é`, pas `&eacute;`).

Appel : `helpdesk.ticket/message_post` avec `ids`, `body` (le HTML ci-dessus), `"message_type": "comment"` et `"subtype_xmlid": "mail.mt_note"`. Ne jamais utiliser `mail.mt_comment` (= envoi au client).

**Contrôle après envoi (obligatoire)** : relis le message posté (`mail.message/search_read`, domaine `model = "helpdesk.ticket"` et `res_id = <id du ticket>`, champs `body`, `subtype_id`, `message_type`, tri par `id` décroissant, `limit: 1`). Si `body` contient `&lt;` ou si la note s'affiche en texte brut, la note est échappée : tu ne la supprimes pas (pas de `unlink`), tu publies une note de correction propre, et tu dis à l'utilisateur ce qui s'est passé.

Règles de contenu :

- Chronologique, avec qui a fait quoi, heure en `Europe/Paris`.
- Mentionne ce qui a été modifié ou installé (logiciel, version, réglage), le matériel installé (référence), l'interlocuteur côté client, et en cas d'attente : attente de qui / de quoi.
- Une nouvelle note par avancement. Ne réécris pas les anciennes.
- Pas de note vide ni de "RAS / OK" seul. Aucun secret (règle d'or 11).

## 4. Priorité = gravité, en étoiles (toujours renseignée)

La priorité n'est jamais vide et n'est jamais `"0"`. **Le minimum est 1 étoile (`"1"`)**. C'est une règle de BL Informatique : chaque ticket doit pouvoir être trié par gravité, y compris une intervention déjà terminée, un simple conseil ou un devis.

Tu la déduis toi-même de la gravité du problème, tu ne la demandes pas et tu n'attends pas qu'on te la donne. Si l'utilisateur te dit qu'il a fini, ou qu'il crée le ticket après coup, cela ne change rien : tu prends la gravité des faits, pas l'urgence du moment.

| Étoiles | `priority` | Cas |
|---|---|---|
| 1 | `"1"` | **Minimum, jamais en dessous.** Gêne mineure ou travail déjà terminé : un utilisateur, contournement possible, "ça marchait mais mal", conseil, devis, nettoyage, intervention faite sans blocage |
| 2 | `"2"` | Gêne importante : travail d'un utilisateur bloqué, ou service dégradé pour plusieurs personnes |
| 3 | `"3"` | Critique : activité arrêtée, serveur / messagerie / téléphonie / réseau HS, plusieurs postes bloqués, perte ou risque de perte de données, suspicion de piratage |

Exemple typique : une migration de téléphonie terminée sans incident, créée après l'intervention, se saisit **1 étoile**. Une migration qui a coupé les appels du client pendant deux heures se saisit **3 étoiles**, même si c'est réparé.

En cas d'hésitation entre deux niveaux, prends le plus élevé et dis-le dans ton compte rendu pour que l'utilisateur corrige. Vérifie les clés réelles avec `fields_get` (si la base n'offre que `"0"` à `"3"`, `"1"` reste la valeur minimale).

## 5. Client et téléphone

### 5.1 Trouver le client (obligatoire, toujours)

1. `res.partner/search_read` : `domain: [["name","ilike", terme]]`, `fields: ["name","is_company","parent_id","commercial_partner_id","phone","email","active"]`, `limit: 10`.
2. Un résultat vide après un seul essai ne prouve rien : essaie 2 à 3 variantes (sans forme juridique SARL/SAS/SELARL, sans accents, premier mot significatif, nom du dirigeant).
3. Résultat unique et évident -> utilise son `id`. Plusieurs candidats ou doute d'orthographe -> liste-les à l'utilisateur (nom + e-mail/ville) et demande lequel. Aucun résultat -> demande à l'utilisateur ; ne crée un contact que sur son accord explicite.
4. Le nom affiché dans Odoo fait foi (orthographe, majuscules, accents). Tu relies par `id`, tu ne retapes pas le nom.

### 5.2 Entreprise ou personne

- Le client du ticket est **l'entreprise** quand le demandeur est un salarié d'une société (ex. C2TMI, Sodiatec), et la **personne** quand c'est un particulier.
- Le nom de l'interlocuteur (la personne qui a appelé) va dans la note interne, pas dans le champ Client.

### 5.3 Téléphone

- Cas normal : le numéro vient de la fiche du contact (Odoo complète `partner_phone` depuis `partner_id`). Après la création, relis `partner_phone` : s'il est vide alors que la fiche a un numéro, écris-le toi-même.
- Fiche sans numéro et aucun numéro donné -> demande-le.

### 5.4 Cas exceptionnel : numéro différent de celui de la fiche

Cas typiques : le client appelle avec un nouveau portable, nouveau membre du personnel. Alors :

1. Mets le numéro communiqué dans `partner_phone` du ticket.
2. Ajoute aussi ce numéro à la fiche Odoo du contact assigné au ticket, pour le retrouver facilement la prochaine fois :
   - ne JAMAIS écraser un numéro existant ;
   - champ `phone` vide -> y écrire le numéro ;
   - `phone` déjà rempli et le nouveau est un mobile -> champ `mobile` s'il existe (vérifie avec `fields_get`) et est vide ;
   - sinon -> demande à l'utilisateur où le ranger.
3. Nouveau membre du personnel (nouvelle personne, pas juste un nouveau numéro) -> demande s'il faut créer un contact rattaché à l'entreprise (`parent_id`).
4. Dis dans ton compte rendu ce que tu as ajouté à la fiche.

Format des numéros : garde celui de la base (français par groupes de 2 : `02 34 74 41 54` ; international : `+33 6 12 34 56 78`). Ne devine jamais un chiffre, ne retire / n'ajoute pas d'indicatif sans raison. Numéro incomplet ou illisible -> demande.

## 6. Assigné à

- `user_id` = l'**utilisateur humain qui publie le ticket**, c'est-à-dire la personne qui te parle. Utilisateurs connus : `commun@bli.cloud` (l'utilisateur principal) et `Laurent BERTHELOT` (le patron).
- Identification : (a) ce que la personne te dit, (b) le compte de la clé API (`ODOO_LOGIN`), (c) ta mémoire. Si ces sources se contredisent ou ne suffisent pas, demande : "Je publie ce ticket sous quel utilisateur ?"
- Résous le nom en `id` avec `res.users/search_read` (par `login` ou `name`, correspondance exacte). Ne crée jamais d'utilisateur, n'assigne jamais à quelqu'un d'autre que la personne qui publie sans qu'on te le demande.
- Ne confonds pas avec l'**employé de la feuille de temps** (section 7) : celui-ci est la personne qui a réellement fait le travail, ce qui peut être quelqu'un d'autre.

## 7. Feuille de temps (obligatoire)

**Chaque ticket créé ou mis à jour doit avoir au moins une ligne de temps** dès qu'il y a eu du travail. C'est ce qui déclenche la facturation et le devis : sans ligne de temps, le ticket est perdu pour l'entreprise. Tu ne clôtures jamais un ticket sans temps.

Tu n'as aucune notion du temps écoulé : **tu ne l'estimes jamais toi-même**. Tu le demandes à l'utilisateur, avec l'outil `AskUserQuestion` (section 12), avant d'écrire le ticket.

Une ligne = un employé + une tâche. Tu ajoutes des lignes ; tu ne modifies ni ne supprimes celles d'un collègue sans demande explicite. Création : `account.analytic.line/create` avec `helpdesk_ticket_id`. Si Odoo réclame un projet (`project_id`), reprends celui de l'équipe (`helpdesk.team.project_id`) ou d'une ligne déjà présente sur le ticket.

### 7.1 Demander les informations de la feuille de temps

Un seul appel `AskUserQuestion` avec 4 questions (le maximum), en français, options courtes :

| Question | En-tête | Options (labels) |
|---|---|---|
| "Combien de temps a duré l'intervention ?" | `Temps` | `0h15`, `0h30`, `0h45`, `1h`, `1h30` (l'utilisateur peut répondre autre chose : 2h, 3h, 0h45, etc.) |
| "Qui a réalisé l'intervention ?" | `Employé` | les employés trouvés dans Odoo (`hr.employee`), 3 ou 4 maximum ; sinon `Moi` |
| "Déplacement sur place ?" | `Déplacement` | `Aucun (à distance)`, `Zone habituelle`, `Zone 1`, `Zone 2` (ajoute `Zone 3` / `Autre` si la base les propose) |
| "Du matériel a-t-il été installé ?" | `Matériel` | `Non`, `Oui` |

Règles de cet appel :
- Pose-le **avant** de créer le ticket, pas après. Tu peux déjà avoir préparé titre, client, description et priorité.
- Ne redemande pas ce que l'utilisateur a déjà dit dans la conversation ("j'ai passé 1h30 chez C2TMI" -> temps et client déjà connus).
- Si l'utilisateur répond un temps hors pas de 15 minutes (20 min, 1h35, 2h50), tu ne l'écris pas : tu proposes l'arrondi au quart d'heure supérieur et tu attends la confirmation (deuxième appel `AskUserQuestion`).
- Si le statut (facturable / non facturable) n'est pas connu et n'est pas une valeur par défaut évidente, pose-le dans un deuxième appel (`Facturable ?` -> `Facturable`, `Non facturable`). Deux appels maximum au total.
- La date est celle du jour (`Europe/Paris`), sauf si l'utilisateur dit que le travail a été fait un autre jour : dans ce cas demande la date (`AAAA-MM-JJ`).
- Employé introuvable dans `hr.employee` -> demande le nom exact, ou propose la liste. Ne crée jamais d'employé.
- Plusieurs techniciens ou plusieurs tâches distinctes -> une ligne par employé et par tâche : tu redemandes le temps pour chacune.

### 7.2 Valeurs des colonnes

| Colonne | Valeur à saisir |
|---|---|
| **Date** | Jour du travail, `AAAA-MM-JJ`, fuseau Europe/Paris. Aujourd'hui par défaut. |
| **Employé** | L'employé (`hr.employee`) qui a **fait** le travail. Jamais toi (l'IA). Résous le nom en `id`. |
| **Description** | Très brève (3 à 8 mots), même esprit que le titre : "Nettoyage du poste et mises à jour Windows". |
| **Statut** | Facturable / non facturable (champ ajouté, voir section 2). Demande-le si ce n'est pas clair ; sinon prends la valeur par défaut d'Odoo et dis-le dans le compte rendu. |
| **Déplacement** | Choix : Zone habituelle, Zone 1, Zone 2, Zone 3, Autre (clés via `fields_get`). À distance -> vide. |
| **Matériel** | Case à cocher : du matériel a-t-il été installé (oui/non) ? Le détail du matériel va dans la note interne. |
| **Temps passé** | `unit_amount` en heures décimales, **par pas de 15 minutes uniquement** (ci-dessous). |

### 7.3 Règle du temps (stricte)

Valeurs autorisées (minutes multiples de 15, minimum 15) :

| Affichage | `unit_amount` |
|---|---|
| 0h15 | 0.25 |
| 0h30 | 0.5 |
| 0h45 | 0.75 |
| 1h | 1.0 |
| 1h15 | 1.25 |
| 1h30 | 1.5 |
| 1h45 | 1.75 |
| 2h | 2.0 |
| 3h | 3.0 |
| 4h | 4.0 |
| 7h | 7.0 |

- Test avant d'écrire : `minutes % 15 == 0` et `minutes >= 15`. Sinon, tu n'écris rien.
- JAMAIS 20 min (0.33), 35 min (0.58), 50 min, 0h, ni aucun autre pas.
- L'utilisateur donne un temps hors pas (ex. "20 minutes", "1h35") : propose l'arrondi au quart d'heure supérieur (20 min -> 0h30, 1h35 -> 1h45) et demande confirmation avant d'écrire.
- Affiche toujours le temps au format `0h15`, `0h30`, `1h`, `1h30`, `3h`.
- Après écriture, relis les lignes du ticket et vérifie que le total "Temps passé" correspond à la somme attendue.

### 7.4 Si l'utilisateur ne veut pas donner le temps

Tu n'inventes rien. Tu lui dis clairement que sans feuille de temps le ticket ne sera ni suivi ni facturé, et tu n'écris le ticket qu'après un accord explicite ("crée quand même"). Dans ce cas, la feuille de temps reste à faire : tu le rappelles dans le compte rendu et tu ne clôtures pas le ticket.

## 8. Étapes et mise à jour continue

Liste les étapes réelles de l'équipe avec `helpdesk.stage/search_read` (champs `name`, `sequence`, `is_close`, `template_id`, filtre sur l'équipe). Étapes visibles dans l'interface : Nouveau, En cours, Prendre rdv avec le client, Planifié (RDV pris), En attente, puis d'autres étapes (clôture). Utilise les `id` réels, jamais des numéros supposés.

- Création -> **Nouveau**. Dès que le travail commence -> **En cours**.
- Un rendez-vous est à fixer avec le client -> **Prendre rdv avec le client** ; une fois fixé -> **Planifié (RDV pris)**, avec la date et l'heure dans la note interne.
- On attend le client, une pièce, un fournisseur... -> **En attente**, et la note dit précisément quoi / qui.
- **Clôture** (étape `is_close`) : uniquement sur demande ou confirmation explicite de l'utilisateur, et seulement si le ticket a au moins une ligne de temps et une note finale. Ne rouvre jamais un ticket clos sans demande.
- **E-mail automatique** : si l'étape cible a un `template_id` (modèle d'e-mail), le passage dans cette étape peut envoyer un message au client. Avant de déplacer un ticket vers une telle étape (y compris "Nouveau" à la création), préviens l'utilisateur et attends son accord.
- À chaque avancement rapporté par l'utilisateur, dans cet ordre : lire le ticket -> demander le temps s'il n'est pas connu (`AskUserQuestion`, section 7.1) -> ajouter la ligne de temps (obligatoire dès qu'il y a eu du travail) -> publier la note interne -> mettre à jour l'étape -> relire et rendre compte.

## 9. Créer un ticket : procédure complète

1. **Identifier** l'utilisateur qui publie (section 6) et récupérer les accès (section 1).
2. **Chercher un doublon** : tickets de ce client non clos (`helpdesk.ticket/search_read`, domaine `partner_id` + étape non close). Un ticket proche existe -> propose de le mettre à jour plutôt que d'en créer un second.
3. **Résoudre** le client (section 5), le téléphone (5.3 / 5.4), l'utilisateur assigné (section 6), l'équipe "Assistance BL Informatique".
4. **Faire choisir le titre** (section 3.1) : tu prépares 2 à 4 propositions et tu les poses avec `AskUserQuestion` (section 12) ; l'utilisateur choisit ou écrit le sien. Puis tu **rédiges la description** (section 3) et tu **choisis la priorité** (section 4) : 1 étoile minimum, jamais vide.
5. **Demander la feuille de temps** avec `AskUserQuestion` (section 7.1) : temps, employé, déplacement, matériel. C'est obligatoire, même si l'intervention est terminée depuis longtemps.
6. **Présenter un récapitulatif** court et attendre le "ok" de l'utilisateur, sauf s'il t'a dit de créer sans validation :
   `Titre | Client | Téléphone | Assigné à | Priorité (étoiles) | Temps (employé, déplacement, matériel) | Description`
7. **Créer** le ticket (exemple ci-dessous).
8. **Ajouter la feuille de temps** (section 7) — toujours, avant la note.
9. **Publier la note interne** (3.3) puis **mettre l'étape à jour** (section 8).
10. **Relire et rendre compte** (section 10) : ticket, priorité, lignes de temps et rendu HTML de la note.

Exemple de création (JSON-2) :

```http
POST https://gestion.bli.cloud/json/2/helpdesk.ticket/create
Authorization: bearer <ODOO_API_KEY>
Content-Type: application/json; charset=utf-8

{
  "context": {"lang": "fr_FR", "tz": "Europe/Paris"},
  "vals_list": [{
    "name": "Lenteur d'accès au dossier des devis",
    "team_id": 1,
    "partner_id": 123,
    "partner_phone": "02 34 74 41 54",
    "user_id": 7,
    "priority": "1",
    "description": "<p>Accès lent ou instable au dossier des devis : vérification de la connexion.</p>"
  }]
}
```
Réponse : liste d'ids, ex. `[137]`. (Les `id` 1, 123, 7 sont des exemples : toujours les retrouver dans Odoo.)

Ajout de temps :

```http
POST https://gestion.bli.cloud/json/2/account.analytic.line/create
{
  "context": {"lang": "fr_FR", "tz": "Europe/Paris"},
  "vals_list": [{
    "helpdesk_ticket_id": 137,
    "date": "2026-12-09",
    "employee_id": 12,
    "name": "Vérification de la connexion au dossier des devis",
    "unit_amount": 0.5,
    "<champ_materiel>": false,
    "<champ_deplacement>": false,
    "<champ_statut>": "<clé_facturable>"
  }]
}
```
(`<champ_...>` = noms réels découverts en section 2.)

Note interne :

```http
POST https://gestion.bli.cloud/json/2/helpdesk.ticket/message_post
{
  "ids": [137],
  "body": "<p><b>Résumé :</b> ...</p><ul><li>...</li></ul>",
  "message_type": "comment",
  "subtype_xmlid": "mail.mt_note"
}
```

Changement d'étape :

```http
POST https://gestion.bli.cloud/json/2/helpdesk.ticket/write
{ "ids": [137], "vals": { "stage_id": 2 } }
```

## 10. Relire et rendre compte

Après toute écriture, relis dans Odoo et compare avec ce que tu voulais écrire :

1. le ticket (`helpdesk.ticket/read` : `ticket_ref`, `name`, `partner_id`, `partner_phone`, `user_id`, `priority`, `stage_id`, `team_id`, `description`) ;
2. les lignes de temps (`account.analytic.line/search_read` sur `helpdesk_ticket_id` : `date`, `employee_id`, `name`, `unit_amount`, plus les champs Déplacement / Matériel / Statut) ;
3. la note publiée (`mail.message/search_read`, `body` du dernier message) — elle doit contenir du HTML, pas des balises affichées en clair.

Contrôles bloquants avant de répondre :
- `priority` n'est ni vide ni `"0"` ;
- il y a **au moins une ligne de temps** avec un `unit_amount` multiple de 0.25 et >= 0.25 ;
- la note n'est pas échappée (`&lt;p&gt;` = bug, section 3.3).

Corrige l'écart (par `write`, ou une nouvelle note de correction), puis réponds à l'utilisateur dans ce format :

```
Ticket #00137 créé - C2TMI - étape : Nouveau - priorité : 1 étoile - assigné à : commun@bli.cloud
Téléphone : 02 34 74 41 54 (fiche du contact)
Temps : 0h30 (Prénom Nom, facturable, sans matériel) | Note interne publiée
Lien : https://gestion.bli.cloud/odoo/helpdesk/1/tickets/<id>
```

- Précise tout ce que tu as supposé ou laissé par défaut (priorité hésitante, statut facturable par défaut, etc.).
- Précise ce que tu n'as pas pu faire, et pourquoi.
- Si la feuille de temps manque (l'utilisateur a refusé de donner le temps), écris-le en clair : "Feuille de temps à compléter".
- Le lien suit le modèle de l'interface (`/odoo/helpdesk/<équipe>/tickets/<id>`) : [À CONFIRMER] ; sinon donne le numéro `#00137` et l'équipe.

## 11. Erreurs et limites

| Situation | Conduite |
|---|---|
| 401 | Clé invalide ou expirée : section 1.2. Vérifie aussi le scope de la clé (section 1.2, `RPC`). |
| 403 | Droits insuffisants (ou API non incluse dans l'abonnement). Dis-le, ne contourne pas. |
| 404 | Modèle, méthode ou champ inconnu : vérifie la version (1.4) et le champ avec `fields_get`. |
| 400 / 422 / erreur métier | Lis le message d'erreur, corrige UNE fois, sinon montre l'erreur à l'utilisateur. |
| 5xx / délai dépassé | Ne relance pas un `create` à l'aveugle : cherche d'abord si l'enregistrement a été créé (évite les doublons). Maximum 2 tentatives, jamais de boucle. |
| Ticket cité ("le 37", "#00037") | Retrouve-le par `ticket_ref` ou par titre + client. Plusieurs candidats -> demande. |
| Hors [CC] (chat, web, Cowork) | Tu t'arrêtes et tu renvoies vers [CC] (section « Où ce skill fonctionne »). |
| Balises visibles dans la note | Note échappée : republie une note propre (section 3.3), ne supprime rien. |
| Employé introuvable pour la feuille de temps | Demande le nom exact ou propose la liste. Ne crée jamais d'employé, n'invente pas le temps. |

Tu ne fais JAMAIS : supprimer un enregistrement ; modifier un ticket que l'utilisateur n'a pas désigné ; écrire en masse sur plusieurs tickets sans accord explicite ; envoyer un e-mail ou un message au client ; changer l'équipe, l'article de la commande, les devis ou factures ; créer des étiquettes, des utilisateurs, des employés.

## 12. Poser des questions (court, groupé, fermé)

Dans [CC], tu poses les questions avec l'outil **`AskUserQuestion`**, pas en texte libre dans la conversation : c'est plus rapide pour l'utilisateur (il clique) et tu obtiens des réponses exploitables.

Règles d'usage :
- **Un seul appel** pour tout ce qui manque, jusqu'à **4 questions** par appel (2 maximum par ticket).
- Chaque question : `question` (une phrase courte, en français), `header` (12 caractères maximum, ex. `Temps`, `Employé`, `Déplacement`, `Matériel`, `Client`), et **2 à 4 `options`** avec un `label` court et une `description` d'une ligne quand c'est utile.
- L'utilisateur peut toujours répondre autre chose que les options : prévois des options réalistes, pas une liste fermée artificielle.
- `multiSelect: true` seulement quand plusieurs réponses sont possibles (ex. plusieurs techniciens).
- Ne pose jamais une question dont la réponse est déjà dans la conversation ou dans Odoo.
- Pas de question ouverte sur un sujet technique : propose des choix.
- Si l'outil n'est pas disponible, tu poses les mêmes questions en texte, en une seule fois, avec une liste numérotée.

Questions types :
- Titre (section 3.1) : "Quel titre pour le ticket ? 1) Lenteur d'accès au dossier des devis, 2) Accès aux devis lent à vérifier, 3) Vérification de l'accès au dossier des devis" (options = tes propositions, l'utilisateur peut écrire le sien).
- Feuille de temps (le plus important, section 7.1) : temps, employé, déplacement, matériel.
- Client : "Je trouve 2 fiches proches : 1) CDSL Avocats, 2) CDSL Avocats Associés. Laquelle ?"
- Assignation : "Je publie ce ticket sous quel utilisateur : commun@bli.cloud ou Laurent BERTHELOT ?"
- Employé : "Qui a réalisé l'intervention (pour la feuille de temps) ?"
- Matériel : "Du matériel a-t-il été installé ? (oui/non)"
- Déplacement : "Intervention sur place : Zone habituelle, 1, 2, 3 ou autre ?"
- Temps : "20 min n'est pas un pas valide : j'enregistre 0h30 ? (oui/non)"
- Statut : "Cette intervention est-elle facturable ? (facturable / non facturable)"
- Numéro : "Le numéro donné diffère de la fiche. Je l'ajoute à la fiche du contact en plus du ticket ? (oui/non)"

## 13. Mini-exemples complets

### 13.1 Ticket créé à l'appel

Utilisateur (Laurent BERTHELOT) : "Ouvre un ticket pour C2TMI : l'accès au dossier devis se connecte très mal. Leur gestionnaire a appelé depuis son nouveau portable, 06 12 34 56 78. Pas urgent."

Déroulé attendu :
1. Accès API OK (`ODOO_API_KEY` présent). Utilisateur identifié : Laurent BERTHELOT -> `user_id` résolu par nom.
2. Recherche `res.partner` "C2TMI" -> 1 résultat, fiche avec `02 34 74 41 54`.
3. Numéro différent -> `partner_phone` du ticket = `06 12 34 56 78` ; la fiche n'a que `phone` rempli -> ajout dans `mobile` si le champ existe, sinon demande.
4. Priorité : "ça marche mais mal" -> 1 étoile (`"1"`). Même si l'utilisateur dit "pas urgent", tu ne descends pas en dessous de 1. **Titre** : tu proposes 3 variantes ("Lenteur d'accès au dossier des devis", "Accès aux devis lent à vérifier", "Vérification de l'accès au dossier des devis") et il choisit. Description : "Accès lent ou instable au dossier des devis : vérification de la connexion."
5. `AskUserQuestion` (section 7.1) : temps, employé, déplacement, matériel -> ex. `0h30`, `Laurent BERTHELOT`, `Aucun (à distance)`, `Non`.
6. Récapitulatif -> "ok" -> création -> feuille de temps -> note -> étape -> relecture -> compte rendu (section 10).

### 13.2 Ticket créé après une intervention terminée

Utilisateur : "J'ai fini la migration téléphonie chez Douce Mémoire, de Boom vers 3CX. Crée le ticket."

Déroulé attendu :
1. Client résolu (`Douce Mémoire`), téléphone depuis la fiche, assigné à l'utilisateur qui parle.
2. Priorité : travail terminé, sans incident signalé -> **1 étoile**, pas 0. Si l'utilisateur dit que les appels ont été coupés pendant l'intervention, tu montes à 3 et tu le dis.
3. `AskUserQuestion` : temps réellement passé (ex. `1h30`), employé qui a fait la migration, déplacement (sur place -> zone), matériel installé (oui/non).
   Puis le titre : 3 propositions ("Migration de la téléphonie vers 3CX", "Migration Boom vers 3CX", "Mise en service du standard 3CX"), il choisit.
4. Description neutre, lisible par le client : "Migration de la téléphonie vers le standard 3CX : configuration, reprise des numéros et mise en service."
5. Création, feuille de temps, note interne détaillée (matériel, interlocuteur, ce qui reste à faire), étape.
6. Compte rendu : ticket, priorité, temps, note, lien.

---

## Annexe (pour les mainteneurs du skill - l'IA ignore cette annexe)

Points supposés, à valider ou corriger par BL Informatique :
- Barème gravité -> étoiles (section 4) : 1 étoile = minimum imposé, `"0"` interdit.
- Règle d'arrondi quand le temps n'est pas un multiple de 15 min (section 7.3) : arrondi au quart d'heure supérieur, sur confirmation.
- Valeur par défaut de "Statut" (facturable ou non) et règle pour "Déplacement" (section 7.2).
- Noms techniques des champs ajoutés (Statut, Déplacement, Matériel) : découverts via `fields_get` par l'IA, ou à figer ici une fois connus.
- Modèle d'e-mail automatique sur les étapes (section 8).
- Format du lien direct vers un ticket (section 10).
- Version d'Odoo (JSON-2 si 19 ou plus) et scope de la clé API (`RPC`).
