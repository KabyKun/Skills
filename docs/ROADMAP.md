# Feuille de route : un skill par action Odoo

Objectif : un dépôt, une installation, plusieurs skills. Chaque catégorie d'action a son
propre skill, et tous vivent dans `skills/` (donc dans le plugin `skills`, installé d'un coup).

## Principe

- **Un skill = une action** : tickets d'assistance, facturation, planning, déplacement…
  Pas de skill fourre-tout, pas de skill qui fait « un peu de tout ».
- Le skill **tickets** (`skills/odoo-assistance-tickets/`) est la référence en production :
  **on n'y touche pas**.
- Chaque nouveau skill est créé depuis le gabarit :
  ```
  ./scripts/new-skill.sh facturation
  ```
  Il copie `template/SKILL.md` et le socle `template/references/odoo-base.md`
  (identifiants, protocole, `AskUserQuestion`, HTML, secrets). Le socle est copié dans
  chaque skill pour qu'un skill installé seul reste complet.
- Un skill est autonome : `npx skills add <repo> --skill facturation` doit suffire,
  sans fichier partagé à côté.
- Le nom du dossier = `name` du frontmatter (minuscules, tirets), sinon l'upload Claude
  échoue et OMP nomme le skill d'après le dossier.

## Skills prévus

| Skill | État | Modèles Odoo | Décisions prises |
|---|---|---|---|
| `odoo-assistance-tickets` | en production, ne pas toucher | `helpdesk.ticket`, `account.analytic.line`, `mail.message` | — |
| `odoo-facturation` | créé (v0.5.0) | `account.analytic.line`, `sale.order`, `sale.order.line`, `account.move`, `sale.advance.payment.inv`, `purchase.order`, `planning.slot` | base = feuilles de temps via `so_line` ; récap de fin de mois puis factures en brouillon après accord ; matériel = bon de commande brouillon seulement ; les heures planifiées ne se facturent pas ; jamais de validation ni d'envoi |
| `odoo-planning` | à faire | `planning.slot`, `planning.plan`, `resource.resource` | les heures planifiées ne sont pas facturées (décidé) ; reste : qui planifie qui, quels créneaux, absences |
| `odoo-deplacement` | à faire | zones et frais (champs `x_...` de la feuille de temps) | reste : barème des zones, frais, notes de frais, matériel |

## À remplir quand le contexte arrive

Pour chaque skill, avant d'écrire le SKILL.md :

1. **Objet** : quelles actions exactement, et ce que le skill ne fait pas.
2. **Modèles et champs** : modèles Odoo, champs techniques, champs ajoutés par BL (`x_...`)
   à découvrir avec `fields_get`.
3. **Règles** : ce qui est obligatoire, ce qui est interdit, ce qui se demande.
4. **Questions** : les informations à demander avec `AskUserQuestion` (temps, employé,
   zone, matériel, statut…), et leurs options.
5. **Conséquences** : ce qui part chez le client, ce qui part en facturation, ce qui se
   voit dans le travail d'un collègue.

## Ordre de travail proposé

1. Stabiliser les tickets (en cours).
2. Facturation : la plus sensible (devis, factures, avoirs).
3. Planning : créneaux et ressources.
4. Déplacement : zones, frais, matériel.

## Rappels

- Aucune action destructive (`unlink`), aucun secret, aucune validation de document
  sans demande explicite.
- Chaque nouveau skill se teste sur un vrai cas avant publication, puis se publie avec
  `./scripts/release.sh <version>` (la version déclenche la mise à jour côté Claude).
