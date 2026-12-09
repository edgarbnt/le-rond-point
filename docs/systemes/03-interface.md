# Système · L'interface et la prise en main

> Chantier Q2, refondu le 04/12/2026 (décision de l'auteur, après les maquettes : piste C, « tout dans le monde »,
> avec ses filets). Style : la charte `../direction-artistique.md` (3.10). La section « Version 2 » ci-dessous fait
> autorité ; les sections suivantes restent valables tant qu'elles ne la contredisent pas (zones, entrées et sorties,
> audit).

## Version 2 · Le monde dit, le papier retient, le jeu rattrape

L'auteur trouvait l'interface « application web » (cadres à liseré, notifications qui couvrent le haut de l'écran).
On vise un **écran presque vide** : l'information vient du monde. Le risque est un joueur qui oublie, passe un
dialogue et perd le fil. Trois règles l'en protègent : le joueur reçoit l'information dans le monde, il ne peut
jamais la perdre, et il n'est jamais perdu longtemps.

**Le papier de l'interface** (09/12/2026) : tout ce qui reste à l'écran sur du papier (ligne d'objectif,
notifications, étape de la carte) est dessiné par `PaperSlip` : un bout de papier scotché, jamais un cadre à liseré
de couleur. Les objectifs ont une case de formulaire qui se coche.

### 1. Le monde dit

| Information | D'où elle vient |
|---|---|
| La mission | Un habitant, un conseiller ou un collègue la dit (bulle) ; l'ordre de mission la retient (2) |
| L'heure, le jour | L'horloge du beffroi, la cloche (chaque heure, le nombre de coups), le carton du matin ; en tête de l'ordre de mission |
| Où aller | Les lieux se reconnaissent de loin (beffroi, enseignes, panneaux) ; la carte du carnet |
| Ce qu'on peut faire ici | Une **pastille de touche** posée près de la chose ou de la personne (« E · Parler »), dans le monde, à la place de la liste en bas à droite |
| Plusieurs choses à faire sur la même cible (parler à un habitant **et** le tamponner) | Les pastilles s'empilent près de la cible, la principale en premier et plus grande (« E · Parler »), les autres en dessous, plus petites (« T · Tamponner ») ; jamais plus de trois ; elles ne se chevauchent pas entre elles ni avec une bulle (audit). Demande de l'auteur, 04/12/2026 |
| Ce qu'on porte | La pile dans les bras, qu'on voit (plus d'étiquette « Dans les bras ») |
| Budget, popularité | Les réactions des gens (applaudissements, râlements) et un « +3 » qui monte de la personne ; les chiffres sont dans le carnet |
| Un moment pour son rôle | L'ordre de mission (une ligne étoilée pour soi), voir 4 |

### 2. Le papier retient : l'ordre de mission

- **Touche maintenue : A (AZERTY ; touche physique Q, `controls.gd` « mission »).** Le personnage sort son ordre de
  mission et le regarde ; la feuille vient en grand devant la caméra, lisible d'un coup d'œil. On relâche, il le
  range. On peut marcher pendant ce temps ; aucune pause.
- **Ce qu'il porte** :
  - en tête, la date et l'heure ;
  - la mission du jour, ligne par ligne, rayée d'un coup de tampon quand c'est fait ;
  - ses moments (une ligne étoilée par rôle qu'il tient) ;
  - au dos, son défi secret.
- **Il se met à jour dans le monde** : quand une ligne change, le personnage jette un œil à son papier pendant une
  seconde (petite scène du haut du corps, sans arrêter la marche), le tampon s'abat, il le range. Plus de
  notification au centre.
- **Rien ne se perd** : la phrase utile d'un dialogue passé trop vite s'inscrit sur l'ordre de mission (« Mme Lemaire :
  le conseil est à 9 h »), avec le même coup de tampon. Le carnet garde les conversations importantes, qu'on peut
  relire (« Ce qu'on m'a dit »).

### 3. Le jeu rattrape : une aide graduée

Le jeu remarque qu'on est perdu et aide de plus en plus, doucement. Le compteur repart à chaque progrès.

| Signal | Ce qui se passe |
|---|---|
| Retour de pause ; un dialogue passé en moins d'une seconde ; reprise de partie | La ligne du moment (« Convoquer le conseil, 3/9 ») apparaît 4 s en haut de l'écran, puis s'efface |
| 60 s sans progrès | Un habitant proche ou un collègue en parle (réplique en données, une par objectif) |
| 90 s sans progrès | Un repère discret dans le monde sur la cible la plus proche (fanion, flèche peinte au sol) |
| 120 s sans progrès | L'indice de la secrétaire générale (le plus vague d'abord), comme aujourd'hui |

Pendant une conversation, une cinématique ou une petite scène, le compteur s'arrête. Rien de tout ça ne coupe ce
que fait le joueur ; une aide déjà vue ne revient pas avant le palier suivant.

**Comment c'est construit (#336).** L'hôte compte (`QuestEngine` : `_stuck`, `_help_step`) : chaque progrès
(un objectif fait, un « 2/3 » de plus, une nouvelle étape) remet le compteur à zéro, efface le repère et recommence
au premier palier. Les paliers ne concernent que la mission (la quête principale) : une quête facultative ne laisse
personne « perdu ».
- 60 s : `QuestEngine.beacon`, envoyé à tous, sur la cible restante la plus proche d'un joueur ; chaque ordinateur
  le montre avec l'épingle (sa flèche au bord de l'écran, sa ligne au sol) ; il s'efface au premier progrès. (Avant
  #365, une réplique « de rattrapage » d'un habitant proche venait à 60 s et le repère à 90 s : retirée, personne ne
  parle au joueur sans qu'il l'ait voulu, `17-clarte.md` §3.)
- 120 s : l'indice de la secrétaire générale (le plus vague d'abord), si un joueur est à portée de voix.
- La ligne du moment (`CatchUp`, chaque ordinateur) : au retour dans la fenêtre après 20 s d'absence, après un
  dialogue fermé en moins d'une seconde, à la reprise d'une partie.
- Rien ne se perd : une réplique qui donne une tâche porte une phrase `retenir` (`data/dialogues.json`) ; dite, elle
  s'inscrit dans `QuestEngine.memo` (envoyé à tous, sauvegardé) : sur l'ordre de mission (« On m'a dit », les trois
  plus récentes) et au carnet, onglet Mission (« Ce qu'on m'a dit »).

### 4. Les moments

L'ordre de mission dit les trois choses que le joueur doit comprendre : **c'est pour moi** (à mon nom, mon rôle),
**c'est facultatif** (« facultatif, mais très apprécié »), et **ce que c'est** (une ligne étoilée). Le moment vécu
est tamponné sur le papier. La récompense en photo (la Gazette du Bourg, maquettes du 04/12) reste une question pour
l'auteur.

### 5. Ce qui reste à l'écran

| Élément | Quand |
|---|---|
| La pastille de touche, près de la cible | Quand une action est possible ; les actions sur ce qu'on porte (poser, lancer, tamponner) en pastilles près du personnage, seulement les deux premières fois (tuto) |
| L'ordre de mission en grand | Tant que A est maintenue |
| La ligne du moment | 4 s, aux signaux du tableau 3 |
| Bulles, conversation dans le monde (5 bis), carnet, documents, cartons, bilan | Comme aujourd'hui, dans le style de la charte |

Retirés de l'écran : le pense-bête, l'éphéméride, le post-it du défi secret, la liste des actions en bas à droite,
« Dans les bras », les notifications au centre.

### 5 bis. La conversation dans le monde (ticket #349, décision de l'auteur du 08/12)

Deux façons ont été comparées (l'écran « en grand », fond sombre et portrait, depuis #193 ; et la conversation dans
le monde). L'auteur a gardé **dans le monde** ; l'écran en grand est retiré.

- **Rien ne couvre le jeu.** Les deux personnages se **font face** : l'habitant s'arrête et se tourne vers le joueur
  (`Schedules.hold`, puis `release` : il rattrape sa journée en marchant), le joueur se tourne vers lui
  (`player.gd`). La caméra vivante (`15-camera.md`) se met de biais pour cadrer les deux visages.
- L'habitant parle dans **sa propre bulle**, au-dessus de sa tête ; « [E] ou clic : continuer » à côté d'elle.
- Les **réponses** arrivent en bulles du joueur, en cascade, à côté de sa tête, la pointe vers lui, du côté opposé à la
  bulle de l'habitant, sans jamais la chevaucher ni sortir de l'écran (`DialogueFocus.reply_layout`, pur et testé).
- **Choisir** : flèches (ou Z/S), ou survol à la souris ; la bulle choisie s'avance vers l'habitant, s'éclaire et
  prend un liseré (0,1 s). **Répondre** : E, Entrée ou clic ; la bulle s'enfonce, rebondit, puis part vers le joueur
  en s'effaçant, les autres s'effacent tout de suite, avec un son. **Pas de chiffres.** Échap : partir.
- Local : le face-à-face se joue chez le joueur qui parle ; un autre joueur voit l'habitant suivre sa journée.

### 6. Tests d'expérience

- **Le joueur distrait** : le joueur virtuel passe tous les dialogues d'un coup, n'ouvre jamais le carnet et part
  parfois dans la mauvaise direction. Il finit le chapitre **sans jamais plus de 120 s sans progrès**, seulement grâce
  aux filets (en CI, à côté de l'essai du chapitre).
  *Comment c'est construit (#337)* : `PROFIL=distrait tools/godot.sh essai-chapitre` (`Playtest.distracted`, en CI
  à côté de l'essai appliqué, en parallèle). Il quitte chaque conversation la première fois (Échap) et n'écoute qu'au
  deuxième passage ; à l'étape du carnet, il passe la fin du tuto (Échap maintenu) ; il ignore les quêtes des
  habitants (elles sont au carnet) ; après un progrès, deux fois sur cinq, il part se promener à 14–22 m et oublie sa
  mission, jusqu'à ce que le repère apparaisse (60 s) ou que l'indice vienne (120 s). Le rapport dit
  combien de fois il s'est perdu et a été rattrapé.
  *La méthode du joueur virtuel* (revue avec l'auteur le 07/12) : une seule façon d'aborder une personne, partout (une
  place libre d'où on la voit, tourné vers elle, même assise à une table) ; un donateur essayé en vain est réessayé
  après 90 s ; le hasard du joueur distrait vient de la graine de la partie (`--graine`), séparé de celui du jeu ; le
  rapport dit, pour le plus long temps mort, la part où **le joueur virtuel** n'avait aucun chemin vers sa cible (ce
  temps-là vient de l'outil, pas forcément du jeu).
- Chaque phrase utile d'un dialogue se retrouve sur l'ordre de mission (test sur les données des conversations).
- L'écran est vide quand on marche sans rien faire après la mise en route (audit d'interface : aucun élément
  visible hors des cas du tableau 5).
- L'ordre de mission en grand est lisible en 1280×720 et ne cache jamais une bulle ni une pastille (audit).

### 7. Mise en place

D'abord un **prototype sur la première étape** du chapitre, avec un build pour l'auteur ; puis tout le chapitre.

- Fait : l'ordre de mission (#334) ; les pastilles de touche (#335 : `KeyPills`, voir `01-interactions.md`), la liste
  en bas à droite et « Dans les bras » retirés. Le tuto des pastilles de ce qu'on porte compte depuis le lancement du
  jeu (pas d'une partie à l'autre : les captures et les essais restent identiques d'une machine à l'autre).

## Le principe : un écran propre (version 1)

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

**Le carton d'ellipse et la conversation ne se partagent jamais l'écran** (essais des PR #354 et #355, 08/12) :
le temps qui saute pendant une conversation la clôt poliment (« Au revoir », sans vexer) ; une conversation engagée
pendant le carton (le matin, juste après « Rentrer dormir ») le fait s'effacer, et ses réponses attendent qu'il soit
tout à fait parti (`EllipseCard.on_screen`, `DialogueFocus.choices_ready`).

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
