# Le Rond-Point : consignes pour Claude Code

## Protocole de session (obligatoire)

1. **En début de session** : lire `docs/plan.md` (« Où on en est ») et la dernière entrée de `docs/journal.md`,
   puis lister les tickets GitHub ouverts : d'abord ceux étiquetés `bloquant`, puis `bug`, puis ceux du **jalon en cours**.
2. **Choisir un ticket** (le premier non bloqué du jalon en cours) et suivre le circuit ci-dessous.
3. **En fin de session** : mettre à jour `docs/plan.md` (cases, « Où on en est ») et ajouter une entrée en haut de
   `docs/journal.md`, dans la PR du ticket.

## Circuit de travail : ticket → branche → PR → fusion automatique

- **Un ticket = une tâche faisable en une session**, avec ses critères d'acceptation. Les tickets d'un palier sont créés
  au début du palier, à partir de `docs/plan.md` et des fiches (`docs/fiches/`), rattachés au jalon du palier.
- **Une branche par ticket** : `t<numéro>-<court-nom>` (ex. `t12-visages-peints`), partie de `main` à jour.
- **Une PR par ticket**, avec le modèle et la ligne **`Closes #12`** (mot-clé anglais obligatoire : GitHub ne reconnaît
  pas « Ferme #12 » et le ticket ne se fermerait pas). Vérifications cochées. Ne jamais pousser directement sur `main`.
- **Fusion automatique** : l'action « Fusion automatique » fusionne la PR (squash) dès que les tests sont verts.
  Elle ne fusionne pas une PR en brouillon ni une PR étiquetée `à décider` ou `ne pas fusionner`.
- Si les tests échouent : corriger sur la même branche. Ne jamais désactiver ou contourner un test.
- Étiquettes et jalons sont décrits dans `tools/github-organisation.sh` (synchronisés par l'action « Organisation »).

## Droits de décision

| L'agent décide seul | L'agent demande à l'auteur (étiquette `à décider`) |
|---|---|
| Architecture, structure du code, outils, tests | Toute nouvelle mécanique de jeu ou changement de règle du cadrage |
| Corrections de bugs | Direction artistique : nouveau style, couleurs hors palette, nouveaux personnages |
| Réglages fins dans l'esprit des docs (vitesses, tailles, timings) | Ton de l'humour, textes importants (cinématiques, dialogues clés) |
| Découpage des paliers en tickets | Ajout ou suppression d'un palier, changement d'ordre |
| Détails d'implémentation des fiches d'étape | Tout ce qui contredit `docs/cadrage.md` ou une fiche |
| Sourcer une règle (avec sa source) | Présenter comme vraie une règle non sourcée (interdit) |

En cas de doute sur une question de design : écrire la question dans le ticket, ajouter `à décider`,
et passer au ticket suivant plutôt que d'inventer.

## Règles du projet

1. **Le fun d'abord.** Ne jamais empêcher une bêtise des joueurs (tamponner un copain, jeter un dossier,
   monter sur le bureau du maire). Une erreur doit avoir une conséquence drôle, pas un écran « Game over ».
2. **Tout ce qui est présenté comme vrai doit l'être.** Chaque règle administrative utilisée dans le jeu
   est stockée avec sa source (texte de loi, site officiel). Si une règle n'est pas vérifiée,
   la marquer `a_verifier` et ne pas l'afficher dans le bouton « C'est vrai ? ».
   Ne jamais inventer un numéro d'article. Aucune vraie personne politique ni vrai parti dans le jeu.
   Les règles sont dans `data/regles.json` (statuts `verifie`, `source_officielle`, `a_verifier`), détaillées dans `docs/procedures.md`.
   Un test vérifie que toute règle affichable a au moins une source.
3. **Tout est pilotable par le code.** Les scènes se construisent en GDScript ; les fichiers `.tscn` restent minimaux.
   Les contenus (quêtes, dialogues, procédures) vont dans des fichiers de données, pas en dur dans le code.
4. **Style visuel (piste H)** : volumes cubiques, couleurs et matière peinte de la piste B, ombre douce, sans contour.
   Couleurs dans `scripts/core/palette.gd`, matière dans `scripts/core/painted.gd`.

## Conventions de code

- GDScript typé (`var x := …`, types de retour). Identifiants en anglais ; commentaires, textes du jeu et docs en français.
- Une classe par fichier avec `class_name`. Dans les tests, précharger avec un alias différent du `class_name`.
- Touches déclarées dans `scripts/core/controls.gd` en **touches physiques** (ZQSD = WASD).

## Réseau

- Chaque joueur fait autorité sur son personnage ; l'hôte fait autorité sur tout le reste (objets, quêtes, PNJ).
- Les joueurs apparaissent via le `MultiplayerSpawner` de `scripts/main.gd` (fonction appelée sur tous les ordinateurs).
- Un nœud synchronisé crée son `MultiplayerSynchronizer` dans `_init()` et fixe son autorité dans `_enter_tree()`.
- Tout effet visuel « local » (vue en coupe, caméra) ne réagit qu'au joueur local (`Player.is_local()`).
- Les objets (`Prop`, données dans `data/objets.json`) : physique calculée chez l'hôte seulement (moteur Jolt), clients figés qui suivent la position reçue.

## Journaux et bugs

- Jamais de `print()` dans le jeu : `Log.info("catégorie", "message")` (voir `docs/qualite.md`).
- Le dernier journal de partie : `tools/godot.sh journaux`. F8 en jeu crée un rapport de bug, F3 affiche le débogage.

## Vérifier son travail

```bash
tools/godot.sh test                                   # doit afficher « 0 échec(s) »
tools/godot.sh coop-test                              # doit afficher « Coop : OK »
tools/godot.sh captures                               # captures de référence (tools/captures.json) dans .tools/captures/
tools/godot.sh shot /chemin/capture.png --autowalk=3  # puis regarder l'image
```

Options de capture (après le nom du fichier) : `--autowalk=SECONDES`, `--spawn=x,z`, `--yaw=RADIANS`, `--shot-at=SECONDES`.
Pour tout changement visuel, faire une capture et la regarder avant de dire que c'est fait.
Un nouvel écran ou une nouvelle mécanique visible : ajouter sa capture à `tools/captures.json`. À chaque PR, l'action
« Captures » commente la PR avec les captures modifiées (avant / après) : regarder ce commentaire après avoir poussé.
Le rendu ici est logiciel et lent : juger le rendu sur la capture, pas la fluidité.
