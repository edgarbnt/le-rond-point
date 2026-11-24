# Journal de bord

> Une entrée par session, la plus récente en haut. Court : ce qui a été fait, les décisions, ce qui reste en suspens.
> Le plan d'ensemble est dans [`plan.md`](plan.md).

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

**En suspens**
- 11 règles `a_verifier` dans `data/regles.json` ; nombreux points « à sourcer » dans les fiches.
- Vérifier la CI GitHub après l'ajout des journaux.
- Prochain palier : P3 · Nouveau look.
