# Qualité : journaux, bugs, tests

## Les journaux de partie

Chaque lancement du jeu écrit un fichier `partie_AAAAMMJJ_HHMMSS.log` (les 10 derniers sont gardés) :

| Système | Dossier |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Le Rond-Point\logs` |
| Linux | `~/.local/share/godot/app_userdata/Le Rond-Point/logs` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Le Rond-Point/logs` |

Format d'une ligne : `date heure.ms [NIVEAU] [catégorie] (j<identifiant réseau>) message`.
Les erreurs et avertissements du moteur (erreurs de script, `push_error`…) sont capturés automatiquement, catégorie `moteur`.

**Dans le code** : `Log.debug/info/warn/error("catégorie", "message")`. Catégories utilisées : `jeu`, `reseau`, `joueurs`,
`menu`, `bug`, `test`, `outils`, `moteur`. En ajouter au besoin (`quete`, `objets`, `audio`…), en minuscules sans accent.
Ne jamais utiliser `print()` directement dans le jeu.

## Signaler un bug

1. En jeu, appuyer sur **F8** au moment du problème. Un dossier est créé dans `…/Le Rond-Point/rapports/` avec
   `capture.png`, `journal.txt` (500 dernières lignes) et `etat.json` (version, système, réseau, joueurs).
2. Ouvrir un ticket GitHub avec le modèle **Bug** et y glisser ces fichiers.
3. **F3** affiche les informations de débogage (images par seconde, réseau, position, nombre d'erreurs, chemin du journal).

## Les tests

| Niveau | Commande | Ce qui est vérifié | Quand |
|---|---|---|---|
| Unitaires | `tools/godot.sh test` | Logique pure, données (`regles.json`, fiches), village, journal | À chaque modification, en CI |
| Coop | `tools/godot.sh coop-test` | Un hôte et un client se voient bouger | À chaque modification du réseau, en CI |
| Captures | `tools/godot.sh captures` | Série d'images de référence à regarder (liste : `tools/captures.json`) | À chaque modification visuelle |
| Comparaison | `tools/godot.sh comparer [--noms 58,cafe]` | Compare les captures à celles de `main`, pixel par pixel : rapport et images de différence | À chaque modification visuelle |
| Interface | `tools/godot.sh audit-interface [--noms 58,cafe]` | Sur chaque capture de référence, en 1280×720, 1920×1080 et 2560×1080 : aucun élément d'interface n'en chevauche un autre ni ne sort de l'écran, aucune bulle n'en chevauche une autre | À chaque modification de l'interface, en CI |
| Parties scriptées | (à venir, P5–P6) | Une journée ou une quête se termine par un chemin automatique | À chaque modification de contenu |
| Jeu réel | L'auteur, sur PC | Fluidité, sensation, fun, vrai réseau entre deux machines | À chaque palier |

**Écrire un test** : un fichier `tests/test_<sujet>.gd` avec des méthodes `test_<ce_qui_est_vérifié>()` qui renvoient `""`
si tout va bien, ou un message d'échec. Un test qui a besoin de l'arbre de scène déclare `var tree: SceneTree` et attend
une image (`await tree.process_frame`) après avoir ajouté un nœud.

## Les captures de référence

`tools/godot.sh captures` prend toutes les captures de `tools/captures.json` (nom, titre, description, arguments).
Depuis le ticket #249, le jeu est en **rendu complet (Forward+, Vulkan)** : sans carte graphique, les captures passent
par Vulkan logiciel (lavapipe, paquet `mesa-vulkan-drivers`, installé au besoin par `tools/godot.sh`), environ 35 s
par capture. `RENDU=compat tools/godot.sh shot …` prend une capture avec l'ancien rendu OpenGL (plus rapide, moins
fidèle : pour un essai, pas pour juger l'image). Pour régler la lumière à l'œil sans toucher au code :
`AMB_TEST='{"ssao_intensity":3,"gain_soleil":1.5}' tools/godot.sh shot …` (propriétés d'`Environment`, plus
`gain_soleil` et `gain_ambiant`, voir `scripts/world/ambiance.gd`).
Elles sont **déterministes** : le temps du jeu avance à pas fixe (`--fixed-fps`) et le hasard est le même à chaque
capture, si bien que deux séries du même code sont identiques au pixel près. Un ticket qui change le visuel ajoute sa
capture à `tools/captures.json`.

### Comparer aux captures de main (ticket #164)

`tools/godot.sh comparer` prend les captures de la branche (`.tools/captures/`) et les compare à celles de la dernière
version de `main`, prises une fois dans un checkout de `main` et gardées dans `.tools/captures-ref/<commit>/`. Pour
chaque capture, le rapport dit `=` (identique au pixel près), `léger` (moins de 0,05 % des pixels), `CHANGÉE` (avec la
part des pixels et la zone qui les contient), `nouvelle` ou `manquante`. L'image de différence
(`.tools/captures/differences/<nom>.png`) montre la capture en gris pâle et les pixels changés en rouge : on voit
d'un coup d'œil si le changement est bien là où on l'attendait, et seulement là. `--noms` limite la série (une partie
du nom suffit), `--reference DOSSIER` compare à un autre dossier. Un pixel compte comme changé si une composante
diffère de plus de 12/255 (`ImageDiff`).

**Valider, c'est fusionner** : une fois la PR fusionnée, ses captures deviennent la référence des suivantes. Rien
n'est versionné ni envoyé en CI (la galerie des PR a été retirée à la demande de l'auteur, ticket #50).

### Vérifier l'interface (ticket #253)

Le vérificateur `UiAudit` (`scripts/core/ui_audit.gd`) regarde l'interface affichée et signale trois défauts :
**chevauchement** (deux éléments d'interface se recouvrent de plus de 2 pixels), **bulles** (deux bulles d'habitants
se recouvrent) et **hors de l'écran** (un élément dépasse du bord de plus d'un pixel). Les mesures sont en pixels
d'interface (base 1280 × 720, étirée) ; les éléments penchés (post-it) sont comparés tournés, pas par leur boîte droite.

**Ce qu'est un élément d'interface**, sans liste à tenir à jour : chaque `Control` visible (opacité > 5 %) posé dans
un `CanvasLayer`. Les simples conteneurs de mise en page (`Control` nu sans dessin, `BoxContainer`,
`CenterContainer`…) ne comptent pas : on regarde leurs enfants. Le reste passe par des **marques** que l'élément pose
lui-même :

| Marque | Pour | Exemples |
|---|---|---|
| `UiAudit.mark(c, UiAudit.VEIL)` | Un voile ou fond plein écran voulu : ce qui est dessous n'est pas comparé à ce qui est dessus | Écran de dialogue, menu, carton de l'ellipse, tuto qui montre un élément |
| `UiAudit.mark(c, UiAudit.BUBBLE)` | Une bulle d'habitant | `SpeechBubble` |
| `UiAudit.mark(c, UiAudit.GROUP)` | Un conteneur dont on vérifie les enfants un par un | |
| `UiAudit.mark(c, UiAudit.IGNORED)` | Hors vérification | Affichage de débogage (F3) |
| `UiAudit.set_shapes(c, func() -> Array: …)` | Un `Control` plein écran qui ne dessine qu'une carte : les rectangles vraiment dessinés | Carte du tuto, des gestes, réponses de l'écran de dialogue |

Un nouvel élément d'interface n'a rien à faire s'il occupe exactement son rectangle ; sinon il pose sa marque.

**Où il tourne** :

- `tools/godot.sh audit-interface` (en CI) : chaque capture de `tools/captures.json` est rejouée **sans écran**
  (rapide : environ 2 minutes pour toute la série) aux trois tailles, l'une après l'autre dans la même partie ; une
  ligne par défaut, et la commande **échoue** s'il y en a un (« Interface : OK » sinon). Rapports :
  `.tools/audit-interface/<nom>.interface.json`. Options : `--noms`, `--tailles 1280x720,3440x1440`, `--jobs N`.
- Chaque capture (`tools/godot.sh shot`, `captures`) vérifie aussi l'interface à sa taille (`SHOT_SIZE`) : résultat
  dans le journal (catégorie `interface`) et dans `<capture>.interface.json` ; s'il y a un défaut,
  `<capture>.interface.png` entoure les éléments fautifs (rouge : chevauchement, orange : hors de l'écran).
- En jeu, **F3** affiche une ligne « Interface » : le nombre d'éléments vus et le premier défaut.

Les bulles des habitants (`Dialogue.resolve`) évitent les autres bulles et les éléments d'interface dessinés
au-dessus d'elles (`UiAudit.obstacles`) : empilées, sinon la place libre la plus proche dans l'écran.

## Définition de « terminé » pour une tâche

1. Les tests existants passent (`tools/godot.sh test`, et `coop-test` si le réseau est touché).
2. Un test couvre la nouvelle logique quand c'est possible.
3. Pour un changement visuel : une capture a été faite et regardée.
4. Aucune nouvelle erreur dans le journal d'une partie de test (`tools/godot.sh journaux`).
5. `docs/plan.md` est à jour (case cochée) et une ligne est ajoutée au journal de bord de la session.

## Organisation sur GitHub

- **Jalons** : un par palier du plan (P2 à P20). **Tickets** : une tâche par session, rattachée à son jalon.
- **Étiquettes** : `bug`, `idée`, `technique`, `contenu`, `DA`, `documentation`, `bloquant`, `à décider`, `ne pas fusionner`.
- **PR** : une par ticket ; fusion automatique quand les tests sont verts, sauf brouillon, `à décider` ou `ne pas fusionner`.
- Détails du circuit et droits de décision : `CLAUDE.md`.

## Gestion des bugs connus

Les bugs sont des tickets GitHub avec l'étiquette `bug`. Un bug bloquant passe avant la suite du plan.
Quand un bug est corrigé, on ajoute si possible un test qui l'aurait détecté.

**Le jeu figé à la compilation des shaders (ticket #318).** Godot 4.5 se bloquait au hasard (fil principal arrêté,
fils de travail en attente d'un verrou qu'il tient) quand il devait compiler des shaders neufs : premier lancement,
cache vidé, shader modifié. Sur une machine à 4 cœurs, environ une capture sur deux restait figée, `main` compris.
Les fils de travail par défaut (un par cœur) étaient tous pris. Avec `threading/worker_pool/max_threads=16`
(`project.godot`), aucun des essais qui bloquaient ne s'est figé. Le test `test_quality` garde ce réglage.

## Le joueur virtuel et le film d'une partie (ticket #269)

Les tests vérifient le code ; le **joueur virtuel** vérifie ce que vit le joueur. Il joue la cinématique, le tuto et
l'étape 1 du rond-point **comme un débutant** : il ne lit que ce qu'un joueur voit (étape du tuto et sa flèche,
pense-bête, liste des actions, écran de conversation) et n'agit qu'en appuyant sur les touches que la liste affiche
(vrais évènements de touche). Il se déplace par la grille des chemins (`scripts/core/nav_grid.gd`, A* sur les
obstacles du village).

- `--essai[=SECONDES]` : le lancer dans une partie (voir `scripts/core/playtest.gd`). Sans écran et à pas fixe, c'est
  rapide (moins d'une minute) : `.tools/godot/… --headless --fixed-fps 10 --path . -- --solo --tutoriel --ecran-neuf
  --sans-cinematique --essai=300`.
- `tools/godot.sh film [dossier]` : la même partie, **filmée** en rendu complet logiciel (`.tools/film/partie.mp4`),
  avec des planches d'images (une toutes les 5 s) à regarder, et le journal de la partie (`partie.txt`).
- Son rapport (catégorie « essai », ligne `RAPPORT_ESSAI`) : durée de chaque étape, nombre de fois où il s'est
  retrouvé bloqué, défauts d'interface vus pendant la partie (UiAudit toutes les 2 s).

Ce qu'il a déjà trouvé (02/12/2026) : le E de « suite » du tuto faisait aussi l'action devant soi ; « Lire » disparaissait
de la liste derrière « Lancer » et « Poser » ; une bulle passait un instant sur la fiche qui venait d'apparaître.
