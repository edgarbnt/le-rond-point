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
| Parties scriptées | (à venir, P5–P6) | Une journée ou une quête se termine par un chemin automatique | À chaque modification de contenu |
| Jeu réel | L'auteur, sur PC | Fluidité, sensation, fun, vrai réseau entre deux machines | À chaque palier |

**Écrire un test** : un fichier `tests/test_<sujet>.gd` avec des méthodes `test_<ce_qui_est_vérifié>()` qui renvoient `""`
si tout va bien, ou un message d'échec. Un test qui a besoin de l'arbre de scène déclare `var tree: SceneTree` et attend
une image (`await tree.process_frame`) après avoir ajouté un nœud.

## Les captures de référence

`tools/godot.sh captures` prend toutes les captures de `tools/captures.json` (nom, titre, description, arguments).
Elles sont **déterministes** : le temps du jeu avance à pas fixe (`--fixed-fps`) et le hasard est le même à chaque
capture, si bien que deux séries du même code sont identiques au pixel près. Un ticket qui change le visuel ajoute sa
capture à `tools/captures.json`.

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
