# Le prompt-installeur : ce que ça peut, et ce que ça ne peut pas

Idee de depart : `npx` pour les agents de code, et un **prompt** pour Claude Desktop
pour qu'il s'installe tout seul. C'est jouable, mais pas partout de la meme facon.

| Surface | Le prompt peut-il installer ? | Resultat |
|---|---|---|
| Claude Code (terminal) | oui, il execute les commandes `claude plugin …` | 0 clic, recharger la session |
| Onglet Code de l'app | oui, meme chose (c'est Claude Code) | 0 clic |
| OMP, Codex, Cursor, Gemini CLI… | oui, il execute `npx skills add …` | 0 clic |
| Chat de l'app Claude | **non** : rien n'ecrit dans le compte | au mieux 1 clic (`.skill` + « Save skill ») |
| Cowork | **non** : il charge les skills du **compte**, pas `~/.claude/skills` | marketplace ou fichier, 2 clics |

Pourquoi le chat ne peut pas : le compte ne s'ecrit que par l'interface
(Customize → Skills/Plugins : upload d'un ZIP, d'un `.skill` ou d'un `.md`, ou
`Add marketplace`). Il n'y a pas de commande qui ajoute un skill au compte depuis
la conversation. `npx skills` ecrit sur le **disque** (`~/.claude/skills`,
`~/.agents/skills`), et le chat ne lit pas le disque.

## 1. Prompt pour Claude Code / onglet Code (0 clic)

```
Installe le plugin interne BL Informatique :
1. `claude plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git`
2. `claude plugin install skills@bli-skills --scope user --yes`
3. `claude plugin list` : verifie que skills@bli-skills est enabled et que
   l'inventaire contient odoo-assistance-tickets.
Puis dis-moi de lancer /reload-plugins (ou de redemarrer la session).
```

Variante sans plugin (dossiers de skills) :

```
Execute `DISABLE_TELEMETRY=1 npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y --copy`
puis `npx skills list -g` et confirme que odoo-assistance-tickets est installe.
```

## 2. Prompt pour OMP / Codex / Cursor / Gemini CLI (0 clic)

```
Execute `npx skills add https://git.pandem.fr/outage.sh/Skills.git -g -y --copy`,
puis `npx skills list -g`. Confirme que le skill odoo-assistance-tickets apparait.
```

OMP peut aussi passer par son marketplace :
`omp plugin marketplace add https://git.pandem.fr/outage.sh/Skills.git`
puis `omp plugin install skills@bli-skills`.

## 3. Prompt pour le chat de l'app Claude (1 clic, pas 0)

Le mecanisme : Claude lit le `SKILL.md`, fabrique un fichier `.skill`, et la carte
du fichier porte un bouton **Save skill** (1 clic, le skill va dans le compte).
Il faut que Claude puisse lire le fichier : URL **publique**, ou contenu colle.

Depot public / miroir public :

```
Installe ce skill : https://git.pandem.fr/outage.sh/Skills/raw/branch/main/skills/odoo-assistance-tickets/SKILL.md
Lis-le, puis cree un fichier .skill que je peux enregistrer dans mon compte.
Dis-moi quand le bouton Save skill est pret.
```

Depot prive : ne pas coller de token dans le chat. Coller le contenu :

```
Voici le SKILL.md de mon entreprise. Cree un fichier .skill que je peux enregistrer,
sans le modifier : <coller le contenu>
```

Ce que ca ne fait pas : pas de mise a jour automatique ensuite, et il faut refaire
le prompt a chaque nouvelle version.

## 4. Prompt pour Cowork (2 clics)

Cowork charge les skills **du compte** : le prompt ne peut que guider, pas installer.

```
Pour installer le plugin interne BL Informatique :
Customize → Plugins → Add → Add marketplace → outage.sh/Skills, puis installe `skills`,
puis active Sync automatically.
Verifie ensuite dans Customize > Plugins que le plugin `skills` est installe et
que ses skills sont listes.
```

## Regles

- Jamais de token Forgejo dans un prompt ou un chat : il finit dans l'historique.
  Pour un depot prive, coller le contenu du `SKILL.md`, ou passer par un miroir
  lisible par les clients (GitHub prive + Claude GitHub App).
- Le prompt n'est pas une installation : c'est une aide a un clic. La seule
  installation sans clic pour le chat/Cowork reste le marketplace du compte.
- Un prompt qui « installe tout seul » n'existe donc que la ou il y a un shell :
  Claude Code, onglet Code, OMP, Codex, Cursor.
- `npx` exige Node >= 22.20 ; sur Windows, `--copy` si les symlinks echouent.
