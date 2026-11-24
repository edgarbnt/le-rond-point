# Fiche 05 : Les autorisations

## En bref

| | |
|---|---|
| **Objectif** | Avoir le droit de fermer le carrefour et de creuser : arrêté de circulation, déviation, accord des Bâtiments de France pour ce qui est près de l'église, réponse du service de l'archéologie, déclaration de l'entreprise aux réseaux. |
| **Journée** | 7 : lundi 6 septembre 2027 |
| **Pense-bête** | « Prendre l'arrêté de circulation » · « Installer la déviation » · « Obtenir l'avis des Bâtiments de France » · « Prévenir les riverains » |
| **Fin de l'étape** | Tout est en place pour le premier coup de pelle. |

## Lieux et personnages

| Lieu | Qui | Lubie |
|---|---|---|
| Église Saint-Tampon (XIIe siècle, monument historique classé, à 300 m du carrefour) | **M. Henri Patrimoine**, architecte des Bâtiments de France | Juge tout à l'aune de la covisibilité. Déteste le jaune. |
| Local technique | L'agent technique, les panneaux | Les panneaux sont rangés dans un ordre que seul l'agent comprend |
| Courrier | Le service régional de l'archéologie (préfecture de région) | |
| Le village | **Les riverains** du carrefour | M. Maillet (artisan, conseiller) et sa boulangerie ; Mme Insomnie (dort le jour, travaille la nuit) |
| Cabane de chantier | Le conducteur de travaux de l'entreprise retenue | Pressé |

## Déroulé

**1. L'arrêté de circulation**
- En agglomération, la police de la circulation appartient au **maire**, même sur une route départementale
  `[police-circulation]`. Pour des travaux qui imposent une déviation, il prend un **arrêté temporaire de circulation**
  `[arrete-temporaire-circulation]`.
- La secrétaire générale rédige l'arrêté (choisir : dates, itinéraire de déviation sur une carte, limitation de vitesse,
  alternat ou fermeture totale). Le maire le signe. Il est **affiché** et inscrit au registre des arrêtés.
- **L'agglomération** : le carrefour doit bien être **dans** l'agglomération pour que ce soit le maire qui décide. Le maire
  fixe lui-même les limites de l'agglomération par arrêté `[limites-agglomeration]`. Easter egg : si l'équipe déplace le
  panneau d'entrée du village **sans arrêté**, ça ne compte pas ; avec un arrêté, ça compte.

**2. Installer la déviation**
- L'agent technique ouvre le local technique (exclusif) et sort les panneaux : route barrée, déviation (flèches), travaux,
  limitation de vitesse. La signalisation temporaire suit une instruction nationale `[signalisation-temporaire]` (à sourcer
  dans le détail).
- Mini-jeu : poser les panneaux **dans le bon ordre** le long de l'itinéraire, à la bonne distance. Un panneau à l'envers
  envoie tout le trafic dans la cour de Mme Insomnie.
- L'agent peut conduire la **camionnette** de la commune (engin, exclusif) pour transporter les panneaux.

**3. Les Bâtiments de France**
- L'église est un monument historique à 300 m, visible depuis le carrefour. Dans un rayon de 500 m, les travaux sur les
  immeubles visibles en même temps que le monument demandent l'**accord de l'architecte des Bâtiments de France**,
  qui peut ajouter des prescriptions `[abf-500m]`.
- **Ce qui est vérifié** : la règle générale des 500 m. **Ce qui ne l'est pas encore** : la façon exacte dont elle s'applique
  à un aménagement de voirie. En jeu, M. Patrimoine donne donc son **avis sur ce qui se voit** : lampadaires, mobilier,
  couleur de la sculpture centrale. On ne présente pas son avis comme obligatoire pour la chaussée tant que ce n'est pas sourcé.
- Mini-jeu **« Le nuancier »** : proposer des couleurs pour la sculpture et les lampadaires. Il refuse le jaune, toujours.
  Recours possible devant le préfet de région s'il refuse tout (ellipse, rarement utile).

**4. L'archéologie préventive**
- Le dossier du projet a été transmis au service régional de l'archéologie (automatiquement, pendant le projet, fiche 02). Le préfet de région
  avait **un mois** pour prescrire, ou non, un **diagnostic** `[archeologie-delai]`.
- Le courrier arrive. **Tirage au sort** (1 partie sur 3) : « prescription d'un diagnostic archéologique ». Sinon :
  « absence de prescription ». Si diagnostic : les archéologues arrivent à la journée 8 (fiche 06).

**5. La déclaration de l'entreprise aux réseaux**
- Avant de commencer, l'**entreprise** envoie à son tour une **déclaration d'intention de commencement de travaux**
  aux exploitants `[declaration-projet-travaux]`. La commune n'a rien à faire… sauf vérifier que c'est fait (sinon, voir fiche 06).

**6. Prévenir les riverains**
- Ce n'est pas une obligation légale (à vérifier), mais c'est bon pour la popularité : courrier dans chaque boîte, réunion
  publique à la salle des fêtes, ou porte-à-porte de l'adjoint (exclusif : recevoir et rassurer les habitants).
- M. Maillet (boulanger) veut un panneau « Boulangerie ouverte pendant les travaux ». S'il l'a eu, il vote pour vous à vie.

## Mini-jeux de l'étape

| Mini-jeu | Description |
|---|---|
| **La carte de la déviation** | Tracer l'itinéraire sur la carte de l'arrêté. Il doit éviter l'école et passer par des routes assez larges. |
| **Les panneaux** | Les poser dans l'ordre, à l'endroit, sans en oublier. |
| **Le nuancier** | Trouver une couleur qui plaise à M. Patrimoine (et à Monique). |
| **La réunion publique** | Répondre aux questions des riverains avant que la salle ne s'échauffe. |

## Ce qui peut rater

| Erreur | Conséquence |
|---|---|
| Arrêté non affiché | Un automobiliste verbalisé conteste : l'arrêté n'est pas opposable. Lettre de la préfecture. |
| Déviation mal signalée | Un camion de 38 tonnes se retrouve coincé dans la rue de l'église. Imprévu « le camion » (fiche 09). |
| Sculpture jaune malgré l'avis | Lettre de M. Patrimoine, de plus en plus longue à chaque relance. |
| Riverains non prévenus | Pétition le lendemain (popularité −4). |

## Imprévus propres à l'étape

- **Le panneau « Route barrée » a disparu** (le comité des fêtes l'a emprunté pour la kermesse).
- **M. Patrimoine arrive à l'improviste** pendant que l'équipe repeint un lampadaire en jaune.
- **Une famille de hérissons** est installée dans le terre-plein : le chantier devra attendre qu'ils partent (à sourcer avant
  d'en faire une règle ; sinon, simple gag).

## Bêtises et easter eggs

- **Déplacer le panneau d'entrée du village** jusqu'au carrefour, ou jusqu'à la ville voisine : avec un arrêté, le maire
  récupère la police de la circulation… et le maire de la ville voisine téléphone, furieux.
- **Déviation absurde** : faire passer la déviation par la cour de la mairie. Possible, popularité en chute libre.
- **Peindre l'église en jaune** : impossible, M. Patrimoine apparaît derrière vous à chaque tentative.

## Selon le nombre de joueurs

| Joueurs | Organisation conseillée |
|---|---|
| 4 | Agent + un autre sur la déviation ; secrétaire et maire sur l'arrêté ; adjoint à la réunion publique |
| 1 | Le stagiaire porte les panneaux |

## Jauges

| Action | Popularité |
|---|---|
| Réunion publique réussie | +4 |
| Panneau « Boulangerie ouverte » | +2, M. Maillet à vie |
| Camion coincé | −3 |

## « C'est vrai ? »

`[police-circulation]` `[limites-agglomeration]` `[abf-500m]` `[archeologie-delai]` `[arrete-temporaire-circulation]`
`[declaration-projet-travaux]`
À sourcer : `[signalisation-temporaire]`, application des abords aux travaux de voirie, information des riverains.
