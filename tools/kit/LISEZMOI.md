# Kit Blender : l'essai (ticket #214)

La planche d'essai du 01/12/2026 (`docs/da/planche-essai-kit-blender.png`) : 3 objets × 3 façons (le code actuel,
le kit Blender, un pack libre repeint). Décision de l'auteur : le kit Blender, partout.

- `essai_kit.py` : modélise la maison, la camionnette et l'arbre (Blender 5.3 en module Python : `pip install bpy`).
  `python essai_kit.py -- <dossier de sortie>` → `.glb` ; matériaux `c_<couleur>` (palette du jeu).
- `essai_planche.gd.txt` : le rendu de la planche dans le jeu (même lumière, matière peinte). À renommer en `.gd`
  pour s'en servir : `godot --path . -s essai_planche.gd -- <glb du kit> <packs> <sortie>` (avec un écran, xvfb).

Point de départ du vrai kit : à reprendre proprement au début du chantier.
