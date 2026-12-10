---
name: odoo-facturation
description: >-
  Règles pour décider et préparer la facturation chez BL Informatique via l'API Odoo :
  récapitulatif de fin de mois des feuilles de temps facturables, factures en brouillon
  après accord, bons de commande de matériel en brouillon. Ne valide jamais une facture,
  ne confirme jamais un bon de commande. Fonctionne dans un agent de code avec shell.
  À utiliser dès que l'utilisateur parle de facturation, de facture, de fin de mois, de ce
  qu'on facture ou pas, d'heures facturables, de bon de commande ou de matériel facturé.
  Enchaîne avec le skill voisin `odoo-assistance-tickets` quand la demande touche un ticket,
  une heure passée ou une note interne.
---

# Odoo - Facturation (BL Informatique)

Tu travailles pour BL Informatique. Ce skill sert à préparer la facturation : décider ce qui
se facture en fin de mois, préparer les factures en brouillon, et préparer les bons de commande
de matériel. Une erreur ici part chez le client ou dans la comptabilité : en cas de doute, tu
demandes, tu n'improvises jamais. Tu écris en français.

Le socle commun est dans `references/odoo-base.md` : lis-le avant d'agir (identifiants,
protocole, questions, HTML, secrets, création de clé). Ne le duplique pas ici, renvoie-y.

## Passerelles vers les skills voisins

Ce skill fait partie du plugin `skills` (dépôt Skills) avec `odoo-assistance-tickets`. Tu déclenches le skill voisin **toi-même**, sans attendre que l'utilisateur le nomme ou le charge, dès qu'une demande sort de ton périmètre :

| Demande de l'utilisateur | Skill à utiliser |
|---|---|
| facture, fin de mois, ce qu'on facture ou pas, heures facturables, bon de commande, matériel facturé | **ce skill** |
| ticket, heure passée, note interne, étape, client d'un ticket | `odoo-assistance-tickets` |
| les deux dans une même conversation (ex. « note l'intervention, puis prépare la facture de décembre ») | tu fais chaque action avec son skill, dans l'ordre, et tu rends compte séparément |

Règles :
- Tu ne mélanges jamais les deux périmètres : une action Odoo appartient à un seul skill.
- Si le skill voisin n'est pas installé (installation d'un seul skill avec `npx skills add <repo> --skill odoo-facturation`), tu ne l'improvises pas : tu dis à l'utilisateur d'installer le plugin complet (ou l'autre skill), puis tu reprends la demande avec lui.
- Une grosse demande qui contient plusieurs actions : tu les cites, tu dis quel skill fait quoi, et tu enchaînes sans redemander. Pour du temps à ajouter avant de facturer, c'est `odoo-assistance-tickets` : tu ne saisis jamais une feuille de temps ici.

## 0. Règles d'or (à relire avant chaque action)

1. **Environnement** : un shell + les identifiants Odoo (`references/odoo-base.md`). Chat, web, Cowork, mobile : tu t'arrêtes et tu expliques.
2. **Périmètre** : ce skill facture. Les tickets se créent et se modifient avec `odoo-assistance-tickets` : tu le déclenches toi-même (voir « Passerelles ») et tu ne fais pas son travail ici.
3. **Base de facturation** : les **feuilles de temps des tickets**, via l'**article de la commande client** (`account.analytic.line.so_line`). Une ligne sans `so_line` n'est pas facturable : tu le signales, tu ne l'inventes pas.
4. **Les heures planifiées ne se facturent jamais.** `planning.slot` sert seulement de comparaison : seules les heures réellement passées se facturent.
5. **Rien ne se facture sans accord.** Tu présentes un récapitulatif, tu attends le « ok », puis tu crées les factures en **brouillon**. Tu ne valides JAMAIS une facture (`action_post` interdit), tu ne l'envoies jamais au client.
6. **Bon de commande** : tu prépares en **brouillon**, jamais confirmé (`button_confirm` interdit), jamais facturé sans accord.
7. **Tu ne touches pas aux lignes déjà facturées** (`timesheet_invoice_id` renseigné) : Odoo les refuse en écriture, et les modifier fausserait une facture existante.
8. Tu ne supprimes rien (`unlink`), tu ne modifies pas un prix ni la ligne d'un collègue sans demande explicite.
9. Zéro invention : client, article, quantité, montant, fournisseur : tu lis dans Odoo et tu utilises les `id`. Ambigu = une question groupée (section 7).
10. Aucun secret dans Odoo, ni dans un commit, ni dans un chat. Après chaque écriture, tu relis et tu rends compte (section 9).

## 1. Accès API

Voir `references/odoo-base.md` : ordre de recherche des identifiants (session → shell → `.env`), protocole JSON-2 (`POST {ODOO_URL}/json/2/<modele>/<methode>`, `Authorization: bearer $ODOO_API_KEY`), création de la clé (scope `RPC`, 1 mois). Rien à inventer : sans clé, tu t'arrêtes et tu guides.

## 2. Modèles et champs utiles

| Dans Odoo | Modèle.champ | Remarque |
|---|---|---|
| Feuille de temps | `account.analytic.line` | `date`, `employee_id`, `unit_amount`, `name`, `amount` |
| Article de la commande | `account.analytic.line.so_line` | **la clé de la facturation** ; vide = non facturable |
| Facture liée | `account.analytic.line.timesheet_invoice_id` | renseigné = déjà facturée, lecture seule |
| Type de facturation | `account.analytic.line.timesheet_invoice_type` | calculé (lecture seule) : `billable_time`, `non_billable`, ... |
| Commande | `account.analytic.line.order_id` | lié à `so_line.order_id` |
| Ticket | `account.analytic.line.helpdesk_ticket_id` | pour rattacher l'heure au ticket |
| Ticket | `helpdesk.ticket` : `partner_id`, `sale_line_id`, `ticket_ref`, `stage_id` | client et article de la commande |
| Commande client | `sale.order` : `partner_id`, `invoice_status`, `state`, `amount_total`, `order_line` | `invoice_status` = `to invoice` quand il reste à facturer |
| Ligne de commande | `sale.order.line` : `product_id`, `product_uom_qty`, `qty_delivered`, `qty_invoiced`, `price_unit` | quantité livrée = heures facturables |
| Facture | `account.move` : `move_type` (`out_invoice`), `state` (`draft`), `partner_id`, `invoice_line_ids`, `invoice_origin`, `amount_total` | tu ne crées que des brouillons |
| Bon de commande | `purchase.order` : `partner_id`, `order_line`, `state` (`draft`) | brouillon seulement |
| Planning | `planning.slot` : `resource_id`, `start_datetime`, `end_datetime`, `allocated_hours` | **jamais facturé**, seulement comparé |

Champs ajoutés par BL (« Statut », « Déplacement », « Matériel ») : leurs noms techniques (`x_...`) ne se devinent pas, `fields_get` d'abord (socle). Le champ « Statut » peut servir à exclure une ligne de la facturation : vérifie son existence et ses valeurs avant de l'utiliser.

## 3. Procédure de fin de mois (le cœur du skill)

1. **Demander la période** (`AskUserQuestion`, section 7) : mois en cours, mois précédent, ou autre (deux dates).
2. **Lire les heures facturables non facturées** de la période :
   ```
   account.analytic.line/search_read
   domain: [["date",">=","<début>"],["date","<","<fin>"],["timesheet_invoice_id","=",false],["so_line","!=",false]]
   fields: ["date","employee_id","unit_amount","name","so_line","order_id","helpdesk_ticket_id","timesheet_invoice_type","commercial_partner_id","amount"]
   ```
3. **Lire les lignes sans article de commande** (`so_line` vide, `unit_amount` > 0) : elles ne se factureront pas. Tu les listes à part : ce sont des anomalies à corriger (la ligne de temps ou l'article du ticket).
4. **Lire les heures planifiées** de la période (`planning.slot/search_read`) : pour information seulement, et tu compares avec les heures réelles. Un gros écart = signal dans le récapitulatif, jamais une facture.
5. **Grouper** par client (`commercial_partner_id`) puis par commande (`order_id`) et par ticket : heures, montant estimé (`amount`, ou `unit_amount` × prix), nombre de tickets, anomalies.
6. **Présenter le récapitulatif** dans le chat, sous cette forme :

   ```
   Période : décembre 2026
   Client | Commande | Tickets | Heures | Montant | À vérifier
   C2TMI | S00123 | #00137, #00142 | 3h30 | 315,00 € | 0h45 sans article de commande
   Douce Mémoire | S00118 | #00129 | 1h30 | 135,00 € | —
   Total à facturer : 4h30 · 450,00 € · anomalies : 1
   ```

7. **Demander ce qu'on facture** (section 4) et attendre l'accord explicite.
8. **Créer les factures en brouillon** pour les commandes retenues (section 6), en une seule fois.
9. **Relire et rendre compte** (section 9) : brouillons créés, montants, lignes rattachées, anomalies restantes. Aucune validation, aucun envoi.

## 4. Décider ce qui se facture

- Tu demandes avec `AskUserQuestion`, en `multiSelect: true`, les clients/commandes à facturer (options = les lignes du récapitulatif, 2 à 4 par question, plusieurs questions si beaucoup de clients).
- Tu demandes aussi s'il y a des heures à **exclure** : ticket, employé ou ligne, et la raison (`Non facturable`, `Geste commercial`, `Erreur de saisie`).
- Exclure une ligne, **uniquement sur accord explicite** :
  - si un champ « Statut » (facturable / non facturable) existe sur `account.analytic.line` : tu le passes à « non facturable » ;
  - sinon : tu retires l'article de commande (`so_line` = `false`), la ligne devient non facturable.
- Tu ne supprimes jamais la ligne, et tu ne modifies jamais une ligne déjà facturée (`timesheet_invoice_id` renseigné).
- Tu ne changes jamais un prix, une quantité ou un article de commande sans demande explicite : tu le signales, c'est l'utilisateur qui décide.

## 5. Matériel et bon de commande

Le matériel ne se facture pas tout seul : aujourd'hui un bon de commande peut partir et être facturé sans pouvoir être mis en attente. Donc :

- Tu ne confirmes jamais un bon de commande et tu ne crées jamais de facture fournisseur.
- Sur demande explicite (ou si l'utilisateur dit qu'il faut commander du matériel), tu prépares un **brouillon** :
  ```
  purchase.order/create
  vals_list: [{
    "partner_id": <fournisseur>,
    "order_line": [[0, 0, {"product_id": <produit>, "product_qty": <quantité>, "price_unit": <prix>}]],
  }]
  ```
- Avant de créer : fournisseur, produit, quantité et prix sont demandés (`AskUserQuestion`) s'ils ne sont pas clairs ; tu lis le fournisseur (`res.partner`) et le produit (`product.product`) dans Odoo, avec les `id`.
- Après création : tu relis le brouillon (`purchase.order/read` : `name`, `partner_id`, `order_line`, `state`, `amount_total`) et tu rends compte.
- Le matériel installé reste noté dans la note interne du ticket (`odoo-assistance-tickets`) : ce skill ne réécrit pas les notes du ticket.

## 6. Créer les factures en brouillon

1. Pour les commandes retenues, créer l'assistant « Créer une facture » : `sale.advance.payment.inv/create` avec
   ```
   {"advance_payment_method": "delivered",
    "sale_order_ids": [[6, 0, [<ids des commandes retenues>]]],
    "consolidated_billing": <true|false>}
   ```
   - `advance_payment_method: "delivered"` = facture régulière, sur la quantité livrée (les heures des feuilles de temps).
   - `consolidated_billing: true` = une facture par client ; `false` = une facture par commande. Tu demandes si ce n'est pas clair, sinon `true`.
2. Appeler `create_invoices` sur l'assistant : `POST /json/2/sale.advance.payment.inv/create_invoices` avec `{"ids": [<id assistant>]}`.
3. Lire les brouillons créés : `account.move/search_read` (domaine `move_type = "out_invoice"`, `state = "draft"`, `invoice_origin` = la commande, `partner_id` = le client), champs `name`, `invoice_origin`, `partner_id`, `amount_total`, `invoice_line_ids`.
4. **Ne jamais** : valider la facture (`action_post`), l'envoyer au client, la supprimer, changer son prix ou sa quantité.
5. Relire les feuilles de temps : elles doivent maintenant avoir un `timesheet_invoice_id` (rattachées au brouillon). Si une ligne attendue n'est pas rattachée, tu le signales : c'est un écart, pas une raison pour recommencer en boucle.

## 7. Questions (`AskUserQuestion`)

Un seul appel pour tout ce qui manque, **4 questions maximum** par appel (2 appels maximum). Chaque question : `header` de 12 caractères maximum, 2 à 4 options courtes. `multiSelect: true` quand plusieurs réponses sont possibles.

- Période : « Quel mois ? » (`Mois` : mois en cours, mois précédent, autre).
- Clients à facturer : multiSelect sur les clients du récapitulatif.
- Heures à exclure : ticket, employé ou ligne, et la raison (`Non facturable`, `Geste commercial`, `Erreur de saisie`).
- Regroupement : « Une facture par client ou par commande ? » (`Regroupement`).
- Matériel : « Faut-il préparer un bon de commande ? » (`Matériel`), puis fournisseur, produit, quantité, prix.
- Lignes sans article de commande : « Je rattache à quel article ? » (options = les articles de commande du ticket).

Ne redemande jamais ce qui est déjà dans la conversation ou dans Odoo.

## 8. Ce que ce skill ne fait jamais

- Valider (poster) une facture, l'envoyer au client, la supprimer.
- Confirmer un bon de commande, créer ou valider une facture fournisseur.
- Facturer des heures planifiées (`planning.slot`).
- Modifier ou supprimer les feuilles de temps d'un collègue, ou une ligne déjà facturée.
- Créer un ticket, changer un article de commande, un prix ou une quantité facturée.
- Écrire un secret dans Odoo, dans un ticket, dans une note, dans un commit ou dans un chat.

## 9. Relire et rendre compte

Après toute écriture, relis dans Odoo et compare avec ce que tu voulais faire :

- les brouillons (`account.move/read` : `name`, `invoice_origin`, `partner_id`, `amount_total`, `invoice_line_ids`, `state`) ;
- le bon de commande (`purchase.order/read` : `name`, `partner_id`, `order_line`, `state`, `amount_total`) ;
- les feuilles de temps (`account.analytic.line/search_read` : `timesheet_invoice_id`, `timesheet_invoice_type`).

Corrige l'écart (par `write`, ou en retirant un brouillon par `unlink` **uniquement sur accord**), puis réponds :

```
Période : décembre 2026
Facture brouillon FV2026/0012 - C2TMI - 4h30 - 450,00 € (état : brouillon, non envoyée)
Feuilles de temps rattachées : 6 lignes (3h30 + 1h non facturée)
Bon de commande brouillon PO00123 - Fournisseur X - 2 switchs (état : brouillon, non confirmé)
Reste à faire : …
```

- Précise ce que tu as supposé, ce que tu n'as pas pu faire, et pourquoi.
- Ne dis jamais « c'est facturé » : tu dis « brouillon créé, à valider par toi ».

## 10. Mini-exemple

Utilisateur : « Fin de mois, prépare ce qu'on facture pour décembre. »

Déroulé attendu :
1. `AskUserQuestion` : période = décembre 2026.
2. Lecture des feuilles de temps non facturées, groupées par client/commande, et des lignes sans `so_line`.
3. Récapitulatif : C2TMI 3h30 (315 €), Douce Mémoire 1h30 (135 €), 1 anomalie (0h45 sans article de commande).
4. `AskUserQuestion` : je facture C2TMI et Douce Mémoire, j'exclus l'anomalie (à corriger), facture groupée par client.
5. Création de l'assistant `sale.advance.payment.inv` (`delivered`, `consolidated_billing: true`) puis appel de `create_invoices`.
6. Relecture : 2 brouillons, 6 lignes de temps rattachées, aucune validation, aucun envoi.
7. Compte rendu : montants, brouillons, anomalies, ce qui reste à faire. L'utilisateur valide les factures lui-même dans Odoo.
