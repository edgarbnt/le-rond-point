# Système · Le carnet du maire et la carte

> **Depuis le 09/12/2026, la carte a son propre écran (touche M) : voir [`16-la-carte.md`](16-la-carte.md)**, qui
> l'emporte sur ce document pour tout ce qui touche à la carte et à l'épingle. Le carnet garde ses autres onglets.

> Chantier Q3. Référence : la carte de GTA VI, à la façon d'un plan cadastral de mairie. Remplace `ui/notebook.gd`
> et les jauges affichées en permanence (`ui/gauge_card.gd`, `ui/ephemeride.gd`).

## Ce que voit le joueur

**Tab** (manette : Select) ouvre le **carnet du maire** : un grand carnet à spirale qui s'ouvre au centre de l'écran,
le monde flouté derrière. Dans le monde, le personnage sort un carnet et le lit (on peut le bousculer pendant ce
temps : le jeu ne se met pas en pause en coop). **Tab** ou **Échap** le referme.

Des onglets en intercalaires de couleur :

| Onglet | Contenu |
|---|---|
| **Carte** (ouvert par défaut) | Le plan du village, dessiné à la main façon cadastre. Les joueurs (pastilles à leur couleur), **les cibles de la mission en cours** (boîtes aux lettres pas encore faites, habitants à convaincre, lieu du conseil…), les quêtes découvertes, les lieux connus. Zoom à la molette, déplacement au glisser. Une légende. |
| **Mission** | Le rond-point : étapes faites et à faire, objectifs de l'étape. Les quêtes des habitants découvertes. |
| **Mairie** | **Popularité** (et qui est pour, qui hésite, qui est contre), **budget** (recettes, dépenses), la date et l'heure. |
| **Habitants** | Les habitants connus, leur humeur, ce qu'ils pensent du projet, leurs souvenirs de nous. |
| **Options** | Les réglages (voir `09-menus.md`), sans quitter la partie. |

## Épingler une cible

Sur la carte, cliquer une cible **l'épingle** : un petit marqueur discret apparaît dans le monde au-dessus d'elle,
et une flèche au bord de l'écran quand elle est hors champ. Pendant le tuto, la cible de l'étape est épinglée
d'office. Un seul épingle par joueur ; il disparaît quand la cible est faite.

## Ce que doit fournir le moteur de quêtes

Chaque objectif peut dire **où** il se fait. Dans `data/quetes/*.json`, un objectif gagne un champ `cibles` :

```json
{"id": "boites", "texte": "Glisser le projet dans les boîtes aux lettres",
 "condition": {"type": "evenement", "nom": "tract_distribue", "nombre": 3},
 "cibles": {"type": "boites_aux_lettres", "sauf": "deja_servies"}}
```

Types de cibles : `boites_aux_lettres`, `habitants` (avec un filtre : « pas encore pour le projet »), `lieu`
(un nom du village), `objet` (un type d'objet), `pnj` (un habitant nommé). Le moteur de quêtes les résout en
positions (`QuestEngine.targets_of(objective) -> Array[Vector3]`), l'hôte les synchronise.

Une étape qui ne fait que compter (réunir le budget) n'est jamais sans piste quand elle prévoit des dons : ses cibles
sont les habitants pour le projet qui n'ont pas encore donné, puis ceux qu'il reste à convaincre (`QuestTargets`).
Un objectif d'évènement sans cible donnée mène au poste de l'étape qui le déclenche, ou à la charge à porter
(le tronc, le piano) puis à sa destination dès qu'on la porte.

## Comment c'est construit

- `MayorNotebook` (`scripts/ui/notebook/`) : le carnet, ses onglets (une scène par onglet, construite en code).
- `MapView` : dessine le plan depuis les données du village (`Village` : routes, bâtiments, lieux) avec `_draw`
  (traits légèrement tremblés, aplats de couleur papier), pas une caméra vue de dessus : net à toutes les tailles
  et dans le style papeterie.
- `MapMarkers` : joueurs, cibles, quêtes, épingle ; mêmes pictogrammes que les marqueurs du monde.
- `WorldPin` : le marqueur dans le monde et la flèche de bord d'écran. Devenu `Destination` (ticket #368,
  `16-la-carte.md`) : l'itinéraire le long des rues, les marques au sol.

## Tests

- Pour chaque objectif du chapitre 1 : `targets_of` rend au moins une position, ou l'objectif est marqué « sans
  lieu » volontairement.
- Capture : chaque onglet, la carte avec les boîtes aux lettres de l'étape 1.
- Aucune jauge n'est visible hors du carnet (test d'interface).
