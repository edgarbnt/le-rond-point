# Système · L'interface et la prise en main

> Chantier Q2. Style : papeterie administrative (`../direction-artistique.md`), animée.

## Le principe : un écran propre

Au départ, **rien à l'écran**. Chaque élément d'interface est **débloqué** par le tuto au moment où il sert, avec une
petite mise en scène (il arrive en glissant, une flèche le montre, le reste de l'écran s'assombrit une seconde).
Ensuite, il ne s'affiche **que quand il sert**.

| Élément | Débloqué quand | Visible ensuite |
|---|---|---|
| Liste des actions (bas droite) | La première action possible | Quand une action est possible |
| Pense-bête (haut gauche) | La secrétaire donne la mission | Toujours, sauf en conversation et cinématique ; réduit à une ligne après 10 s sans changement |
| Ce qu'on porte (bas gauche) | Le premier objet pris | Quand on porte quelque chose |
| Notifications (haut centre) | — | Une à la fois, 3 s, file d'attente ; **jamais** dans la zone de la liste d'actions |
| Heure et date | Le carnet s'ouvre la première fois | Dans le carnet ; 3 s au début de chaque journée |
| Popularité, budget | Le carnet s'ouvre la première fois | Dans le carnet ; une notification animée quand ils changent (« +3 popularité ») |
| Touches de rappel du tuto | Pendant le tuto | Disparaissent dès que l'action a été faite deux fois |

## Les zones de l'écran

L'écran est découpé en **zones réservées** ; deux éléments ne partagent jamais une zone. Toutes les positions sont
relatives à la taille de l'écran (16:9, 16:10, 21:9) et à l'échelle d'interface choisie dans les options.

```
┌───────────────────────────────────────────────┐
│ Pense-bête        Notifications               │
│                                               │
│                                               │
│            (monde, bulles des habitants)      │
│                                               │
│ Ce qu'on porte                 Liste actions  │
└───────────────────────────────────────────────┘
```

Les bulles des habitants restent dans le monde, **sous** l'interface, et s'écartent les unes des autres (pas de
chevauchement entre bulles : on les empile verticalement si besoin).

Quand un élément passager prend une zone déjà tenue, l'occupant **cède sa place** pour une raison nommée et la
reprend quand plus aucune raison ne le cache : « Dans les bras » se range pendant la lecture d'une feuille, une
cinématique ou un geste (dont la carte monte du bas de l'écran) ; lever une raison ne le rend pas si une autre le
cache encore (`ArmsIndicator.suppress`).

**Ce qui s'en va tient sa place jusqu'au bout.** Un élément qui se range (animation de sortie) occupe encore sa zone :
rien ne s'y installe avant qu'il soit tout à fait parti, et rien ne part de dessous un élément qui entre. La liste des
actions évite la carte d'un geste tant qu'elle est à l'écran (`Gestures.on_screen`), pas seulement pendant le geste,
et « Dans les bras » ne revient qu'une fois cette carte partie ;
le bilan attend que l'interface de jeu soit rangée pour entrer, et elle attend qu'il soit parti pour revenir. (Deux
chevauchements de ce genre en un jour, essais et audit du 04/12 : la règle vaut pour tout nouvel élément.)

## Le tuto : apprendre en jouant

1. Cinématique, carton « Six semaines plus tard… » (voir `08-mise-en-scene.md`).
2. On arrive devant la mairie. **Bouger** : rappel « ZQSD » en bas, qui disparaît dès qu'on a marché.
3. **Caméra** : rappel « souris », idem.
4. La secrétaire sort et fait signe : la liste d'actions apparaît avec « [E] Parler à Mme … » (première interaction).
5. Conversation : elle explique la mission → **le pense-bête** arrive, mis en scène.
6. Les feuilles du projet sur le banc : **prendre** ; **ce qu'on porte** apparaît.
7. Boîte aux lettres : **glisser** ; le pense-bête coche la ligne (on raye à la main, comme une liste de courses).
8. Un habitant : **donner en main propre**.
9. Fin de l'étape : le **carnet** s'ouvre pour la première fois sur la carte (voir `04-carnet-et-carte.md`).

Chaque étape attend que le joueur **fasse** la chose, sans limite de temps ; aucune étape ne bloque le jeu (on peut
partir faire autre chose ; le rappel revient quand on revient). En coop, chacun a son propre tuto ; au lobby, l'hôte
peut cocher « On connaît déjà » pour tout débloquer.

## Comment c'est construit

- `Hud` (remplace `ui/interface.gd`) : registre des éléments (`HudElement` : id, zone, débloqué, veut être visible),
  qui place chaque élément dans sa zone et anime ses entrées et sorties (`UiMotion`, voir `06-sensations.md`).
- `Onboarding` (remplace `ui/tutorial.gd` et `data/tutoriel.json` garde les étapes) : la suite d'étapes, avec pour
  chacune son déclencheur, ce qu'elle débloque et son rappel.
- Progression retenue dans la sauvegarde (par joueur).
- `Notifications` (`ui/notifications.gd`, ticket #253, en place) : en haut au centre, une à la fois, file d'attente,
  entrée et sortie en glissant ; `Notifications.push(texte, secondes)`.
- `UiAudit` (`core/ui_audit.gd`, ticket #253, en place) : le vérificateur des zones (voir `../qualite.md`). Il sert
  aussi aux bulles des habitants, qui évitent l'interface dessinée au-dessus d'elles (`UiAudit.obstacles`) : elles
  s'empilent, sinon prennent la place libre la plus proche dans l'écran, reliées à leur personnage par un fil.

## Tests

- Au démarrage d'une partie neuve, aucun élément d'interface n'est visible.
- Pour chaque capture de référence : aucun chevauchement, rien hors de l'écran, en 1280×720, 1920×1080 et 2560×1080
  (`tools/godot.sh audit-interface`, en CI ; `tests/test_ui_audit.gd`).
- Le tuto se termine dans la partie scriptée ; un joueur qui saute le tuto a tout débloqué.
