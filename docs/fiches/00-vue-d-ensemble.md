# Fiches d'étape : vue d'ensemble

> Les fiches décrivent la partie d'une heure, étape par étape, comme des niveaux.
> Elles s'appuient sur [`../cadrage.md`](../cadrage.md), [`../roles-et-mecaniques.md`](../roles-et-mecaniques.md)
> et [`../procedures.md`](../procedures.md). Les identifiants entre crochets, comme `[quorum]`, renvoient aux règles de
> [`../../data/regles.json`](../../data/regles.json) : ce sont elles qu'affiche le bouton « C'est vrai ? ».

## Les fiches

| Fiche | Contenu |
|---|---|
| [01 – Le projet](01-le-projet.md) | Lancer le projet : estimation, conseil municipal, convention avec le Département, subvention DETR |
| [02 – Les élections](02-les-elections.md) | ★ Mi-partie : la campagne, le scrutin, la défaite possible |
| [03 – Le budget](03-le-budget.md) | Voter le budget avant le 30 avril, l'équilibrer avec des cubes |
| [04 – Le marché public](04-le-marche-public.md) | Déclarer le projet aux réseaux, publier, choisir l'entreprise, signer avant le recours |
| [05 – Les autorisations](05-les-autorisations.md) | Arrêté de circulation, déviation, Bâtiments de France, archéologie |
| [06 – Les travaux](06-les-travaux.md) | Le chantier, les imprévus, la réception des travaux |
| [07 – L'inauguration](07-l-inauguration.md) | Ruban, discours, plaque, bilan et trophées |
| [08 – Demandes courantes](08-demandes-courantes.md) | Les habitants qui viennent en mairie, tout au long de la partie |
| [09 – Imprévus](09-imprevus.md) | Les événements tirés au hasard |
| [10 – Lettres de retour](10-lettres-de-retour.md) | Les courriers absurdes quand on se trompe |
| [11 – Trophées et bilan](11-trophees-et-bilan.md) | La fin de partie |

## Le calendrier de la partie

Le jeu affiche une **date réelle** pour chaque journée. Les ellipses entre les journées couvrent des semaines ou des mois,
comme dans la vraie vie d'un projet. Le calendrier est calé sur le prochain renouvellement des conseils municipaux
(mars 2032, déduit du mandat de 6 ans `[mandat-6-ans]`).

| Journée | Date affichée | Étape | Ellipse à la fin de la journée |
|---|---|---|---|
| 1 | Lundi 15 septembre 2031 | Le projet (1/2) | « 3 jours francs plus tard… » (convocation du conseil) |
| 2 | Vendredi 19 septembre 2031 | Le projet (2/2) | « Six mois plus tard… » |
| 3 | Samedi 13 et dimanche 14 mars 2032 (veille et jour du scrutin) | ★ Les élections | « Un mois plus tard… » |
| 4 | Mardi 27 avril 2032 | Le budget | « Deux mois plus tard… » |
| 5 | Lundi 28 juin 2032 | Le marché public (1/2) | « Trois semaines plus tard… » (délai de remise des offres) |
| 6 | Lundi 19 juillet 2032 | Le marché public (2/2) | « Après les vacances… » |
| 7 | Lundi 6 septembre 2032 | Les autorisations | « Un mois plus tard… » |
| 8 | Lundi 4 octobre 2032 | Les travaux (1/2) | « Six semaines de chantier plus tard… » |
| 9 | Lundi 15 novembre 2032 | Les travaux (2/2), réception | « Au printemps… » |
| 10 | Samedi 2 avril 2033 | L'inauguration | Fin de partie |

> Jours de la semaine vérifiés. Les 3 jours francs tombent juste : convocations envoyées le lundi 15, les mardi 16,
> mercredi 17 et jeudi 18 sont les jours francs, la séance peut se tenir le vendredi 19 `[convocation-3-jours-francs]`.
> Les dates exactes des élections de 2032 ne sont pas encore fixées (elles le seront par décret) : le jeu présente le
> dimanche 14 mars comme une date de fiction.

**La période pré-électorale.** Les journées 1 et 2 tombent moins de 6 mois avant le mois des élections : toute
campagne de promotion du bilan de la commune est interdite `[promotion-6-mois]`. En jeu : imprimer des tracts
« Notre beau rond-point » à la photocopieuse est possible… et peut faire annuler l'élection.

## La structure de chaque fiche

1. **En bref** : objectif, journées, texte du pense-bête.
2. **Lieux et personnages** : où ça se passe, qui on rencontre (avec leurs lubies).
3. **Déroulé** : les étapes, les documents à produire (et leurs cases), qui fait quoi.
4. **Mini-jeux** de l'étape.
5. **Ce qui peut rater** et la lettre de retour correspondante.
6. **Imprévus propres à l'étape** (en plus des imprévus généraux).
7. **Bêtises et easter eggs.**
8. **Selon le nombre de joueurs.**
9. **Jauges** : ce qui fait monter ou baisser le budget et la popularité.
10. **« C'est vrai ? »** : les règles réelles utilisées.

## Les chiffres de départ

| | Valeur | Remarque |
|---|---|---|
| Commune | Bourg-les-Dossiers, 480 habitants | Moins de 3 500 habitants : règles des petites communes |
| Conseil municipal | 11 membres (maire et adjoints compris) | Nombre lié à la population `[nombre-conseillers]` (à vérifier) |
| Projet | Giratoire au carrefour RD 12 / voie communale 3, en agglomération | Route du Département `[convention-departement]` |
| Coût estimé | 1 030 000 € HT, soit 1 236 000 € TTC | Arrondi à 1 240 000 € TTC sur le panneau |
| Budget communal disponible au départ | 260 000 € | Doit couvrir au moins 20 % des financements publics `[participation-20]` |
| Popularité de départ | 55 % | Seuil des élections : 50 % (réglable) |

## Ce qui reste commun à toutes les journées

- Le **guichet** ouvre à 8h30, ferme de 12h à 13h30, ferme à 17h.
- Les **demandes courantes** arrivent pendant les heures d'ouverture (fiche 08).
- **Un ou deux imprévus** par journée, tirés au sort parmi ceux qui conviennent à l'étape (fiche 09).
- Le **courrier** arrive à 8h30 dans la boîte aux lettres de la mairie : réponses, accusés de réception, lettres de retour (fiche 10).
- La **secrétaire générale** peut consulter le classeur des procédures : il donne un indice sur l'étape en cours.
