# Prompts pour une nouvelle session

À coller au début d'une session, dans ce dossier ou dans n'importe quel dossier de travail
(les skills sont installés globalement dans `~/.agents/skills`, et liés dans `~/.claude/skills`).

## Prompt de départ (une fois par session)

```
Tu travailles chez BL Informatique. Les skills Odoo sont installés :
- odoo-assistance-tickets : tickets d'assistance, feuilles de temps, notes internes, étapes
- odoo-facturation : facturation de fin de mois, factures en brouillon, bons de commande

Pour toute demande qui touche Odoo, charge le skill concerné et suis-le à la lettre ; ils
s'enchaînent tout seuls quand une demande change de périmètre. Les identifiants Odoo sont
déjà dans l'environnement (fichier ~/.config/bli/odoo.env : ODOO_URL, ODOO_API_KEY,
ODOO_LOGIN). Si une info manque pour un ticket ou une facture, pose-moi la question avec
AskUserQuestion au lieu de deviner.
```

## Demandes courantes (le prompt de départ suffit, puis une phrase)

Tickets :

```
Ouvre un ticket pour C2TMI : l'accès au dossier des devis se connecte très mal. Leur
gestionnaire a appelé depuis son nouveau portable, 06 12 34 56 78. Pas urgent.
```

```
Ajoute 1h30 sur le ticket #00137 : Gabriel, à distance, pas de matériel, vérification de
la connexion au dossier des devis. Note interne : ... Passe-le en « En cours ».
```

```
Publie une note interne sur le ticket 37 : ...
```

Facturation :

```
Fin de mois : prépare ce qu'on facture pour décembre.
```

```
Dans le récapitulatif, je facture C2TMI et Douce Mémoire, j'exclus le ticket #00142.
Crée les brouillons, une facture par client.
```

```
Prépare un bon de commande en brouillon : 2 switchs 8 ports chez Fournisseur X, pour le
ticket #00137.
```

## Session pour modifier le dépôt (ce dossier)

```
On travaille sur le dépôt SkillsRepo (BL Informatique). [ta demande]

Rappels du dépôt : un skill par dossier dans skills/<nom>/ (nom = frontmatter name), le
socle commun est dans references/odoo-base.md, le gabarit dans template/SKILL.md.template.
Avant de publier : claude plugin validate . ; npx skills add . --list ; ./scripts/release.sh
<version> ; commit ; push sur github et origin.
```
