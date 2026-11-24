# Le Rond-Point : consignes pour Claude Code

## Protocole de session (obligatoire)

1. **En début de session** : lire `docs/plan.md` (section « Où on en est ») et la dernière entrée de `docs/journal.md`.
   Vérifier les tickets GitHub ouverts avec l'étiquette `bug`.
2. **Pendant** : suivre le palier en cours ; respecter la « définition de terminé » de `docs/qualite.md`.
3. **En fin de session** (ou avant de rendre la main pour longtemps) : cocher les cases de `docs/plan.md`, mettre à jour
   « Où on en est », ajouter une entrée en haut de `docs/journal.md`, commiter et pousser.

Jeu coop (1 à 4) en 3ᵉ personne, Godot 4.5, satire exacte de l'administration française.
Lire `docs/cadrage.md` (décisions qui font autorité) puis `docs/conception.md` avant tout travail de gameplay.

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

## Journaux et bugs

- Jamais de `print()` dans le jeu : `Log.info("catégorie", "message")` (voir `docs/qualite.md`).
- Le dernier journal de partie : `tools/godot.sh journaux`. F8 en jeu crée un rapport de bug, F3 affiche le débogage.

## Vérifier son travail

```bash
tools/godot.sh test                                   # doit afficher « 0 échec(s) »
tools/godot.sh coop-test                              # doit afficher « Coop : OK »
tools/godot.sh captures                               # captures de référence dans .tools/captures/
tools/godot.sh shot /chemin/capture.png --autowalk=3  # puis regarder l'image
```

Options de capture (après le nom du fichier) : `--autowalk=SECONDES`, `--spawn=x,z`, `--yaw=RADIANS`, `--shot-at=SECONDES`.
Pour tout changement visuel, faire une capture et la regarder avant de dire que c'est fait.
Le rendu ici est logiciel et lent : juger le rendu sur la capture, pas la fluidité.
