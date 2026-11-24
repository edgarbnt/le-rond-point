# Journal de bord

> Une entrée par session, la plus récente en haut. Court : ce qui a été fait, les décisions, ce qui reste en suspens.
> Le plan d'ensemble est dans [`plan.md`](plan.md).

## 24/11/2026 · Personnages à grosse tête (ticket #2)

**Fait**
- `PersonModel` refait d'après la planche : tête 0,62 × 0,58 × 0,58 (≈ 1/3 de la hauteur), corps cubique, jambes courtes,
  pivot de tête exposé (pour les expressions du ticket #3). Cotes de la planche réduites de `SCALE = 0,8` pour rester
  à l'échelle du village (≈ 1,1 m avec les cheveux).
- Coiffures : côtés, carré, chignon, casquette, courts. Lunettes et moustache en petits cubes (remplacés par la texture
  peinte au ticket #3).
- Paramètre `role` (`apply_role`) : tenue par défaut + attribut fixe toujours présent (écharpe, badge, chemise verte
  dans la main, gilet orange à bandes + casquette). Joueurs : J1 maire, J2 adjoint(e), J3 secrétaire, J4 agent.
- Capsule de collision, repère et étiquette du joueur calés sur `PersonModel.HEIGHT`.
- Capture `--vitrine` (les 4 rôles côte à côte), ajoutée à `tools/godot.sh captures` (`05-roles.png`).
- Le lanceur de tests compte en échec un fichier de test qui ne se charge pas (avant : il bloquait sans fin).

**Décisions notables**
- Couleurs des tenues de rôle ajoutées à `palette.gd` (reprises de la planche de DA, pas de nouvelle couleur).
- Les joueurs ne portent plus leur couleur J1–J4 sur le corps : la tenue du rôle l'emporte, la couleur reste sur l'étiquette.

- La capture `02-mairie` entre vraiment dans la mairie (départ dans l'axe de la porte : avant, J1 butait sur le mur).

**En suspens**
- Ticket suivant : #3 (visages peints), qui s'appuie sur le pivot `head` et les options lunettes / moustache.

## 24/11/2026 · Préproduction complète, socle, outillage

**Fait**
- Recherche d'idées de projet, choix du jeu « Le Rond-Point ».
- Prototypes web : 6 pistes graphiques, fusion retenue (piste H), prototype jouable de la quête DETR (`prototypes/web/`).
- Choix technique : Godot 4.5, GDScript, coop hôte + clients, GodotSteam plus tard.
- Projet Godot : village porté, déplacement 3e personne, caméra, vue en coupe de la mairie, coop en réseau local
  jusqu'à 4 joueurs, tests, CI, LFS.
- Préproduction : cadrage, rôles et mécaniques, 41 règles sourcées, 12 fiches d'étape, histoire
  (cinématique dans la voiture, élections en tutoriel, épilogue de réélection), direction artistique et planche.
- Outillage : journal de partie, rapports de bug F8, affichage de débogage F3, modèles de tickets, plan de production.

**Décisions notables**
- Les deux employés de la mairie ne peuvent pas être candidats (Code électoral, art. L231) : c'est le gag d'ouverture.
- La défaite drôle est passée en épilogue (mars 2032).
- Interface « papeterie administrative », documents en chemises de couleur, badge pour l'adjoint(e).

**Organisation (fin de session)**
- Jalons P2 à P20, étiquettes, fusion automatique des PR aux tests verts, droits de décision dans `CLAUDE.md`.
- Palier P3 découpé en tickets (#2 à #10). Bug #1 (texte STOP coupé) corrigé par le premier passage
  ticket → branche → PR, avec un test de non-régression.

**En suspens**
- 11 règles `a_verifier` dans `data/regles.json` ; nombreux points « à sourcer » dans les fiches.
- Prochain palier : P3 · Nouveau look.
