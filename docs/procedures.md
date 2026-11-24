# Les procédures réelles du rond-point

> Ce document décrit ce qu'une **petite commune (moins de 3 500 habitants)** doit vraiment faire pour construire
> un giratoire, acte par acte, avec les sources. Les règles utilisables en jeu sont aussi dans
> [`data/regles.json`](../data/regles.json), lu par le bouton « C'est vrai ? ».
>
> **Niveau de vérification.** Les sources sont des pages officielles (préfectures, ministères,
> collectivites-locales.gouv.fr, vie-publique.fr) ou des réponses ministérielles. Les textes eux-mêmes n'ont pas encore été
> relus un par un sur Légifrance : c'est le statut `source_officielle`. Les points où les sources divergent ou restent
> floues sont marqués `a_verifier` et **ne doivent pas** être affichés comme vrais. Dernière recherche : 24/11/2026.

## Le cadre choisi pour le jeu

- **Bourg-les-Dossiers**, commune rurale de moins de 3 500 habitants.
- Le carrefour du futur giratoire croise la **RD 12 (route départementale)** et une voie communale, **en agglomération**.
- Montant estimé : **1 240 000 € TTC** (environ 1 030 000 € HT).

Ces choix ne sont pas anodins : chacun déclenche de vraies règles (voir ci-dessous).

## Ce que la recherche change au jeu

1. **La route appartient au Département.** Pour aménager un giratoire sur une route départementale en agglomération,
   la commune doit passer une **convention avec le Département** (transfert temporaire de maîtrise d'ouvrage).
   → Nouvel interlocuteur et nouvelle étape : *le Département*, son règlement de voirie, sa convention à signer.
2. **On ne peut pas tout faire payer par les autres.** La commune doit financer au moins **20 % des financements publics**
   du projet. → Le budget communal compte vraiment ; pas de rond-point gratuit.
3. **La « secrétaire de mairie » s'appelle désormais « secrétaire général(e) de mairie »** (loi du 30 décembre 2023).
   → On renomme le rôle. Dans les communes de moins de 3 500 habitants, le maire doit en nommer un.
4. **Le maire fixe lui-même les limites de l'agglomération**, et c'est en agglomération qu'il a la police de la circulation,
   même sur une route départementale. → Easter egg tout trouvé : déplacer le panneau d'entrée du village pour récupérer
   le pouvoir sur le carrefour (à condition de prendre l'arrêté…).
5. **Le prototype contenait une approximation.** Pour une subvention de l'État, le principe est que les travaux ne doivent pas
   commencer **avant la réception de la demande** (et non « avant que le dossier soit complet » comme affiché dans le prototype).
   Le point exact varie selon les lectures : à vérifier sur le décret de 2018.

## Acte 1 : le projet et la subvention

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Le conseil décide | Le conseil municipal règle par ses délibérations les affaires de la commune ; c'est lui qui adopte le projet et son plan de financement. | CGCT, art. L2121-29 | `a_verifier` (article cité de mémoire, non relu) |
| Convocation | Moins de 3 500 habitants : convocation au moins **3 jours francs** avant la séance (5 jours francs à partir de 3 500). Le jour d'envoi et le jour de séance ne comptent pas. | CGCT, art. L2121-11 et L2121-12 | `source_officielle` |
| Quorum | Le conseil ne délibère que si **la majorité des membres en exercice est présente** ; les procurations ne comptent pas. Sinon, nouvelle convocation à 3 jours au moins, et là, plus besoin de quorum. | CGCT, art. L2121-17 | `source_officielle` |
| Majorité | Les délibérations sont prises à la **majorité absolue des suffrages exprimés**. | CGCT, art. L2121-20 | `source_officielle` |
| Délibération exécutoire | Une délibération devient exécutoire après **publication et transmission à la préfecture**. Sans transmission, elle n'a aucun effet juridique. | CGCT, art. L2131-1 | `source_officielle` |
| Contrôle de légalité | Le préfet ne peut pas annuler lui-même : il saisit le tribunal administratif dans les **2 mois** suivant la transmission. | CGCT, art. L2131-6 | `source_officielle` |
| La DETR | Subvention de l'État pour les investissements des communes rurales. La liste des pièces est fixée par chaque préfecture (souvent : note explicative, plan de financement, devis détaillé, échéancier, attestation de non-commencement). | Guides DETR des préfectures | `source_officielle` |
| Commission d'élus | Une commission d'élus donne son avis sur les projets dont la subvention DETR dépasse **100 000 €**. C'est le **préfet** qui décide. | CGCT, art. L2334-37 | `source_officielle` |
| Pas de travaux trop tôt | Aucun commencement d'exécution avant la réception de la demande de subvention. Le commencement, c'est le **premier acte juridique** (ex. signer un marché), pas les études. | Décret n° 2018-514 du 25 juin 2018 | `source_officielle` (article exact `a_verifier`) |
| L'engagement de l'État | Seul l'**arrêté attributif** engage l'État à payer. Un accusé de réception n'est pas une promesse. | Préfecture de l'Allier | `source_officielle` |
| Participation minimale | La commune finance au moins **20 % des financements publics** du projet (dérogation possible par le préfet). | CGCT, art. L1111-10 | `source_officielle` |
| La route du Département | Giratoire sur une route départementale en agglomération : **convention** entre la commune et le Département (transfert temporaire de maîtrise d'ouvrage). | Code de la commande publique, art. L2422-12 ; conventions départementales | `source_officielle` |

## Acte 2 : le budget

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Date limite | Le budget primitif est voté **avant le 15 avril** (avant le 30 avril l'année du renouvellement du conseil). | CGCT, art. L1612-2 | `source_officielle` |

## Mi-partie : les élections municipales

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Mandat | Les conseillers municipaux sont élus pour **6 ans** et renouvelés intégralement **en mars**. Dernières élections : 15 et 22 mars 2026. | Code électoral, art. L227 | `source_officielle` |

En jeu, l'élection arrive bien plus vite que dans la réalité : c'est assumé (ellipse « Six ans plus tard… » possible).

## Acte 3 : le marché public

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Procédure adaptée | Pour des travaux, entre **100 000 € HT** et **5 404 000 € HT** (seuils 2026-2027), la commune passe un marché en **procédure adaptée (MAPA)**. Notre giratoire (~1 030 000 € HT) est dedans. | Avis NOR ECOM2600976V (JORF 13/01/2026) ; décret n° 2025-1386 | `source_officielle` |
| Publicité | Au-delà de **90 000 € HT**, publicité obligatoire au **BOAMP** ou dans un **journal d'annonces légales**. | Code de la commande publique | `source_officielle` |
| Recours du perdant | Un candidat évincé peut saisir le juge en **référé précontractuel**, mais **avant la signature** du marché. En MAPA, pas de délai d'attente obligatoire avant de signer. | Code de justice administrative, art. L551-1 ; CE 12/07/2017 n° 410832 | `source_officielle` |
| Seuil 2027 | Le seuil de dispense pour les travaux pourrait évoluer au 1er janvier 2027. | Loi n° 2026-403 (selon une source) | `a_verifier` |

## Acte 4 : les autorisations

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Police de la circulation | En agglomération, le **maire** exerce la police de la circulation, y compris sur les routes départementales. Hors agglomération, c'est le président du conseil départemental. | CGCT, art. L2213-1 | `source_officielle` |
| Limites de l'agglomération | Le **maire** fixe les limites de l'agglomération par arrêté. | Code de la route, art. R411-2 | `source_officielle` |
| Carrefours | Règles spécifiques pour les intersections de routes départementales (arrêté du président du Département, arrêté conjoint hors agglomération). | Code de la route, art. R411-8 | `a_verifier` |
| Monument historique | À moins de **500 m** d'un monument historique et en covisibilité, les travaux sur les immeubles protégés sont soumis à l'**accord de l'architecte des Bâtiments de France**, qui peut ajouter des prescriptions. Recours possible devant le préfet de région. | Code du patrimoine, art. L621-30 et L632-2 | `source_officielle` (application aux travaux de voirie : `a_verifier`) |

## Rôles et vie de la mairie

| Règle | Résumé | Référence | Statut |
|---|---|---|---|
| Délégation à un adjoint | Le maire peut déléguer une partie de ses fonctions à un adjoint **par arrêté** précis et publié. Sans arrêté exécutoire, les actes signés par l'adjoint sont illégaux. | CGCT, art. L2122-18 | `source_officielle` |
| Secrétaire général de mairie | La loi du 30 décembre 2023 crée la fonction de secrétaire général de mairie ; dans les communes de moins de 3 500 habitants, le maire nomme un agent pour l'exercer. | Loi n° 2023-1380 ; CGCT, art. L2122-19-1 | `source_officielle` |
| Mariage | L'officier d'état civil lit aux époux les articles **212, 213, 214 (1er alinéa), 215 (1er alinéa) et 371-1** du Code civil, en présence de **2 à 4 témoins**. On ne peut pas y déroger. | Code civil, art. 75 | `source_officielle` (texte en vigueur `a_verifier`) |

## Ajouts de la recherche du 24/11/2026 (fiches d'étape)

Nouvelles règles, détaillées dans `data/regles.json` et utilisées par les fiches :
`promotion-6-mois` (interdiction de promotion 6 mois avant le mois de l'élection, Code électoral L52-1),
`declaration-projet-travaux` (déclaration aux réseaux avant la consultation des entreprises),
`archeologie-delai` (1 mois pour prescrire un diagnostic), `arrete-temporaire-circulation`,
`reception-travaux` (CCAG Travaux 2021, art. 41), `parfait-achevement` (1 an, Code civil art. 1792-6),
`officiers-etat-civil` (maire et adjoints, CGCT L2122-32). Plusieurs règles restent `a_verifier`
(budget en équilibre, budget hors délai, référé contractuel, délégation des marchés au maire, signalisation temporaire,
ordre de service, nombre de conseillers).

Sources supplémentaires : [justice.fr, DT-DICT](https://www.justice.fr/fiche/declaration-travaux-proximite-reseaux-dt-dict),
[ministère de la Culture, archéologie préventive](https://www.culture.gouv.fr/Thematiques/archeologie/L-archeologie-en-France/les-operations-archeologiques/l-archeologie-preventive),
[vie-publique.fr, communication préélectorale](https://www.vie-publique.fr/eclairage/269985-municipales-2026-quelle-communication-en-periode-pre-electorale),
[CCAG Travaux 2021, art. 41](https://www.marche-public.fr/CCAG-travaux2021/41-reception.htm),
[garantie de parfait achèvement](https://www.marche-public.fr/Marches-publics/Definitions/Entrees/Garantie-parfait-achevement.htm),
[DDT de l'Allier, compétences déviation](https://www.allier.gouv.fr/contenu/telechargement/4628/45523/file/1400_a_tableau_competences_deviation.pdf),
[collectivites-locales.gouv.fr, le maire officier d'état civil](https://www.collectivites-locales.gouv.fr/animer-les-territoires/services-la-population/le-maire-officier-detat-civil).

## Prochaines recherches

- Relire sur Légifrance chaque article marqué `source_officielle` et passer son statut à `verifie`.
- Étapes des travaux : arrêté de circulation temporaire, déviation, signalisation de chantier, réception des travaux.
- Archéologie préventive (le fameux chantier arrêté par une découverte) : quand un diagnostic peut-il être prescrit ?
- Inauguration : règles de protocole (qui coupe le ruban, plaque, préséances).

## Sources

- Convocation et séances : [préfecture de l'Aude](https://www.aude.gouv.fr/contenu/telechargement/24166/166455/file/fiche_01_la_convocation_du_conseil_municipal.pdf), [préfecture de La Réunion (quorum)](https://www.reunion.gouv.fr/contenu/telechargement/41815/313225/file/Fiche%202%20-%20Quorum.pdf), [Doctrine, CGCT](https://www.doctrine.fr/l/texts/codes/LEGITEXT000006070633/sections/LEGISCTA000006180960)
- Caractère exécutoire, contrôle de légalité : [préfecture de l'Ardèche](https://www.ardeche.gouv.fr/contenu/telechargement/21824/181762/file/Fiche%201_Champ%20d_application%20du%20controle%20de%20legalite.pdf), [collectivites-locales.gouv.fr](https://www.collectivites-locales.gouv.fr/connaitre-les-acteurs-et-les-institutions/controle-de-legalite/procedure-prefectorale), [préfecture de l'Aude](https://www.aude.gouv.fr/contenu/telechargement/24174/166495/file/fiche_09_publicite_et_transmission_des_actes.pdf)
- DETR : [préfecture de l'Allier](https://www.allier.gouv.fr/Actions-de-l-Etat/Relations-avec-les-collectivites-territoriales/Dotation-d-Equipement-des-Territoires-Ruraux), [préfecture de la Moselle](https://www.moselle.gouv.fr/Politiques-publiques/Collectivites-territoriales/Subventions/Dotation-d-equipements-des-territoires-ruraux-DETR), [guide DETR Loire-Atlantique 2024](https://www.loire-atlantique.gouv.fr/index.php/contenu/telechargement/59918/437550/file/Guide%20pratique%20DETR%20DSIL%202024.pdf), [appel à projets Meuse 2024](https://www.meuse.gouv.fr/contenu/telechargement/27830/203602/file/Appel%20%C3%A0%20projets%202024.pdf)
- Subventions de l'État (décret 2018-514) : [collectivites-locales.gouv.fr](https://www.collectivites-locales.gouv.fr/gerer-les-finances-publiques-locales/execution-des-recettes-et-des-depenses-locales/recettes-locales/subventions/subventions-de-letat-pour-des-projets-dinvestissement), [Banque des Territoires](https://www.banquedesterritoires.fr/subventions-de-letat-les-demandes-sont-simplifiees)
- Participation minimale : [Banque des Territoires](https://www.banquedesterritoires.fr/quel-est-le-montant-minimal-de-financement-des-investissements-communaux-et-intercommunaux)
- Convention avec le Département : [question parlementaire](https://www.assemblee-nationale.fr/dyn/13/questions/QANR5L13QE34856.pdf), [Département de l'Ille-et-Vilaine](https://ille-et-vilaine.fr/sites/iev/files/rapports/annexe_fusionne_49676.pdf)
- Budget : [Banque des Territoires](https://www.banquedesterritoires.fr/vote-du-budget-primitif-la-date-limite-est-elle-fixee-au-15-avril), [vie-publique.fr](https://www.vie-publique.fr/fiches/21947-comment-un-budget-local-est-il-vote)
- Élections : [vie-publique.fr](https://www.vie-publique.fr/elections-municipales-et-communautaires-des-15-et-22-mars-2026), [question AN 17-1415](https://questions.assemblee-nationale.fr/dyn/17/questions/QANR5L17QE1415.pdf)
- Marchés publics : [seuils 2026, code-commande-publique.com](https://www.code-commande-publique.com/nouveaux-seuils-2026-pour-la-passation-des-marches/), [marche-public.fr](https://www.marche-public.fr/Marches-publics/Definitions/Entrees/Seuil.htm), [référé précontractuel](https://www.marche-public.fr/Marches-publics/Definitions/Entrees/Refere-precontractuel.htm)
- Police de la circulation : [préfecture des Deux-Sèvres](https://www.deux-sevres.gouv.fr/contenu/telechargement/6055/45410/file/pouvoirs_de_police_cle5117e1.pdf), [Banque des Territoires](https://www.banquedesterritoires.fr/sites/default/files/2021-07/Police%20de%20la%20circulation%20et%20du%20stationnement%20fondamentaux%20juridiques.pdf)
- Abords des monuments historiques : [ministère de la Culture](https://www.culture.gouv.fr/Thematiques/Monuments-Sites/Interventions-demarches/Realiser-des-travaux-en-abords-d-un-monument-historique), [question AN 17-1099](https://questions.assemblee-nationale.fr/dyn/17/questions/QANR5L17QE1099.pdf)
- Délégations : [préfecture de Loire-Atlantique](https://www.loire-atlantique.gouv.fr/index.php/contenu/telechargement/45692/300389/file/Fiche%20r%C3%A9flexe_Les%20d%C3%A9l%C3%A9gations%20au%20sein%20des%20communes%20MAJ.pdf), [Banque des Territoires](https://www.banquedesterritoires.fr/delegation-aux-adjoints-attention-la-preuve-du-caractere-executoire)
- Secrétaire général de mairie : [vie-publique.fr](https://www.vie-publique.fr/loi/289937-proposition-de-loi-patriat-secretaire-de-mairie), [Banque des Territoires](https://www.banquedesterritoires.fr/revalorisation-du-metier-de-secretaire-de-mairie-que-prevoit-la-loi)
- Mariage : [question AN 13-117679](https://questions.assemblee-nationale.fr/dyn/13/questions/QANR5L13QE117679.pdf), [Légifrance, Code civil](https://www.legifrance.gouv.fr/codes/id/LEGISCTA000006136104/2020-12-03/)
