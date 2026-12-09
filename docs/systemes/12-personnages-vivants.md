# Système · Des personnages vivants

> Chantier Q5b (décision de l'auteur du 03/12/2026, tickets #296 à #300). Ce qui fait le plus « cheap » aujourd'hui :
> des personnages qui glissent, des visages figés, des habitants qui attendent sans rien faire. Référence : Untitled
> Goose Game (un monde qui réagit) et GTA VI (des gens occupés, qui ont une vie).

## Le principe

**Chaque personnage a du poids, une humeur et une occupation.** Il bouge comme un corps (élan, rebond), son visage dit
ce qu'il ressent, il fait quelque chose quand on ne lui parle pas, et il réagit aux bêtises avec une conséquence drôle.

## Le style d'animation (décisions de l'auteur, 07/12/2026)

L'animation fait une grande part de la qualité du rendu. Le style retenu :

- **Fluide, 60 i/s** (pas de stop-motion), avec une **élasticité douce** : le corps s'écrase un peu à l'arrêt et à la
  réception, le ventre suit avec un temps de retard, la tête fait un petit rebond ; jamais de déformation cartoon.
- **Une démarche par caractère**, en données (`data/habitants.json`) : Gérard traîne un peu les pieds, Kévin
  sautille, Calculo marche raide et pressé, Monique trottine, Dubéton roule des épaules, Jean-Pierre bombe le torse.
  On reconnaît quelqu'un de loin à sa silhouette.
- **Réactif d'abord** : le personnage du joueur répond à la touche dans l'image même ; l'animation habille (le buste
  part en avance, rebond à l'arrêt) mais ne retarde jamais le contrôle, sauf pendant une petite scène qu'il a choisie.
- **Les regards** : à moins de 5 m, un habitant suit le joueur des yeux, puis tourne la tête s'il reste ; il revient
  à son occupation quand on s'éloigne ; son regard dit son humeur envers nous (sourire, sourcil froncé, regard
  détourné).
- **La bouche suit les syllabes** du texte qui s'écrit (voyelles ouvertes, consonnes fermées), la moustache à un
  tiers du mouvement ; un petit babillage sonore propre à chaque voix. (Fait au ticket #369 : `Lips`, en conversation
  et en cinématique ; la moustache ne bouge pas encore.)
- **Jamais figé** : respiration (le buste se soulève) et clignements au hasard, jamais en même temps que les voisins.
- **Les tics de caractère, très légers** : rares, à intervalles irréguliers (30 à 90 s), jamais le même deux fois de
  suite, plusieurs variantes par habitant et une ampleur qui change un peu à chaque fois. **On ne doit jamais voir la
  boucle**, même en restant un moment à côté (Gérard regarde sa montre, Calculo ajuste ses lunettes, Monique lisse sa
  jupe, Kévin regarde son téléphone, Dubéton remonte son pantalon).
- **Mouvement secondaire** : cheveux et mèches, pans de tissu (écharpe du maire, cravate, tablier) et gros ventres
  suivent avec un temps de retard et rebondissent à l'arrêt. Les objets portés n'en ont pas.
- **Mains en moufle avec un pouce** : elles se ferment sur un objet, pointent, saluent.
- **Pieds posés** : chaque pied se pose vraiment sur la marche ou le trottoir (le bassin descend, la jambe se plie) ;
  aucun pied ne glisse au sol à l'arrêt.
- **Chutes en burlesque contrôlé** : chute animée (on vacille, on tombe sur les fesses, petit rebond), relevé en deux
  temps, on s'époussette, regard noir ; jamais de poupée de chiffon.
- **Les gestes du joueur** (mécanique ajoutée par l'auteur) : une roue de 4 à 6 gestes (saluer, applaudir, hausser
  les épaules, montrer du doigt…) ; les habitants proches y réagissent (on salue, il salue ; on applaudit au conseil,
  les autres suivent). En coop, on se parle sans mots.

## Le mouvement (#296)

Animation **procédurale**, jouée sur les os simples des modèles de la fabrique (`13-nouvelle-image.md` : bassin,
buste, tête, bras, avant-bras, jambes), sans animations importées, réglée dans une seule table.

| Moment | Ce qu'on voit |
|---|---|
| Démarrer, s'arrêter | Anticipation (le buste part avant), petit rebond à l'arrêt |
| Marcher, courir | Balancement des bras et du buste, inclinaison dans les virages, pas au rythme de la vitesse |
| Porter | Les bras tiennent vraiment la pile ; plus elle est haute, plus on se cambre et on titube |
| Lancer | On arme (recul du buste), on lance (élan), on suit le geste |
| Recevoir, tomber | Écrasement à la réception, chute avec rebond, relevé en deux temps |

**Comment c'est fait** (ticket #296)

- **Le corps mesure son propre mouvement.** Chaque `PersonModel` (joueur, autre joueur, habitant) lit à chaque image
  sa position et son orientation dans le monde, et en tire sa vitesse, son accélération et sa vitesse de virage. Rien à
  brancher chez l'appelant : un habitant qui suit sa journée et le personnage d'un autre joueur ont le même élan.
- **Des ressorts amortis** (`BodyMotion`, pur calcul, testé) donnent le mouvement secondaire :
  - *tangage* : le buste part en avant quand on accélère (anticipation), et dépasse un peu vers l'avant quand on
    s'arrête avant de revenir (rebond) ;
  - *roulis* : on s'incline vers l'intérieur des virages, d'autant plus qu'on va vite ;
  - *tassement* : le corps s'écrase un instant à l'arrêt et à la réception, puis revient ;
  - *titubement* : avec une pile, le buste se cambre en arrière selon sa hauteur, et oscille de plus en plus en marchant.
- **Une démarche par caractère** : `data/mouvement.json` décrit les ressorts et les démarches (cadence, foulée, bras,
  rebond, buste penché ou bombé, roulis des épaules, pieds traînés) ; `data/habitants.json` donne à chacun la sienne
  (`"demarche"`). Le joueur a la démarche « normale ».
- **Ce qu'on tient suit le buste** : la pile de documents est placée dans le repère du buste
  (`PersonModel.body_frame()`), pas du personnage ; cambré ou titubant, on ne la lâche pas des mains.
- **Le contrôle d'abord** : le ressort habille la pose, il ne déplace jamais le personnage ni ne retarde la touche.
- **Tests d'expérience** (`tests/test_elan.gd`) : à l'arrêt, les deux pieds touchent le sol pour chaque démarche ;
  les pieds et les mains ne passent jamais de l'autre côté du corps (pas de membres croisés) en marchant, en portant,
  en lançant ; la pile reste dans les mains ; un démarrage penche en avant, un arrêt rebondit puis se pose ; un virage incline vers l'intérieur ;
  les ressorts restent bornés quoi qu'on leur donne.

## Les visages (#297)

Les visages en volume de la fabrique ont des expressions en données : **neutre, content, étonné, fâché, endormi,
gêné, méfiant** (#315), plus **ennuyé** et **ébloui**. Un événement choisit l'expression et sa durée ; on revient doucement à l'humeur du moment
(`Relations` : un habitant fâché garde un sourcil froncé).

**Comment c'est fait** (ticket #297)

- **La table** `data/visages.json` : un événement → une courte suite d'expressions `[visage, secondes]` (au plus 4 s),
  avec une priorité. Les événements sont ceux des relations (`data/relations.json` : bousculé, tamponné, le projet
  présenté, aidé, envoyé bouler…), plus « dossier jeté » et « attente ».
  - bousculé : la panique (le visage étonné, la tête qui tremble) pendant la chute, puis fâché ;
  - le projet donné : étonné, puis content ;
  - un dossier jeté sous ses yeux : fâché ;
  - on le fait attendre devant les réponses : ennuyé (au bout de 6 s, puis toutes les 9 s).
- **Le réacteur** (`FaceReactions`, pur calcul, porté par chaque `PersonModel`) joue la suite, puis rend le visage
  de repos ou celui de l'humeur. Une petite réaction (l'ennui) ne coupe pas une plus grande (la colère). Le même
  événement reçu deux fois en moins d'une seconde (localement, puis par le réseau) ne la rejoue pas. Ce que le jeu
  impose ensuite (une cinématique, un joueur) garde la main.
- **En douceur** : le visage du modèle change pendant un clignement, on ne le voit jamais sauter.
- **L'humeur du moment** : chaque seconde, le village relit ce que pense chaque habitant du joueur local (`Relations`).
  Fâché, il reste méfiant au repos ; ami, il sourit. Un visage de repos particulier (Gérard qui dort) reste tel quel.
- **Le réseau** : l'hôte envoie les réactions (`Village.npc_face`) ; chaque événement des relations y passe
  (`Relations.record_place`), même s'il n'est compté qu'une fois par jour. L'ennui en conversation reste local, comme
  le face-à-face.
- **Tests d'expérience** (`tests/test_visages.gd`) : chaque événement donne ses visages dans l'ordre puis le repos ;
  le changement se fait pendant un clignement ; les priorités ; un doublon ne rejoue pas ; le retour à l'humeur (fâché :
  méfiant ; réconcilié : le repos) ; le jeu garde la main ; on le fait attendre, il s'ennuie. Capture de référence
  `49d-reactions`.

## Les occupations (#298)

Dans `data/habitants.json`, chaque habitant a des occupations selon l'heure, avec un objet : Gérard balaie,
Monique arrose ses fleurs, Calculo mesure tout au mètre, Sylvie charge son tracteur, Nadia répare un câble… Une
occupation s'interrompt quand on lui parle (il pose l'objet, se tourne) et reprend après. **Aucun habitant ne reste
figé plus de 30 s sans raison.**

**Comment c'est fait** (ticket #298)

- **Les activités** (`data/occupations.json`) : balayer, arroser, mesurer, charger, réparer un câble, lire le journal,
  noter, tamponner, téléphoner, pianoter, marteler, boire un café, distribuer des tracts. Chacune a un objet du kit
  (`tools/kit/outils.py` : balai, arrosoir, mètre ruban, sac de grain, journal, carnet, marteau, tasse…), la main qui
  le tient (droite, gauche, les deux), une boucle de poses (bras, coudes, buste, tête, genoux) de quelques secondes
  jouée en douceur, et ses sons (le balai qui frotte, le coup de tampon, la page qu'on tourne). Ce qui va avec
  paraît devant l'habitant (le pot de géraniums de Monique sur la table du conseil, la bûche où Bernard tape).
- **Qui fait quoi, et quand** : `occupations` de `data/habitants.json` (`occupations_week_end` le samedi et le
  dimanche), selon l'heure de la partie : Gérard balaie la salle du conseil le matin et lit son journal l'après-midi,
  Monique arrose ses fleurs puis prépare la fête, M. Jean-Pierre distribue ses tracts… Le soir au café, on boit un café.
  Tout se calcule avec l'heure (synchronisée) : pareil sur tous les ordinateurs, sans rien envoyer.
- **Le joueur** (`OccupationPlayer`, porté par chaque `PersonModel`) : la pose entre et sort en 0,35 s, l'objet
  paraît et disparaît en grandissant et en rétrécissant ; en marchant, l'objet se range et les bras balancent ; une
  chute, un geste ou une émote passent devant. Deux habitants ne font pas leur geste en mesure (boucle décalée).
- **On lui parle** (`Schedules.held`) : il quitte sa pose, se penche et pose son objet à côté de lui (« poser ») ;
  on s'en va, il le reprend (« prendre ») et s'y remet. Local au joueur qui parle, comme la conversation.
- **Tests d'expérience** (`tests/test_occupations.gd`) : sur toute la journée (semaine et week-end), un habitant
  qu'on voit et qui ne marche pas s'occupe, et chaque boucle bouge en moins de 30 s ; le balai est dans ses mains et
  frotte le sol sans s'y enfoncer ; on lui parle, il pose son objet par terre, puis le reprend ; rien ne paraît
  d'un coup ; en marchant, il range son objet ; Monique verse au-dessus de son pot. Capture de référence
  `49e-occupations`.

**On n'est jamais coincé par un habitant** (fait, essai du chapitre du 04/12) : qui pousse contre un habitant qui se
déplace, sans courir, pendant 1,5 s se faufile à côté de lui (`Player._squeeze_past`) ; son corps compte de nouveau dès
qu'on s'en est écarté. Jamais à côté d'un habitant qui reste à sa place (il n'enferme personne), ni de celui à qui
l'on peut parler (on venait parler à Brigitte et on entrait dedans). Un habitant revenu à sa place autour de la table du conseil enfermait le joueur. Désormais (#299), **il s'écarte lui-même en le disant** (« Pardon ! ») :
voir « Pardon ! » dans les bêtises en chaîne ci-dessous.

## Les bêtises en chaîne (#299)

Une table en données : **événement → réaction**. Jamais de « Game over » (règle 1 du projet), toujours une suite
drôle :

| Événement | Réaction |
|---|---|
| Un dossier jeté par terre | Un habitant le ramasse et vient le rendre en râlant (« C'est à vous, ça ? ») |
| Un habitant bousculé | Il tombe, se relève, s'époussette ; il s'en souvient (souvenir, rumeur) |
| Une chaise à roulettes lancée | Elle renverse ce qu'elle touche ; la secrétaire soupire |
| Un tampon sur un copain | Le tampon reste sur son front jusqu'au soir |
| On pousse contre un habitant | Il s'écarte en disant « Pardon ! », attend qu'on soit passé, reprend sa place |

### Comment c'est fait (ticket #299)

- **La table** : `data/betises.json`, une réaction par ligne, avec ses réglages (distances, durées, répliques de
  `data/dialogues.json`, visages de `data/visages.json`, événement de `data/relations.json`). Le nœud « Betises »
  (`scripts/world/mischief.gd`, classe `Mischief`) les joue ; l'hôte décide, les autres ordinateurs suivent.
- **Les courses** : quand une réaction fait marcher un habitant (aller ramasser, rendre, s'écarter, revenir), il porte
  la méta « course » et les horaires (`Schedules`) le laissent ; l'hôte envoie sa position (15 fois par seconde) comme
  pour un habitant accompagné. Il marche sur la grille des chemins (`NavGrid`, sans les habitants), rangeant son objet
  d'occupation. Son obstacle le suit (pas de mur invisible à sa place). À la fin, il revient à sa place et à son
  orientation ; un habitant qui a un emploi du temps le rattrape en marchant (`Schedules.catch_up`).
- **Un dossier jeté par terre** : une chemise lancée qui s'immobilise au sol (sous 25 cm) ; au bout d'une seconde,
  l'habitant libre le plus proche (12 m ; ni en conversation, ni accompagné, ni assis, ni dans une cinématique) va le
  ramasser (il se penche, le dossier pend à sa main, de face), le rapporte à qui l'a lancé, le lui tend en râlant
  (« C'est à vous, ça ? », visage fâché) et le lui met dans les mains (en haut de sa pile), ou à ses pieds s'il n'est
  pas à portée. Fui plus de 25 s : il le pose là (« Bon. Je le laisse là, hein. »). Bousculé en route : le dossier
  tombe, il rentre. Un peu de sympathie en moins (« papiers_jetes », une fois par jour).
- **Un habitant bousculé** (en courant, ou par une chaise) : relevé, il s'époussette (geste « epousseter », un petit
  nuage de poussière) et le dit (« Non mais ça va pas ? »). Le souvenir et la rumeur existaient (#124, #132).
- **Une chaise lancée** (un choc au-delà de `Prop.CHAIR_CRASH`) : dans un habitant, il tombe (le passager, ou le dernier
  qui l'a poussée, en est tenu pour responsable) ; contre un bureau, ce qui est posé dessus à moins de 1,3 m saute et
  tombe ; la secrétaire, à moins de 16 m, soupire (visage « soupir », « Mes chaises… »), une fois toutes les 20 s au plus.
- **Un tampon sur un copain** (ou un habitant) : la marque s'imprime sur son front (`PersonModel.FOREHEAD`, repère de
  la tête : elle suit ses mouvements) et y reste jusqu'au soir (19 h ; tamponné après 19 h, jusqu'au soir suivant).
  Elle s'efface en rétrécissant, sans disparaître d'un coup.
- **« Pardon ! »** : le joueur pousse contre un habitant (il est à moins de 62 cm devant lui et n'avance presque plus)
  pendant 0,7 s (2,5 s pour celui à qui l'on peut parler : on venait lui parler) : l'habitant s'écarte de 70 cm sur le
  côté libre, le plus loin du joueur (sinon en reculant de biais), en le disant ; il attend que sa place soit dégagée
  (au moins 1,2 s, au plus 8 s), puis la reprend. La poussée se mesure à la distance, pas aux contacts du moteur
  physique : coincé dans l'angle entre la table du conseil et un habitant, la vitesse tombe à zéro et le moteur ne
  signale plus aucun contact (c'est pourquoi on y restait enfermé). S'il ne peut pas s'écarter, se faufiler reste le
  dernier recours.
- Capture de référence `49f-betises` (vitrine des personnages) ; tests d'expérience `tests/test_betises.gd`, un par
  ligne de la table.

## Les petites scènes (#332)

Demande de l'auteur (04/12/2026) : **bien plus de détails, et des petites scènes**. Un geste qui compte (tendre le
projet à un habitant, tamponner, signer…) n'est pas instantané : c'est une scène de **1,5 à 3 secondes, sans
changement de caméra**, où les personnages jouent tous les deux. C'est ce qui fait un rendu travaillé (charte de la DA,
3.9).

| Temps | Ce qu'on voit (exemple : donner le projet à Sylvie) |
|---|---|
| Approche | Le joueur se tourne vers elle ; elle lève les yeux, s'arrête (son occupation attend) |
| Offre | Il tend le projet à deux mains ; elle avance la main |
| Passage | Le projet passe de sa main à la sienne, sans téléportation ; petit bruit de papier |
| Lecture | Elle baisse les yeux sur la feuille, sourcils qui montent |
| Réaction | Son visage dit son avis (content, sceptique), une réplique courte ; elle range la feuille sous le bras |

**Les premières scènes** : donner le projet, tamponner (le bras se lève, le coup, l'encre), glisser dans la boîte
(on se penche, on pousse, le clapet claque), signer (la plume, le paraphe), serrer la main, couper le ruban.

**Règles**

- Données : `data/scenes/*.json` (rôles, étapes, durées, poses, expressions, sons), un petit moteur de scènes qui joue
  les étapes sur les deux corps (mouvement procédural de #296, visages de #297).
- On ne bloque jamais : le joueur peut bouger et partir pendant la scène. Partir ou se faire bousculer l'interrompt
  avec une suite drôle (le projet tombe, l'habitant ramasse en râlant).
- En coop, la scène se joue à l'identique chez tous (l'hôte la lance, chacun la joue localement à partir de la même
  heure de départ).
- Tests d'expérience : durée entre 1,5 et 3 s ; l'objet est dans une main à chaque image ; même déroulé chez deux
  joueurs ; une scène interrompue a sa sortie drôle.

### Comment c'est fait (ticket #332)

- **Les données** : une scène par fichier, `data/scenes/<id>.json` : ses **rôles** (« joueur » ou « habitant »), ses
  **étapes** (nom, durée, pose de chaque rôle, où est l'objet, son, visages, effet, « fragile »), ses **poses** (même
  vocabulaire que les occupations de #298 : bras `[avant, écart]`, coudes, buste, tête, genoux, plus « agite » pour
  des mains qui s'agitent) et son **interruption** (la sortie drôle et la distance qui la déclenche). L'objet est
  dans une main (`droite`, `gauche`, `deux`), passe d'une main à l'autre (`[d'où, vers où]`, en douceur), ou va dans
  un lieu de la scène (la fente de la boîte) ; `objet_range` : il se range en douceur à la fin (sous le bras, dans la
  boîte), rien ne disparaît d'un coup.
- **Le calcul** (`LittleScene`, pur) : à l'instant t, l'étape, la pose fondue champ par champ avec celle d'avant
  (0,18 s), le poids sur le corps (pris en 0,2 s, rendu en 0,35 s), où est l'objet. Tout ne dépend que de t.
- **Le moteur** (`LittleScenes`, « PetitesScenes », sur tous les ordinateurs) : une scène part d'un événement que
  l'hôte envoie déjà à tous (`Props._rpc_feel` pour remettre un document gardé et glisser dans une boîte,
  `Stamps._rpc_mark` pour le tampon) ; chacun la joue chez lui à partir de cet instant : **même déroulé partout**, sans
  message de plus. Le jeu a déjà compté le geste (le document est remis, la boîte l'a reçu, la marque est posée) : la
  scène le montre, elle ne retarde rien. Une copie de l'objet (`PropModels.build`) suit les mains à chaque image ; le
  vrai objet, s'il est encore là chez un client, est caché le temps de la scène.
- **Les corps** : `PersonModel.scene_pose` / `scene_weight`, appliqués après les gestes et les émotes, avant l'élan ;
  le haut du corps seulement, les jambes restent au joueur (il peut marcher pendant). Un habitant s'arrête et se
  tourne vers le joueur (`Schedules.hold`, son occupation attend), puis reprend sa journée. La caméra se rapproche
  comme pour un geste (`CameraRig` : `scene_weight > 0`).
- **Les trois premières scènes** :

| Scène | Déroulé | Interrompue (le joueur part ou tombe pendant une étape fragile) |
|---|---|---|
| `donner` (2,2 s) | il tend le projet à deux mains, elle avance la main (offre) ; la feuille passe de main en main, bruit de papier (passage) ; elle lit, sourcils levés (lecture) ; des cœurs, elle la range sous le bras | la feuille tombe à plat, l'habitant se penche, la ramasse, râle (« On ne lâche pas un document officiel comme une peau de banane ! ») et la range |
| `glisser` (1,7 s) | on se penche, la feuille vise la fente ; on pousse ; le clapet claque, la boîte saute ; on se frotte les mains | la boîte aspire la feuille toute seule et en saute de contentement |
| `tamponner` (1,55 s) | le coup part tout de suite (le jeu reste immédiat) ; on appuie bien ; on regarde la marque ; on souffle sur l'encre (petit nuage) | (le haut du corps seul : marcher ne l'interrompt pas ; une chute l'emporte) |

- Capture de référence `49h-scenes` (vitrine des personnages) ; tests d'expérience `tests/test_petites_scenes.gd`.
- **Ensuite** (mêmes données, même moteur) : signer, serrer la main, couper le ruban, et « montrer » (l'habitant lit
  puis rend la feuille).

## Les animaux (#300)

Des pigeons sur la place, qui s'envolent en groupe quand on court près d'eux (son d'ailes) et reviennent ; le chat de
Monique, qui se promène selon ses habitudes et qu'on peut porter (il sert sa quête).

### Comment c'est fait (ticket #300)

- **Les pigeons** (`scripts/world/pigeons.gd`, posés par #317) : ils ont peur selon la vitesse du passant. On peut
  s'approcher d'eux en marchant jusqu'à 1,4 m. Un passant qui court (plus de 4 m/s) les fait partir de 3,2 m, et Pompon
  aussi, quand il chasse sur la place. La volée part dans **un seul** bruit d'ailes (`ailes`), pas un par oiseau. Ils
  vont se percher, puis reviennent se poser loin des passants. Ce n'est que du décor : chaque ordinateur a les siens.
- **Pompon** (`scripts/world/pompon.gd`, `data/animaux.json`) est l'objet `chat_1` (`data/objets.json`), présent dès le
  début de la partie. On le prend, on le porte, il saute des bras comme avant.
  - **Ses habitudes** dépendent de l'heure :

    | Heure | Ce qu'il fait |
    |---|---|
    | La nuit | Il dort devant chez Monique. |
    | À partir de 7 h 30 | Il l'attend assis sur le parvis de la mairie. |
    | À partir de 10 h | Il flâne sur la place et chasse les pigeons. |
    | À partir de 13 h | Il fait la sieste au soleil, au pied de la jardinière. |
    | À partir de 15 h 30 | Il redescend vers sa rue en traînant. |
    | À partir de 19 h 30 | Il dort sur le seuil. |

    Les lieux, la vitesse et les pauses sont dans les données.
  - **L'hôte le promène.** Il fige l'objet et le fait avancer le long d'un chemin de la grille (`NavGrid`, construite
    une fois, sans les habitants). Il le pose sur le sol (`Village.surface_top`), et la position part sur le réseau
    comme celle de tout objet. Porté, il se laisse faire. Une fois posé, il reste assis 6 s, puis reprend sa journée.
  - **Chaque ordinateur l'anime** d'après ce qu'il voit, sans rien de plus sur le réseau. Les pièces du modèle (tête,
    queue, quatre pattes : rôles du kit, `tools/kit/objets.py`) passent sous des pivots :
    - quand il bouge, il marche, les pattes en diagonale ;
    - porté, il pendouille, regarde partout et ronronne (`miaou` quand on le prend, `ronron` ensuite) ;
    - sinon, il prend la pose de l'heure : assis (il fait sa toilette de temps en temps) ou roulé en boule (il respire).
  - **Sa quête** (`data/quetes/chat_monique.json`) le trouve déjà là. `poser_objet` le fait monter sur le toit, figé
    (meta `fige`) : il n'en descend pas seul. `liberer_objet` le dépose au pied de l'échelle (meta `attend`) : il
    attend qu'on le porte à Monique. Dès qu'on le prend, il reprend sa vie.
- Tests d'expérience (`tests/test_animaux.gd`) :
  - Les pigeons restent devant qui marche et fuient qui court, dans un seul bruit d'ailes.
  - Pompon flâne sur la place à 11 h et rentre dormir chez Monique à 20 h.
  - Porté, il ne bouge plus seul. Posé, il attend, puis repart.
  - Sur le toit, il ne descend pas seul. Descendu, il attend qu'on le prenne.
  - Ses pattes bougent quand il marche, et il est plus bas roulé en boule qu'assis.
- Capture : `49g-animaux` (la vitrine).

## Tests

- Mouvement : aucune pose cassée (membres qui se croisent), pieds au sol à l'arrêt, sur chaque capture.
- Visages : chaque événement donne la bonne expression, puis le retour à l'humeur.
- Occupations : sur une journée accélérée, aucun habitant immobile plus de 30 s hors conversation ou sommeil.
- Réactions : un test par ligne de la table.
- Captures avant/après pour chaque ticket.
