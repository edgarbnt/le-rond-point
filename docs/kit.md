# Le kit Blender (ticket #214)

Décision de l'auteur (01/12/2026) : tous les graphismes du jeu sont refaits avec un kit Blender, en gardant la DA
(volumes, palette, matière peinte, ombre douce, sans contour). Planche d'essai : `docs/da/planche-essai-kit-blender.png`.

## Fabriquer

```bash
tools/godot.sh kit            # tous les modèles : tools/kit/*.py → assets/modeles/*.glb (Blender 5.3 en module Python)
tools/godot.sh kit nature     # une seule famille
tools/godot.sh planche arbre_rond maison_0   # la planche : 4 angles par modèle, dans .tools/planche/
```

- `tools/kit/kit.py` : la bibliothèque (palette, pièces biseautées, fenêtres, portes, toits, chaînes d'angle…) et
  l'export. Un script par famille : `maisons.py`, `nature.py`… Rien n'est retouché à la main : tout se régénère.
- Couleurs : celles de `scripts/core/palette.gd` ; chaque matériau s'appelle `c_<hex>` et le jeu le remplace par la
  matière peinte (`Models.paint`). Les vitres partagent la matière de `Palette.WINDOW` : elles s'allument la nuit.
- Rôles (les pièces sont fusionnées par rôle) : `corps`, `feuillage_0/1/2` (recoloré selon la saison, nuance gardée),
  `branches` (arbres nus de novembre), `accent` (fleurs ou fruits de saison).
- Une pièce est contrôlée par son **enveloppe convexe** (`DecorCheck`) : ce qui est loin du reste de son groupe a son
  propre rôle (`seuil`, `parvis`, `drapeaux`), sinon l'enveloppe avale ses voisins. Les accessoires fins accrochés au
  mur (gouttières, descentes de zinc) : rôle `detail`, hors du contrôle. Une pièce très détaillée (feuillage : plus de
  600 directions d'arêtes) est approchée par un k-DOP et ses directions dominantes, pour que le contrôle reste rapide.
- Échelle des personnages (1,4 m) ; sol à z = 0 ; l'avant regarde -y dans Blender, +z dans le jeu.

## Utiliser

`Models.instance("maison_0")` : le modèle peint ; `Models.instance("voiture", false, Palette.BLUE)` : un modèle
mobile (texture qui suit l'objet) et sa teinte (matériaux `c_teinte`, `c_teinte_sombre`). Le modèle, un seul objet pour le contrôle du décor. Les collisions restent
celles du village (blocs simples). Chaque modèle passe par sa planche (4 angles) avant d'entrer dans le jeu.

## Où on en est

| Lot | Ticket | Contenu |
|---|---|---|
| 1 | #223 | outillage, planche ; 6 maisons ; 3 arbres, haie, haie taillée, buisson, troncs |
| 2 | #224 | véhicules |
| 3 | #225 | mobilier |
| 4 | #226 | bâtiments visitables |
| 5 | #227 | chantier et objets |
