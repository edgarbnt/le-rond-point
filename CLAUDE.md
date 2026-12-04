# Le Rond-Point : consignes pour Claude Code

## Protocole de session (obligatoire)

1. **En début de session** : lire `docs/plan.md` (« Où on en est ») et la dernière entrée de `docs/journal.md`,
   puis lister les tickets GitHub ouverts : d'abord ceux étiquetés `bloquant`, puis `bug`, puis ceux du **jalon en cours**.
   Avant de toucher à un système, relire son document dans `docs/systemes/`.
2. **Choisir un ticket** (le premier non bloqué du jalon en cours) et suivre le circuit ci-dessous.
3. **En fin de session** : mettre à jour `docs/plan.md` (cases, « Où on en est ») et ajouter une entrée en haut de
   `docs/journal.md`, dans la PR du ticket.

## Les documents qui font autorité

1. **`docs/gdd.md`** : la vision, les piliers, la **barre de qualité**. Il l'emporte sur tout le reste.
2. **`docs/direction-artistique.md`** : la charte de l'image, « notre patte » (formes, personnages, village du Nord,
   matières, lumière, petites scènes). Elle fait autorité sur l'image ; seul le GDD l'emporte sur elle.
3. **`docs/systemes/`** : comment marche chaque grand système. Écrits **avant** le code, mis à jour avec lui.
4. `docs/cadrage.md` et `docs/fiches/` : décisions passées et réserve d'idées, valables tant qu'ils ne contredisent
   pas les trois premiers.

## Viser la qualité (décision de l'auteur, 02/12/2026)

L'auteur veut un jeu **qui ne fait pas « cheap » ni « jeu web »** : robuste, ergonomique, travaillé, conçu pour le
joueur. Il préfère un travail ambitieux en plusieurs itérations à une solution minimale.

- **Système avant rustine.** Devant un retour ou un bug, chercher d'abord le système qui manque ou qui est mal
  conçu. Une rustine n'est permise qu'une fois pour un même genre de problème ; la deuxième fois, on refait le système
  (document dans `docs/systemes/`, puis code).
- **On peut jeter et refaire** un système entier quand c'est la bonne solution.
- **Fini = soigné** : une fonctionnalité est finie quand elle passe la barre de qualité du GDD (retour visuel et
  sonore, animation d'entrée et de sortie, pas de chevauchement, lisible), pas quand elle fonctionne.
- **Tests d'expérience** : chaque système apporte des tests qui vérifient ce que vit le joueur (voir
  `docs/systemes/README.md`), en plus des tests de code.
- **Grands chantiers** : le travail est organisé en jalons Q1 à Q7 (`docs/systemes/README.md`). Chacun se termine par
  un build que l'auteur joue ; ses retours arrivent en deux colonnes, *ressenti* et *cassé*.

## Circuit de travail : ticket → branche → PR → fusion automatique

- **Un ticket = une tâche faisable en une session**, avec ses critères d'acceptation. Les tickets d'un grand chantier sont créés
  à son début, à partir de `docs/systemes/`, rattachés à son jalon. Un chantier dure plusieurs sessions.
- **Une branche par ticket** : `t<numéro>-<court-nom>` (ex. `t12-visages-peints`), partie de `main` à jour.
- **Une PR par ticket**, avec le modèle et la ligne **`Closes #12`** (mot-clé anglais obligatoire : GitHub ne reconnaît
  pas « Ferme #12 » et le ticket ne se fermerait pas). Vérifications cochées. Ne jamais pousser directement sur `main`.
- **Fusion automatique** : l'action « Fusion automatique » fusionne la PR (squash) dès que les tests sont verts.
  Elle ne fusionne pas une PR en brouillon ni une PR étiquetée `à décider` ou `ne pas fusionner`.
- Si les tests échouent : corriger sur la même branche. Ne jamais désactiver ou contourner un test.

### Taille des tickets (décision de l'auteur, 04/12/2026)

Chaque PR paie un coût fixe (environ 40 min de CI, un essai du chapitre) : on découpe juste ce qu'il faut.

- **Un ticket = une fonctionnalité ou un système qui se juge seul**, faisable en une session (ex. « la fête du
  village », « le chantier mis en scène »). Ni plus gros (une PR impossible à relire), ni plus petit.
- **Les toutes petites corrections** (un test instable, un réglage, une coquille) vont dans le ticket en cours ou sont
  groupées dans une même PR, pas une PR chacune.
- **Pas plus d'une ou deux branches empilées** : au-delà, chaque fusion oblige à tout rebaser. Des tickets qui
  dépendent l'un de l'autre et sont déjà faits peuvent partir dans **une seule PR** (une ligne `Closes #N` par ticket).
- **Un problème qui revient d'une PR à l'autre devient un ticket de système** (document, puis code), au lieu d'être
  corrigé par morceaux dans chaque PR.
- Étiquettes et jalons sont décrits dans `tools/github-organisation.sh` (synchronisés par l'action « Organisation »).

## Droits de décision

| L'agent décide seul | L'agent demande à l'auteur (étiquette `à décider`) |
|---|---|
| Architecture, structure du code, outils, tests ; refaire un système entier | Ce qui contredit le GDD (piliers, barre de qualité, déroulé de la partie) |
| Corrections de bugs | Une mécanique de jeu **absente** du GDD et des documents de système |
| Tout ce que décrivent le GDD et `docs/systemes/`, y compris les nouvelles mécaniques qu'ils prévoient | Direction artistique : changer de style ; nouveaux personnages principaux |
| Écrire et faire évoluer les documents de système dans l'esprit du GDD | Ton de l'humour, textes importants (cinématiques, dialogues clés) |
| Réglages fins (vitesses, tailles, timings, couleurs d'ambiance, lumière) | Ajout ou suppression d'un grand chantier, changement de leur ordre |
| Découpage des grands chantiers en tickets ; choix des sons, musiques et banques libres | Réintroduire de la législation réelle ; ouvrir un nouveau chapitre |
| Inventer l'administration du jeu (formulaires, lettres absurdes) | |

En cas de doute sur une question de design : écrire la question dans le ticket, ajouter `à décider`,
et passer au ticket suivant plutôt que d'inventer. Proposer, dans la question, une recommandation : l'auteur répond
souvent « OK ».

## Règles du projet

1. **Le fun d'abord.** Ne jamais empêcher une bêtise des joueurs (tamponner un copain, jeter un dossier,
   monter sur le bureau du maire). Une erreur doit avoir une conséquence drôle, pas un écran « Game over ».
2. **Pas de législation réelle** (décision de l'auteur, 01/12/2026, `docs/cadrage.md`) : le jeu doit se jouer sans
   rien connaître des lois françaises. L'administration du jeu est inventée et drôle ; aucune règle n'est présentée
   comme vraie. Aucune vraie personne politique ni vrai parti dans le jeu. Le but : construire et améliorer sa ville,
   un chapitre par grand chantier (chapitre 1 : le rond-point).
3. **Tout est pilotable par le code.** Les scènes se construisent en GDScript ; les fichiers `.tscn` restent minimaux.
   Les contenus (quêtes, dialogues, procédures) vont dans des fichiers de données, pas en dur dans le code.
4. **Style visuel** : la charte « notre patte » (`docs/direction-artistique.md`) : grosses têtes, village du Nord,
   volumes doux du kit Blender (`docs/kit.md`), matières réalistes et douces, sans contour, rendu complet (Forward+) avec réglages de qualité (`docs/systemes/05-image.md`).
   Couleurs dans `scripts/core/palette.gd`, matière dans `scripts/core/painted.gd`.
5. **Un écran propre** : aucune interface qui ne serve à l'instant ; rien n'apparaît ni ne disparaît d'un coup ;
   deux éléments d'interface ne se chevauchent jamais (`docs/systemes/03-interface.md`).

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
tools/godot.sh comparer --noms 58,cafe                # compare à main, pixel par pixel (images de différence)
tools/godot.sh shot /chemin/capture.png --autowalk=3  # puis regarder l'image
```

Options de capture (après le nom du fichier) : `--autowalk=SECONDES`, `--spawn=x,z`, `--yaw=RADIANS`, `--shot-at=SECONDES`.
Pour tout changement visuel, faire **2 ou 3 captures ciblées** et les regarder avant de dire que c'est fait.
**Pas de série complète** (`captures` : plus d'une heure en rendu logiciel) : l'audit d'interface sans écran
(`tools/godot.sh audit-interface`, aussi en CI) vérifie toutes les captures de référence ; le ressenti se juge sur le
build que l'auteur joue en fin de chantier (décision de l'auteur, 02/12/2026).
Une seule commande Godot lourde à la fois sur la machine ; une fusion de branche se fait dans une copie de travail à
part (`git worktree`), jamais sous des tests qui tournent.
Un nouvel écran ou une nouvelle mécanique visible : ajouter sa capture à `tools/captures.json`.
Le rendu ici est logiciel et lent : juger le rendu sur la capture, pas la fluidité.
