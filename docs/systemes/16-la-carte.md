# Système · La carte du village

> Chantier **Q5c · Clarté et carte** (décision de l'auteur du 09/12/2026, après le build de Q5b). Référence : la carte
> de GTA VI. Remplace l'onglet « Carte » du carnet (`ui/notebook.gd`, `04-carnet-et-carte.md`) ; reprend l'épingle
> (`ui/world_pin.gd`) pour en faire une destination avec son itinéraire.
>
> « Je veux que tu travailles beaucoup plus la carte et que tu la présentes comme un point central du jeu. Elle doit
> être vraiment belle, travaillée, interactive… Inspire-toi de GTA 6. » (l'auteur)

## Ce que voit le joueur

### Ouvrir et fermer

- **M** (manette : Select) ouvre la carte **en plein écran**. **M** ou **Échap** la referme. Le carnet (Tab) n'a plus
  d'onglet Carte : il garde la mission, la mairie, les habitants et les options.
- **Entrée** (0,35 s) : l'image du jeu se floute et s'assombrit, la carte arrive en zoom depuis la position du
  joueur, avec le bruit d'un grand plan qu'on déplie. **Sortie** (0,25 s) : l'inverse, la carte se resserre sur le
  joueur. Rien n'apparaît d'un coup : les points arrivent après le plan, en petite cascade (0,02 s d'écart).
- **En solo**, le jeu se met en pause. **En coop**, il continue : le personnage sort un plan et le consulte, et les
  autres le voient faire (on peut le bousculer).

### Le plan

- C'est **le vrai village, rendu en 3D vu d'en haut**, dans notre style : toits d'ardoise et de tuile, tilleuls ronds,
  pavés de la Grand-Place, champs autour. Une vue de **maquette** légèrement inclinée (on voit un peu les façades),
  en lumière de jour douce, quelle que soit l'heure ; la nuit, une teinte bleutée et les fenêtres allumées.
- Ce qui change dans le village change sur la carte : le chantier du rond-point à chaque phase, la fête, les engins.
- Le plan est posé sur **une grande feuille** au bord frangé, avec un **cartouche** (« Commune de … · Plan du
  village »), une rose des vents, une échelle. Au-delà du village, les champs s'estompent dans le papier : on ne voit
  jamais le bord du monde.
- **Les noms des lieux** (la Grand-Place, la mairie, l'église, le café-tabac…) et des rues sont écrits sur le plan,
  dans une belle typographie, et s'affichent selon le zoom (les grands lieux d'abord, les rues en zoomant).
- **Zoom** à la molette (ou gâchettes), centré sur le curseur, du village entier jusqu'à une rue ; **déplacement** au
  glisser, aux touches de déplacement ou au stick gauche ; **C** recentre sur soi. Tout glisse avec un peu d'inertie.
- En haut à gauche, **l'étape en cours** (la même ligne que l'objectif en jeu, `17-clarte.md`) ; en bas, les touches
  utiles de l'instant (« Clic : voir · Double-clic : y aller · C : me retrouver · M : fermer »).

### Les points, du plus important au moins important

Comme dans GTA, la taille et l'éclat d'un point disent son importance :

| Niveau | Quoi | Allure |
|---|---|---|
| 1 · La mission | Les cibles de l'étape en cours (habitants à convaincre, boîtes aux lettres à servir, lieu du conseil…) | **Grand** rond doré, pictogramme, halo qui respire ; toujours visibles, même dézoomé |
| 2 · Les quêtes des habitants | Les quêtes découvertes, pas finies | Rond **moyen** bleu, pictogramme de la quête |
| 3 · Les gens | Les joueurs (flèche à leur couleur, dans le sens où ils regardent) ; les habitants rencontrés (petit portrait rond) | Petits ; les habitants apparaissent en zoomant |
| 4 · Les lieux et les choses | Commerces, mairie, boîtes aux lettres, objets de quête (le piano, le tronc…) | **Petits** pictogrammes neutres, en zoomant |
| La destination | Ce que le joueur a choisi | Une épingle à sa couleur, et l'itinéraire tracé |

Deux points ne se recouvrent jamais : les plus petits s'écartent ou se regroupent (« 3 » dans une pastille) quand on
dézoome.

### Survoler, cliquer, lire la fiche

- **Survol** : le point grossit (×1,2, 0,12 s), s'entoure d'un liseré, et son nom s'écrit à côté. Le curseur change.
- **Clic** : le point fait un petit rebond (écrasé puis gonflé), un son de punaise, et **sa fiche** glisse depuis la
  droite. Le plan se décale doucement pour que le point reste visible à côté de la fiche.
- **La fiche** dit, en peu de mots :
  - **un habitant** : son portrait (le vrai visage, rendu), son nom et son métier, ce qu'il pense du projet (pour,
    hésite, contre), ce qu'il pense de nous, sa quête s'il en a une, et où il est à cette heure-ci (« au café,
    jusqu'à midi ») ;
  - **un lieu** : son nom, une phrase drôle, qui s'y trouve en ce moment, ce qu'on peut y faire ;
  - **une chose** (le piano, une boîte aux lettres) : ce que c'est et à quoi elle sert pour la mission ;
  - **une cible de la mission** : ce qu'il faut y faire, en une phrase avec un verbe.
- Dans la fiche, **[Entrée] Y aller** pose la destination. Un **double-clic** sur un point fait pareil ; un **clic
  droit** sur le sol pose une destination libre. Recliquer la destination l'enlève.
- **Manette** : un curseur se déplace au stick et s'aimante aux points proches ; A ouvre la fiche, X pose la
  destination.

### La destination et l'itinéraire

- Sur la carte, l'**itinéraire** se trace en pointillés dorés **le long des rues et des chemins** (pas à vol
  d'oiseau), du joueur à la destination, avec la distance.
- **Dans le monde**, pas de minicarte : des **petites marques lumineuses au sol** montrent les quinze prochains
  mètres du chemin, discrètes, qui s'effacent derrière le joueur ; si la destination est hors champ, une **flèche au
  bord de l'écran** dit de quel côté aller. On recalcule si le joueur s'écarte.
- **Arrivé** (à 1,6 m) : un petit son, l'épingle et le tracé s'effacent. Une destination qui était une cible de la
  mission s'efface aussi quand la cible est faite.
- Une destination par joueur ; chacun voit la sienne. Pendant le tuto, la cible de l'étape est posée d'office.

## Les règles

1. **La carte dit la vérité** : c'est le village rendu, pas un dessin à part ; un point est là où est la chose.
2. **L'importance se voit** : un point de niveau 1 n'est jamais plus petit ni plus terne qu'un point de niveau 2.
3. **Tout répond** : survol, clic, destination, ouverture et fermeture ont une animation et un son.
4. **Rien ne se chevauche** : points, noms, fiche et cartouche (vérifié par l'audit d'interface).
5. **On ne se perd jamais** : chaque objectif du chapitre a au moins une cible sur la carte, ou il est déclaré « sans
   lieu » volontairement (`QuestEngine.targets_of`, déjà testé).

## Comment c'est construit

- **`MapScreen`** (`scripts/ui/map/map_screen.gd`) : l'écran plein, l'entrée et la sortie (`UiMotion`), la pause en
  solo, les entrées (souris, clavier, manette), le cartouche et l'aide en bas. Groupe modal (curseur visible).
- **`MapRender`** (`scripts/ui/map/map_render.gd`) : une `SubViewport` qui partage le monde du jeu, une caméra
  **orthogonale** au-dessus du village (inclinée de 20° pour l'effet maquette), son propre `Environment` (lumière de
  jour, pas de brouillard). Les choses qui n'ont rien à faire sur une carte (nuages, noms en 3D, pastilles) sont sur
  une couche que sa caméra ne voit pas (`MapRender.HIDDEN_LAYER`). Deux images :
  - **le fond** : tout le village, rendu une fois à l'ouverture (et après un changement du chantier) ;
  - **le net** : la partie visible, rendue à la taille de l'écran quand le zoom et le déplacement s'arrêtent
    (0,15 s), et fondue par-dessus. On ne rend jamais le monde deux fois à chaque image.
  `MapRender.world_to_map(pos)` et `map_to_world(px)` passent du monde au plan (fonctions pures, testées).
- **`MapPoints`** (`scripts/ui/map/map_points.gd`) : rassemble les points (cibles de la mission par
  `QuestEngine.targets`, quêtes découvertes, joueurs, habitants rencontrés, lieux de `data/lieux.json`, choses), leur
  niveau, leur regroupement selon le zoom (fonctions pures), et les dessine.
- **`MapCard`** (`scripts/ui/map/map_card.gd`) : la fiche. Son contenu se calcule à part (`MapCard.content(point)`,
  pur) : les tests le lisent. Les portraits viennent de la fabrique des personnages (`PortraitCache`, une
  `SubViewport` qui rend chaque visage une fois).
- **Les données** : `data/lieux.json` gagne pour chaque lieu une `description` (une phrase drôle), un `picto`, et
  les rues leur nom (`data/lieux.json`, liste `rues`). Les habitants ont déjà nom, métier et emploi du temps
  (`data/habitants.json`, `data/occupations.json`).
- **`Destination`** (`scripts/ui/map/destination.gd`, remplace `WorldPin`) : la destination du joueur local, son
  chemin par `NavGrid` (le plus court chemin dans les rues), recalculé quand on s'en écarte de plus de 3 m ; les
  marques au sol (`MultiMesh`, une petite flèche lumineuse tous les 1,2 m, sur 15 m) ; la flèche au bord de l'écran ;
  l'arrivée. Effet local (joueur local seulement).

## Fait

- **#366** (09/12/2026) : l'écran (M, entrée et sortie, pause en solo, geste en coop), `MapRender` (fond à
  l'ouverture, image nette à l'arrêt ; une caméra neuve à chaque rendu), la feuille (frange, cartouche, boussole,
  échelle, champs estompés), les noms selon le zoom (lieux par `niveau`, rues le long de leur tracé), le zoom au
  curseur, l'inertie, C pour recentrer, l'étape en haut à gauche. Les cadres fixes sont réservés : aucun nom ni point
  ne passe dessous ni hors de la feuille (`MapScreen.is_free`). Les points sont encore ceux de l'ancien carnet
  (cibles en or épinglables) : leur importance et les fiches viennent avec #367, la destination avec #368.
  Pas encore : la teinte de nuit (le fond suit la lumière du monde).
- **#367** (09/12/2026) : les points hiérarchisés. `MapPoints` (`scripts/ui/map/map_points.gd`) rassemble les points
  (mission, quêtes et moments, joueurs, habitants rencontrés, boîtes aux lettres, lieux) et les place sans recouvrement
  (`layout`, pur : même niveau, ils se regroupent en pastille chiffrée ; sinon le moins important s'efface à ce zoom ;
  un nom de lieu ou de rue s'écarte d'un point, ou se tait). `MapIcons` dessine les pictogrammes en formes simples
  (`picto` de `data/lieux.json`). Une cible de la mission sur un habitant montre son visage cerclé d'or.
  `MapCard` (`map_card.gd`) : la fiche sur un pense-bête (`PaperSlip`), glissée depuis la droite, contenu pur
  (`content`) relu chaque seconde ; `PortraitCache` (`portrait_cache.gd`) rend le vrai visage d'un habitant une fois,
  dans un monde à part. Survol (×1,2, liseré d'encre, nom à côté, curseur main), clic (rebond, punaise), double-clic
  ou Entrée : « y aller » (épingle, en attendant la destination de #368), Échap ferme d'abord la fiche. Manette :
  curseur aimanté, A la fiche, X y aller, Y recentrer ; le bord pousse la carte.
- **#368** (09/12/2026) : `Destination` (`scripts/ui/map/destination.gd`) remplace `WorldPin`. Trois sortes :
  `MISSION` (une cible de la mission : s'efface quand elle est faite, la suivante vient seule), `TUTO` (posée et
  enlevée par le tuto), `FREE` (choisie sur la carte ; un habitant, on le suit s'il marche). L'itinéraire (`route`)
  vient de `NavGrid`, recalculé si l'on s'en écarte de plus de 3 m (et toutes les 2 s). Au sol : des chevrons
  lumineux (`MultiMesh`, un tous les 1,2 m sur 15 m) qui avancent doucement, naissent devant les pieds et s'effacent
  au bout et avant l'arrivée (`marks_along`, pur) ; la ligne jaune continue de #274 disparaît. Le repère flotte avec
  la distance **à pied**. Arrivé : son, notification, tout s'efface (le tuto garde la sienne). Sur la carte : clic
  droit (X à la manette) pose une destination libre ou enlève celle qu'on vise ; « y aller » et le double-clic
  aussi ; l'itinéraire en pointillés dorés qui se trace en 0,5 s puis avance, l'épingle à la couleur du joueur qui
  tombe et se plante, « 85 m à pied ». En passant : l'aide du bas touchait le cartouche ; elle se centre entre
  l'échelle et le cartouche, et un test vérifie que les cadres ne se recouvrent jamais.

## Tests

- **Code** : `world_to_map` et `map_to_world` sont inverses ; les niveaux des points (une cible de la mission est de
  niveau 1) ; le regroupement ne laisse aucun point en recouvrir un autre, à tous les zooms ; le chemin de
  `Destination` suit les rues (aucun segment ne traverse un bâtiment) ; la fiche d'un habitant donne son avis sur le
  projet et son lieu de l'heure.
- **Expérience** : pour chaque étape du chapitre 1, en ouvrant la carte, au moins un point de niveau 1 est dans le
  cadre ; cliquer un point ouvre sa fiche en moins de 0,3 s ; poser une destination fait apparaître des marques au sol
  devant le joueur ; en arrivant, elles s'effacent.
- **Captures** (`tools/captures.json`) : la carte entière à l'étape 1 ; zoomée sur la Grand-Place avec une fiche
  d'habitant ouverte ; l'itinéraire au sol vu en jeu.
