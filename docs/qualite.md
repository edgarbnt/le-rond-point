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
