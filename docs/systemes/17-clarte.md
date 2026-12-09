# Système · La clarté : savoir quoi faire, sans bruit autour

> Chantier **Q5c · Clarté et carte** (décision de l'auteur du 09/12/2026, après avoir joué le build 0.2.0) :
> « Ce n'est vraiment vraiment pas clair ce qu'on doit faire. Il faudrait que les quêtes soient très explicitement
> dites : "la première étape vers la construction du rond-point est de convaincre les habitants : convainquez
> 5 habitants"… et qu'on doive la fermer nous-mêmes pour bien l'avoir lue. Là ça fait très brouillon avec toute la
> multitude des interactions affichées + les bulles des gens. »
>
> Ce sont des problèmes **qui reviennent** (Q2 : `01-interactions.md`, `10-attention.md`, `03-interface.md`). Ce
> document refait les règles au lieu d'ajouter une rustine de plus. Il l'emporte sur ces trois documents là où ils
> se contredisent.

Quatre parties, chacune un ticket : **dire l'étape**, **une action à la fois**, **la parole en ordre**, et les
**petits défauts** du build.

## 1. Dire l'étape

### Ce que voit le joueur

- **La carte d'étape.** Quand une étape de la mission commence, une grande carte cartonnée arrive au centre de
  l'écran (glisse d'en bas et se pose de travers, 0,3 s, un coup de tampon « MAIRIE ») :

  ```
  ÉTAPE 1 SUR 10 · FAIRE CONNAÎTRE LE PROJET
  Avant de construire quoi que ce soit, le village doit savoir ce qu'on prépare.

  ▸ Glisser le projet dans 3 boîtes aux lettres
  ▸ Le donner en main propre à 2 habitants

                    [M] Voir sur la carte     [E] C'est parti
  ```

  Le titre dit l'étape et sa place dans le chantier ; une phrase dit **pourquoi** ; chaque objectif dit **quoi**,
  avec un verbe et un nombre. Le joueur la **ferme lui-même** (E, Entrée ou clic) ; la touche ne répond qu'après
  0,8 s, pour qu'on ne la ferme pas sans l'avoir vue en appuyant sur E pour autre chose. **M** la ferme et ouvre la
  carte sur les cibles de l'étape.
- En **solo**, le jeu se met en pause derrière la carte. En **coop**, il continue, le personnage s'arrête, et chacun
  ferme sa carte.
- Une **quête d'habitant** acceptée a sa carte aussi, plus petite (le portrait de l'habitant à la place du tampon),
  fermée de la même façon.
- **La ligne d'objectif.** Une fois la carte fermée, l'objectif reste écrit **en haut à gauche**, sur une bande de
  papier, tant que l'étape dure :

  ```
  FAIRE CONNAÎTRE LE PROJET
  ▸ Glisser le projet dans les boîtes aux lettres   1/3
  ▸ Le donner en main propre                         0/2
  ```

  Quand un compteur avance, le chiffre rebondit, un petit son ; un objectif fini est rayé d'un coup de tampon puis
  s'efface. L'étape finie : la bande se tamponne « FAIT », sort, et la carte de l'étape suivante arrive.
- Elle **remplace** la ligne du moment (`MissionNote`) et ses rappels (`CatchUp`), et l'annonce « Votre moment » :
  les moments des rôles restent sur l'ordre de mission (A) et au carnet, sans bandeau.
- Elle s'efface (fondu) pendant une conversation, une cinématique, et quand la carte ou le carnet sont ouverts.

### Comment c'est construit

- **Les textes sont dans les données** (`data/quetes/rond_point.json`) : chaque étape gagne `pourquoi` (une phrase)
  et chaque objectif un `texte` court avec un verbe et, s'il compte, son `nombre` (déjà là pour la plupart). Les
  quêtes des habitants (`data/quetes/*.json`) gagnent `pourquoi` de même.
- **`StepCard`** (`scripts/ui/step_card.gd`) : la carte d'étape ; son contenu se calcule à part
  (`StepCard.content(step)`, pur). Elle attend que rien ne soit déjà au centre de l'écran (dialogue, carton).
- **`ObjectiveStrip`** (`scripts/ui/objective_strip.gd`) : la ligne d'objectif, lue sur `QuestEngine` (objectifs de
  l'étape et leurs compteurs) à chaque changement.

**Fait (ticket #363).** `StepCard` est dans la couche du dessus de l'interface ; elle fait la file des cartes (l'étape
de la mission passe avant les quêtes d'habitants ; une étape dépassée avant d'être lue laisse la place à la suivante),
attend son tour (`can_show`), se met en pause en solo, avale les appuis sur E pendant `ARM`. Les quêtes déjà
découvertes à la reprise d'une partie ne s'annoncent pas. La carte d'une quête d'habitant porte le tampon « QUÊTE »
(le portrait viendra avec les fiches de la carte, #367) ; la touche M sur la carte d'étape viendra avec la carte (#366).
Dans les parties automatiques (captures, tests, parties scriptées), les cartes ne s'ouvrent pas, sauf
`--cartes-etape` et le joueur virtuel, qui les lit 1,5 s puis les ferme comme un joueur. Le tuto débloque l'objectif
après la secrétaire (étape « Votre mission » : le voile laisse voir la ligne). `MissionNote` (la ligne du moment) est
supprimée ; `CatchUp` ne garde que le repère de 90 s ; « Moment vécu » passe par les notifications. Captures
`49i-carte-etape` et `49j-ligne-objectif`. La ligne et les notifications (en haut au centre) ne se chevauchent
jamais : la ligne réserve sa place finale (`reserved_right`), la notification glisse de côté vers elle, et la ligne
n'entre qu'une fois la place libre (`may_enter`) ; si la ligne s'élargit sous une notification, celle-ci se pousse.
La notification s'écarte de même de la fiche cartonnée en haut à droite (`GaugeCard.GROUP`, `Notifications._right_limit`) ;
si elle ne tient pas entre la ligne et la fiche (`fits_beside`), elle passe sous la ligne ; si la place change pendant
qu'elle est là, elle sort et revient à la bonne place (#365, essai « distrait »).

## 2. Une action à la fois

> Remplacé par « L'action voulue » (`18-le-jeu-qui-comprend.md` §1, décision de l'auteur après le build 0.3.0) :
> une pastille pour l'action voulue, les autres actions toujours en bas à droite.

### Ce que voit le joueur

- **Une seule pastille**, sur **une seule cible** : la chose ou la personne qu'on vise, avec l'action principale
  (E). Si la même cible a une deuxième action utile (« [T] Parler » quand E sert à donner), elle s'affiche **petite**,
  sous la première. Jamais plus de deux, jamais deux cibles à la fois (le repli sur T vers une *autre* cible
  disparaît : on vise d'abord, on agit ensuite).
- **Les actions sur ce qu'on porte** (lire, poser, lancer, tamponner) s'apprennent dans le tuto, deux fois chacune,
  puis **ne s'affichent plus jamais** : on s'en souvient **d'une partie à l'autre** (gardé dans les réglages du
  joueur). Elles restent toutes sur l'ordre de mission (A), au dos, « Ce que je sais faire ».
- Pendant une conversation, aucune pastille dans le monde : seuls les choix de réponse.

### Comment c'est construit

- `Interactions.resolve` : une cible (la meilleure, avec l'hystérésis actuelle), ses actions ; `KeyPills` montre la
  principale et au plus une seconde de la même cible.
- `KeyPills.uses` devient persistant (`Settings`, section `appris`) ; le seuil `TUTO_TIMES` reste à 2.

**Fait (ticket #364).** `Interactions.focus` (pur) choisit la cible avant `resolve` : les actions sont groupées par
cible (leur `anchor`, sinon leur `target`) ; la cible est la plus proche du segment qui va du joueur à un point
à 0,6 m devant lui (ce qu'on a sous les pieds, comme le véhicule où l'on est debout, compte autant que ce qui est devant), avancée
d'un mètre par 100 de priorité ; une grande cible (un engin : `taille` dans le poste, `InteractionAction.radius`) se
mesure depuis son bord, si bien qu'on vise l'engin contre lequel on se tient plutôt que le cône posé à ses pieds, et celle d'avant est gardée tant qu'une autre n'est pas plus près de 30 cm. On garde
ses deux meilleures actions, plus les actions **sur soi** (sans cible ni ancre : ce qu'on porte, la feuille ouverte,
se lever, descendre, lâcher une charge), qui ne font jamais concurrence aux cibles. Le chevron du marqueur suit la
cible choisie. Chaque poste dit où poser sa pastille (`prompt_for` rend `ancre`, un nœud, ou `position`, un point) :
le véhicule lui-même, le poste de quête, le bout de la charge, la rame, la chaise pliante, la boîte aux lettres
devant la porte ; « Glisser dans la boîte aux lettres » va sur la boîte. `Hands` garde un point d'ancrage par poste
(cause de la pastille du vélo « dans un coin » : elle était ancrée au gestionnaire, à l'origine du monde).
`KeyPills.MAX_PER_TARGET` passe à 2 ; `uses` est lu et écrit dans `user://reglages.cfg`, section `appris` (pas dans
les parties automatiques). L'ordre de mission porte « Ce que je sais faire » : les gestes appris, avec leur touche.

## 3. La parole en ordre

### Ce que voit le joueur

- **Chacun son tour.** Dans une conversation, une réplique ne commence que quand la précédente a **fini de
  s'écrire**, puis après un temps de lecture (0,5 s + 0,03 s par lettre, au plus 2,5 s). Le joueur peut presser E
  pour passer à la suite : la bulle en cours se complète d'un coup, et la suivante vient aussitôt après.
- **Personne ne s'adresse au joueur sans qu'il l'ait voulu.** Pas de « réplique de rattrapage » d'un habitant
  proche, pas de « Bonjour monsieur le maire ! » quand on passe : c'est la ligne d'objectif et la carte qui aident.
  Ce qui reste de vie : les habitants **bavardent entre eux** (petites bulles, sans « vous »), et réagissent quand on
  les bouscule ou les tamponne (une exclamation, c'est la conséquence d'un geste du joueur).
- Les bavardages se taisent près d'une conversation en cours (8 m), et jamais plus de deux bulles de bavardage à
  l'écran.

### Comment c'est construit

- **`SpeechFloor`** (`scripts/world/speech_floor.gd`) : le tour de parole d'une conversation. `Conversations`
  n'appelle plus `Dialogue.say` à la suite : il met les répliques dans la file du `SpeechFloor`, qui donne la parole
  au suivant quand la bulle du précédent a fini (`SpeechBubble.is_typing()` et temps de lecture).
- **Une seule porte pour parler au joueur** : `Dialogue.say` prend une sorte (`conversation`, `scene`, `bavardage`,
  `reaction`). Une réplique adressée au joueur n'est permise qu'en `conversation` ou `scene` ; le reste est refusé et
  journalisé (`Log.info("parole", …)`), ce qui se voit dans les tests. La réplique de rattrapage
  (`QuestEngine`, `TALK_DELAY`, `_rattrapage` des données) disparaît.

### Fait (ticket #365)

- `SpeechFloor` est une file pure (testable sans écran) : `push`, puis `next_due(delta, état)` où l'état de la
  réplique en cours (« attend », « ecrit », « lue », « partie ») est lu par `Dialogue._line_state` sur la bulle
  (méta `ligne`). `Dialogue` garde un tour de parole par nom (`floor` de `say`) : `conv:<habitant>` pour chaque
  conversation (`Conversations.floor_of`), `discours` (chantier), `vote` (conseil), `indice` (secrétaire générale).
- `choose()` coupe d'abord ce que l'habitant disait (`interrupt`), puis met la phrase du joueur et la réponse sur le
  même tour : la réponse attend que la phrase du joueur ait fini de s'écrire et ait été lue. `DialogueFocus` attend
  aussi les répliques encore dans le tour avant de montrer les choix (`Dialogue.queued`).
- Les sortes : `conversation`, `scene` (cinématiques, discours, vote, actions « dire » des quêtes), `bavardage`,
  `reaction` (ce qui répond à un geste du joueur : bousculade, remise du projet, « Un instant, je suis à vous »),
  `indice` (la secrétaire générale, aide demandée par la mission). Seule `bavardage` est filtrée (deux bulles au plus,
  rien à 8 m d'une conversation) ; une sorte inconnue est refusée et journalisée.
- Les salutations, souvenirs et rumeurs de `Relations` ne viennent plus quand on passe : l'habitant les dit en
  ouvrant la conversation (`Relations.greeting_text`, avant sa première réplique).
- La réplique de rattrapage est retirée (code, données, essai « distrait ») ; le repère vient à 60 s, l'indice à 120 s.
- `tests/test_parole.gd` (7 tests) : temps de lecture, chacun son tour, E qui complète puis passe, une seule porte,
  bavardages discrets, passer près de chaque habitant sans qu'il parle, le souvenir dit en conversation. L'essai du
  chapitre compte un défaut si deux répliques de conversation s'écrivent en même temps.

## 4. Les petits défauts du build 0.2.0

- **Le vélo** (et chaque véhicule) : la pastille « Monter » et la portée se mesurent depuis **le centre de la
  selle**, pas depuis l'origine du modèle (qui est dans un coin) ; chaque véhicule déclare son point d'accroche
  dans `Vehicles.DEFS`.
- **Les conducteurs** des voitures qui passent ont encore les anciens personnages : ils passent par la fabrique des
  personnages, comme les habitants.
- **Les lèvres dans la cinématique** : la bouche suit les syllabes des répliques de la cinématique, comme en
  conversation (`12-personnages-vivants.md`).

**Fait (ticket #369).** Chaque véhicule déclare sa `selle` dans `Vehicles.DEFS` (repère du modèle) : un `Marker3D`
« Selle » porte la pastille (`TargetMarker.top_of` prend un point d'accroche pour le haut), et la portée (1,6 m) se
mesure depuis lui (`Vehicles.seat_at`). Les automobilistes (`VehicleStyle.DRIVERS`, `car_driver`) sont quatre
figurants tirés par la fabrique (`tools/kit/personnages_jeu.py`, FIGURANTS `automobiliste_1` à `_4`) : au volant
des voitures de la cinématique et du carrefour. La bouche (`Lips`) : une case par syllabe (groupe de voyelles) ou par
pause (ponctuation), 5,5 syllabes par seconde, ouverte sur 60 % de chaque syllabe ; le modèle montre alors la peau
« bouche ouverte » (celle du visage étonné, faute d'une peau « parle » propre), le reste du visage garde son
expression. Pur sur le texte et le temps : la cinématique fixe le temps (captures stables), les bulles de
conversation lancent la réplique.

## Tests

- **Code** : `StepCard.content` donne pour chaque étape du chapitre un titre, un pourquoi et au moins un objectif
  avec un verbe ; une carte d'étape ne se ferme pas avant 0,8 s ; `KeyPills` ne montre jamais plus de deux pastilles,
  toutes sur la même cible ; `uses` survit au redémarrage ; `SpeechFloor` ne donne jamais la parole pendant qu'une
  bulle s'écrit ; `Dialogue.say` refuse une réplique adressée au joueur hors conversation et scène ; l'accroche du
  vélo est sur la selle.
- **Expérience** : un joueur virtuel traverse le village et passe à 1,5 m de chaque habitant : **aucune** bulle ne
  lui est adressée. Dans une conversation, deux bulles ne s'écrivent jamais en même temps. Porter un document devant
  un habitant (la capture 1 du retour de l'auteur) : au plus deux pastilles, sur l'habitant. Au début de chaque étape
  de la partie scriptée, une carte d'étape s'ouvre et la ligne d'objectif affiche ses compteurs ensuite.
- **Captures** : la carte d'étape 1 ; la ligne d'objectif à 1/3 ; un joueur portant le projet devant Jean-Pierre.
