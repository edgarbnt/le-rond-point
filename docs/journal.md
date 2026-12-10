# Journal de bord

> Une entrée par session, la plus récente en haut. Court : ce qui a été fait, les décisions, ce qui reste en suspens.
> Le plan d'ensemble est dans [`plan.md`](plan.md).

## 10/12/2026 · Build 0.5.0 (fin de Q5e)

- **Build de fin de Q5e** (0.5.0, Windows, Mac, Linux) envoyé à l'auteur ; vérifié en lançant le binaire Linux exporté.
- Le test coop compte désormais 27 objets : le ballon que Kévin envoie à l'hôte qui sort (crescendo) arrive aussi chez
  le client.
- L'essai du chapitre (joueur distrait) s'est coincé 216 s au conseil sur la PR du build : le projet était sous la
  convocation montrée à Kévin, et « Faire » parlait à Jean-Pierre assis à côté. Le joueur virtuel pose maintenant ce
  qui couvre le document de l'étape avant de le poser sur la table.
- Puis l'essai appliqué, 600 s planté à 20 cm de la dernière jardinière : sans place libre autour de la marque, la place
  visée était la marque elle-même, et le pas en arrière pour se tourner n'avait plus de direction. Il recule désormais
  d'où il vient.

## 10/12/2026 · Q5e : le crescendo (ticket #404)

- **Chaque verbe arrive avec son moment** (`data/presentations.json`, `Presentations`, une fois par partie, joué chez
  l'hôte) : la secrétaire pour Poser (le premier objet en main), Glisser (la convocation) et Tamponner (le tampon) ;
  la première feuille se lève d'elle-même (Lire) ; Kévin, sur la Grand-Place, envoie son ballon au maire qui sort,
  « Renvoyez ! » (Lancer) ; M. Dubéton près d'un engin (Conduire).
- **Rien n'est verrouillé** : avant son moment, un geste marche, il n'a juste pas de pastille (Poser et Lancer ne
  s'affichent à côté du maire qu'une fois présentés, et tant qu'on apprend). Le ballon est un objet ordinaire
  (`ballon`, il rebondit) qui reste sur la place.
- « Ce que je sais faire » (dos de l'ordre de mission) compte aussi Glisser et Conduire. Tests : `test_crescendo`
  (quel moment, le ballon aux pieds, Lancer montré au bon moment puis appris), capture `113-ballon-de-kevin`.
- Q5e est fini : prochain build pour l'auteur.

## 10/12/2026 · Q5e « Trois touches » : Faire, Poser, Lancer ; lire tout seul ; une étiquette à l'arrêt (#402, #403)

- **Retour sur 0.4.0** : « pour le nombre d'interactions c'est un peu mieux, mais c'est toujours pas ça » ; aller
  crescendo. Proposition (ce que font *Untitled Goose Game*, *Overcooked*, *Breath of the Wild*, *Red Dead
  Redemption 2*) validée par l'auteur : **Q5e · Trois touches** (`systemes/19-trois-touches.md`, GDD §18, tickets
  #402 à #404). Trois itérations avaient changé l'affichage ; le vrai problème était le nombre de verbes.
- **#402** : trois touches d'action. T et V disparaissent (clavier et manette). « Faire » (E) choisit le verbe selon
  la chose devant et ce qu'on tient (`Hands.verb_for`, le tableau du document, testé case par case) : un seul verbe
  par cible, plus de touche de repli. Devant un habitant, une feuille en main : Donner s'il l'attend
  (`QuestEngine.wants`), sinon Parler, et la conversation propose « Lui montrer : … ». Tamponner, lire, remplir,
  ranger et le mini-jeu de document passent sur E. `Interactions.per_key` garde une action par touche (sortie d'état,
  feuille ouverte, engin sous les pieds, action voulue, ce qui est devant, ce qu'on tient).
- **Lire tout seul** : la première feuille d'un genre nouveau se lève d'elle-même dès qu'on s'arrête ; marcher la
  range ; Faire sans rien devant la rouvre.
- **#403** : une étiquette au plus, et seulement à l'arrêt (`Interactions.label_for`, `Hands._still`). En marchant,
  rien ; arrêté depuis 0,15 s, l'action de Faire si sa chose est à 1,4 m (une cible de mission : 2 m). Poser et
  Lancer s'affichent à côté du maire tant qu'on les apprend. La touche n'est dessinée que les trois premières fois
  qu'un verbe sert (`KeyPills.learned`, pastille « sans touche ») ; la liste en bas à droite (`ActionList`) est
  supprimée.
- **Bugs du retour sur 0.4.0** : le curseur revient sur la carte même jeu en pause (#398, `Controls` tourne
  toujours) ; le panneau stop ne scintille plus (#399 : le dos de la plaque rouge rentre dans la blanche, et
  `DecorCheck.coplanar` juge « vers l'intérieur » surface par surface, ce qui l'a trouvé) ; les réverbères et le vélo
  ne sont plus sur la chaussée élargie en #233 (#400, nouveau test `test_routes_libres` : aucune voiture ni tracteur
  ne traverse un décor du village). Les petites scènes ne plantent plus sur un objet déjà libéré.
- Suite : #404 (le crescendo : les moments qui présentent chaque verbe, le ballon de Kévin).

## 10/12/2026 · Retour sur 0.4.0 ; le conseil qu'on n'a pas convoqué (ticket #397)

- **Retour de l'auteur** : moins d'interactions mais « toujours pas ça » (il propose d'y aller crescendo) ; bloqué au
  conseil ; pas de curseur sur la carte ; ça scintille encore (panneau STOP) ; des voitures traversent le réverbère
  et le vélo. Tickets #397 (bloquant), #398, #399, #400. Il valide la proposition « trois touches, rien à l'écran par
  défaut, un crescendo qui montre sans interdire » : prochain chantier.
- **#397** : le vote n'a lieu qu'une fois la convocation partie ; l'auteur avait posé le projet avant, et le jeu
  attendait sans rien dire (l'indice « ça vote ce qu'on pose sur sa table » l'y poussait). Désormais le doyen dit
  « nous n'avons reçu aucune convocation… » (toutes les 25 s tant que le projet attend), l'indice dit l'ordre, et la
  convocation partie, le projet resté sur la table est voté tout seul. Test d'expérience dans `test_council`.

## 10/12/2026 · Build 0.4.0 ; le tracteur arrêté ne renverse plus (ticket #395)

- **Build de fin de Q5d** (0.4.0, Windows, Mac, Linux) envoyé à l'auteur ; vérifié en lançant le binaire Linux exporté.
- **#395** : depuis #386 le tracteur s'arrête devant le joueur, mais celui qui marchait dedans tombait quand même, se
  relevait et recommençait (36 chutes dans un essai du chapitre). Arrêté, il écarte sans renverser (comme une voiture
  arrêtée) ; il donne son emprise à la grille des chemins (`nav_footprints`, `NavGrid.GROUP_MOBILE`).

## 10/12/2026 · Rien ne scintille (ticket #387)

- **Un contrôle des surfaces confondues** : `DecorCheck.coplanar` trouve deux surfaces visibles dans le même plan
  (à 2 mm), du même côté, de matières différentes, qui se recouvrent. Le test `test_rien_ne_scintille` le vérifie sur
  des cas faits à la main, puis sur le village entier, mailles du kit comprises.
- **85 paires → 0** : planchers à 6 mm au-dessus de l'herbe (`Proportions.FLOOR_TOP`), route nord-sud 4 mm sous la
  RD 12 au croisement ; dans le kit, terre de la jardinière, chaînages de la mairie, bande du panneau du projet,
  affiches du panneau d'affichage décalées, vitres un peu plus petites que leur bois, rosace de l'église.
- **Une échelle des hauteurs au sol** dans `Proportions` (au moins 4 mm entre deux couches) ; un plancher se déclare
  `DecorCheck.floor_of` (les meubles posés au niveau de l'herbe s'y enfoncent de 6 mm sans erreur).
- Version 0.4.0 : le build de fin de Q5d.

## 10/12/2026 · Les voitures font attention (ticket #386)

- **Une voiture ne passe plus à travers quelqu'un** : chaque voie (la file, la déviation, l'anneau, le tracteur du
  comptage) suit sa propre horloge (`TrafficClock`, synchronisée), qui s'arrête quand un joueur ou un habitant est sur
  la trajectoire d'un véhicule, à moins de 4 m devant lui, virages compris. Le véhicule attend, klaxonne une fois, le
  conducteur lance « Attention ! » ou « On traverse ? », et repart quand la voie est libre.
- Tests : la file s'arrête devant un joueur sur la RD 12 à plus d'un mètre de lui et repart, l'anneau freine dans le
  virage, le tracteur aussi. Suite complète sans échec ; essai du chapitre OK (appliqué et distrait).

## 10/12/2026 · Chacun sa voix (ticket #385)

- **Douze habitants, douze voix** : `data/voix/<habitant>.json`, 756 répliques, aucune partagée. Salutations selon
  l'humeur, avis sur le projet, réactions, dons, bousculades, dossiers rendus ; l'ouverture et les réponses des sujets
  communs (matin, soir, don, réconciliation, chantier fini) ; le bavardage. Monique parle de son chat, Sylvie de ses
  poules.
- **Jamais deux fois de suite** : `Voices` retient les 40 dernières répliques du village et en choisit une autre.
- Un habitant qui nous connaît nous salue à sa façon, une fois par jour.
- 617 tests, 0 échec ; essai du chapitre OK.

## 10/12/2026 · Une demande à la fois (ticket #384)

- **Une demande ouverte par joueur** : quand toutes les places sont prises, l'habitant qui voudrait nous confier
  quelque chose le dit sans le confier (« Mais un dossier à la fois : finissez d'abord avec Gérard. C'est la procédure. »,
  une réplique propre à chacun) ; sa demande attend dans une file (synchronisée et enregistrée). Une demande rendue libère la place :
  la prochaine fois qu'on lui parle, il la confie (« Vous avez un moment, maintenant ? »).
- Le carnet et la fiche de la carte notent qui « a quelque chose à vous demander ». La fête du village et les moments
  ne sont pas des demandes (`"demande": false`).
- Correction groupée : la pile renversée par une chaise lancée quittait parfois son bureau, parfois non (hasard dans
  le sens du lancer) ; le hasard ne joue plus que de côté (test instable de `test_betises` en CI).
- 613 tests, 0 échec ; essai du chapitre OK.

## 09/12/2026 · Convaincre, pour de vrai (ticket #383)

- **Chaque habitant qui hésite dit son souci** (fiche de la carte, carnet, conversation « Le projet ») et un argument y
  répond ; la conversation propose trois arguments dont le bon. Le bon convainc (« Vu comme ça… D'accord. ») ; un
  mauvais ne fâche pas (« Mouais… »), on peut réessayer le lendemain. Rendre service convainc aussi.
- **Un partisan acquis le reste** (`Relations.acquired`, synchronisé et enregistré) : bousculer ou tamponner fâche,
  mais le compteur ne redescend plus en silence ; seul « l'envoyer bouler » retire le soutien, et c'est annoncé.
- **L'annonce** : « Gérard est pour le projet ! (3 sur 5) », notification et son, sur chaque ordinateur.
- Le joueur virtuel choisit le bon argument. 605 tests (1 échec de données corrigé : le ton des arguments).

## 09/12/2026 · L'action voulue (ticket #382)

- **Une pastille, celle qu'on veut** : `Interactions.intent` note chaque action possible (ce que demande la mission,
  ce qu'on regarde de près, la suite de ce qu'on vient de faire, sa priorité) ; la mieux notée, au-dessus d'un seuil,
  a seule sa pastille dans le monde, au-dessus de sa cible ou de la tête du maire. Hystérésis de 30 % : en longeant la
  place devant cinq habitants, la pastille ne fait pas de va-et-vient. Une cible seulement à portée, sur le côté, n'a
  pas de pastille.
- **Les petites actions en bas à droite** (`ActionList`, nouveau) : tout le reste, quatre lignes au plus, dans l'ordre
  des touches, jamais en double avec la pastille ; elle se range pendant une conversation ou la lecture d'une feuille.
  Les gestes appris ne disparaissent plus : la liste est l'aide permanente.
- `Interactions.focus` (une cible à la fois, #364) est remplacé ; ses cas de l'essai du chapitre (le rouleau, la
  pelleteuse, la cible disparue) sont repris en tests de l'action voulue. 602 tests, 0 échec.

## 09/12/2026 · Build 0.3.0, retour de l'auteur, chantier Q5d ; la carte sur la lettre M (ticket #381)

- **Build de fin de Q5c** (0.3.0, Windows, Mac, Linux) envoyé ; vérifié en lançant le binaire Linux exporté. Avant
  lui, l'essai distrait de #373 a montré la file de 8 h comme un mur invisible pour la grille des chemins (corrigé :
  les voitures entrent dans `NavGrid`).
- **Retour de l'auteur** : toujours trop d'interactions (« dès qu'on bouge, de nouvelles actions partout ») ; la carte
  ne s'ouvre pas avec M ; on ne sait pas comment convaincre, le compteur monte et descend ; les habitants enchaînent
  les demandes ; dialogues pauvres et partagés ; des voitures traversent les personnages ; des surfaces scintillent.
- **Décisions** (GDD §17) : sa proposition d'une action voulue, au-dessus de la cible ou de la tête du maire, et des
  petites actions toujours en bas à droite ; un soutien annoncé ; une régulation des demandes. Chantier **Q5d · Le
  jeu qui comprend** (`systemes/18-le-jeu-qui-comprend.md`), tickets #381 à #387.
- **#381, la carte sur M** : les touches étaient toutes des positions physiques ; sur un AZERTY, la position « M » du
  QWERTY est la virgule. `Controls.LETTERS` déclare par leur étiquette (`key_label`) les touches choisies pour leur
  lettre (la carte) ; `KeyPills.key_name` les nomme. Test : la lettre M d'un AZERTY ouvre la carte, la virgule non.

## 09/12/2026 · Les petits défauts du build 0.2.0 (ticket #369)

- **Le vélo** : chaque véhicule déclare sa `selle` dans `Vehicles.DEFS` ; la pastille « Monter » se pose au-dessus
  (un `Marker3D` « Selle », que `TargetMarker.top_of` prend pour le haut) et la portée se mesure depuis elle
  (`Vehicles.seat_at`). Test : un rayon tombé sur l'accroche touche bien la selle du modèle.
- **Les automobilistes** : quatre figurants tirés par la fabrique (`automobiliste_1` à `_4`, FIGURANTS de
  `tools/kit/personnages_jeu.py`) conduisent les voitures de la cinématique et du carrefour (`VehicleStyle.car_driver`).
- **La bouche qui parle** (`Lips`, nouveau) : elle n'existait nulle part. Une case par syllabe (groupe de voyelles) ou
  par pause (ponctuation), 5,5 syllabes par seconde ; ouverte, le modèle montre la peau « bouche ouverte » (celle du
  visage étonné en attendant une peau « parle » de la fabrique), les yeux et sourcils gardent l'expression. En
  conversation (chaque bulle lance la réplique) et en cinématique (au temps de la cinématique : captures stables).
- **La notification change de place dans la même image** : quand la fiche cartonnée arrive à droite et qu'une large
  notification n'a plus la place à côté de la ligne d'objectif, elle passe tout de suite sous la ligne (elle sortait
  puis revenait, et restait 15 px sur la ligne pendant sa sortie : essai « distrait » de cette PR). Elle se place
  après l'interface (`process_priority`). Test d'intégration avec une vraie notification.
- Capture `61b-velo-selle`. En passant : la capture 31 (téléobjectif) ne montre plus qu'un feuillage, avant comme
  après (ticket à part).

## 09/12/2026 · L'essai « distrait » mesure le rattrapage (ticket #373)

- Le joueur virtuel distrait échouait une fois sur deux à quelques secondes du seuil de 120 s sans progrès : le seuil
  comptait surtout sa promenade tirée au hasard. Désormais (`Playtest`, `docs/systemes/11-le-chapitre.md`) : **le
  rattrapage** (du dernier progrès au moment où le jeu le remet sur la voie) doit venir en moins de 75 s (le repère
  vient à 60 s), puis les 120 s sans progrès comptent **depuis ce rattrapage**.
- **Reproductible** : la graine est dans le rapport ; `PROFIL=distrait GRAINE=7 tools/godot.sh essai-chapitre` rejoue
  la même partie.
- Essais locaux : graines 1 à 5 au vert (au plus tard 60 s après un progrès ; plus long temps sans progrès de 33 à
  61 s).
- **Les voitures arrêtées dans la grille des chemins** : en CI, au réveil (file de 8 h), il a poussé 160 s contre une
  voiture de la file au STOP. Les voitures ne sont pas des corps (elles repoussent le joueur hors de leur emprise) :
  `NavGrid` ne les voyait pas, et la file était un mur invisible de z = 0,3 au bout du village. Désormais les nœuds du
  groupe `obstacle_mobile` donnent leurs emprises (`CrossroadsTraffic.nav_footprints`, marge de la poussée comprise),
  comptées comme les habitants (pas sur le plan de la carte) ; pour se dégager, il ne choisit plus une case bouchée.
- Version 0.3.0 : le build de fin de Q5c.

## 09/12/2026 · La destination et l'itinéraire (ticket #368)

- **`Destination`** (`scripts/ui/map/destination.gd`) remplace l'épingle `WorldPin` : trois sortes (mission, tuto,
  libre), l'itinéraire par `NavGrid` recalculé si l'on s'écarte de 3 m, la distance **à pied**.
- **Au sol** : la ligne jaune continue disparaît ; à sa place, des chevrons dorés sur liseré sombre, un tous les
  1,2 m sur les 15 m suivants, qui avancent doucement, naissent devant les pieds et s'effacent au bout. Trois réglages
  regardés en capture : trop petits et pâles d'abord (on aurait dit des papiers), puis plus grands et d'un or franc.
- **Sur la carte** : clic droit (X à la manette) pose une destination libre, ou enlève celle qu'on vise ; « y aller »
  et le double-clic aussi. L'itinéraire en pointillés dorés se trace en 0,5 s puis avance ; l'épingle à la couleur du
  joueur tombe et se plante, « 10 m à pied » à côté. Un habitant choisi comme destination est suivi s'il marche.
- **Arrivée** : son, « Vous y êtes », tout s'efface (la cible suivante de la mission vient seule quand la tâche est
  faite ; le tuto garde la sienne).
- **Deux défauts de la carte trouvés en capture** et réglés à la racine : l'aide du bas touchait le cartouche (elle se
  centre entre l'échelle et le cartouche) ; deux noms pouvaient s'écrire l'un sur l'autre (les lieux d'abord, puis
  les rues là où il reste de la place ; le placement, `place_names`, est séparé du dessin). Tests : les cadres ne se
  recouvrent jamais, les noms non plus.
- `tests/test_destination.gd` (4 tests : marques devant le joueur et effacées en arrivant, itinéraire sans traverser
  de bâtiment dans le vrai village, pose et retrait sur la carte, flèche du bord) ; captures `53h-destination-sol`
  et `53i-carte-itineraire` (`--destination=x,z`).

## 09/12/2026 · Les points de la carte et leurs fiches (ticket #367)

- **Quatre niveaux** (`MapPoints`, `scripts/ui/map/map_points.gd`) : la mission (grand rond doré qui respire), les
  quêtes et moments (moyens), les gens (joueurs, habitants rencontrés, en zoomant), les lieux et les boîtes aux
  lettres (petits pictogrammes, en zoomant). Un point plus important n'est jamais plus petit. `layout` (pur) : deux
  points du même niveau trop proches se regroupent (« 2 » dans une pastille, un clic s'en approche) ; sinon le moins
  important s'efface. Les noms des lieux et des rues s'écartent des points (dessus, dessous) ou se taisent.
- **Pictogrammes** (`MapIcons`) en formes simples : drapeau de la mairie, croix, baguette, tasse, fanions, plot,
  fontaine, rond-point, boîte aux lettres. Une cible de la mission sur un habitant : son visage, cerclé d'or.
- **Survol et clic** : le point grossit, un liseré d'encre, son nom à côté, curseur main ; au clic, rebond et punaise,
  la fiche glisse depuis la droite (entre la boussole et le cartouche), le plan se décale si le point allait dessous.
  Double-clic ou Entrée : y aller (épingle, en attendant #368). Échap ferme d'abord la fiche.
- **Les fiches** (`MapCard`) : habitant (vrai portrait rendu une fois par `PortraitCache`, métier, avis sur le projet,
  sur vous, sa demande, « Balaie, à la mairie, jusqu'à 10 h 30 » ; la nuit « À la maison, jusqu'à 7 h 30 »), lieu
  (phrase drôle, ce qu'on y fait, qui y est), chose, cible de la mission. Textes dans `data/lieux.json` (`picto`,
  `description`, `faire`, `ou`, `choses`, `activites`).
- **Manette** : un curseur au stick, aimanté aux points proches ; A la fiche, X y aller, Y recentrer ; l'aide en bas
  change selon l'appareil.
- `tests/test_carte.gd` : 5 tests de plus (rangs, aucun recouvrement sur 40 tirages, où est l'habitant, contenu des
  fiches, un clic ouvre la fiche en 0,3 s) ; capture `53g-carte-fiche` (`--carte-fiche=habitant`).

## 09/12/2026 · La carte en plein écran (ticket #366)

- **Touche M** (manette : Select) : la carte a son écran à elle. Le jeu se floute derrière, la feuille grandit depuis
  le joueur avec le bruit du papier ; en solo le jeu attend, en coop le personnage consulte son plan. M ou Échap
  referment. L'onglet Carte quitte le carnet (Mission, Mairie, Habitants).
- **Le vrai village** (`MapRender`, `scripts/ui/map/map_render.gd`) : une `SubViewport` qui partage le monde, caméra
  orthogonale inclinée de 20° (effet maquette), lumière de jour à elle. Le fond (tout le village) est rendu à
  l'ouverture ; l'image nette de la partie visible quand on s'arrête de zoomer ou de glisser, fondue par-dessus.
  Piège trouvé : une caméra réutilisée gardait son premier cadrage ; une caméra neuve à chaque rendu.
- **La feuille** (`MapScreen`, `scripts/ui/map/map_screen.gd`) : bord frangé, ombre, cartouche « Plan du village »,
  boussole, échelle ronde (1 à 50 m), champs qui s'estompent dans le papier, l'étape en cours en haut à gauche, l'aide
  en bas. Noms des lieux selon le zoom (`niveau` dans `data/lieux.json`), noms des rues le long de leur tracé (liste
  `rues`). Aucun nom ni point ne passe sous un cadre ni hors de la feuille (`is_free`).
- **Le zoom** autour du curseur (lissé), le déplacement au glisser avec inertie (ou au stick), C recentre.
- Les points de cette version : cibles de la mission (or, épinglables au clic en attendant #368), quêtes des
  habitants, joueurs (flèche, « VOUS », gardée au bord si hors de la vue). Leur importance et les fiches : #367.
- `tests/test_carte.gd` (7 tests) ; captures `53e-carte` et `53f-carte-grand-place`.
- **Plus de liseré** (retour de l'auteur : « le liseré rouge vertical fait très IA », et la charte 3.10 l'interdit
  déjà) : la ligne d'objectif, les notifications et l'étape de la carte avaient chacune le leur. Un seul papier
  partagé, `PaperSlip` (`scripts/ui/paper_slip.gd`) : un pense-bête scotché au coin, ombre douce ; chaque objectif a
  sa case de formulaire, cochée à l'encre verte quand il est fait.
- Reste pour plus tard : la teinte de nuit sur la carte (`16-la-carte.md`) ; le fond suit l'éclairage du monde.

## 09/12/2026 · La parole en ordre (ticket #365)

- **Chacun son tour** : `SpeechFloor` (`scripts/world/speech_floor.gd`), un tour de parole par conversation. Une
  réplique ne commence que quand la précédente a fini de s'écrire, puis après un temps de lecture (0,5 s + 0,03 s
  par lettre, au plus 2,5 s). E complète la bulle, puis passe à la suivante. La réponse d'un habitant n'arrive plus
  pendant que notre phrase s'écrit (retour de l'auteur sur le build 0.2.0).
- **Une seule porte** : `Dialogue.say` prend une sorte (`conversation`, `scene`, `bavardage`, `reaction`, `indice`).
  Les bavardages se taisent à 8 m d'une conversation, deux bulles au plus.
- **Personne ne parle au joueur parce qu'il passe** : salutations, souvenirs et rumeurs sont dits en ouvrant la
  conversation ; la réplique de rattrapage est retirée (code, 12 répliques des données, essai « distrait ») ; le
  repère vient à 60 s au lieu de 90 s.
- `tests/test_parole.gd` (7 tests) ; l'essai du chapitre compte un défaut si deux répliques s'écrivent ensemble.
- Docs : `17-clarte.md` §3 (fait), `03-interface.md` (paliers d'aide), `02-conversations.md`.
- **Le recoin du bureau du maire** (ticket #372, troisième essai « appliqué » rouge à « financer ») : entre le bureau
  du maire et le mur, 54 cm, juste la largeur d'un personnage. Le joueur virtuel s'y faufilait en suivant Sylvie, puis
  la grille des chemins ne voyait derrière le bureau qu'une île sans sortie : 316 s enfermé. Le bureau, le maire et ce
  qui est posé dessus glissent de 35 cm vers le meuble du courrier : 90 cm pour passer derrière, comme le voulait #178.
  Test : aucune case libre de la mairie n'est coupée de l'entrée (il échoue sur l'ancien décor).
- **La notification et la fiche cartonnée** (troisième chevauchement de la notification en haut de l'écran, essai
  « distrait ») : elle s'écarte maintenant de la colonne de droite comme de la ligne d'objectif ; si elle ne tient pas
  entre les deux, elle passe sous la ligne. Si la place change pendant qu'elle est là, elle sort et revient à la bonne
  place (jamais de saut).

## 09/12/2026 · Une action à la fois (ticket #364)

- `Interactions.focus` : une seule cible (la plus proche devant le joueur, sans clignotement) et deux actions au plus
  sur elle ; ce qu'on fait sur soi (porter, la feuille, descendre, lâcher) reste à côté du personnage. Porter le
  projet devant un habitant : « Donner » et « Parler », plus « Lire » et « Poser » tant qu'on ne les a pas appris.
- Chaque poste pose sa pastille sur lui-même (`ancre` ou `position` dans `prompt_for`) : la pastille du vélo n'est
  plus « dans un coin » (elle était ancrée au gestionnaire des véhicules, à l'origine du monde).
- Les gestes sur ce qu'on porte, appris deux fois, sont retenus d'une partie à l'autre (réglages, section `appris`)
  et écrits au dos de l'ordre de mission, « Ce que je sais faire ».
- Les deux pastilles d'un habitant le nomment pareil (`Conversations.short_name` : « Donner … à Thibault », « Parler à Thibault » ; avant : « M. Calculo » et « Thibault »).
- La cible : la plus proche du segment joueur → point devant lui (ce qu'on a sous les pieds, le véhicule où l'on est, compte aussi) ; une cible disparue est oubliée.
- Un engin se vise depuis son bord (`taille` du poste) : contre la pelleteuse, on la voit, pas le cône à ses pieds
  (deuxième fois que « Prendre le cône » cachait un engin dans l'essai du chapitre : réglé dans le système).
- La ligne d'objectif attend, pour entrer, que la notification se soit écartée de sa place ; la notification vise la
  place finale de la ligne (deuxième chevauchement des deux dans l'essai « distrait »).
- `tests/test_une_action.gd` (9 tests) ; capture `49k-une-action`, regardée.

## 09/12/2026 · Build 0.2.0, retour de l'auteur, chantier Q5c ; dire l'étape (ticket #363)

- **Build de fin de Q5b** (0.2.0, Windows, Mac, Linux) envoyé ; vérifié en lançant le binaire Linux exporté.
- **Retour de l'auteur** : « pas clair du tout ce qu'on doit faire » ; trop de pastilles (cinq en portant le projet
  devant un habitant) ; les habitants répondent avant que notre phrase ait fini de s'écrire ; certains parlent quand
  on les approche ; la pastille du vélo est dans un coin ; les conducteurs ont les anciens personnages ; les lèvres
  dans la cinématique. Et : « la carte doit être un point central du jeu, belle, interactive, inspirée de GTA VI ».
- **Décisions de l'auteur** (GDD §16) : quêtes dites très explicitement, carte d'étape qu'on ferme soi-même ; carte
  en plein écran sur M, plan illustré en 3D du vrai village, points hiérarchisés, survol et clic animés qui ouvrent
  une fiche, destination et itinéraire au sol, pas de minicarte. Nouveau chantier **Q5c · Clarté et carte** avant
  Q6 ; documents `systemes/16-la-carte.md` et `systemes/17-clarte.md` ; tickets #363 à #369.
- **#363, dire l'étape** : `StepCard` (titre, place dans le chantier, pourquoi, objectifs avec leurs nombres ; on la
  ferme soi-même, pas avant 0,8 s ; pause en solo) et `ObjectiveStrip` (en haut à gauche, compteurs qui rebondissent,
  objectifs rayés, tampon « FAIT » en fin d'étape). Chaque étape du rond-point a son `pourquoi` ; « Rallier des
  habitants » devient « Convaincre des habitants de soutenir le projet (0/5) ». La ligne du moment, ses rappels et le
  bandeau « Votre moment » disparaissent. Le joueur virtuel lit et ferme les cartes.
- `tests/test_clarte.gd` (8 tests) ; captures `49i-carte-etape` et `49j-ligne-objectif`, regardées.

## 09/12/2026 · Les petites scènes (ticket #332)

- Un geste qui compte n'est plus instantané : une **petite scène** de 1,5 à 3 s, décrite en données
  (`data/scenes/*.json` : rôles, étapes, poses, objet, sons, visages, interruption), calculée par `LittleScene` (pur)
  et jouée par le nouveau nœud « PetitesScenes » (`LittleScenes`) sur tous les ordinateurs.
- Trois scènes en jeu : **donner** (le projet passe des deux mains du joueur à celle de l'habitant, qui lit, sourit,
  le range sous le bras), **glisser** (on se penche, on pousse, le clapet claque, on se frotte les mains),
  **tamponner** (le coup part tout de suite, puis on appuie, on regarde, on souffle sur l'encre ; nouveau son
  `souffle`).
- Rien n'est bloqué ni retardé : le jeu compte le geste tout de suite, la scène le montre. Partir pendant que la
  feuille passe de main en main : elle tombe, l'habitant la ramasse en râlant ; devant une boîte aux lettres, la
  boîte l'avale toute seule.
- Même déroulé partout sans message de plus : la scène part d'un événement que l'hôte envoie déjà à tous.
- Trouvé en capture : un document qui n'est pas du courrier reste posé sur la boîte (comportement existant) ; la scène
  ne le fait donc plus entrer.
- `tests/test_petites_scenes.gd` (6 tests) ; capture `49h-scenes`, regardée (boîte d'abord cachée par la secrétaire :
  tournée de profil) ; captures en jeu de la boîte aux lettres regardées.
- Trouvé en CI (« partie à deux », reproduit sous charge) : un client tamponné avant d'avoir reçu la date de la
  partie datait la marque du jour par défaut, et elle s'effaçait dès que la vraie date arrivait (#299). C'est
  maintenant l'hôte qui date la marque et l'envoie avec elle ; un test le vérifie.
- Ensuite (mêmes données) : signer, serrer la main, couper le ruban, montrer.

## 09/12/2026 · Les animaux : les pigeons qui fuient qui court, Pompon qui vit sa vie (ticket #300)

- **Les pigeons** se laissent approcher à pas lents (1,4 m). En courant, ou quand Pompon chasse, ils partent de 3,2 m,
  dans un seul bruit d'ailes par volée. Trois nouveaux sons fabriqués par le code : `ailes`, `miaou`, `ronron`. On peut
  maintenant refaire un seul son avec `tools/audio/sfx.py --seulement=…`, sans toucher aux autres.
- **Pompon** (`chat_1`) est là dès le début de la partie et suit ses habitudes (`data/animaux.json`) : la nuit chez
  Monique, le matin sur le parvis, la place et ses pigeons, la sieste au soleil, le retour le soir. L'hôte le promène
  le long de la grille des chemins (`scripts/world/pompon.gd`). On le porte toujours : il pendouille, miaule, ronronne,
  et une fois posé, il reste assis un moment avant de repartir.
- **Le modèle du chat** est refait en pièces mobiles (tête, queue, quatre pattes). Il marche, s'assoit (toilette) ou se
  roule en boule.
- **Sa quête** le trouve déjà là : `poser_objet` le fait monter sur le toit (figé), et `liberer_objet` le laisse
  attendre qu'on le rapporte.
- Le test de coop compte un objet de plus (26).
- Tests : `tests/test_animaux.gd` (5 tests). Capture : `49g-animaux`.
- Reste à faire dans Q5b : les petites scènes (#332), puis le build de fin de Q5b pour l'auteur.
## 09/12/2026 · Les bêtises en chaîne (ticket #299)

- Une table en données (`data/betises.json`), jouée par le nouveau nœud « Betises » (`Mischief`) : l'hôte décide,
  les autres suivent. Jamais de « Game over », toujours une suite drôle.
- Un dossier jeté par terre : l'habitant libre le plus proche va le ramasser, le rapporte à qui l'a lancé et le lui
  rend en râlant (« C'est à vous, ça ? »), puis retourne à sa place. Les « courses » des habitants (aller, ramasser,
  rendre, revenir) passent par la grille des chemins ; les horaires les laissent faire, puis ils rattrapent leur
  journée.
- Un habitant bousculé s'époussette une fois relevé (nouveau geste) et le dit ; une chaise lancée renverse un habitant
  ou la pile d'un bureau, et Monique soupire ; un tampon sur un copain s'imprime sur son front et y reste jusqu'au
  soir, puis s'efface en douceur.
- « Pardon ! » (reporté de #298) : poussé, un habitant s'écarte sur le côté libre, attend qu'on soit passé et reprend
  sa place. Trouvé en écrivant le test : coincé dans l'angle entre un mur et un habitant, le moteur physique ne
  signale plus aucun contact (vitesse nulle) ; c'est pourquoi on restait enfermé à la table du conseil. La poussée
  se mesure maintenant à la distance.
- `tests/test_betises.gd` (8 tests, un par ligne de la table) ; capture `49f-betises`, regardée (le dossier d'abord
  vu par la tranche, le « VU » trop bas : corrigés).

## 09/12/2026 · Des habitants occupés (ticket #298)

- Chaque habitant fait quelque chose de ses mains quand il ne marche pas, selon l'heure (`occupations` de
  `data/habitants.json`) : Gérard balaie la salle du conseil (puis lit son journal), Monique arrose son géranium,
  Calculo mesure au mètre, Sylvie charge des sacs de grain, Nadia répare un câble, Brigitte tamponne, Bernard tape au
  marteau sur son billot, M. Jean-Pierre distribue ses tracts, Kévin pianote, Dubéton téléphone ; le soir au café, on
  boit un café.
- Treize activités en données (`data/occupations.json`) : un objet du kit (`tools/kit/outils.py`, douze modèles neufs
  à l'échelle des grosses têtes), une boucle de poses jouée en douceur, des sons. `OccupationPlayer` les joue sur
  chaque `PersonModel` : entrée et sortie en douceur, l'objet grandit et rétrécit, rangé pendant la marche. On lui
  parle : il se penche, pose son objet à côté de lui, puis le reprend.
- Réglé à la mesure (sonde des mains et des objets) plutôt qu'à l'œil : le balai frotte le sol sans s'y enfoncer,
  l'arrosoir verse au-dessus du pot. La première capture montrait le ruban du mètre parti du mauvais côté et une
  bûche du chantier énorme devant Bernard : retournés et remplacés par un billot.
- Piège : après un rebase, les modèles neufs (en LFS, non poussés) étaient redevenus des pointeurs de 131 octets ;
  refaits avec Blender, imports ratés supprimés.
- `tests/test_occupations.gd` (9 tests, dont « aucun habitant figé plus de 30 s » sur toute la journée, semaine et
  week-end) ; capture `49e-occupations`, regardée.
- Reste à faire : qu'un habitant s'écarte lui-même en disant « Pardon ! » quand on le pousse (noté au document) ; à
  reprendre avec les bêtises en chaîne (#299).

## 09/12/2026 · Les visages qui réagissent (ticket #297)

- Avant : seule la bousculade changeait un visage, avec deux minuteurs en dur. Désormais une table en données
  (`data/visages.json`) et un réacteur par personnage (`FaceReactions`) : une suite courte d'expressions par
  événement, puis le retour à l'humeur du moment (fâché avec le joueur : méfiant ; ami : content).
- Branchés : tous les événements des relations (bousculé, tamponné, le projet présenté, aidé, envoyé bouler…), un
  dossier jeté sous les yeux d'un habitant, l'attente devant les réponses d'une conversation. L'hôte les envoie à
  tous (`Village.npc_face`).
- Bug trouvé par le test : une réaction partie d'un visage d'humeur prenait ce visage pour le repos (un habitant
  réconcilié restait méfiant).
- `tests/test_visages.gd` (9 tests) ; capture `49d-reactions` (vue `--vitrine-perso=reactions`), regardée.
- Essai du chapitre (distrait) en échec : les réponses d'une conversation, posées à côté de la bulle de l'habitant
  pendant qu'il tapait encore, la chevauchaient de 7,5 px quand elle grandissait. Les réponses attendent désormais la
  fin de la réplique (`DialogueFocus.choices_ready`).

## 09/12/2026 · Le mouvement avec élan (ticket #296)

- Q5a fusionnée (#354 le village, #355 la lumière, #356 le conseil) ; **build de fin de Q5a** produit et envoyé à
  l'auteur. Piège trouvé : la copie principale avait des modèles en pointeurs LFS (132 octets) et le premier export
  était sans bâtiments ni personnages. `find -size -1k` ne les voit pas (arrondi au kilo-octet) : chercher avec
  `-size -200c`, puis `git lfs pull` et supprimer leurs imports ratés (`valid=false`) avant d'exporter.
- **Le corps mesure son propre mouvement** (`BodyMotion`) : chaque `PersonModel` lit sa position et son orientation
  dans le monde et en tire, par des ressorts amortis, le tangage (le buste part en avant au démarrage, l'élan le
  pousse à l'arrêt puis il rebondit), le roulis (incliné vers l'intérieur des virages), le tassement (à l'arrêt et à
  la réception : le bassin descend, les jambes plient, les pieds restent posés) et le titubement sous une haute pile.
  Joueur, autres joueurs et habitants ont le même élan, sans rien brancher chez l'appelant.
- La pile portée suit le buste (`PersonModel.body_frame()`) : la première capture montrait la secrétaire cambrée,
  bras en arrière, et sa pile restée en l'air devant elle.
- Le buste tourne désormais toujours autour des hanches (plus seulement pendant un geste). Le lancer s'arme : le
  buste recule et tourne, puis suit le geste.
- **Une démarche par caractère**, en données (`data/mouvement.json`, `"demarche"` dans `data/habitants.json`) :
  Gérard traîne, Kévin sautille, Calculo marche raide, Monique trottine, Dubéton roule des épaules, Jean-Pierre bombe
  le torse. Les amplitudes restent douces (au plus 6° de buste au démarrage et dans un virage serré).
- `tests/test_elan.gd` : pieds au sol à l'arrêt pour chaque démarche, aucun membre croisé (marche, virage, pile de
  14, lancer), l'élan du démarrage et de l'arrêt, le virage, la pile, des ressorts bornés quoi qu'on leur donne.
  Deux captures de référence : `49b-elan`, `49c-demarches` (vues `--vitrine-perso=elan` et `demarches`).

## 08/12/2026 · La lumière de référence et le banc de mesure (ticket #319)

- **La lumière de 16h45**, regardée à côté de la maquette : le soleil du Nord plus bas (55° à midi, 31° à 16h45),
  venu de la gauche de la place, prend la mairie de biais ; soleil plus fort, ambiance plus faible : des ombres
  franches sur les pavés. Capture de référence `112-lumiere-reference`.
- **Le ciel** : il sortait gris-brun (la teinte orangée du moment multipliait tout le ciel, et la tonalité AgX délave
  les bleus pâles). Le haut du ciel garde son bleu, plus saturé ; nuages de traîne plus rares, aux bords doux.
- **Le banc de mesure** (`tools/godot.sh banc`, ou `--banc` sur un build) : quatre vues chargées, trois niveaux, temps
  d'image moyen et 1 % lent, GPU, appels, triangles, et les plus gros consommateurs. Il a montré 5 millions de
  triangles par image en « haut » sur la place, dont la moitié pour la campagne lointaine redessinée dans chaque
  découpe d'ombre. Maintenant : 2,6 M en « haut », 1,3 M en « bas » (modèles simplifiés plus tôt, ombres moins
  loin). Tests : `test_bench.gd`.
- CI de la PR : le chevauchement carton d'ellipse / réponses revenait, dans l'autre sens (la conversation engagée
  pendant le carton du matin). Deuxième fois : la règle est écrite dans `03-interface.md` et vaut dans les deux sens ;
  le carton s'efface, les réponses attendent son départ. Test.
- CI de la PR (essai distrait) : 600 s bloqué au conseil. Le projet était tombé dans un coin de la mairie, sous la
  chemise bleue ; « Prendre » visait la chemise, le robot attendait. Il prend maintenant la feuille qui couvre celle
  qu'il cherche, comme un joueur. Test.
- À faire sur les vraies machines : le banc sur la RX 5600 XT et le Zenbook, avec le build de fin de Q5a.
- Vu en passant : depuis les champs, le sol du village s'arrête sur un cercle net (existait avant) : à reprendre.
- Leçon : un relevé fait au lancement voit les anciens personnages à cubes (le modèle de la fabrique se pose une
  image plus tard) : mesurer après la mise en route.

## 08/12/2026 · Les maisons, les tilleuls et le reste du village (ticket #318)

- Consigne de l'auteur : « voir très grand », un rendu de très grande qualité. Cible : la maquette
  `place_grosses_tetes.png` (lumière neutre, fronts bâtis denses, briques fines, vitres claires).
- **L'étalonnage** : soleil et ciel plus neutres, verts moins saturés, ACES, brume de beau temps allégée.
- **Le vécu dans la matière** : un shader du bâti (`bati.gdshader`), avec mousse au pied des murs, coulures sous les
  corniches et une variation par bâtiment. Nouvelles matières : pierre, enduit, bois peint, verre, zinc, enrobé,
  terre. Briques plus fines (13 rangs par mètre).
- **Les maisons de ville du Nord** (`maisons.py` refait) : un étage, fenêtres à petits bois, portes peintes toutes
  différentes, gouttières de zinc, soupiraux, lucarnes, une vigne grimpante.
- **Le reste du village** au même niveau (`batiments.py`) :
  - l'église et son clocher ;
  - la boulangerie, avec une vraie vitrine et une enseigne en lettres dorées ;
  - l'estaminet, la salle des fêtes, la cabane.
- **Les tilleuls** (`nature.py` refait) : des houppiers en chou-fleur, ronds même de près, avec une ombre au cœur
  calculée dans le kit (couleur de sommet lue par le shader du feuillage).
- **Bug du moteur trouvé en chemin** : Godot 4.5 se figeait au hasard en compilant des shaders neufs, `main` compris
  (une capture sur deux ici, 4 cœurs). La bissection a écarté le contenu du shader, la campagne et le cache. Les fils
  de travail étaient tous pris ; `threading/worker_pool/max_threads=16` règle le problème (aucun
  blocage ensuite), et un test garde ce réglage. Un joueur avec une petite machine aurait pu le voir.
- Quatre captures de référence (`111-…`) : le village depuis les champs, la rue de l'église, sous un tilleul, la
  boulangerie.
- Retour de l'auteur sur une capture : Bernard attendait debout **dans** le banc de sa maison. Les meubles du kit
  devant les façades n'avaient aucune collision. Système : `kit.solid()` déclare l'obstacle d'une pièce (banc,
  appentis, pots), et `Models` en fait une collision que voient joueurs, objets et grille des chemins. Test
  d'expérience : aucun habitant posté dans un meuble du kit. Bernard attend maintenant devant son banc.
- CI de la PR : le carton d'ellipse de fin de journée arrivait par-dessus les réponses d'une conversation
  (chevauchement, essai distrait). Le temps qui saute clôt maintenant la conversation poliment (« Au revoir », sans
  vexer), avec un test.
- CI de la PR (essai appliqué) : le robot a glissé deux feuilles du projet de trop dans les boîtes ; plus aucune à
  remettre en main propre, et l'étape bloquée 600 s. Un joueur peut faire la même bêtise : une pile posée par l'étape
  peut maintenant revenir quand elle est vide (`reassort` dans la quête), avec un mot de la secrétaire. Test.
- Leçon : jamais de `git stash` dans une copie qui a des modèles LFS (ils reviennent en pointeurs).
- CI de la PR : les tests Godot ne finissaient plus (plus de 3 h, arrêtés à la main). Le contrôle du décor teste
  chaque paire de pièces par les axes séparateurs ; un feuillage de tilleul (2 000 directions d'arêtes) en faisait des
  milliards de calculs. Système : une pièce très détaillée est approchée par un k-DOP et ses directions dominantes
  (test : rapide, et la traversée se voit encore). Le test, enfin au bout, a montré 32 vrais écarts des nouveaux
  bâtiments : les gouttières et descentes jointes au toit (enveloppe du sol au faîtage : rôle `detail`, hors du
  contrôle), les chemins sous les nouvelles marches de pierre bleue (ils partent du bord de la marche), le parvis de
  l'église dans l'enveloppe de la façade (rôle `parvis`), le toit à 48° de l'église (encastrement admis : 25 cm).
- Leçon : `git checkout` d'un modèle LFS donne aussi un pointeur ; ensuite `git lfs checkout <fichiers>`.

## 08/12/2026 · Personne ne cache personne à la table du conseil (ticket #353)

- Gérard et Nadia, assis au fond de la table, derrière Monique et le conseiller : depuis le hall, « Parler » ne les
  visait que d'un seul carreau de 25 cm. Le choix de l'interlocuteur devient une fonction pure (`Hands.pick_npc`),
  que le test d'expérience utilise : chaque habitant posté a au moins quatre places d'où c'est lui qu'on vise.
- Les conseillers sont assis vers l'entrée de la table (z −7,45 et −6,6 au lieu de −7,8 et −6,7) : à portée de voix
  du hall, et plus dans l'axe l'un de l'autre.

## 08/12/2026 · La conversation dans le monde (ticket #349)

- Demande de l'auteur : deux cas à comparer, (1) le portrait en grand réparé (#347), (2) la conversation dans le
  monde. Décision de l'auteur : **dans le monde**, les personnages face à face, sans chiffres, aux flèches ou au clic,
  avec un survol et une animation au clic. L'écran en grand, son portrait et le réglage du menu sont retirés.
- Face à face : `Schedules.hold` / `release` (l'habitant s'arrête, se tourne vers le joueur, puis rattrape sa
  journée en marchant, sans saut) ; le joueur se tourne vers lui.
- Les réponses : bulles du joueur à côté de sa tête ; la choisie s'avance, s'éclaire, prend un liseré ; au clic elle
  s'enfonce, rebondit et part vers le joueur. Option de capture `--avancer` (passe les répliques).
- « [E] ou clic : continuer » est maintenant **dans la bulle** de l'habitant (sa dernière ligne, gardée pendant toute
  la conversation) : l'essai du chapitre relevait l'étiquette flottante hors de l'écran ou sur la bulle.
- Essais du chapitre (CI de la PR #352) : le joueur virtuel répondait avec la touche 1, qui déclenche maintenant une
  émote ; il répond avec E comme un joueur. Puis la flèche de l'épingle passait sur une notification : sa liste
  d'éléments à éviter n'était jamais remplie ; elle évite maintenant tout ce que voit l'audit d'interface, sauf les
  bulles des habitants (`tests/test_epingle.gd`).
- Essai distrait (123 s sans progrès à « financer ») : à la table du conseil, le joueur virtuel se plaçait derrière
  un conseiller assis dans l'axe de Nadia, et « Parler » visait le conseiller. Il ne choisit plus qu'une place d'où
  l'habitant visé est bien celui qu'on regarde (`_first_in_line`, même calcul que `Hands`), fait le dernier pas
  jusqu'à portée de voix, et passe au suivant quand il n'y en a aucune (Gérard, derrière Monique). En local :
  « financer » 490 s au lieu de 654, au plus 96 s sans progrès. Gérard reste presque inabordable pour un vrai joueur
  aussi : noté dans un ticket.
- Un bug du jeu, trouvé par l'essai suivant (124 s) : le rappel de 60 s choisissait un habitant jusqu'à 9 m, mais
  on n'entend une bulle qu'à 6 m. La réplique partait dans le vide, comptait pour dite, et le joueur perdu attendait
  le repère de 90 s. L'habitant du rappel est désormais pris à portée de voix (`QuestEngine.TALK_REACH`, tiré de
  `Dialogue.HEARING_DISTANCE`), avec un test. En local : au plus 73 s sans progrès.
- Essai distrait en CI : 155 s sans progrès à l'étape des dons, Gérard et Nadia assis à la table du conseil. Le
  joueur virtuel ne voyait aucune place d'où leur parler : ses 24 directions manquaient la case libre. Il parcourt
  maintenant les cases libres de la grille autour d'eux. En local : au plus 74 s sans progrès.
- `tests/test_conversation_monde.gd` : 5 tests (placement, rien ne couvre le jeu, flèches sans chiffres, face à face).
  Captures regardées : les choix, vus des deux côtés (le maire et Kévin se font face).
- Le face-à-face est local au joueur qui parle (`Schedules` tourne sur chaque ordinateur) : en coop, l'autre joueur voit
  l'habitant suivre sa journée. Acceptable pour l'instant.

## 08/12/2026 · La caméra vivante (ticket #347)

- Demande de l'auteur du 08/12 : la caméra plus haute par défaut (6 m, 7,5 m derrière ; la molette entre ×0,7 et
  ×1,3, retenue) et vivante : elle glisse, sans coupure, vers un cadrage selon ce que fait le joueur : conversation
  (plus bas, plus près, de biais, les deux visages dans le cadre), petite scène (léger rapprochement), arrivée dans un
  lieu (elle s'élargit un instant ; `data/lieux.json`), allure (la course recule, l'immobilité rapproche).
- `CameraShots` : le calcul pur, 7 tests (dont : jamais de saut, le plus fort l'emporte). Le joueur garde la main :
  s'il tourne la caméra, le biais de conversation s'efface.
- Captures regardées : la vue par défaut, une conversation avec Kévin.
- Bug signalé par l'auteur : le portrait de l'écran de conversation en grand avait disparu depuis les personnages de
  la fabrique (#314). Deux causes : la copie de l'habitant se reconstruisait (deux modèles l'un dans l'autre) ; la peau
  translucide effaçait tout le personnage dans l'écran à fond transparent. Le portrait est maintenant un personnage neuf
  à la même apparence, peau mate ; test `test_portrait`.
## 08/12/2026 · La mairie à beffroi et la Grand-Place (ticket #317)

- La mairie en brique du Nord, pierre blanche et ardoise, coiffée d'un vrai beffroi (horloge, abat-son, tourelles,
  bulbe, lanternon et cloche dorée, girouette : 12,6 m, plus haut que le clocher).
- La Grand-Place : pavés, quatre guirlandes de fanions qui se balancent (on passe dessous), un lampadaire de plus, un
  vélo garé, les affiches drôles des panneaux, l'ardoise de l'estaminet (`data/affiches.json`), et sept pigeons qui
  s'envolent en volée quand on approche, se perchent et reviennent.
- Option de capture `--vue` (caméra fixe) ; capture de référence `01b-grand-place` au cadrage de la maquette.
- Le beffroi est hors du contrôle géométrique du décor (son enveloppe convexe coûtait plus de 10 minutes).
- Demande de l'auteur du 08/12 : une caméra vivante, plus haute par défaut (#347), avant #318.

## 07/12/2026 · Les matières de la nouvelle image (ticket #316)

- `Matters` : peau, tissu, cheveux, lisse, brique, ardoise, tuile, pavé, générées par le code et réglées par la qualité
  (« bas » : ni relief ni translucidité). Les personnages les prennent (d'après les noms de la fabrique) ; le kit peut
  nommer la matière d'une couleur (`"a0533c:brique"`) : les six maisons passent en brique, toits en tuile ou en ardoise.
- Captures regardées : une façade de près (brique, joints, ardoise), le maire (peau translucide).

## 07/12/2026 · Les neuf visages (ticket #315)

- Chaque personnage porte ses neuf visages (neutre, content, fâché, étonné, endormi, gêné, méfiant, ennuyé, ébloui ;
  décision de l'auteur du 07/12), faits par la même fabrique ; seules les pièces qui changent sont en double (peau du
  visage, sourcils, moustache, barbe, paupières, pupilles). Endormi : les yeux vraiment fermés (sans pupilles).
- Dans le jeu, le visage change pendant un clignement, jamais d'un coup ; chacun cligne aussi tout seul, au hasard.
  Les anciens noms d'expression y mènent (énervé → fâché, panique → étonné, fier → content).
- La vitrine des expressions montre les neuf visages. 6 tests des personnages (dont : les neuf visages, un seul à la
  fois, le bon après le clignement).

## 07/12/2026 · Interface v2 : le joueur distrait (ticket #337)

- Un second profil du joueur virtuel, « distrait » (`PROFIL=distrait tools/godot.sh essai-chapitre`) : il quitte
  chaque conversation sans lire la première fois, n'ouvre jamais le carnet (il passe la fin du tuto), ignore les
  quêtes des habitants et, après un progrès, part parfois se promener en oubliant sa mission ; seuls les filets du
  rattrapage (#336) le remettent sur le chemin. En CI, à côté de l'essai appliqué (les deux en parallèle).
- Ce qu'il a révélé, corrigé : un avancement (« 1/3 » d'un évènement, un don, une tranche du chantier) n'était pas
  un progrès pour l'aide, qui restait au dernier palier (perdu 600 s) ; personne à portée de voix à 60 s : le repère
  vient tout de suite ; une pastille pouvait se poser sur une bulle quand l'écran était plein (carte du tuto, écran de
  conversation qui s'efface) : elle cède toujours aux bulles.
- La nuit, à l'étape du budget : ceux qui donneraient sont rentrés chez eux ; le repère montrait alors un habitant
  contre le projet, seul dehors. Il mène maintenant aux portes des maisons (on va dormir, ils reviennent demain), et
  l'on peut se coucher dès 19h (avant : 21h, alors que les habitants rentrent de 17h30 à 20h).
- Le jour, à l'étape du budget, sans donateur dehors : le repère montrait Jean-Pierre, qui ne donne jamais (198 s, et le
  rapport le dit : 0 s sans chemin, donc le jeu). Il mène maintenant à la fête du village, le cœur de l'étape. Les
  pastilles se cachent sous l'écran de conversation, même celles d'une feuille. La méthode du joueur virtuel est revue
  avec l'auteur (une seule approche des personnes, son propre hasard, un rapport qui dit qui est en tort).
- Résultat : le joueur distrait finit le chapitre (perdu 33 fois, rattrapé 33 fois), au plus 91 s sans progrès,
  0 défaut d'interface ; 460 tests.
- Décisions de l'auteur pour la suite : la nouvelle image (`13-nouvelle-image.md` : fabrique des planches, habitants
  dessinés un à un, sept expressions, bâtiments « vécus » chaleureux, personnages d'abord) et le style d'animation
  (`12-personnages-vivants.md` : fluide, élasticité douce, une démarche par caractère, regards, bouche aux syllabes,
  tics très légers jamais en boucle, mains en moufle, pieds posés, chutes burlesques, roue de gestes du joueur).

## 07/12/2026 · Les personnages de la fabrique dans le jeu (tickets #313, #314)

- Les quinze apparences (quatre rôles, les habitants nommés, M. Dubéton, deux conseillers figurants tirés au hasard,
  graine fixe) sortent de la fabrique des planches avec un squelette simple (`tools/kit/personnages_jeu.py` →
  `assets/personnages/<id>.glb`) ; `data/apparences.json` remplace `tools/da/apparences.json`.
- Dans le jeu, `PersonRig` : chaque os suit le pivot que `PersonModel` anime déjà ; marcher, porter, s'asseoir, les
  gestes, la chute et le réseau ne changent pas ; l'ancien modèle à cubes reste, invisible. La couleur de tenue choisie
  au salon teint le haut ; Brigitte prend l'apparence de la secrétaire.
- Retour de l'auteur sur la première capture (« pixelisé ») : la subdivision n'était pas appliquée à l'export (peau à
  facettes), les couleurs par face faisaient des escaliers (écharpe, bouche), l'allègement écrasait les yeux. Corrigé
  à la source : lissage appliqué, découpe exacte le long des limites de couleur, plafond de détail par pièce
  (18 000 à 23 000 triangles par personnage).
- 462 tests (dont `test_person_rig.gd` : un modèle pour chacun, plus de cubes, la main suit le bras, pieds au sol).
- En attente : les expressions (#315) ; d'ici là, chacun garde l'expression de son apparence.

## 07/12/2026 · Interface v2 : le jeu rattrape, rien ne se perd (ticket #336)

- L'aide graduée, comptée par l'hôte et remise à zéro à chaque progrès (même un « 2/5 ») ; elle s'arrête en
  conversation, en cinématique et au tutoriel, et ne concerne que la mission : 60 s, un habitant proche dit la
  réplique de rattrapage de l'objectif (une par objectif du rond-point, en données) ; 90 s, un repère (l'épingle et sa
  ligne au sol) sur la cible la plus proche ; 120 s, l'indice de la secrétaire générale (avant : 90 s).
- La ligne du moment revient 4 s au retour dans la fenêtre, après un dialogue passé en moins d'une seconde, à la
  reprise d'une partie (`CatchUp`).
- Rien ne se perd : 20 répliques qui donnent une tâche ont leur phrase « retenir » ; dites, elles s'inscrivent sur
  l'ordre de mission (« On m'a dit ») et au carnet (« Ce qu'on m'a dit ») ; sauvegardées.
- 457 tests, coop, audit d'interface et essai du chapitre : OK (on y voit les paliers jouer).

## 07/12/2026 · Interface v2 : les pastilles de touche (ticket #335)

- Ce qu'on peut faire se dit dans le monde, près de la cible : « E · Parler à Gérard » au-dessus de lui ; plusieurs
  actions s'empilent (la principale en premier et plus grande, trois au plus). Ce qu'on porte (poser, lancer,
  tamponner, lire) : à côté du personnage, les deux premières fois seulement. La feuille ouverte garde ses actions
  dessous. La liste en bas à droite et « Dans les bras » sont retirés (`KeyPills`, `01-interactions.md`).
- Le tuto des pastilles compte depuis le lancement du jeu (captures et essais identiques sur toutes les machines).
- Tests d'expérience : la pastille suit sa cible, reste dans l'écran, ne chevauche ni une autre pile ni la carte d'un
  geste ; une cible derrière la caméra ne montre rien. 450 tests, coop OK.

## 07/12/2026 · Planches à valider : personnages de base et lieux iconiques (ticket #338)

- Dix planches dans `docs/da/planches/`, chacune à côté de sa maquette de référence, avec un `README.md` qui les
  présente et liste ce que l'auteur doit trancher (13 questions, une recommandation chacune). PR étiquetée `à décider` ; **validées par l'auteur le 07/12** (« OK » aux 13 recommandations).
- Les personnages : les quatre rôles et les huit habitants de `data/habitants.json`, sous quatre angles, en ombre
  chinoise, vus de la caméra de jeu ; quatre humeurs (content, fâché, surpris, hésitant) ; quatre tirages de deux
  habitants types. Chacun a un signe (objet ou geste) et une touche de couleur discrète qu'on retrouve chez lui.
- Les lieux : la mairie à beffroi et la Grand-Place (au cadrage de la maquette, à la caméra de jeu, en plan
  rapproché), le carrefour avant les travaux ; à l'heure dorée et le soir ; les signatures de la charte (choses de
  travers, plaques émaillées, maisons qui racontent leur habitant, mousse et volets passés, fenêtres allumées).
- La chaîne : `tools/da/apparences.json` (les personnages en données), `personnages.py` (générateur prototype aux
  cotes de la table, visages, tirages, contrôles du kit), `lieux.py`, `planches.py`, `assembler.py`. Contrôles :
  `docs/da/planches/controles.txt`, tout passe (cotes, pied au sol, maillages fermés, aucune face retournée).
- Constat pour #317 : à la caméra de jeu actuelle, le beffroi sort du cadre sur la place (question 10).
- Retours de l'auteur pendant le travail : yeux, oreilles et cheveux qui flottaient, front chauve, bouche bizarre,
  verres collés. Plutôt que de corriger pièce par pièce, la fabrique des personnages a été refaite
  (`systemes/14-fabrique-des-personnages.md`) : une tête d'une seule forme, des pièces qui épousent la peau ; contrôle
  « rien ne flotte » sur les personnages et le décor. Essai sur le maire validé avant de l'étendre aux douze.
- Consigne de l'auteur pour la suite : les bâtiments sont trop propres (#316, #318).

## 04/12/2026 · L'ordre de mission, en maintenant A (ticket #334, interface v2 : premier pas)

- Interface v2 « le monde dit, le papier retient, le jeu rattrape » (`systemes/03-interface.md`) : le post-it, la fiche
  du jour et les notifications de quête au centre disparaissent de l'écran. À leur place, **l'ordre de mission** : une
  feuille de la mairie qu'on relit en maintenant A (touche physique Q, épaule gauche à la manette), au nom du joueur
  et de ses rôles, avec la date, l'heure et le guichet, la mission du jour (lignes barrées et tamponnées « FAIT »),
  « Vos moments » (facultatifs, étoile orange) et, au dos, le défi secret.
- **La ligne du moment** : une bande de papier en haut de l'écran, 4 s, quand l'ordre change (nouvelle ligne, moment,
  quête au carnet), avec un bruit de papier ; plusieurs lignes arrivées ensemble font une seule annonce (« Ouvrir la
  séance, et 3 autres moments ») ; elle attend tant qu'une feuille est ouverte. L'avancement « 1/3 → 2/3 » ne
  s'annonce pas ; une ligne faite s'entend (tampon). Elle partage le haut de l'écran avec les notifications : elle
  passe d'abord, la notification se range et revient après (l'audit d'interface avait trouvé les deux l'une sur l'autre).
- Dans le monde, le personnage sort la feuille et la regarde (geste `regarder_papier`) : les autres voient qui relit.
- Tests : `test_mission_order` (nom et rôles, contenu, vient en main tant qu'on maintient A, tient dans l'écran,
  ce qui s'annonce et ce qui ne s'annonce pas, une seule annonce pour plusieurs lignes, la touche) ; tests de
  l'interface, de l'écran propre, du bilan et du tutoriel adaptés. Capture 103 (`--ordre-de-mission`).
- Décisions de l'auteur : l'usure du village est « un peu vécu » (écrit dans la charte, 3.5) ; le photographe de la
  Gazette reste une idée en réserve (`fiches/12-monde-ouvert.md`), hors des chantiers en cours.
- Ensuite : #335 (pastille de touche dans le monde, à la place de la liste d'actions), #336 (rattrapage gradué),
  #337 (joueur distrait en CI, build de la première étape pour l'auteur).

## 04/12/2026 · La charte de l'image : notre patte (ticket #331)

- Demande de l'auteur : un document pour la DA, comme le GDD pour le jeu. `docs/direction-artistique.md` devient la
  charte « notre patte » (version 2), qui fait autorité sur l'image juste après le GDD (`CLAUDE.md`). Elle contient :
  - la phrase de l'identité et la façon de juger une image à côté des maquettes ;
  - des règles vérifiables : formes douces, proportions, personnages, village du Nord, matières, couleurs, lumière,
    densité et humour du décor, petites scènes, interface, son ;
  - ce qu'on ne fait plus ;
  - la fabrication sans bug : kit déterministe, noms de matière, matières dans l'espace du monde, contrôles à
    l'export et à l'import, planches.
- Malentendu corrigé : « patte » (notre main, notre identité), pas « pâte à modeler ». Le rendu visé est celui des
  maquettes, réaliste et doux. `13-nouvelle-image.md`, le README des systèmes et le ticket #316 corrigés.
- Nouvelle demande de l'auteur : bien plus de détails et des **petites scènes** de 2 s sans changement de caméra
  (tendre le projet à un habitant…). Section « Les petites scènes » dans `12-personnages-vivants.md`, ticket #332
  (Q5b).
- Maquettes de l'interface présentées à l'auteur (inventaire, trois pistes, trois façons d'expliquer les moments).
  **Décision de l'auteur : piste C, « tout dans le monde »**, avec trois filets pour ne jamais perdre le fil : le
  monde dit, le papier retient (l'ordre de mission, touche A maintenue), le jeu rattrape (aide graduée de 4 s à
  2 min). `03-interface.md` gagne sa « Version 2 » ; tickets #334 à #337, avec un « joueur distrait » en CI et un
  build de la première étape pour l'auteur.

## 04/12/2026 · Le monde à la taille des grosses têtes (ticket #312, Q5a commence)

- Une table unique des cotes (`scripts/core/proportions.gd`), relue par le kit Blender (`COTES`) : personnage 1,30 m
  (tête 0,51 m), main à 0,45 m, table et guichet à 0,55 m, meuble bas à 0,66 m, assise à 0,30 m, porte 1,9 × 0,95 m
  (deux battants : 1,9 m), marche 0,12 m, papiers ×1,2.
- Meubles du kit refaits sur la table (comptoir, bureaux, table du conseil, bancs, chaises, boîtes aux lettres, table
  de bistrot) ; un seul constructeur de meuble à plateau dans le village (collision, modèle et surface à la même cote) ;
  portes de la mairie, de l'église, des commerces, des maisons, du clocher et de la cabane aux cotes.
- Le personnage actuel passe aux grosses têtes en attendant #313 (hauteur et tête tirées de la table, bras plus
  courts) ; la pile se tient bras tendus, devant le visage.
- Les objets de départ se posent sur la surface sous eux (plus de hauteur écrite dans `data/objets.json`).
- Tests : `test_proportions` (le kit lit la table, chaque meuble, chaque porte et un chemin jusque dans chaque
  bâtiment, les mains, les objets posés) ; il a trouvé le meuble du courrier dont la surface dépassait de 2 cm.

## 04/12/2026 · Un moment fort par rôle, à chaque étape (ticket #295)

- Cinq quêtes « de moments » (`data/quetes/moments_*.json`), une par étape du rond-point (le chantier couvre ses cinq
  phases), plus les quatre stands de la fête : chaque rôle (maire, adjoint, secrétaire, agent) a son moment à chaque
  étape ; avec moins de quatre joueurs, les rôles cumulés donnent à chacun les siens. Un moment se fait seul, d'un
  geste, avec une réplique d'habitant (19 nouvelles) et parfois un décor qui reste (affiche du projet, passage piéton
  repeint, procès-verbal, première pierre et sa truelle, permis affiché).
- Jamais bloquant : rien à valider, et la quête se range sans bruit quand l'étape passe (`SideQuests.retired`) ; pas de
  « Nouvelle quête » mais une notification sur plusieurs lignes (« Vos moments, à vivre quand vous voulez ») qui ne
  liste que les siens ; le carnet et la carte ne montrent à chacun que ses moments (étoile orange, « Vos moments »).
- Un moment vécu : un son de cloche (`moment`), « Moment vécu : … », le compteur `moments` ; trophée « Toujours là au
  bon moment » (six moments) et secours « Présent au rendez-vous » au bilan.
- Tests : `test_moments` (chaque rôle à chaque étape, de 1 à 4 joueurs, seul et dit, atteignable à pied, chacun les
  siens, rangés quand l'étape passe, comptés au bilan) ; capture de référence `102-moments-conseil`.
- Audit d'interface en CI : la notification des moments, plus haute (plusieurs lignes), passait sous la feuille d'un
  document et sous le bilan. Système : une vue pleine passe avant, la notification se range et revient après
  (`Notifications.FULL_VIEWS`, `test_notifications`).
- Retour de l'auteur : le concept des « moments » n'est pas expliqué au joueur, et l'étiquette à liseré rouge fait
  « application web ». On repense l'interface ensemble avant de changer son visuel ; l'explication des moments en fera
  partie.
- Q5 est fini : prochain build à jouer par l'auteur ; ensuite Q5a (la nouvelle image).

## 04/12/2026 · Le joueur virtuel fiabilisé : un système, pas des rustines (ticket #326)

- Déplacement en trois règles (`docs/systemes/11-le-chapitre.md`) : le chemin arrive d'où l'on voit la cible (la salle
  du conseil pleine envoyait derrière la façade ; l'épingle avait le même défaut) et part d'une case atteignable tout
  droit (coincé dans un recoin, chaque chemin l'y ramenait) ; une cible sans chemin, on l'approche par une place ; une
  seule règle d'abandon, la patience (`core/patience.gd`), à la place de la minute de marche et des douze blocages.
- Interface : la liste des actions évite la carte d'un geste jusqu'à ce qu'elle soit rangée, et « Dans les bras »
  attend qu'elle soit partie pour revenir (essai en CI) ; règle générale écrite
  dans `03-interface.md` (« ce qui s'en va tient sa place jusqu'au bout »).
- Tests : `test_essai_porte` (de la place à la table du conseil, places des essais, pas de chemin derrière un mur),
  `test_nav_grid` (départ atteignable), `test_essai_degage` (patience), `test_interface` (carte qui se range).
- Cinq essais du chapitre en local après correction : tous au bout, au plus 99 s sans progrès (seuil 120 s) ; un
  défaut d'interface (corrigé ci-dessus) ; un dernier passage à refaire en CI.

## 04/12/2026 · Le bilan de fin de chapitre (ticket #292)

- Après l'inauguration : un rapport d'observations définitives tamponné « CHAPITRE CLOS » (`ui/report_view.gd`),
  avec une note absurde et sa mention, des observations tirées de la partie (`core/chapter_summary.gd`), la photo
  souvenir du ruban coupé, et au moins un trophée drôle par joueur (`data/bilan.json`).
- Tests : `test_bilan` ; capture de référence du rapport.
- Inauguration et bilan partent dans une seule PR (branches empilées). Méthode (décision de l'auteur) : la taille des
  tickets est écrite dans `CLAUDE.md` (un ticket = une fonctionnalité qui se juge seule ; petites corrections
  groupées ; au plus une ou deux branches empilées ; un problème qui revient devient un ticket de système). Le joueur
  virtuel, corrigé par morceaux dans chaque PR, devient le ticket #326.
- Audit d'interface en CI : le défi secret sous la feuille du bilan (14 px). Cause : entre la fin de la scène
  d'inauguration et l'arrivée du bilan, l'interface de jeu revenait quelques images. Désormais la scène et le bilan
  font une seule séquence (l'interface attend le bilan, au plus 3 s) ; la feuille entre une fois l'interface rangée,
  et l'interface revient une fois la feuille partie. La capture du bilan est prise 2 s plus tard (feuille posée).

## 04/12/2026 · L'inauguration mise en scène (ticket #291)

- La foule se place selon l'avis de chacun (les opposants boudent au fond), le discours, le ruban coupé sous les
  confettis, la première voiture qui fait le tour du rond-point, puis le bilan (`InaugurationCutscene`, modèle
  `data/cinematiques/inauguration.json` avec des groupes `@foule`, `@officiels`, `@boudeurs`).
- `--sans-cinematique` passe aussi les scènes de quête.
- Le validateur des cinématiques connaît les noms `@…` d'un modèle (remplis à la construction).

## 04/12/2026 · Le chantier mis en scène : ellipses et accélérés (ticket #290)

- Chaque phase du chantier s'ouvre sur un carton d'ellipse (« Le lendemain… ») et la découverte de la nouvelle
  tâche, et se ferme sur un accéléré où le carrefour refait la phase sous nos yeux (`ChantierCutscene`, modèle
  `data/cinematiques/chantier.json` complété par les textes et la caméra de chaque phase, `data/chantier.json`).
- À deux, l'un guide l'engin et la phase va deux fois plus vite.
- Le plan de découverte du modèle a sa propre caméra (remplacée par celle de la phase) : un plan sans caméra ne se
  validait pas (`test_cinematic`).
- Essai du chapitre : une bordure restée près d'une marque scellée est à poser (la bordure posée disparaît dans le
  décor) ; le joueur virtuel la croyait posée et cherchait 167 s (CI).
- « Dans les bras » cède sa place à la carte d'un geste (chevauchement de 3 px pendant qu'elle monte, CI) : chaque
  occupant d'une zone se range pour une raison nommée (lecture, cinématique, geste), `docs/systemes/03-interface.md`.
- Une bulle qui naît se place sur l'interface telle qu'elle est à cet instant (une bulle neuve recouvrait la fiche
  cartonnée revenue après une cinématique, CI).

## 04/12/2026 · La fête du village finance le rond-point (ticket #289)

- La fête se découvre quand le rond-point en est à « financer » (hors du chapitre : le week-end, quand Monique
  apprécie l'équipe). Elle commence et finit par une scène (`fete_debut`, `fete_fin`) ; on prépare la place (tables et
  guirlandes à deux, podium pour l'agent), puis chaque rôle tient son stand : le discours du maire, les gaufres,
  la caisse, la tombola ; chaque stand rapporte 5 000 € au budget (en solo, on cumule les rôles).
- Une cinématique lancée pendant une autre attend son tour (`Cutscenes`).
- Deux anciens tests suivent le nouveau déroulé (la recette vient des stands ; la fête finit après eux).
- Essai du chapitre : bloqué douze fois vers la même cible, le joueur virtuel y renonce (il allait et venait 455 s
  dans l'embrasure de la mairie vers le mariage de Kévin, CI).

## 04/12/2026 · Le test du lancer sur un toit, stable (ticket #323)

- `test_throw › test_un_objet_lance_sur_un_toit_y_reste` a échoué une fois en CI. Ce n'était pas un effet tunnel :
  lancée avec un peu de rotation au hasard, la chemise glissait parfois du bord d'un toit de 2 m et tombait sans fin
  (pas de sol dans la scène de test). Le toit du test fait 4 m, comme un vrai toit ; 12 passages de suite : verts.
  Dans le jeu, un objet qui tombe hors du monde est déjà remis à sa place.

## 04/12/2026 · Les quatre quêtes secondaires suivantes (ticket #294)

- La cloche de 13 h 12 : on l'entend sonner midi depuis la place, ou Gérard la raconte l'après-midi ; au clocher,
  l'étiquette « Réglé par G. Pinçon, 1987 » ; on la remet à l'heure à deux (l'un tient le balancier). Gérard a le mot
  de la fin : « Trente-neuf ans que je déjeune à midi, à 13 h 12. »
- Le mariage de Kévin : il le demande quand on lui parle (et qu'il apprécie l'équipe), plus en passant.
- Les nids-de-poule : le dernier se tasse à deux (l'un tient la plaque, l'agent tape).
- La statue : Jean-Pierre est sur la carte pour « qui était le fondateur ? ».
- Moteur : condition de découverte `"ou"` ; un poste « à deux » réservé à un rôle sert au nom de celui qui l'a (avant :
  au nom du premier qui forçait, et l'agent pouvait se voir refuser son propre poste).
- Tests : les critères (découverte en parlant, cibles, action à plusieurs, fin drôle et récompense) pour les huit ;
  cloche et nids joués de bout en bout.
## 04/12/2026 · Essai du chapitre : le comptoir et le coin de Gérard (ticket #321)

- En CI (#310), 124 s sans progrès à l'étape « conseil » : le projet et la convocation réimprimés étaient posés au
  milieu du comptoir du secrétariat (le joueur virtuel tournait devant), et Gérard, assis dans le coin de la table du
  conseil, coûtait 60 s avant que le joueur virtuel y renonce.
- Les documents du conseil sont posés au bord du comptoir, côté public ; un conseiller injoignable : 40 s au plus.

## 04/12/2026 · Quatre quêtes secondaires finies et drôles (ticket #293)

- Chat de Monique : on pose l'échelle, puis on la tient à deux pour attraper Pompon (« Puis il griffe. Puis il
  ronronne. ») ; Monique remercie, Pompon non (« C'est un chat. »).
- Café de Jean-Pierre : on commande, puis on trinque à deux sans renverser (raté : le café finit sur son pantalon,
  il le note dans son carnet) ; il votera contre quand même, avec le sourire.
- Registre perdu : on fouille les archives à deux (l'un tient la pile).
- Poules de Sylvie : la dernière étape (« que faire de tous ces œufs ? ») mène à Sylvie sur la carte (elle n'avait
  pas de cible).
- En solo, les actions à deux se font quand même, plus lentement. Test d'expérience : `test_quetes_secondaires`
  (découverte en parlant, une cible par objectif, une action à plusieurs, fin drôle et récompense, le café et le
  registre joués jusqu'au bout).
## 04/12/2026 · Essai du chapitre : froisser, saisir, se dégager (ticket #311)

- En CI, le joueur virtuel finissait le chapitre mais restait plus de 240 s sans progrès (PR #308, #309). Le journal de
  l'essai : il froissait des feuilles en boucle à la ramette (à côté de la table du conseil), saisissait le piano de
  Monique pour aller convoquer le conseil, et restait coincé 250 s dans le coin de la ramette à « contourner ».
- Il ne froisse plus et ne saisit une charge que pour la quête de cette charge.
- Coincé (trois détours de suite sans bouger de 30 cm), il essaie seize directions et part par la libre la plus
  proche de son chemin (`escape_direction`, testé).
- Une feuille hors d'atteinte pour convaincre un conseiller (30 s) : il en cherche une autre ; un conseiller en
  60 s au plus. Essai local : chapitre fini, au plus 83 s sans progrès (avant : 243 s en CI).
- En CI ensuite : une bordure en trop, tombée sur une marque déjà faite, passait pour posée (220 s à chercher la
  dernière) : sur une marque faite, un seul objet compte comme posé (`placed_on`, testé) ; le chrono de la feuille
  pour convaincre va par conseiller (deux feuilles à égale distance le remettaient à zéro) ; une feuille hors
  d'atteinte, 30 s au lieu de 45.
- Côté jeu : une charge à porter (le tronc de la VC 3) n'avait aucune cible sur la carte ; l'épingle mène
  maintenant à la charge, puis à sa destination quand on la porte (`QuestTargets`, `HeavyLoads.target_of`, testé).
- Du coup, le joueur virtuel (seul) traînait le piano de Monique 600 s : il ne se lance plus dans une étape de charge
  (c'est fait pour deux) et n'appuie jamais sur « Lâcher ».

## 04/12/2026 · Le carrefour vivant (ticket #287)

- `world/crossroads_traffic.gd` (nœud « Carrefour ») : avant le chantier, la file au STOP de la VC 3 (jusqu'à
  7 voitures à 8 h et à 17 h) avance d'une place toutes les 6 s, klaxonne, un conducteur râle ; pendant le chantier,
  la barrière « Route barrée (un peu) » et des voitures qui font demi-tour en râlant ; après l'inauguration, deux
  voitures tournent autour du rond-point (l'une fait deux tours pour le plaisir).
- Tout se calcule de l'heure de la partie et de l'état du chantier, déjà synchronisés : aucun flux réseau.
- Tests d'expérience (`test_carrefour`) et trois captures de référence (44 à 46).
## 04/12/2026 · Le conseil municipal mis en scène (ticket #288)

- Poser le projet sur la table du conseil lance la séance chez tout le monde, construite d'après le vrai vote
  (`CouncilCutscene.build`, `data/cinematiques/conseil.json`) : carton, marteau, mains levées une par une de plus en
  plus lentement, Jean-Pierre les deux bras, abstentions en haussant les épaules, Gérard qui recompte avec les doigts,
  fin adoptée (applaudissements) ou rejetée (Jean-Pierre applaudit seul, on peut revenir convaincre).
- Les conseillers sont joués par des acteurs à la ressemblance des habitants ; gestes `lever_main`,
  `lever_deux_mains`, `hausser` ; sons `marteau`, `applaudissements`, `murmure` ; musique du conseil. L'heure s'arrête
  pendant la séance. Document : `08-mise-en-scene.md`. Tests : `test_conseil_scene`.

## 04/12/2026 · Le joueur virtuel joue tout le chapitre (ticket #286)

- `tools/godot.sh essai-chapitre` : le joueur virtuel joue de la cinématique à l'inauguration, sans écran, en suivant
  l'épingle, le pense-bête et la liste des actions. Rapport : durée de chaque étape, plus long temps sans progrès
  (seuil 120 s), bulles non demandées (au plus une rumeur toutes les 3 min, comme le veut le régulateur d'attention),
  défauts d'interface, blocages. Lancé en CI, dans une tâche à part. `TESTS=fichier,…` pour ne lancer que certains tests.
- Ce qu'il a trouvé dans le jeu, corrigé avec un test chacun :
  - au volant du rouleau, entré dans la mairie, l'imprimante prenait E : impossible de descendre (« Descendre » passe
    désormais avant tout, comme « Se lever ») ;
  - une feuille tombée près de la corbeille ne se prenait plus (« Prendre » se replie sur T) ;
  - un habitant « pour » le projet ne donnait jamais (il ne parlait que quand son avis changeait) ;
  - bulles : une bulle poussée recouvrait l'autre pendant son glissement, une bulle pas encore placée apparaissait
    dans le coin, le glissé d'entrée faisait chevaucher ; une bulle s'écarte maintenant d'un élément qui commence son
    entrée (la fiche cartonnée revenait dessus après un dialogue en grand) ;
  - la fiche cartonnée et le pense-bête : `UiMotion.place` déplace un élément même pendant son animation (elle restait
    sous le pense-bête qui s'allongeait) ; elle suit sa taille visible (agrandi à son entrée) ;
  - la carte des gestes recouvrait la liste des actions ; « de le serveur » (`Vehicles.de_nom`) ;
  - les engins laissés sur le chantier bloquaient les jardinières (ils retournent à leur place) ;
  - poser un pas trop tôt devant une table faisait tomber le projet à côté (on vise la table un peu plus loin) ;
  - les rumeurs du village : une toutes les 3 min au plus (au lieu de 2).
  - pris entre deux conseillers qui marchent, on restait coincé : on se faufile entre deux habitants qui marchent
    après 1,5 s de poussée (pas à travers un habitant immobile ni un mur ; `12-personnages-vivants.md`) ;
  - deux lignes de la liste des actions se chevauchaient pendant une entrée (glissé de 10 px pour 8 px d'écart) : elles
    arrivent de côté ;
  - le test du pop (`test_feel`) échouait lancé seul (une seule mesure, après une première image longue) : il relève
    l'agrandissement image par image.
  - les dons : l'épingle ne menait nulle part une fois le budget lancé (elle mène aux habitants « pour » qui n'ont pas
    encore donné, puis à ceux qu'il reste à convaincre) ;
  - une quête « poser » ou « accompagner » finie ne savait pas quel joueur l'avait faite (l'aide de Monique ne
    comptait pour personne, le soutien n'arrivait jamais) ;
  - la grille des chemins ignorait les habitants assis (cylindres) : le joueur virtuel marchait dans les conseillers ;
    elle se recalcule toutes les 10 s, le plan du carnet ne les dessine pas ;
  - personne ne pouvait parler aux conseillers du fond de la table (1,9 m de la place libre la plus proche, portée
    1,8 m) et l'ordinateur de la mairie ne laissait que 67 cm pour entrer dans la salle du conseil. On parle désormais
    à 2,2 m, à l'habitant qu'on regarde (et non au plus proche : Monique cachait Gérard), jamais à travers un mur ;
    l'ordinateur est contre la façade. Test d'expérience : chaque habitant posté a une place atteignable d'où lui
    parler (`test_talk_reach`).
  - une bulle mordait de 6 px sur la fiche cartonnée qui glissait (lue une image trop tôt) : les bulles gardent 8 px
    autour de l'interface ; enfermé derrière Gérard rassis, on se faufile aussi à côté de celui à qui l'on parlerait
    (après 3,75 s de poussée).
- Ce qui compte comme progrès dans l'essai : l'étape et ses compteurs, les avis des habitants, les sujets de
  conversation vus et les promesses. Résultat (graine 1) : chapitre fini en 843 s, au plus 99 s sans progrès.
- Le joueur virtuel lui-même : marche limitée à une minute vers une cible, places libres autour d'une table, plus de
  boucle de choix, il descend de l'engin après sa phase, il ne pose le projet que pour l'étape ; il suit les cases de
  la grille en visant la plus lointaine qu'il voit, et choisit sa place à portée de voix, en vue de l'habitant.
- La partie scriptée du chapitre (`partie-chapitre1`) fait six quêtes d'habitants, escortes et objets posés compris.
- En suspens : le test du tampon dans `test_carry` échoue quand un test de pose passe juste avant (ordre des tests ;
  le test de pose est placé à la fin du fichier, la cause n'est pas trouvée) ; le chapitre à deux joueurs virtuels.
- Fusion de main : la branche de Q3 (#301), puis la nouvelle image (#303).

## 03/12/2026 · Maquettes de la nouvelle image (ticket #302)

- L'auteur trouvait que les graphismes ne rendaient pas hommage aux systèmes (personnages trop simples, décor plat, air de « jeu web »). Quatre questions, puis des maquettes rendues par le code (`tools/da/maquettes.py`, Blender et Cycles) : une Grand-Place de village du Nord (mairie à beffroi flamand, estaminet, tilleuls, fanions, pigeons, lumière dorée, nuages) et deux familles de personnages en volumes fondus, « caricature élancée » et « grosses têtes ».
- **Décision de l'auteur : les grosses têtes**, dans ce rendu de pâte à modeler peinte ; c'est un chantier de plusieurs sessions, **Q5a**, placé après #286 et avant Q5b (on anime les nouveaux personnages). Document : `docs/systemes/13-nouvelle-image.md` (cible, proportions du monde, fabrication, 8 étapes, tests). Références : `docs/da/maquettes/`.
- Leçons de Blender 5.3 sans écran : `transform_apply` applique aussi la position (une rotation posée ensuite tourne autour de l'origine) ; le disque solaire du ciel physique brûle tout si on garde aussi une lampe ; les couleurs « web » sont à convertir en linéaire.

## 01/12/2026 · 03/12 · Flow et son réunis, build pour l'auteur

Fusion du flow (t275) dans le son (t280). Le film du joueur virtuel a trouvé trois défauts, corrigés : les habitants qui marchent n'avaient pas de corps (on entrait dans M. Calculo et « Donner » disparaissait : 187 s bloqué) ; les répliques en variantes étaient dites toutes d'affilée (nouveau champ « au_choix » dans data/dialogues.json, 27 répliques) ; la secrétaire donnait un indice juste après la cinématique (le délai sans progrès s'arrête pendant cinématique et tuto). Camionnette reculée du banc (retour de l'auteur). Résultat : étape 1 finie en 148 s, 0 bulle non demandée, 352 tests, interface, coop et chapitre 1 OK. Builds Windows, Mac et Linux envoyés. CI GitHub toujours bloquée par la facturation.

## 03/12/2026 · Le joueur virtuel qui joue la partie et la filme (ticket #269)

- Proposé à l'auteur, accepté : Claude voit enfin une partie. Le joueur virtuel (`--essai`) joue la cinématique, le tuto et l'étape 1 comme un débutant : il ne lit que ce qu'un joueur voit et n'appuie que sur les touches de la liste des actions ; il se déplace par la grille des chemins (`NavGrid`, A* sur les obstacles du village). `tools/godot.sh film` : la partie filmée (vidéo, planches d'images, rapport).
- Trouvé et corrigé grâce à lui : le E de « suite » du tuto faisait aussi l'action devant soi ; « Lire » disparaissait de la liste ; Monique (et quatre autres) parlaient de leurs ennuis quand on passait à côté et la quête se déclenchait (« parler » = sur E désormais) ; des quêtes s'annonçaient pendant le tuto (plus rien pendant le tuto) ; l'écran « neuf » ne l'était pas ; le carnet recouvrait la liste ; bulle sur une fiche qui apparaît ; cinématique délavée, sous-titres minuscules, date incohérente avec « six semaines plus tard » ; cinq noms de pièces affichés d'un coup dans la mairie (en fondu de près) ; menu fragile quand une partie est enregistrée.
- Résultat : tuto + étape 1 en 58 s de jeu (sans écran), 165 s filmées avec la cinématique ; 0 défaut d'interface sur tout le film. 345 tests, 0 échec.

## 02/12/2026 · Le tuto refait : la secrétaire donne la mission (ticket #261)

- Retour de l'auteur : l'interface doit arriver progressivement avec les explications ; on apprend en jouant.
- Après les premiers pas, Brigitte (secrétaire de mairie) attend à l'accueil (flèche) : on lui parle avec E ; elle explique la mission (sujet `brigitte_accueil`, deux réponses) ; à la fin de la conversation, le pense-bête arrive, mis en scène.
- Plus d'étapes « regardez cet élément » pour la date, la fiche et le défi : ouvrir le carnet débloque la date, le budget et la popularité (écran propre, #260).
- CLAUDE.md : 2 ou 3 captures ciblées, pas de série complète ; une seule commande Godot lourde à la fois ; les fusions dans une copie de travail à part (accord de l'auteur).
- 338 tests, 0 échec ; captures : écran vide au départ, carte du tuto seule ; flèche sur Brigitte.

## 02/12/2026 · Mise en scène de l'ouverture : cinématique en données, carton « Six semaines plus tard » (ticket #262)

- **Lecteur de cinématiques** (`scripts/cinematic/`) : `CutsceneData` (lecture, mise à plat, vérification de
  `data/cinematiques/*.json`), `CutsceneCast` (acteurs : voitures, files, tracteurs, camions, passagers ; avancer,
  aller, regarder, expression, geste, émote, klaxon), `CutscenePlayer` (plans, mouvements de caméra, travellings,
  caméra à l'épaule, fondus, sous-titres, cartons, sons) joué d'après le temps de la cinématique : on saute en avant
  et on retrouve la même scène. Bandes noires ; l'interface du jeu et les notifications se cachent.
- **Passer** : maintenir Échap (ou B) 1 s, anneau qui se remplit ; en coop, une pastille par joueur, on passe quand
  tous ont maintenu (`Cutscenes`, l'hôte compte les votes). On saute au carton, puis à la fin. La première fois, pas
  avant le carton.
- **Ouverture réécrite en données** (~90 s) : plus de voitures (files des deux côtés, convois au pas sur la RD 12, une
  voiture qui se colle derrière eux), plans larges, téléobjectif, travelling sur les conducteurs qui râlent, avant les
  répliques ; un plan par réplique ; répliques en sous-titres avec le prénom du joueur qui a le rôle. Textes inchangés.
- **Carton** « Six semaines plus tard… », « Bourg-les-Dossiers a une nouvelle équipe municipale. » et le générique
  (prénom et rôles de chaque joueur), lettrage Barlow condensé animé ; carton du lieu et de la date au début ; titre.
- **Arrivée** : plan qui descend sur la mairie, la porte, les joueurs sortent sur le perron, la caméra rejoint celle
  du jeu en douceur.
- Sons provisoires fabriqués par le code (klaxons, moteurs, carton, fanfare, accord, porte) en attendant Q4.
- `world/cinematic.gd` supprimé ; `days.cinematic` remplacé par le régisseur « Cinematiques ». La partie scriptée joue
  l'ouverture en accéléré et commence après.
- Partie scriptée : avec un engin, un point du chantier pas compté (le joueur poussé par un habitant) est refait ; il
  manquait parfois un point de l'enrobé (« Chapitre 1 : ÉCHEC » une fois sur deux).

## 02/12/2026 · Écran propre : l'interface arrive quand elle sert (ticket #260)

- Retour de l'auteur : « au début il ne faut pas d'interface, avant le tuto, que chaque chose arrive progressivement avec les explications » ; popularité et budget pas visibles tout le temps.
- Partie neuve, tuto jamais fait : rien à l'écran. Chaque élément (date, pense-bête, fiche budget et popularité, défi) est débloqué quand le tuto l'explique (`Interface.unlock`), tout l'est quand le tuto est fini ou passé ; retenu dans `user://reglages.cfg`.
- Ensuite, il n'apparaît que quand il sert : le pense-bête tant qu'il y a une mission ; la date 4 s à chaque nouvelle journée ; la fiche 4 s quand le budget ou la popularité changent ; les deux quand le carnet est ouvert. Entrées et sorties par UiMotion.
- Cinématique : `interface.hud_hidden` range toute l'interface de jeu.
- Captures et tests : tout débloqué (sauf `--ecran-neuf`).
- 336 tests, 0 échec ; audit d'interface OK ; Coop : OK ; Chapitre 1 : OK.

## 02/12/2026 · Conversations sur E seulement, jamais coupées (ticket #259)

- Retours de l'auteur : « les gens parlent en se rapprochant sans qu'on appuie sur E » ; « parfois la discussion s'arrête sans qu'on puisse faire quelque chose ».
- Une conversation ne commence que sur E (« Parler à … ») et ouvre toujours l'écran en grand, avec une dernière carte « Au revoir » (partir poliment, sans conséquence ; Échap reste le départ qui vexe).
- Les lignes attendent le joueur : tant que l'écran est ouvert, les bulles ne s'effacent plus d'elles-mêmes ; E ou clic passe à la suite. Le joueur ne bouge pas pendant qu'il parle. Un habitant parle à un joueur à la fois (« Un instant, je suis à vous. »).
- L'avis des habitants sur le rond-point et leurs dons passent des salutations en passant à la conversation ; `TalkZone` supprimé (M. Calculo et le maire sortant disent leur réplique quand on leur parle).
- Tests : les remarques en passant ne parlent jamais du projet ; une minute sans rien toucher ne ferme ni ne fait avancer la conversation.
- 336 tests, 0 échec ; audit d'interface OK ; Coop : OK ; Chapitre 1 : OK.

## 02/12/2026 · La liste des actions possibles (ticket #258)

- Retour de l'auteur : « plusieurs choix d'action possibles mais un seul emplacement pour suggérer une touche ; mettre en bas à droite la liste de ce qu'on peut faire, comme dans GTA ».
- `InteractionAction` et `Interactions` (`scripts/interaction/`) : une touche par action, repli (« Parler » passe sur T quand E sert à prendre ou donner), ordre stable par touche, 4 lignes au plus, hystérésis de la cible (+20 %).
- `hands.gd` rassemble toutes les actions (postes du décor compris) au lieu d'une cascade de priorités ; un appui recalcule la liste de l'instant puis exécute l'action de sa touche. Pendant un mini-jeu de feuille, la liste dit quoi faire.
- `ActionList` en bas à droite (étiquettes Dymo, UiMotion, verbes courts, largeur limitée, passe à gauche plutôt que de recouvrir la feuille ouverte) ; `ActionLabel` supprimé ; « [V] lire » n'est plus en double.
- `TargetMarker` : un chevron jaune au-dessus de la cible et le prénom d'une personne.
- Outils : chaque lancement de `tools/godot.sh` prend son propre port réseau (deux tests de coop en parallèle se mélangeaient).
- 334 tests, 0 échec ; audit d'interface 0 défaut ; Coop : OK ; Chapitre 1 : OK. Reste : le robot de la partie scriptée agit encore sans passer par la liste.

## 02/12/2026 · Exports Windows et Mac (ticket #196)

- `tools/godot.sh exports` : les trois jeux à partager d'un coup (Linux `.tar.gz`, Windows `.zip`, Mac `.zip`), ou `export-linux`, `export-windows`, `export-mac` ; modèles d'export téléchargés au besoin.
- Mac : application universelle (Apple Silicon et Intel), signée ad hoc par Godot (pas de compte Apple) ; compression de textures ETC2/ASTC activée pour les puces Apple. Première ouverture : clic droit, Ouvrir.
- Builds de fin de Q1 produits et envoyés à l'auteur (Mac M4, PC Windows, Linux).

## 02/12/2026 · Ciel peint, herbe et feuillage au vent (ticket #251)

- Ciel peint (shader) : dégradé, soleil et halo, nuages aux bords nets qui dérivent, étoiles la nuit ; couleurs selon la saison et l'heure.
- Herbe : ~15 000 touffes (une MultiMesh) posées automatiquement là où aucun maillage ne couvre le sol (routes, place, bâtiments, mairie exclus), pointes plus claires, nuance par touffe, balancement au vent ; densité selon la qualité (#250).
- Feuillage des arbres au vent (même shader, matière peinte gardée) ; rebord éclairé sur ce qui bouge ; saturation par moment de la journée ; brouillard allégé pour le rendu complet.
- Défauts vus sur captures et corrigés : brins noirs (faces arrière éclairées par-dessous), herbe trop discrète, soir brumeux, herbe dans la mairie.
- Les trois tickets #249, #250, #251 partent dans une seule PR (empilés).

## 02/12/2026 · Réglages de qualité de l'image (ticket #250)

- `Quality` : trois niveaux (bas, moyen, haut) qui règlent l'échelle de rendu (FSR), l'anticrénelage, les ombres, SSAO, SSIL et la densité des détails.
- Choix automatique au premier lancement d'après la carte graphique (Apple M → haut, carte dédiée → haut, carte intégrée → bas), retenu dans `user://reglages.cfg` ; F9 change de niveau ; F3 affiche niveau, images par seconde, temps GPU et CPU.
- Captures et tests : toujours « haut » (ou `--qualite=bas`). Captures bas et haut comparées : le niveau bas reste propre.

## 02/12/2026 · Le rendu complet Forward+ (ticket #249)

- Le projet passe au rendu complet (Forward+, Vulkan ; retour automatique à OpenGL si la machine ne sait pas faire).
- Captures en Vulkan logiciel (lavapipe, installé au besoin par `tools/godot.sh`), ~35 s chacune ; `RENDU=compat` pour l'ancien rendu.
- Lumière choisie sur captures comparées (9 variantes) : ombre de contact (SSAO), lumière rebondie (SSIL), halo doux, couleurs un peu plus franches, soleil plus fort, pénombre douce, ombres filtrées. Écartés : SDFGI, ACES, Filmic, AgX.
- `AMB_TEST` : régler la lumière à l'œil sans toucher au code (`docs/qualite.md`).

## 02/12/2026 · Sensations : la bibliothèque Feel et les mouvements d'interface UiMotion (ticket #252)

- **`Feel`** (`scripts/core/feel.gd`) : pop, écrasement, secousse de la caméra du joueur local (désactivable : menu
  principal, `user://reglages.cfg`), gerbes de particules peintes (poussière, papier, encre, étincelles, cœurs, feuilles,
  « ? »), micro-arrêt. Courbes pures testées.
- Branché sur les gestes, vus chez **tous** les joueurs (l'hôte envoie l'évènement, `Props.play_feel`) : prendre
  (l'objet saute dans les mains), poser (poussière), glisser dans la boîte (papier, la boîte sursaute), donner (cœurs,
  ou « ? » si ce n'est pas pour lui), lancer, attraper, pile qui tombe, tamponner (encre, marque qui s'imprime,
  secousse et micro-arrêt pour le tamponneur), bousculer et tomber (poussière, étincelles), atterrir d'une chute.
- **Gestes** du personnage (`person_model.gd`) : se pencher, tendre le bras, enfoncer la feuille, élan du lancer.
- **`UiMotion`** (`scripts/ui/ui_motion.gd`) : entrer 0,2 s, sortir 0,15 s, pulse 0,3 s, compter 0,6 s. Plus rien ne
  paraît ni ne disparaît d'un coup : bulles, dialogue en grand (réponses en cascade), pense-bête, défi secret, fiche
  budget et popularité (chiffres qui défilent), bras, carnet, feuille de près, gestes, tutoriel, ellipse, notifications.
- Le micro-arrêt remet toujours le temps en marche (un minuteur peut sonner une image avant l'horloge).
- Captures des gestes à mi-mouvement ajoutées (`--glisser`, `--donner`). Reste pour Q2 : `action_label.gd` et
  l'arrivée de `interface.gd` (gardent leurs tweens), le test « chaque action déclare son retour » (liste d'actions).

## 02/12/2026 · Tests d'interface : aucun chevauchement, rien hors de l'écran (ticket #253)

- Vérificateur `UiAudit` (`scripts/core/ui_audit.gd`) : chaque `Control` visible d'un `CanvasLayer` est un élément
  d'interface ; marques pour les voiles plein écran, les bulles, le débogage, et les formes réellement dessinées.
  Géométrie exacte (rectangles penchés comparés tournés).
- `tools/godot.sh audit-interface` (en CI) : les 91 captures de référence rejouées sans écran en 1280×720, 1920×1080
  et 2560×1080 ; échoue au moindre défaut. Chaque capture écrit aussi `<capture>.interface.json`. F3 : ligne « Interface ».
- Défauts trouvés et corrigés : bulles d'habitants coincées sur le pense-bête, la feuille ouverte ou la notification
  (elles évitent maintenant l'interface et prennent la place libre la plus proche, reliées par un fil) ; bulles qui
  se chevauchaient au conseil ; la notification « Nouvelle quête » sur l'étiquette d'action (nouvelles
  `Notifications`, en haut au centre, une à la fois) ; la fiche cartonnée sous un pense-bête allongé ; « Dans les
  bras » sous la feuille ouverte ; l'étiquette d'action qui glissait hors de l'écran.
- 308 tests, 0 échec ; Interface : OK (0 défaut) ; Coop : OK ; Chapitre 1 : OK ; Décor : 0 erreur.

## 02/12/2026 · GDD, documents de système et refonte qualité (#247)

- L'auteur veut un jeu plus ambitieux et de meilleure qualité, « pas cheap, pas jeu web », robuste et ergonomique ;
  on reste sur le rond-point, partie d'une heure, on garde l'humour et la coop.
- Nouveau **GDD** (`docs/gdd.md`, validé) : quatre piliers, barre de qualité, déroulé d'une partie, références
  (GTA VI, Untitled Goose Game). Réponses de l'auteur : rendu Forward+ avec réglages de qualité (Mac M4, RX 5600 XT,
  Zenbook à carte intégrée), échéance du 06/12 abandonnée ; les autres recommandations adoptées par défaut.
- **Documents de système** (`docs/systemes/`) : interactions (liste d'actions), conversations (sur E, jamais
  coupées), interface progressive, carnet et carte, image, sensations, son, mise en scène, menus et builds.
- **Grands chantiers Q1 à Q7** (jalons), chacun terminé par un build joué par l'auteur.
- **CLAUDE.md** : documents qui font autorité, « système avant rustine », « fini = soigné », droits de décision revus.

## 01/12/2026 · Les décors qui cachent le joueur s'effacent (ticket #243)

- Revue des 91 captures : le préau, des arbres et des maisons se mettaient entre la caméra et le joueur.
- Un décor du groupe « masque_camera » (préau et son chevalet, arbres, maisons) disparaît le temps qu'il cache le joueur local.
- 298 tests, 0 échec ; Décor : 0 erreur ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Le personnage en grand, de face (ticket #237)

- Au clic sur une bulle : le fond s'assombrit, le personnage apparaît seul, en pied et de face (un double, hors de la scène), son nom au-dessus, sa réplique à côté.
- Test ajouté. 298 tests, 0 échec ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Tutoriel : le voile sombre (ticket #236)

- Quand le tutoriel montre un élément de l'interface, tout le reste de l'écran s'assombrit (la carte et l'élément restent clairs).
- Test du voile ajouté. 297 tests, 0 échec ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Les bulles sous l'interface (ticket #245)

- Les bulles des personnages passent sous l'interface : document, lettres, pense-bête, fiche, cartons et bilan restent lisibles.
- Cinématique : le plan « au STOP » vu d'en haut, dégagé du préau et du lampadaire.
- 297 tests, 0 échec(s) ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Glisser le projet dans les boîtes aux lettres (ticket #234)

- Près d'une boîte aux lettres, le projet en main : [E] « Glisser dans la boîte aux lettres » (avant : seul [F], qui le posait devant, sans compter).
- L'objectif « En parler aux habitants » devient « Donner le projet en main propre à des habitants » ; [E] « Donner … à Kévin Dumoulin ».
- Tutoriel mis à jour. 296 tests, 0 échec ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Cinématique : un vrai bouchon, à l'échelle (ticket #233)

- Deux files (9 voitures) arrêtées au carrefour, vues d'un plan large au-dessus du carrefour dès le carton de date, avant toute réplique.
- Routes élargies à 3,6 m, voitures à 1,2 : une voiture par voie.
- La secrétaire n'est fière qu'à sa réplique (plus de poing levé en boucle).
- 297 tests, 0 échec ; Décor : 0 erreur ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · Le tracteur renverse au lieu de traverser (ticket #235)

- Le tracteur du comptage (position fixée par l'heure) ne s'arrête pas : un joueur sur son passage est poussé sur le bas-côté, renversé, avec un coup de klaxon.
- Test ajouté. 297 tests, 0 échec ; Coop : OK ; Chapitre 1 : OK.

## 01/12/2026 · La cinématique : voir le bouchon (ticket #218)

**Retour de l'auteur** : « on comprend pas ce qui se passe, ni qu'ils sont arrêtés à un carrefour ; il faudrait les
voir arriver vers le bouchon, la queue de voitures, différents plans, qu'on comprenne que c'est chiant ».

**Fait** : une ouverture en quatre plans avant les dialogues (inchangés) : plan large de la file de trois voitures
arrêtées jusqu'au STOP pendant qu'un tracteur se traîne sur la RD 12 (« TÛÛÛT ! », « Pouêt. ») ; travelling sur leur
voiture qui arrive et freine au bout de la file ; le STOP où rien ne passe (la voiture de tête klaxonne, un camion,
un tracteur) ; de derrière, la file avance d'un mètre et s'arrête. Moins de brume (on voit la file) ; les bulles du
village se taisent pendant la cinématique. Captures 88 à 91.

## 01/12/2026 · Kit Blender, lot 5 : chantier, objets, quêtes, charges, mairie (ticket #227)

- Dans le kit : le chantier (cônes, bordures, jardinières, massif, fontaine, tas de terre, ruban), les objets portés
  (tampon, stylo, chaise, tuyau, échelle, Pompon, poule), les décors de quêtes, les charges et les meubles de la mairie.
- Contrôle du décor corrigé (toutes les surfaces) : toits encastrés déclarés, store et enseigne à part, façade coupée
  à la porte, terrasse et carotte du tabac déplacées.
- Vérifications : 296 tests, 0 échec ; Décor : 0 erreur ; Coop : OK ; Chapitre 1 : OK. Build Linux refait.

## 01/12/2026 · Kit Blender, lot 4 : les bâtiments visitables (ticket #226)

- Mairie (murs découpés par côté, façade, toit avec fronton et horloge), église, boulangerie, café, clocher,
  salle des fêtes et cabane de chantier refaits dans le kit Blender ; les collisions restent dans le code.
- Les enseignes (« CAFÉ · TABAC », boulangerie) sont posées devant le panneau de fond du modèle.
- Vérifications : 295 tests, 0 échec ; Coop : OK ; Chapitre 1 : OK ; Décor : 0 erreur.
- Suite : lot 5 (#227) : chantier, objets portés, décors de quêtes, charges, intérieurs.

## 01/12/2026 · Kit Blender, lot 2 : les véhicules (ticket #224)

**Fait**
- Huit véhicules du kit, aux dimensions et repères d'avant (sièges, garde au sol, roues) : la petite décapotable des
  quatre amis (toile roulée, on voit les passagers), la camionnette de M. Calculo, le tracteur, le camion, le vélo, la
  voiture sans permis, la pelleteuse (bras d'un seul tenant, godet au sol), le rouleau. Les fonctions de
  `VehicleStyle` posent les modèles ; la couleur passe par la teinte (`c_teinte`).
- Le contrôle du décor lisait seulement la première surface d'un maillage : il lit toutes celles d'un modèle du kit.
  La règle « avant » vérifie les phares des modèles par leur couleur (un véhicule monté à l'envers est vu).
- Corrigé : « Descendre de le tracteur » → « Descendre du tracteur ».

## 01/12/2026 · Kit Blender, lot 3 : le mobilier (ticket #225)

**Fait** : dix objets du kit, aux places et dimensions d'avant : le banc (fonte et lattes), le lampadaire de style (sa
lanterne s'allume la nuit), la boîte aux lettres de la place et celles des maisons (on pose toujours dessus), le
panneau d'affichage municipal (liège, feuilles punaisées, petit toit), le panneau STOP, le panneau du projet au
carrefour (les textes posés par le jeu restent devant), le monument aux morts (sa plaque, sa couronne), la table et les
chaises du café. Collisions inchangées. Les modèles s'appellent « Kit_<nom> » (pas le nom de leur groupe). Le test des
STOP vérifie le modèle : mince, face à la route, le texte devant.

## 01/12/2026 · Le stagiaire retiré (ticket #216)

**Retour de l'auteur** : « il sert à rien, il nous gêne plus qu'autre chose, il nous suit partout ». Supprimé : le
personnage (`Intern`), son test, sa capture, l'option `--stagiaire`. En solo, le joueur a toujours tous les rôles.

## 01/12/2026 · Kit Blender, lot 1 : l'outillage, les maisons, la nature (tickets #214, #223)

**Décision de l'auteur** : refaire tous les graphismes avec le kit Blender, sans exception.

**Fait**
- L'outillage : `tools/kit/` (Blender 5.3 en module Python), `tools/godot.sh kit` et `tools/godot.sh planche`
  (chaque modèle sous 4 angles), `scripts/core/models.gd` (la matière peinte, les rôles : feuillage de saison, branches
  nues, fleurs de saison). Voir `docs/kit.md`.
- Les six maisons du village : complètes de tous les côtés (fenêtres et volets sur les quatre faces, chaînes d'angle,
  rangs de tuiles, pignons pleins, cheminée), chacune ses détails (appentis, banc, pots, œil-de-bœuf, porte colorée).
- La nature : trois arbres (rond, élancé, fruitier) avec branches d'hiver et fleurs de saison, la haie trop haute et
  la haie taillée, un buisson, le tronc tombé sur la VC 3 et le tronc scié qu'on porte à deux.
- Les tests qui comptaient les pièces d'une maison vérifient maintenant son modèle (ses couleurs).
- Découpage : lot 2 véhicules (#224), lot 3 mobilier (#225), lot 4 bâtiments visitables (#226), lot 5 chantier et
  objets (#227).

## 01/12/2026 · Le tutoriel (ticket #217)

**Retour de l'auteur** : « on est lâché dans le jeu, on n'a aucune idée de l'interface ; un mini tuto, la quête des
prospectus serait parfaite ».

**Fait**
- `Tutorial` (local, `data/tutoriel.json`, 12 étapes) : un « mode d'emploi » (carte papeterie en bas à gauche) présente
  l'éphéméride, le pense-bête, la fiche budget et popularité, le défi secret (une flèche vers chacun), puis fait faire
  la première étape du rond-point : prendre une feuille sur le banc (repère ▼ dans le village), la lire (V), la poser
  sur une boîte aux lettres, parler à un habitant, lui remettre une feuille, ouvrir le carnet. Chaque étape passe
  quand c'est fait (ou Entrée pour les explications). Échap le passe ; fait, il ne revient pas.
- Il démarre après la cinématique, la première fois. Captures 86 et 87, un test des données.

## 01/12/2026 · Plein écran (ticket #215)

**Retour de l'auteur** : « la fenêtre est toute petite ». Le jeu démarre en plein écran (sans bordure) ; F11 bascule
plein écran / fenêtre, et le choix est retenu (`user://reglages.cfg`). Les tests et captures gardent leur taille de
fenêtre. Rappel dans le menu.

## 01/12/2026 · Export Linux (ticket #212)

**Décision de l'auteur** : il joue sous Windows et sous Linux ; d'abord le plus simple, Linux (vérifiable ici).

**Fait**
- `export_presets.cfg` (préréglage Linux : un seul exécutable, données JSON incluses, tests, docs et outils exclus) ;
  `tools/godot.sh export-linux` télécharge les modèles d'export si besoin et produit
  `build/le-rond-point-0.2.0-linux.tar.gz` (28 Mo).
- Vérifié avec l'exécutable exporté : démarrage, quêtes et conversations chargées, partie à deux en réseau local (geste
  à deux, conversation), capture avec un vrai rendu (identique).
- Une erreur interne de Godot au moment de quitter (« disconnect a nonexistent connection… tree_exiting »), seulement
  dans la version exportée, sans conséquence.

## 01/12/2026 · Des quêtes plus variées et plus longues (ticket #205)

**Demande de l'auteur** : varier beaucoup plus les quêtes (accompagner un habitant, porter quelque chose…), plus de
deux étapes.

**Fait**
- Nouvelles mécaniques : accompagner un habitant (il suit le joueur le plus proche jusqu'à destination, condition
  `accompagner`, synchronisé), plusieurs objets à retrouver (`poser_objet` avec `positions`, la poule : un nouvel
  objet qu'on porte à plusieurs dans les bras), une réponse de conversation qui fait avancer une quête (`evenement`,
  condition de sujet `quete_etape`), le décor d'une étape, un poste qui rapporte (`budget`).
- Six nouvelles quêtes (3 à 4 étapes, chacune découverte en conversation) : **les poules de Sylvie** (chercher quatre
  poules dans le village, réparer le grillage à deux, décider des œufs avec Sylvie), **la promenade de Gérard**
  (l'accompagner au carrefour, écouter les klaxons, l'accompagner au café, lui offrir un café : il devient
  « convaincu »), **le tronc de la VC 3** (scier à deux, porter à deux, le donner à Bernard ou le vendre à Dubéton),
  **le serveur de Nadia** (porter, brancher, redémarrer, l'expliquer à Brigitte), **la statue du fondateur** (porter,
  nettoyer, se faire raconter Hippolyte Dossier par Jean-Pierre, l'inaugurer), **la rampe de Kévin** (porter les
  planches, assembler à deux, amener Kévin, essayer : Monique râle). Le tracteur de Sylvie passe à trois étapes.
- Des sujets de conversation qui réagissent aux quêtes finies (le banc de Bernard, l'œuf de Ginette…).
- Le scénario du chapitre 1 garde ses quêtes faisables (nids, registre, mariage, café).
- Captures 84 et 85. 4 tests de plus (longueur et variété des quêtes, chaque quête « conversation » a son sujet,
  l'escorte).

## 01/12/2026 · Des gestes, et des choses à faire à deux (ticket #207)

**Demande de l'auteur** : varier les actions sur les touches, et des actions qui demandent deux joueurs.

**Fait**
- Gestes (`Gestures`, local) : maintenir et lâcher dans le vert, marteler en rythme, alterner ◀ ▶ vite, taper une suite
  de flèches. Un raté a sa bêtise (« CRAC. L'écrou a cassé. ») et on réessaie ; Échap pour laisser. 13 postes en ont
  un : nids-de-poule (pelle, dame), tracteur (serrer sans casser), haie (mesurer, tailler, arracher), fête (tables,
  guirlandes, podium au marteau), cloche (le mécanisme), archives, arche du mariage.
- Postes à deux (`"a_deux"`) : la jauge de l'hôte n'avance que si deux joueurs font le geste ensemble ; en solo, on
  peut seul, plus lentement. Tables du banquet, guirlandes (l'un tient l'échelle), tailler et arracher la haie, arche.
- Charges lourdes (`HeavyLoads`) : chacun saisit un bout ; à deux, on soulève et on avance ensemble, ralentis ; trop
  loin l'un de l'autre, ça tombe ; seul, on traîne, très lentement (jamais bloquant). Première charge : la nouvelle
  quête « Le piano de Mme Clocher » (à porter jusqu'à la salle des fêtes, puis à accorder), découverte en conversation
  avec Monique (découverte `"conversation"`).
- Essais réseau à deux processus : deux joueurs portent le piano jusqu'à la salle des fêtes (l'étape suit), et
  installent les tables à deux. Options de test : `--saisir`, `--geste`, `--geste-auto`, `--autowalk=3+8`.
- Captures 81 à 83. 6 tests de plus. Format : `docs/quetes.md`.

## 01/12/2026 · Reparler aux habitants (ticket #206)

**Demande de l'auteur** : pouvoir reparler aux habitants et qu'ils aient toujours du neuf ; proposer, aider ou
envoyer bouler ; de la matière pour le moteur de relations et la popularité, « énormément de données, très bien
travaillé ». Et, la nuit, un bouton pour rentrer dormir.

**Fait**
- Moteur `Conversations` (hôte) : touche d'action devant un habitant, il aborde un sujet choisi selon son humeur, l'heure,
  la nuit, l'étape du rond-point, les quêtes, ce qui a déjà été dit, les promesses en cours ; le joueur répond.
  Chaque réponse a un ton (écouter, aider, promettre, esquiver, envoyer bouler, payer, plaisanter, flatter, être
  franc) qui passe par le moteur de relations (souvenirs, rumeurs, goûts), plus des effets : sympathie, confiance,
  dette, popularité, budget, voisins et rivaux. Les promesses ont une échéance : tenues, gros bonus ; oubliées, grosse
  perte et rumeur, et l'habitant en reparle. Certaines réponses font découvrir les quêtes secondaires.
- Données : 103 sujets, 275 réponses, ~130 lignes de bavardage (`data/conversations/`, format dans
  `docs/conversations.md`) : chaque habitant a sa présentation, ses sujets du quotidien, ses sujets de nuit, de
  chantier, de fin de chapitre, ses rivalités (Bernard et Sylvie, Brigitte et Nadia, Monique et Kévin), ses promesses
  (la piste de skate, la fontaine, le silence des travaux, la largeur pour les tracteurs, le paiement à trente jours…)
  et un sujet pour se réconcilier quand il est fâché. Les passants ont leurs petites demandes (lampadaire, colis,
  facture d'eau, pétition…).
- Écran : l'écran de dialogue en grand (#193) avec des cartes de réponse (1-4, clic, flèches ; Échap : partir) ; le
  coût en euros est affiché ; les cartes viennent quand l'habitant a fini de parler ; un clic passe à la suite.
  Tout le monde entend l'habitant et la réponse du joueur (bulles) ; seul celui qui parle voit les choix.
- Rentrer dormir : la nuit (21h – 6h), devant une maison ; tous couchés : le lendemain, 7h.
- Corrigé : une bulle dont le personnage disparaît (joueur qui quitte) faisait une erreur de script.
- Captures 78 à 80. 7 tests de plus (dont la validation de toutes les données).

## 01/12/2026 · Lire la feuille du projet (ticket #204)

**Recul demandé par l'auteur** : regarder le jeu en joueur. Constats partagés (premières minutes peu claires,
quêtes courtes et répétitives, relations peu sensibles, touches sans geste, coop peu nécessaire) ; tickets ouverts :
#204 (lire la feuille), #205 (quêtes variées), #206 (reparler aux habitants, choix), #207 (actions à deux, gestes).

**Fait (#204)**
- La feuille du projet était vide (un titre seul) : c'est maintenant un tract (`"tract"` dans `data/documents.json`) :
  le texte, un croquis du carrefour devenu rond-point, l'encadré « ce qu'on en fait », la signature.
- Un document porte son nom (`"nom"`) : « Poser le projet du rond-point » au lieu de « la chemise jaune ».
- Quand on porte un document, l'indicateur « Dans les bras » affiche « [V] lire » ; l'aide « [T] remplir » n'apparaît
  plus sur une feuille sans case.
- Capture 77.

## 01/12/2026 · Les bulles qui se chevauchent, et l'écran de dialogue (ticket #193)

**Choix de l'auteur** : le moteur évite les chevauchements ; survol = premier plan ; au clic, un écran de dialogue
« fait exprès » (fond assombri, le personnage en grand, la bulle au-dessus de tout), fermé par un clic, Échap ou la
touche d'action ; le jeu continue derrière ; local à chaque joueur.

**Fait**
- `Dialogue.resolve` (pur, testé) : la bulle la plus récente garde sa place, devant ; les autres prennent la place
  libre la plus proche (empilées au-dessus, en dessous ou sur le côté, dans l'écran) et y glissent en douceur. Une
  bulle décalée garde un fil pointillé jusqu'à la tête de son personnage. Survolée : au premier plan.
- `DialogueFocus` (nœud « DialogueEnGrand ») : au clic sur une bulle, le vrai modèle du personnage filmé par une petite
  caméra (il bouge, elle suit), dans un cadre papier ; la bulle en grand. Le texte s'écrit toujours lettre à lettre ;
  un clic l'affiche d'un coup, le suivant ferme. Suit les répliques suivantes du même personnage.
- Captures 75 (quatre bulles à la fois) et 76 (l'écran de dialogue) ; options `--bavardage` et `--dialogue-en-grand`.
- 279 tests, coop, chapitre 1 : OK.

## 01/12/2026 · Un vrai cycle jour et nuit (ticket #199)

**Choix de l'auteur** : 24 h en ~24 min, réglable ; pas de saut en partie libre ; nuit bleutée, jamais noire ;
lampadaires et fenêtres allumés ; habitants rentrés, quelques-uns au café ; mairie ouverte mais secrétaire absente et
guichet « fermé » ; l'hôte fait autorité sur l'heure ; la partie d'une heure ne change pas.

**Fait**
- Horloge (`Days`) : en partie libre, le temps coule (`secondes_par_heure_libre` : 60 dans `data/journees.json`) ; à
  minuit, la date avance sans carton (et l'histoire passe à la journée suivante si sa quête est finie). Partie d'une
  heure : inchangée (8h30 – 17h, carton). `Days.calendar` compte les jours de calendrier (courrier, pause déjeuner :
  la caisse de boules ressort chaque jour, ce qui ne marchait pas en partie libre).
- Lumière (`Ambiance`) : 9 moments sur 24 h (`data/ambiances.json`, avec une « clarté »), soleil de 6h30 à 20h, puis
  une lune bleutée ; passage de minuit sans retour en arrière. La nuit, vitres et lanternes s'allument (émission), et
  chaque lampadaire a sa lumière.
- Habitants (`data/habitants.json`, « nuit ») : chacun rentre chez lui le soir (porte de sa maison, ou hors du village
  pour Sylvie et M. Dubéton) et revient le matin ; Jean-Pierre et Monique passent la soirée au café jusqu'à 1h – 1h30.
  La secrétaire part à 17h30, revient à 8h. Un chevalet « FERMÉ » sur le comptoir hors des horaires du guichet.
- Captures 70 à 74 (6h, 12h, 19h, 23h, la mairie la nuit). 4 tests de plus. `HEURE=22:00 tools/godot.sh
  partie-chapitre1` : le chapitre joué de nuit, OK.
- Rien du chapitre 1 n'est bloqué la nuit : vote (le projet sur la table), chantier, budget ; les dons se font auprès
  des habitants croisés (au café la nuit, ou au matin).
- 276 tests, coop, chapitre 1 (de jour et de nuit) : OK ; décor : 0 erreur.

## 01/12/2026 · L'élection supprimée pour de bon (ticket #200)

**Décision de l'auteur** : supprimer définitivement le code de l'élection et les anciennes quêtes de test.

**Fait**
- Supprimés :
  - le bureau de vote (`Scrutin`) et ses tests ;
  - les quêtes `campagne`, `detr` et `exemple` ;
  - la partie scriptée DETR et son étape de CI ;
  - la popularité de campagne et son barème ;
  - les « jours francs » de la convocation ;
  - la saison « élections » (devenue « printemps ») ;
  - l'affiche et la carte électorales, et 4 répliques que plus rien n'utilisait.
- Les mécaniques restent (remettre, envoyer, dossier, plateforme, comptage du trafic) : leurs tests tournent sur de
  petites quêtes d'essai, dans `tests/quetes/` (hors du jeu).
- **Bug corrigé** : glisser la feuille du projet dans une boîte aux lettres ne comptait pas (seuls les « tracts » de
  l'ancienne campagne étaient reconnus) ; la première étape du chapitre était donc impossible en vrai. La partie
  scriptée du chapitre glisse maintenant de vraies feuilles dans de vraies boîtes.
- Test de coop : il part de la quête du rond-point (25 objets).
- Ticket #199 ouvert : un vrai cycle jour et nuit, accéléré (aujourd'hui : 8h30 à 17h en ~5 min, puis saut au
  lendemain).
- 272 tests, coop, parties à deux, rôles, chapitre 1 : OK ; décor : 0 erreur.

## 01/12/2026 · Les derniers vestiges de l'ancien cadrage (ticket #197)

**Décisions de l'auteur**
- Plus aucune règle réelle, même en clin d'œil : la cinématique est réécrite (les quatre amis « s'occupent eux-mêmes
  de la mairie » ; la secrétaire y est déjà, l'agent conduira les engins).
- Répliques générées (#180) : **modèle local**, plus en ligne (commentaire sur le ticket).
- Dimanche : **Windows, même réseau local** ; l'export se fera au dernier moment (ticket #196).

**Fait**
- Retiré ou réécrit : affiche « ÉLECTIONS MUNICIPALES » (→ « AFFICHAGE MUNICIPAL »), urne et isoloirs de la salle des
  fêtes, panneau du projet (285 000 €, « Financement : à trouver ! »), « depuis la loi du 30 décembre 2023 »,
  « la réglementation impose… » (→ Service des Carrefours), trophée du sous-préfet, affiche et carte « électorales »,
  « je vais peut-être voter pour vous », cartons de fin de journée qui annonçaient l'inauguration trop tôt.
- Le test qui balaie ce qui s'affiche refuse aussi « loi du », « réglementation », « élection », « sous-préfet »,
  « maître d'ouvrage ».
- 277 tests, coop, décor (0 erreur) : OK ; captures de la cinématique, de la place et de la salle des fêtes regardées.

**À noter** : le code de l'élection (Scrutin) et les quêtes `campagne`, `detr`, `exemple` restent dans le dépôt pour
tester des mécaniques, hors du parcours. La branche distante « captures » n'a pas pu être supprimée d'ici
(à supprimer sur GitHub).

## 01/12/2026 · La voiture de la cinématique ne traverse plus ses passagers (ticket #191)

**Fait**
- Signalé par l'auteur : la carrosserie était un bloc plein, les quatre amis assis dedans, la main levée du maire
  traversait le toit. La voiture devient une vraie décapotable : plancher, flancs bas, capot, coffre, quatre sièges
  (dossiers à l'avant, banquette à l'arrière), pare-brise en cadre fin, sans toit. Les passagers sont posés sur les
  sièges (`VehicleStyle.CAR_SEATS`). Décor `voiture_bleue` : 0 erreur (nouvelles règles : sièges, flancs).
- Idées de l'auteur notées en tickets pour après dimanche : bulles qui se chevauchent, habitants « à verbes »,
  objets du village interactifs.

## 01/12/2026 · Partie à 2 du chapitre 1 (ticket #178), palier C1 terminé

**Fait**
- `tools/godot.sh partie-chapitre1` (en CI) : un hôte et un client jouent tout le chapitre en ~30 s :
  - projet dans les boîtes, puis remis par le client à Nadia et à Monique (vraie remise par le réseau) ;
  - 5 quêtes secondaires (nids-de-poule, tracteur, registre, mariage, café) : les habitants aidés soutiennent ;
  - conseil convoqué, vote adopté, dons, budget réuni ;
  - chantier : cônes, pelleteuse et rouleau conduits par l'agent (le client se déplace, l'hôte voit) ;
  - le client traverse le ruban : inauguration. Rapport : « Chapitre 1 : OK ».
- **Tout le village accessible** : avant de jouer, l'hôte quadrille le village (25 cm, sonde de 30 cm) et vérifie qu'on
  atteint toute cellule libre depuis la place : **0 inaccessible**. Pour y arriver : le comptoir laisse un passage
  côté secrétaire, la table du conseil et le bureau du maire sont moins larges (on en fait le tour). Décor : 0 erreur.
- Bugs trouvés par la partie et corrigés :
  - **coop** : la table des relations dépassait la taille d'un paquet et n'arrivait plus chez le client (« bigger
    than MTU ») : elle est envoyée de façon fiable, quand elle change ;
  - remettre le projet à un habitant **nommé** (Kévin, Nadia…) répondait « pas pour moi » : il compte comme habitant ;
  - « descendre » en retard (réseau) faisait descendre du véhicule suivant : `descendre:<engin>` ;
  - réglage : le financement passe à 285 000 € (dons 2 500 €), sinon il fallait 8 quêtes secondaires.
- 277 tests, coop, parties à deux, rôles, DETR, chapitre 1 : OK.
- **Palier C1 terminé.**

**À noter** : l'affiche « ÉLECTIONS MUNICIPALES » est encore sur un panneau de la place (vestige, sans règle réelle).

**Reste** : jouer une vraie partie à 2 avant dimanche ; ensuite #180 (répliques par Claude Haiku), #184 à #186.

## 01/12/2026 · Inauguration et fin du chapitre 1 (ticket #177)

**Fait**
- Dernière étape de la quête `rond_point`, « L'inauguration » : un ruban tricolore barre l'entrée sud du rond-point
  fini ; le premier joueur qui le traverse le coupe (même en courant), dit son discours ; la fête est ouverte
  (Monique), popularité +5.
- Le bilan du chapitre s'affiche chez tout le monde (carton kraft agrandi) : rond-point inauguré (avec ou sans
  fontaine), budget, popularité, et les trophées de chacun ; nouveau trophée « Les ciseaux d'or ». Puis le monde
  reste ouvert (quêtes secondaires, exploration).
- L'inauguration est enregistrée avec le chantier. La jauge ne dit plus « Réélection sous 50 % ».
- `--ruban=2.5` (captures) ; captures `03g-inauguration-ruban`, `03h-fin-du-chapitre`. Décor : 0 erreur (assemblage
  `chantier_ruban`). 276 tests, coop : OK.

**À relire par l'auteur** : le discours (« Il est rond. Vive le rond-point ! ») et les répliques de la fin.

**Reste** : #178 (partie à 2 du chapitre de bout en bout).

## 01/12/2026 · Le chantier : bordures, enrobé, centre (ticket #176)

**Fait**
- Le chantier est généralisé (`data/chantier.json`) : actions « poser » (un objet livré à poser sur chaque
  emplacement ; `integre` : il devient le décor) et « engin » (rester sur chaque emplacement avec un véhicule).
- Trois phases de plus, chacune une étape de la quête `rond_point` :
  - bordures : 6 bordures (nouvel objet) à porter autour du futur îlot ;
  - enrobé : le **rouleau** (nouveau véhicule, l'agent) passe sur les 8 morceaux de l'anneau ;
  - centre : 4 jardinières (nouvel objet) sur l'îlot ; la **fontaine de Monique** si elle soutient le projet, sinon
    un massif.
- Le rond-point fini : anneau d'enrobé, îlot, bordures scellées ; les cônes sont rangés et les STOP disparaissent
  (collision comprise). Il est **enregistré** avec la partie (`chantier` dans la sauvegarde).
- Corrigé : une phase passée toute seule ne livrait plus ses objets au début de l'étape suivante.
- Contrôle du décor : rouleau et 5 assemblages de plus, **0 erreur**. Captures `03d`, `03e`, `03f`.
- 275 tests (2 nouveaux), coop : OK.

**Reste** : #177 (inauguration), #178 (partie à 2 du chapitre).

## 01/12/2026 · Le chantier : baliser et creuser (ticket #175)

**Fait**
- Nœud **`Chantier`** (`scripts/world/chantier.gd`, données `data/chantier.json`) : phases du chantier au carrefour,
  hôte qui fait autorité, phase et emplacements faits synchronisés ; le carrefour se redessine à chaque phase
  (cônes qui attendent, marques orange, ronds à creuser, terre retournée).
- Quête `rond_point`, étapes 5 et 6 : action et condition **`chantier`** (avancement « 3/8 » sur le pense-bête).
  - Baliser : 8 cônes livrés près de la cabane de l'agent (nouvel objet `cone`), un sur chaque marque.
  - Creuser : la **pelleteuse** (nouveau véhicule, l'agent seulement, visible une fois le chantier commencé) reste
    1,5 s sur chacun des 4 ronds orange.
- Pelleteuse dans le contrôle du décor (règles : chenilles, phares, cabine, godet) et quatre assemblages
  `chantier_*` : **0 erreur**. Les cônes du carrefour passent du village au chantier.
- Test de coop : `--chantier=creuser@3 --chantier-faits=1`, le client voit la même phase (`CHANTIER_TEST`).
- Captures `03b-chantier-baliser`, `03c-chantier-creuser`. 273 tests (3 nouveaux), coop : OK.
- Idées de l'auteur pour après dimanche : tickets #184 (micro-quêtes), #185 (maintenir, marteler, à deux), #186
  (village plus organique).

**Reste** : #176 (bordures, enrobé, centre), #177, #178.

## 01/12/2026 · Financer le rond-point (ticket #174)

**Fait**
- Étape 4 de la quête `rond_point`, « Financer le rond-point » : condition **`budget`** (`montant` 300 000 €, le
  budget communal part de 260 000 €) ; le pense-bête affiche « 262 000 € / 300 000 € ».
- Sources : chaque quête secondaire finie rapporte 5 000 €, la fête du village 10 000 € (la recette) ; pendant
  l'étape, un habitant qui soutient le projet donne 2 000 € (une fois) quand on le croise (`don_projet`).
- L'étiquette au-dessus d'un conseiller dit désormais ce qu'il **voterait** (jauge ou soutien), comme le vote.
- Capture `53d-don-projet`. 270 tests (2 nouveaux), coop : OK.
- Question de l'auteur (popularité, rumeurs, klaxon) : réponse dans la session ; rien de changé.

**À noter** : pas de tirelire sur la place (les dons des habitants la remplacent). La fête n'a lieu que le week-end :
à surveiller pour la partie à 2 (#178).

**Reste** : #175 et #176 (le chantier), #177, #178.

## 01/12/2026 · Le vote du conseil municipal (ticket #173)

**Fait**
- Étape 3 de la quête `rond_point`, « Faire voter le conseil municipal » : une convocation et un projet neufs sur le
  comptoir ; convoquer (boîte aux lettres ou ordinateur), puis poser le projet sur la table du conseil.
- Condition de quête **`vote`** ; `Council.tally` (pur) : un conseiller vote pour si sa jauge le dit **ou s'il soutient
  le projet** (moteur de relations), contre si sa jauge dit contre, sinon il s'abstient ; Jean-Pierre Opposant vote
  toujours contre ; les « sans lubie » suivent la majorité ; maire et adjoint votent pour. Adopté : plus de pour que
  de contre. Au départ, le vote est perdu (2 pour, 6 contre) : il faut aider des conseillers.
- Vote rejeté : le doyen annonce le score, le projet s'envole de la table ; on revote 20 s plus tard (jamais bloquant).
  `adopted` et `last_vote` synchronisés.
- `--seance=2` (captures) ; capture `53c-vote-conseil`. 268 tests (3 nouveaux), coop : OK.

**Reste** : #174 (financer), puis #175 à #178.

## 01/12/2026 · Le soutien des habitants (ticket #172)

**Fait**
- Condition de quête **`soutien`** (`nombre`, `seuil`) : un habitant soutient le projet quand sa sympathie pour au
  moins un joueur atteint le seuil (8 : une aide suffit) ; fâché, il est contre. Le moteur de relations donne
  `best_sympathy`, `project_stance` et `supporters`.
- Quête `rond_point`, étape 2 « Gagner le soutien des habitants » : 5 habitants pour (les 2 à qui on a remis le projet
  comptent déjà), deux indices, puis la secrétaire annonce le conseil municipal.
- Pendant la quête, un habitant qu'on croise donne son avis sur le rond-point (`avis_projet_pour/hesite/contre`) ;
  le carnet (J) affiche l'avis de chacun.
- `--relation=` accepte plusieurs habitants (`kevin:20,gerard:-30`). Capture `53b-carnet-soutien`.
- 265 tests (3 nouveaux), coop : OK.

**À noter** : `test_un_objet_lance_sur_un_toit_y_reste` a échoué une fois sur quatre (physique, sans lien) ; la jauge
de popularité affiche encore « Réélection sous 50 % » (vestige de l'élection, à revoir avec la fin du chapitre).

**Reste** : #173 (le vote du conseil), puis #174 à #178.

## 01/12/2026 · Changement de cap : améliorer sa ville, chapitre 1 le rond-point

**Décision de l'auteur**
- Le but devient : construire et améliorer sa ville, en monde ouvert ; le rond-point est le point de départ et le
  **chapitre 1**. On reste concentré dessus ; d'autres chantiers seront d'autres chapitres.
- Le jeu doit être jouable par tout le monde : **la législation française sort du parcours** (« C'est vrai ? »,
  règles sourcées, élection, DETR, préfecture). Documents, tampons et signatures restent, avec une administration
  inventée.
- Choix faits avec l'auteur : la quête avance en **convainquant et en finançant** (relations, conseil simplifié,
  argent), le chantier se joue **en phases** (baliser, creuser, bordures, enrobé, centre), l'existant législatif est
  **retiré du parcours** (gardé dans l'historique git).
- Échéance : **dimanche 06/12/2026**, jouable à 2 jusqu'au rond-point fini.

**Fait**
- `docs/cadrage.md` (décisions du 01/12), `CLAUDE.md` (règle 2 et droits de décision), plan : palier **C1**, jalon et
  tickets #171 à #178. Tickets #104, #105, #107 fermés (remplacés) ; le travail de #104 reste sur la branche
  `t104-departement`.
- **#171, la législation sort du parcours** :
  - « C'est vrai ? » est retiré (touche, fiche bristol, statistique), ainsi que `data/regles.json` et les champs
    `regles` des données ;
  - la préfecture devient le « Service des Carrefours », une administration inventée ;
  - la secrétaire ne cite plus le Code électoral dans la cinématique ;
  - le calendrier devient celui du chapitre 1 (quatre journées, quête `rond_point`). Première étape : glisser le
    projet dans les boîtes aux lettres et en parler aux habitants ;
  - un test balaie tout ce qui s'affiche (aucune loi, préfecture ni procédure réelle) ;
  - la partie scriptée de la journée 1 (élections) est retirée avec l'élection. Les quêtes `campagne`, `detr` et
    `exemple` restent pour tester des mécaniques, hors parcours ;
  - captures de l'élection et de « C'est vrai ? » retirées (60 captures) ;
  - 262 tests, coop, partie à deux, partie DETR, parties à 1-2-3-4 : OK.

**Reste** : #172 (le soutien des habitants), puis #173 à #178.

## 01/12/2026 · Comparaison automatique des captures (ticket #164), clôture de R4

**Fait**
- `tools/godot.sh comparer [--noms …]` : prend les captures de la branche et les compare, pixel par pixel, à celles
  de la dernière version de `main` (prises une fois dans un checkout de `main`, gardées dans `.tools/captures-ref/`).
  Rapport par capture (`=`, `léger`, `CHANGÉE` avec la part des pixels et la zone, `nouvelle`, `manquante`) et images
  de différence (capture en gris pâle, pixels changés en rouge) dans `.tools/captures/differences/`.
- `ImageDiff` (scripts/core) fait la comparaison ; 4 tests sur des images construites à la main (273 tests).
- Vérifié : deux séries du même code sont identiques (`=` partout) ; contre `main` avant #167, les zones rouges sont
  exactement la façade du café, l'église et la mairie.
- Valider, c'est fusionner : rien n'est versionné ni lancé en CI (la galerie des PR avait été retirée, ticket #50).
- **Palier R4 terminé** : décor contrôlé par le calcul (12 assemblages à 0 erreur) et captures comparées au pixel.

**Reste** : retour au palier P8 (#104, #105, #107).

## 01/12/2026 · Mairie et lieux visitables robustes (ticket #167)

**Fait**
- Mairie : **0 erreur** (114 avant). Les murs forment un objet soudé ; le plancher affleure le sol (dessus à 2 mm) ;
  piliers de la porte, linteau, plaque « MAIRIE », soubassement (de part et d'autre de la porte) posés contre la face
  du mur ; corniche sur les murs, toit et pignons sur la corniche ; fronton, horloge et mât plantés dans le toit
  (déclarés) ; chaque meuble est posé sur son support (dessus du comptoir, caisse, écran sur le bureau) ; Marianne,
  le drapeau du bureau (écarté du mur qu'il traversait) et chaque bannette du courrier sont des objets soudés ; la
  cloison du bureau du maire s'arrête avant le meuble du courrier.
- Lieux visitables (église, boulangerie, café-tabac) : **0 erreur** (218 avant). `Building` est construit par accroche
  comme les maisons (`HouseStyle` : soubassement, corniche, pignons, toit, à l'emprise extérieure des murs) ; piédroits
  et linteau devant la porte, enseigne sur le linteau. Le clocher (tour, cordons, flèche) est un objet, écarté de
  l'avancée du toit de l'église ; sa porte et son abat-son sont des arches soudées. Chemins de pierre posés sur le sol,
  de la porte vers la route ; tables de terrasse écartées de la façade ; la carotte du tabac contre la façade, au-dessus
  d'une fenêtre ; les baguettes debout plantées dans la panière de l'étagère.
- Liste stricte : 12 assemblages, dont la mairie et les lieux visitables. Le test des objets posés suit le plancher
  de la mairie, qui affleure maintenant (0,002 au lieu de 0,06). 269 tests, coop OK, captures regardées.

**Reste** : #164 (comparaison automatique des captures), puis retour au palier P8 (#104, #105, #107).

## 01/12/2026 · Maisons et mobilier robustes (ticket #163)

**Fait**
- `HouseStyle` reconstruit par accroche : fenêtres, porte, volets et toit (pans et faîtage) sont des objets soudés posés
  contre la face du mur ; les tuiles reposent sur les pans et s'arrêtent avant le faîtage ; soubassement et corniche
  deviennent des plaques posées contre le mur et sur son sommet ; la jardinière est contre le mur, 10 cm sous l'appui ;
  encastrements déclarés (cheminée qui traverse le toit, sommet des pignons sous le toit, fleurs dans la terre,
  marquise dans le mur). La maison : **0 erreur** (137 avant).
- Objets soudés plus exigeants : leurs pièces peuvent se chevaucher, mais **aucune ne doit flotter**. Ça a trouvé le
  panier du vélo, qui flottait devant le guidon (accroché dessous maintenant).
- Lampadaire, banc (traverses sous l'assise) et arbre : objets soudés, **0 erreur**.
- Le contrôle couvre maintenant la mairie et les lieux visitables (rapport : 114 et 218 erreurs, surtout des murs qui
  se chevauchent aux angles) : ticket #167. Les personnages sont exclus du contrôle (ce n'est pas du décor).
- `tools/godot.sh decor` charge les scripts du jeu après la première image (les autoloads, dont Log, existent alors).
- Liste stricte : 6 véhicules, la maison, le lampadaire, le banc, l'arbre (269 tests). Coop, journée 1 : OK.

## 30/11/2026 · Véhicules par accroche, règles par type (tickets #161 et #162)

**Fait**
- `VehicleStyle` reconstruit **par accroche** : chaque pièce est placée à partir des dimensions de son support (le
  dessus plat de la caisse hors biseau, la hauteur utile d'une face, le sol) ; une roue (pneu, jante, moyeu) est un seul
  objet soudé (`DecorCheck.weld`) ; la jante et le moyeu ne dépassent que vers l'extérieur.
- Les six véhicules passent le contrôle : **0 erreur** (voiture bleue : 38 avant). Le toit repose sur ses montants,
  les roues sont hors de la caisse, les pare-chocs et les phares sont accrochés à la face avant, le pare-brise de la
  camionnette est au-dessus du capot, le siège du tracteur est posé sur son plancher.
- Règles par type (#161) : pièces obligatoires (4 roues, 2 phares, pare-chocs, montants, toit…) et « les phares sont
  à l'avant ». Cette règle a trouvé un vrai bug : la camionnette, le tracteur et le camion étaient tournés dans le mauvais
  sens (ils auraient roulé phares derrière). Corrigé.
- Le contrôle découpe un anneau (pneu de vélo) en 16 segments : son enveloppe convexe boucherait le trou.
- Les véhicules sont dans la liste stricte : le test échoue si l'un d'eux a une erreur. Test : une règle voit le
  pare-chocs enlevé et le phare reculé (269 tests).
- Le conducteur du tracteur est recalé sur le nouveau siège.

## 30/11/2026 · Le contrôle géométrique du décor (ticket #160)

**Fait**
- Demande de l'auteur : des montants qui traversent la carrosserie, des panneaux qui se transpercent… « comment
  s'assurer qu'il n'y a aucun bug, mathématiquement ? ». Palier R4 (#160 à #164).
- `DecorCheck` : chaque pièce d'un assemblage devient le polyèdre convexe de son vrai maillage ; entre deux pièces,
  le théorème des axes séparateurs donne la profondeur de traversée ou l'écart (exact pour ces formes à facettes).
  Erreurs : **traverse** (non déclaré), **encastre** (plus profond que déclaré), **flotte** (graphe de contacts jusqu'au
  sol), **scintille** (faces au même plan, du même côté, qui se recouvrent : intersection exacte des polygones).
  Encastrements voulus : `DecorCheck.embed(pièce, "Caisse", 0.03)`.
- `tools/godot.sh decor [assemblage]` : le rapport (une centaine de millisecondes par véhicule).
- Premier rapport : 301 erreurs (voiture bleue : 38 ; maison : 137), dont les emboîtements voulus à déclarer. Sur la
  voiture bleue, il voit ce que l'auteur avait vu : toit et montants arrière qui flottent (le biseau de la caisse),
  pare-chocs qui flottent, roues qui traversent la caisse de 9 cm, montants avant dans le capot.
- Tests du contrôle lui-même : traversée et profondeur, contact, pièce qui flotte, encastrement déclaré puis trop
  profond, faces qui scintillent, cube tourné de 45° (2,9 mm d'écart, puis 1,7 cm de recouvrement) (268 tests).

**En suspens**
- Les corrections : véhicules (#162), bâtiments et mobilier (#163) ; chacun passera dans la liste stricte du test.

## 30/11/2026 · Graphismes B : nature et mobilier (ticket #155)

**Fait**
- Arbres en volumes ronds : tronc qui s'affine, une branche, cinq boules de feuillage (les saisons recolorent
  toujours le feuillage ; en hiver, les branches nues). Le même hasard qu'avant : les arbres restent à leur place.
- Lampadaires à lanterne (socle, fût rond et ses anneaux, lanterne coiffée), bancs à lattes et pieds en fonte, cônes
  arrondis à bande blanche, fente de la boîte aux lettres, haie de la quête en boules de feuillage.
- Palier R3 terminé : maisons, bâtiments, véhicules, nature et mobilier dans le visuel B.
- Tests, coop, journée 1, DETR : OK.

**En suspens**
- Les objets qu'on manipule (chemises, tampons, chaises) et l'intérieur de la mairie gardent leurs formes (biseautées
  par Village.box) : à reprendre si l'auteur le souhaite.

## 30/11/2026 · Graphismes B : les véhicules (ticket #154)

**Fait**
- `VehicleStyle` : roues avec pneu, jante et moyeu ; carrosseries arrondies ; capot, pare-chocs, phares, rétroviseurs.
- La camionnette de M. Calculo, la voiture de la cinématique (capot, coffre, montants ronds, pare-brise), les
  tracteurs (capot, calandre, cabine vitrée sur montants, échappement, garde-boue, grandes roues arrière), le camion,
  le vélo (pneus en anneau, cadre en tubes, panier) et la voiture sans permis. Mêmes échelles et collisions.
- La cabane de l'entreprise a un petit toit de tuiles dans le bon sens.
- Tests, coop, journée 1 : OK.

## 30/11/2026 · Graphismes B : mairie, église et lieux visitables (ticket #153)

**Fait**
- `Village.box()` biseaute désormais les arêtes de tous les blocs du décor (sauf les éléments très fins : marquages,
  plaques) : tout le village s'adoucit d'un coup, mobilier intérieur compris.
- Mairie : murs biseautés, fenêtres en arche, encadrement de porte en pierre et imposte en demi-cercle, soubassement,
  corniche, toit à tuiles rondes avec pignons, jardinières aux fleurs rondes.
- `Building` (église, boulangerie, café-tabac) : encadrement de porte en pierre, linteau, corniche, pignons, toit à
  tuiles rondes, fenêtres en arche, enseigne biseautée, soubassement. `HouseStyle.roof`, `gables` et
  `arched_window` servent à tous les bâtiments.
- Clocher : porte et abat-son en arche, cordons de pierre. Salle des fêtes : poteaux ronds. Cabane : un petit toit de
  tuiles.
- Tests, coop, DETR, journée 1 : OK (261 tests).

## 30/11/2026 · Graphismes B : les maisons (ticket #152)

**Fait**
- Maquette #150 (actuel / A « adouci » / B « formes et courbes ») : l'auteur choisit **B**. Palier R3 (#152 à #155).
- `Shapes` : bloc aux arêtes chanfreinées, demi-disque épais (le haut des arches, sans le cercle complet de la
  maquette), cylindres, sphères ; même matière peinte (projection triplanaire).
- `HouseStyle` : les six maisons du village : murs biseautés, soubassement en pierre, corniche, pignons, toit épais
  qui déborde avec tuiles rondes et faîtage, cheminée, porte et fenêtres en arche, meneau, appui, volets à lames
  (couleur selon la maison), jardinières fleuries, marquise. Collisions et plan au sol inchangés.
- Capture 66 ; tests : la maison est détaillée, six boîtes aux lettres, le demi-disque (261 tests).

## 30/11/2026 · Les trois dernières quêtes secondaires (ticket #134)

**Fait**
- **Le tracteur en panne** (Sylvie, quand elle apprécie l'équipe) : le tracteur fume au milieu du champ ; l'agent le
  répare (« C'était le filtre. Comme d'habitude. »).
- **La lettre égarée** : en passant près du courrier de la mairie, une lettre pour Bernard qui traîne depuis trois
  semaines ; on la lui porte à son atelier.
- **Un café pour Jean-Pierre** (l'après-midi) : on lui offre un café en terrasse du café-tabac. Il votera contre
  quand même, mais avec le sourire.
- Déclencheur « heure » ; décors « tracteur en panne » et « lettre ». **10 quêtes secondaires** en tout (décision de
  l'auteur pour la première version) ; le test vérifie qu'elles sont toutes valides (259 tests).

## 30/11/2026 · Quatre quêtes secondaires de plus, week-end et fêtes (ticket #133)

**Fait**
- **La cloche de 13h12** : près du clocher à 13h12, on l'entend sonner midi ; on monte voir (« Réglé par G. Pinçon,
  1987. Ne pas toucher. ») ; l'agent remet l'horloge à l'heure.
- **Le registre perdu** (Gérard) : on retrouve dans les archives le registre de 1952 qui prouve que son père a planté
  le tilleul ; on le lui montre.
- **La fête du village** (Monique) : seulement le week-end, quand Monique apprécie l'équipe ; tables, guirlandes,
  podium (l'agent), puis le discours d'ouverture (le maire). Le décor reste une fois installé.
- **Le mariage de Kévin** : quand Kévin apprécie l'équipe ; l'arche fleurie dans la salle du conseil, puis la
  cérémonie (le maire). Aucune règle de droit n'est citée.
- Briques : déclencheurs « et » et « jour » (jours de la semaine, dates de fête « 07-14 »), décor de ce qui a été fait
  (podium, tables, guirlandes, arche), répliques dites par le joueur lui-même, `--poste=…` pour les captures (64, 65).
- Un joueur n'est plus salué par toute la salle du conseil à la fois (un salut toutes les 4 s).
- Tests : déclencheurs, la fête se prépare puis s'ouvre et son décor reste, les sept quêtes sont valides (259 tests).

## 30/11/2026 · Partie libre ou partie d'une heure (ticket #135)

**Fait**
- Décision de l'auteur (proposée par Claude) : les deux modes, **partie libre par défaut**. L'hôte choisit au lobby
  (« Mode : Partie libre ↔ ») ; le mode est synchronisé et enregistré dans la sauvegarde ; `--mode=une_heure`.
- Partie d'une heure : comme avant, les journées du rond-point s'enchaînent à 17h.
- Partie libre : à 17h, si la quête principale du jour n'est pas finie, « Le lendemain… » : la date avance d'un
  jour, sans avancer l'histoire ; quand elle est finie, la journée suivante de l'histoire. Après la dernière journée,
  la partie continue. Une quête qui termine elle-même la journée (le scrutin) fait toujours avancer l'histoire.
- Dans le lobby, les habitants ne saluent pas encore.
- Tests : quand on reste, quand on avance, le lendemain (256 tests). Coop, journée 1, DETR : OK.

## 30/11/2026 · Reprise d'une partie à la date réelle (ticket #136)

**Fait**
- Décision de l'auteur : en reprenant une partie, l'éphéméride saute à la date réelle. La sauvegarde garde la date
  réelle de l'enregistrement ; à la reprise, le calendrier de la partie avance d'autant (enregistrée le 1er, reprise
  le 5 : quatre jours ont passé dans le village). Les parties automatiques (tests) ne bougent pas.
- Fiche 12 mise à jour ; test : reprise quatre jours plus tard, le même jour, vieille sauvegarde, test (254 tests).
- Test de coop : l'hôte attend 2 s après son rapport avant de quitter (son rapport attend la chute du client ;
  sur la CI, il partait aussitôt et le client perdait l'hôte avant d'écrire le sien).

## 30/11/2026 · Les rumeurs (ticket #132)

**Fait**
- Ce qu'un joueur fait à un habitant devant témoins (bousculer, tamponner, aider) se sait : les habitants à moins de
  6 m de la scène en tiennent un peu compte tout de suite (un tiers de la variation de sympathie) ; le lendemain, la
  rumeur a fait le tour du village (le café) et touche un peu tous les autres (un cinquième). La popularité suit.
- Les habitants en parlent quand on les croise : « Il paraît que vous avez renversé Kévin Dumoulin. Tout le monde en
  parle au café. » (une fois par rumeur) ; répliques en données (`rumeur_*`), réglages dans data/relations.json.
- `--rumeur=kevin:bouscule` pour les captures (63) ; test : les témoins, puis le village le lendemain, ce qu'on se
  raconte (253 tests).

**En suspens**
- Les rumeurs vivent chez l'hôte pendant la partie (pas encore dans la sauvegarde).

## 30/11/2026 · Les véhicules conduisibles (ticket #131)

**Fait**
- `Vehicles` (nœud « Vehicules ») : le vélo (près de chez Kévin), la voiture sans permis (près du café) et le
  tracteur de l'agent (près de la cabane ; un engin : l'agent seulement, sinon « c'est l'agent technique qui
  conduit »). On monte et on descend au poste (touche d'action).
- Le conducteur pilote son personnage (il en a l'autorité) : plus vite (5 à 7 m/s), assis sur la selle ou le siège ;
  le véhicule le suit sur tous les ordinateurs. Foncer dans quelqu'un le renverse (la bousculade existante).
  L'hôte fait autorité sur qui conduit quoi et où les véhicules sont garés (synchronisé).
- `--conduire=velo` pour les captures (61, 62) ; le test de coop compare l'état des véhicules ; tests : monter,
  descendre, véhicule pris, le plus proche, le tracteur réservé, les modèles (252 tests).
- Rattrapage : la correction du test de coop « attendre la chute du client avant le rapport » (journal du ticket
  #125) n'était pas arrivée sur main (la PR avait été fusionnée juste avant) ; elle est remise ici.

**En suspens**
- Le véhicule n'a pas sa propre collision (c'est celle du conducteur) : il peut frôler un mur.
- Le test de coop ne fait pas encore conduire un joueur (il compare l'état garé).

## 30/11/2026 · Le village agrandi : premiers nouveaux lieux (ticket #130)

**Fait**
- Le monde s'agrandit : rayon de 26 m (16,3 avant), routes prolongées, dix arbres de plus.
- `Building` (scripts/world/building.gd) : un bâtiment visitable (murs et porte, toit, enseigne, fenêtres ; vue en
  coupe quand le joueur local entre, comme la mairie), avec ses collisions.
- Trois nouveaux lieux, à l'échelle des personnages :
  - **l'église** au nord-ouest (bancs, allée, autel, cierges ; clocher de 7 m à l'angle, avec son horloge) ;
  - **la boulangerie** à l'ouest de la RD 12 (comptoir, baguettes, étagère du fond) ;
  - **le café-tabac** à l'est (le zinc, deux tables dedans, la terrasse, la carotte du tabac).
- Kévin passe la fin de matinée en terrasse du café (emploi du temps).
- Captures 58 à 60 ; test : les lieux existent, dans le monde, avec la vue en coupe (248 tests).

**En suspens**
- Ces lieux sont encore vides d'habitants (une boulangère, un cafetier… : de nouveaux personnages, à proposer à
  l'auteur) ; la cloche de 13h12 viendra avec #133.

## 30/11/2026 · Les emplois du temps des habitants (ticket #129)

**Fait**
- `data/habitants.json` : un emploi du temps (et un planning de week-end) pour Kévin, Sylvie (aux champs le matin,
  fiche 02), Bernard, Jean-Pierre (l'après-midi à la mairie), M. Dubéton. Créneaux : à quelle heure, où, par quels
  points de passage (portes, coins de rue, autour des maisons).
- `Schedules` (nœud « EmploisDuTemps ») : la position de chaque habitant se calcule à partir de l'heure de la partie
  (synchronisée), comme le tracteur : au même endroit partout, sans rien envoyer. Ils marchent (animation) d'un lieu à
  l'autre ; un habitant renversé se relève avant de repartir. Les habitants qui bougent n'ont plus d'obstacle fixe.
- Le test de coop compare le créneau de chaque habitant ; capture 57 (midi sur la place) ; tests : chez soi, en
  chemin, arrivé, points de passage, week-end, plannings bien écrits (247 tests).

**En suspens**
- Les chemins sont des lignes droites entre des points de passage écrits à la main (pas de navigation automatique) :
  à revoir avec le village agrandi (#130).

## 30/11/2026 · Trois premières quêtes secondaires (ticket #128)

**Fait**
- **Le chat de Mme Clocher** (on la découvre en parlant à Monique) : Pompon est coincé sur un toit ; l'échelle de
  l'agent (nouvel objet) posée contre la maison le fait descendre ; on le rapporte à Monique (Pompon, nouvel objet :
  on ne le lance pas, il saute des bras et retombe sur ses pattes).
- **Les nids-de-poule de la VC 3** (Bernard) : trois trous dans la route ; l'agent technique les rebouche.
- **La haie de la discorde** (Sylvie) : une haie de 2,60 m ; on la mesure, puis on tranche : la tailler à 2 m (tout
  le monde y gagne), la laisser ou l'arracher (on se fâche avec l'un des deux).
- Des briques réutilisables : les **postes** de quête décrits dans les données (`QuestSpots`, avec décor : trou, haie),
  la condition « poser » pour un objet, les actions « poser_objet » figé et « liberer_objet ». Les bulles des habitants
  portent leur nom et leur métier.
- Règle `distance-plantations` (Code civil, art. 671) ajoutée en **a_verifier** : les sites officiels ne sont pas
  joignables d'ici ; elle n'est pas affichée par « C'est vrai ? » et les personnages en parlent comme d'une rumeur
  (« Il paraît qu'il y a une règle… Faudrait vérifier »).
- Captures 54 à 56 ; tests : quêtes chargées, postes ouverts, nids rebouchés, haie tranchée une seule fois, règle non
  affichée (242 tests).

**En suspens**
- Vérifier l'article 671 du Code civil sur Légifrance (P17) avant de l'afficher.

## 30/11/2026 · Plusieurs quêtes, quêtes à découvrir, carnet (ticket #127)

**Fait**
- Le moteur de quêtes mène la quête principale et des **quêtes secondaires** en même temps : chacune a son
  QuestEngine (chez l'hôte) ; les événements et les remises de documents leur sont transmis.
- `SideQuests` (nœud « QuetesSecondaires ») : une quête de data/quetes/ avec « secondaire » et une « decouverte » se
  découvre en parlant à un habitant, en étant au bon endroit (au bon moment), quand un habitant nous aime assez, ou
  sur un événement. Jamais de point d'exclamation : « Nouvelle quête dans le carnet (J) ». État synchronisé,
  enregistré dans la sauvegarde.
- Nouvelle action de quête « relation » (récompense : un habitant s'en souviendra).
- **Le carnet** (touche J) : à gauche les quêtes (objectifs cochés), à droite les habitants rencontrés et ce qu'ils
  pensent de nous (le premier salut d'un habitant l'y fait entrer). Au-dessus des bulles ; le jeu continue derrière.
- `--decouvrir=id`, `--carnet=1.5` pour les captures ; capture 53.
- Tests : déclencheurs, découverte et avancement, la quête principale reste la principale, carnet (237 tests).

**En suspens**
- Les premières vraies quêtes secondaires : #128.

## 30/11/2026 · La popularité suit les relations (ticket #126)

**Fait**
- Décision de l'auteur : la popularité devient la moyenne des relations. Mise en œuvre : popularité = opinion
  publique (campagne, quêtes, lettres de retour : inchangées) + ce que pensent les habitants de l'équipe en moyenne
  (sympathie moyenne / 2, de −50 à +50 points). Chaque relation qui bouge fait bouger la popularité : renverser Kévin
  coûte un peu de popularité, aider Monique en rapporte.
- F3 affiche la part des habitants dans la popularité.
- Test : la popularité suit une bousculade puis une aide (232 tests). Coop, journée 1, DETR : OK.

**En suspens**
- L'opinion publique (sans les habitants nommés) reste à part : elle représente les électeurs qu'on ne connaît pas.
  Quand le village aura plus d'habitants (#130), leur poids grandira tout seul.

## 30/11/2026 · Les répliques suivent la relation (ticket #125)

**Fait**
- Les habitants nommés saluent le joueur qui s'approche (2 m ; pas plus d'une fois toutes les 45 s), selon leur
  humeur : ami (sympathie ≥ 30), neutre, fâché (≤ −20). Un souvenir pas encore cité passe d'abord : « Vous m'avez
  renversé le 14 septembre. Je m'en souviens, moi. »
- Un habitant fâché prend quand même le document qu'on lui remet (jamais bloquant), en grognant : « Bon. Je le
  prends. Mais je n'oublie pas. »
- Répliques en données (`salut_*`, `souvenir_*`, `remise_fache`) ; en-tête de bulle : nom et métier.
- `--relation=kevin:-50:bouscule` pour les captures (51 et 52).
- Tests : humeur, souvenir cité une fois, répliques présentes (231 tests).

## 30/11/2026 · Le moteur de relations (ticket #124)

**Fait**
- `Relations` (nœud « Relations », scripts/world/relations.gd) et `data/relations.json` : pour chaque habitant et
  chaque joueur (par sa place) : sympathie (-100 à 100), confiance (0 à 100), dette, 3 derniers souvenirs.
- Branché sur ce que font les joueurs, chez l'hôte : bousculer (−15), tamponner (−10), applaudir (+3), râler, klaxonner
  (une fois par jour), montrer un document (+2), aider (remise acceptée : +8, dette +1), convaincre un conseiller
  (+6, confiance +8). Les goûts comptent : Gérard déteste le bruit (une bousculade compte double), Monique aime les
  fêtes, Nadia déteste le papier.
- Synchronisé (aussi pour ceux qui arrivent en cours de partie), enregistré dans la sauvegarde ; F3 montre la relation
  de l'habitant le plus proche ; le test de coop compare les relations (CONSEIL_TEST).
- Tests : goûts, bousculade et souvenir, une fois par jour, dette et souvenirs limités, bornes, équipe (228 tests).

- Réseau : délai ENet avant de considérer un joueur parti porté à 15 – 45 s (5 s par défaut) : la partie à 4 de la
  CI perdait un client sous la charge (personnages plus lourds depuis #115).

**En suspens**
- Les valeurs (−15, +8…) sont un premier réglage ; les répliques (#125) et la popularité (#126) vont s'en servir.

## 30/11/2026 · Les habitants en données (ticket #123)

**Fait**
- `data/habitants.json` : les 12 habitants nommés (secrétaire générale, M. Calculo, les conseillers, Jean-Pierre
  Opposant, M. Dubéton) : métier et traits (repris des fiches 01 et 02), goûts (« aime », « déteste », pour le moteur
  de relations), apparence, place, zone de parole, relations entre eux.
- `Residents` (scripts/world/residents.gd) les lit ; le village les fait apparaître (`_build_residents`), dans le même
  ordre partout (réseau). Les figurants (électeurs) et le maire PNJ restent dans le code.
- Tests : identifiants uniques, relations réciproques, conseillers présents, chacun à sa place (221 tests).

**En suspens**
- Goûts et relations entre habitants : une première proposition (Gérard et Jean-Pierre collègues, Sylvie et Bernard
  voisins, Monique et Kévin voisins), à enrichir avec les quêtes.

## 30/11/2026 · Fiche de conception : le monde ouvert (ticket #118, à décider)

**Fait**
- `docs/fiches/12-monde-ouvert.md` : proposition pour la demande de l'auteur (« très ouvert, à la GTA ») :
  - moteur de relations (sympathie, confiance, dette, souvenirs ; relations entre habitants ; rumeurs) ;
  - quêtes à découvrir (en parlant, en fouillant, au bon endroit au bon moment ; carnet) ;
  - village plus grand et vivant (nouveaux lieux, emplois du temps) ;
  - liberté (quête principale jamais obligatoire) ;
  - ce que ça change dans le cadrage, et un découpage en 10 tickets.

**Décisions de l'auteur** (inscrites dans la fiche et dans `cadrage.md`)
- Les deux modes : partie libre par défaut, et « partie d'une heure » (proposé par Claude à sa demande).
- La popularité devient la moyenne des relations.
- Première version : 10 quêtes secondaires et des véhicules conduisibles.
- En reprenant une partie, l'éphéméride saute à la date réelle.
- Tickets du palier R2 : #123 à #136.

## 30/11/2026 · L'éphéméride à la date réelle (ticket #117)

**Fait**
- Décision de l'auteur : l'éphéméride affiche la date réelle du jour où l'on joue. Tout le calendrier de l'histoire
  (data/journees.json, la date du scrutin, la cinématique « lundi 2 février ») est **décalé** pour que la journée 1
  tombe le jour où la partie commence : les écarts de l'histoire restent justes (3 jours francs, six mois plus tard).
- `GameState.date_offset` (synchronisé, enregistré dans la sauvegarde : une partie reprise garde son calendrier).
- La saison (lumière, feuillage) suit le mois réel : arbres nus de novembre à février, été en juin – août…
- `--date=AAAA-MM-JJ` pour choisir la date ; captures et tests gardent les dates de l'histoire (résultats stables).
- Tests : décalage, jours entre deux dates, saison selon le mois, date en lettres, journée à la date réelle (217).

**En suspens**
- Textes qui citent une date de l'histoire en dur (« Travaux : octobre 2027 » dans l'échéancier, l'épilogue « mars
  2032 ») : à décaler aussi quand on y touchera.
- Les jours de la semaine ne sont plus ceux de l'histoire (les élections ne tombent plus forcément un dimanche).

## 30/11/2026 · Le village à l'échelle des grands personnages (ticket #116)

**Fait**
- Demande de l'auteur : « tout le décor doit grandir en conséquence (la camionnette est petite comparée à la
  personne) ». Plan au sol inchangé (positions des quêtes, des postes, des PNJ), tout le reste grandit :
  - maisons : murs de 2,3 m (1,6 avant), emprise ×1,35, porte de 1,65 m, toits plus hauts ;
  - camionnette de M. Calculo ×1,6 ; voiture de la cinématique, tracteurs et camion ×1,45 (les quatre amis tiennent
    dans la voiture) ; tracteur du comptage ×1,45 ;
  - routes de 2,8 m (1,8 avant), pointillés et passage piéton plus grands, cônes et STOP écartés ;
  - arbres ×1,35 (tronc de 1 m), lampadaires de 2,4 m, bancs, panneaux électoraux, panneau du projet, STOP,
    obélisque, salle des fêtes (préau), isoloirs, cabane de l'entreprise ;
  - caméra plus haute et plus loin (au-dessus des toits) ; cinématique recadrée.
- Déplacés pour la caméra : une maison (vers le nord-ouest), un arbre, un électeur, le panneau du projet.
- Assis : les hanches sur l'assise (prop.gd).
- Test : le décor est à l'échelle des personnages (212 tests). Test de coop, DETR, journée 1, partie à deux : OK.

**En suspens**
- La mairie (murs de 2,4 m) et le mobilier gardent leur taille : à revoir si l'auteur les trouve petits.

## 30/11/2026 · Personnages grands et détaillés (ticket #115)

**Fait**
- Maquettes montrées à l'auteur : le décor (#113, refermée : « détailler, c'est rendre tout plus précis, pas
  ajouter des choses »), puis les personnages (#114). Choix de l'auteur : **niveau 3, grand** ; éphéméride à la
  **date réelle** ; **monde ouvert** (relations, quêtes à découvrir, village vivant, liberté totale).
- Nouveaux paliers R1 (grands personnages, #115 à #117) et R2 (monde ouvert, #118 : fiche de conception d'abord).
- `scripts/world/person_details.gd` : corps élancé (jambes ×2, buste ×1,45, bras ×1,5, tête ×0,85), genoux et
  coudes, mains avec pouce, chaussures, cou, oreilles ; vêtements par rôle (col, cravate, revers, boutons, poches) ;
  nez, sourcils qui suivent l'expression, mèches. Hauteur : environ 1,4 m (au lieu de 1,1 m).
- `PersonModel` : marche lisible (genoux et coudes qui plient, buste penché, épaules qui tournent, écrasement à
  chaque pas), respiration, poids d'une jambe sur l'autre, regard qui se promène, pile bercée dans les bras, genoux
  pliés quand on est assis. Pile portée plus haut (Player.STACK_BASE).
- Vitrine des personnages : `--vitrine-perso=groupe|gros-plan|marche|anim` ; captures 48 et 49.
- Tests : hauteur et proportions, genoux et coudes, assis, sourcils, main au bout du bras (211 tests).

**En suspens**
- Le village est encore à l'ancienne échelle (les personnages dépassent presque les murs des maisons) : #116.

## 30/11/2026 · Les conseillers municipaux et leurs lubies (ticket #103)

**Fait**
- `data/conseillers.json` : les conseillers de la fiche 02 (Gérard Pinçon, Monique Clocher, Nadia Fibre, Jean-Pierre
  Opposant, Sylvie Lavande, Kévin Dumoulin, Bernard Maillet) et deux conseillers « sans lubie » ; leur lubie, ce qui
  les convainc, leur jauge de départ. Avec le maire et l'adjoint joués : 11 membres.
- Les quatre conseillers déjà assis dans la salle du conseil sont Gérard, Monique, Nadia et un conseiller sans lubie ;
  Jean-Pierre est sur la place ; Sylvie aux champs, Kévin sur la place, Bernard à son atelier, une conseillère chez
  elle (nouveaux personnages de la fiche).
- Nœud `Conseil` : une jauge « pour / contre » par conseiller, synchronisée. On montre un document à un conseiller
  (la touche « remettre », il ne le garde pas) : Gérard et le plan de financement (« Et c'est l'État qui paie ? »),
  Sylvie et le plan de situation (les tracteurs), Kévin et la convocation (« on en parle au prochain conseil ») ;
  Nadia aime la convocation par courriel. Jean-Pierre ne bouge pas. Près d'un conseiller : « Pour », « Hésite » ou
  « Contre » au-dessus de sa tête.
- Tests : Gérard, Jean-Pierre, Nadia, tous les conseillers existent dans le village. Test de coop : les mêmes jauges
  chez l'hôte et le client (`CONSEIL_TEST`). Capture `47-conseillers`.

**Décisions notables**
- La fiche compte 7 conseillers nommés + 3 « sans lubie » + les joueurs, soit plus de 11 : deux « sans lubie » ici.
- Monique (la fontaine, fiche 06) et Bernard (la déviation, fiche 05) se convaincront avec ces actes.
- Répliques de lubie écrites d'après la fiche (courtes) : à relire.

## 30/11/2026 · CI : parties réseau robustes sur une petite machine

**Fait**
- En CI, `partie-roles` échouait parfois à 4 joueurs : cinq jeux tournant à fond sur la petite machine de CI, le réseau
  étouffait et un client décrochait. Les jeux de `partie-roles` tournent maintenant à 30 images par seconde
  (`--max-fps 30`).
- Diagnostic : un client qui part avec l'hôte sans avoir fait son rapport l'écrit quand même ; `partie-roles` affiche
  ce que voit chaque client en cas d'écart.
- (Avec #102 : les marques de tampon suivent un personnage refait ; les tests réseau attendent les joueurs au lieu
  de délais fixes.)

## 30/11/2026 · Convoquer le conseil municipal (ticket #102)

**Fait**
- La photocopieuse de la mairie (contre le mur ouest) : avec un document en haut de la pile, « Photocopier » donne
  6 exemplaires identiques (cases comprises) sur la pile ; ça vacille.
- Une convocation posée sur la boîte aux lettres d'une maison est distribuée ; ou bien, posée sur l'ordinateur (la
  secrétaire générale), elle part par courriel à tous d'un coup. La date du premier envoi est gardée.
- La règle des 3 jours francs calculée sur les dates (`GameState.clear_days`, `regular_convocation`) : envoi le lundi
  14, séance le vendredi 18 : régulière ; le mardi : plus régulière. La conséquence (lettre « convocation
  irrégulière ») viendra avec la séance (#105).
- Quête DETR, journée 2 : « Convoquer le conseil municipal » (6 convocations distribuées) ; règle
  `convocation-3-jours-francs` dans « C'est vrai ? ».
- Tests : les jours francs ; photocopier, distribuer, envoyer par courriel. Capture `46-photocopieuse`.

**Décisions notables**
- 6 exemplaires (une par maison du village) au lieu des 10 de la fiche : il y aura une maison par conseiller avec #103.

## 30/11/2026 · Estimer le projet : comptage du trafic et plan de situation (ticket #106)

**Fait**
- Un tracteur traverse la RD 12 toutes les 20 s de jeu ; sa position se calcule à partir de l'heure synchronisée
  (même endroit sur tous les ordinateurs, rien de plus à envoyer).
- Le tuyau compteur (nouvel objet, posé par la quête DETR devant la mairie) : posé en travers de la RD 12, il se
  décroche au premier tracteur (objectif « tuyau », si c'est l'agent qui l'a posé). Puis le clicker sur la chaise
  pliante au bord du carrefour (l'agent, exclusif) : au tracteur suivant, la feuille « Comptage du trafic »
  (« 1 tracteur toutes les 4 minutes ») arrive dans les mains, et l'agent : « Je le savais. »
- La secrétaire générale imprime le plan de situation depuis le cadastre, à l'ordinateur (exclusif ; les autres :
  « Identifiant ou mot de passe incorrect »).
- Quête DETR, étape 1 : M. Calculo veut le comptage **et** le plan (fiche 02, étape 1).
- Tests : le tracteur passe régulièrement ; le tuyau se décroche ; le clicker (agent) ; l'impression (secrétaire).
  `partie-detr` mise à jour. Captures `44-tuyau-compteur`, `45-tracteur`.

- Tests réseau plus robustes sur une machine lente (la CI a échoué sur des délais trop serrés) : avec
  `--expect-players`, le rapport attend que tous les joueurs (et l'équipe) soient là ; `--quitter-avec-hote` : un client
  reste jusqu'au départ de l'hôte ; `--partir-apres-rapport` : l'hôte part après son rapport.

**Décisions notables**
- Le plan de situation qui traîne près du carrefour (depuis #65) est gardé : il sert aux captures et aux tests de
  coop ; l'impression en fait d'autres exemplaires.

## 30/11/2026 · Parties à 1, 2, 3 et 4 joueurs, clôture du palier P7 (ticket #95)

**Fait**
- P7 « Lobby, rôles, solo, sauvegarde » terminé : lobby (#90), répartition des rôles (#91), pouvoirs exclusifs (#92),
  solo et stagiaire (#93), sauvegarde (#94).
- `tools/godot.sh partie-roles` (en CI) : une partie démarre à 1, 2, 3 et 4 joueurs (un hôte et jusqu'à trois clients) ;
  chacun voit la même équipe, et la répartition est celle du document des rôles (à 4 : maire, secrétaire, agent,
  adjoint).
- La synchronisation de l'équipe passe en « toujours, lentement » (0,5 s) : un joueur qui arrive tard la reçoit
  sûrement. Capture `43-roles-cumules` (seul : les quatre attributs).
- Tickets du palier P8 (« Le projet », fiche 02) créés : #102 (convocation), #103 (conseillers), #104 (Département),
  #105 (séance, quorum, vote, délibérations), #106 (comptage du trafic, plan de situation), #107 (clôture).

## 30/11/2026 · Sauvegarde entre les journées (ticket #94)

**Fait**
- À chaque fin de journée (carton d'ellipse), l'hôte enregistre la partie dans `user://partie.json` (JSON lisible,
  version 1) : journée à reprendre, budget, popularité, quête et étape, cases remplies des documents, statistiques,
  défis déjà tirés, prénoms par place.
- Menu : « Reprendre la partie » (si une sauvegarde existe) : la partie est hébergée au début de la journée suivante,
  les amis peuvent la rejoindre (lobby). Une sauvegarde illisible, abîmée ou d'une autre version : avertissement clair et
  nouvelle partie.
- Les tests, captures et parties scriptées n'écrasent jamais la vraie sauvegarde (seulement un fichier donné avec
  `--sauvegarde=`). `--reprendre` pour les tests.
- Tests : enregistrer puis recharger redonne la même partie ; une sauvegarde abîmée ne se charge pas. Test de coop :
  une journée finie en solo est reprise par un hôte, le client voit la journée 3 et le même budget.

## 29/11/2026 · Solo : tous les pouvoirs et le stagiaire (ticket #93)

**Fait**
- En solo (depuis le menu, ou `--stagiaire`), le stagiaire suit le joueur (chemise blanche, « Stagiaire » au-dessus
  de la tête). Face à lui : « Donner au stagiaire » lui passe le document du dessus de la pile ; « Reprendre (stagiaire) »
  le reprend. Il ne fait rien d'autre. C'est un personnage de joueur conduit par le jeu : il porte une pile comme un
  joueur. Pas de défi secret pour lui.
- En solo, tous les rôles et tous les pouvoirs (#91, #92).
- La journée 1 se joue seul de bout en bout : `partie-journee1` joue aussi la journée en solo avec le stagiaire (CI).
- Tests : il prend et rend un document, il suit le joueur. Capture `42-stagiaire`.

**Décisions notables**
- Pas de prénom pour le stagiaire, et une tenue neutre dans la palette (pas de nouveau personnage à décider).
- Il ne tient pas encore le bureau de vote du dimanche (fiche 01) : en solo, le joueur fait voter lui-même.

## 29/11/2026 · Pouvoirs exclusifs des rôles (ticket #92)

**Fait**
- Vérifiés par l'hôte, sur les rôles et les rôles cumulés (`Props.may`) ; jamais un blocage, une conséquence drôle :
  - seul le maire signe « ok » : un autre joueur imite sa signature, la case est remplie « de travers » (la feuille
    le prévient pendant le mini-jeu : « une imitation (seul le maire signe) ») ;
  - seule la secrétaire générale dépose sur la plateforme : posé par un autre, le document reste et l'ordinateur
    répond « Identifiant ou mot de passe incorrect. Veuillez contacter votre secrétaire générale. »
- En solo (et sans équipe, dans les tests), tous les pouvoirs.
- Tests : la signature du maire et l'imitation, la plateforme, le solo.

**Décisions notables**
- La clé du tiroir du tampon officiel, le local technique, les engins et l'accueil viendront avec leurs objets et
  mécaniques (P8 à P14) ; `Props.may(joueur, rôle)` est prêt pour eux.

## 29/11/2026 · Répartition des rôles à 1, 2 et 3 joueurs (ticket #91)

**Fait**
- Au lancement, les rôles que personne n'a choisis sont cumulés : chacun va au joueur qui a son rôle « partenaire »
  (maire ↔ adjoint, secrétaire ↔ agent), sinon au premier joueur. Les joueurs qui arrivent reçoivent par défaut,
  dans l'ordre : maire, secrétaire, agent, adjoint. D'où le tableau de `docs/roles-et-mecaniques.md` : à 1, tout ; à 2,
  maire + adjoint et secrétaire + agent ; à 3, maire + adjoint, secrétaire, agent ; à 4, un rôle chacun.
- Un joueur qui arrive ou part en cours de partie : les rôles sont redistribués (aucun rôle sans joueur).
- Le personnage porte les attributs de tous ses rôles (écharpe et badge, chemise verte et gilet…). Le lobby annonce
  qui cumulera quoi. `Roster.roles_of` / `has_role` pour les pouvoirs exclusifs (#92).
- Tests : à 1, 2, 3 et 4 joueurs, chaque rôle a exactement un joueur ; cumul au lancement ; arrivée et départ en
  cours de partie. Test de coop : la répartition est la même chez l'hôte et le client.

**Décisions notables**
- Le deuxième joueur est maintenant secrétaire générale par défaut (et non plus adjoint) : c'est ce qui donne la
  répartition à 2 du document des rôles ; il peut changer au lobby.

## 29/11/2026 · Lobby : choix des rôles et personnalisation (ticket #90)

**Fait**
- Nœud `Equipe` (synchronisé, l'hôte fait autorité) : pour chaque joueur, son rôle, son prénom, sa couleur, sa coiffure
  et « prêt ». Un joueur qui arrive reçoit le premier rôle libre et un prénom proposé ; deux joueurs ne prennent pas le
  même rôle ; une fois la partie lancée, les rôles ne changent plus (fiche 01).
- Lobby (fiche kraft au centre, avant la partie, depuis le menu « Héberger » / « Rejoindre ») : la liste de l'équipe,
  le prénom, le rôle (◀ ▶ parmi les rôles libres), « Couleur », « Coiffure », « Prêt ! » ; l'hôte lance quand chacun a
  un rôle différent. Les personnages, sur la place, changent en direct ; le prénom s'affiche au-dessus de la tête et
  signe les documents.
- Les tests, les captures et le solo démarrent sans lobby, comme avant.
- Tests : à 4, chacun son rôle ; rôle déjà pris refusé ; prénom nettoyé ; rôles figés après le lancement ;
  l'apparence choisie. Test de coop : la même équipe chez l'hôte et le client (`EQUIPE_TEST`). Capture `41-lobby`.

## 29/11/2026 · Partie scriptée de la journée 1, clôture du palier P6 (ticket #81)

**Fait**
- P6 « Tranche verticale : journée 1 » terminé : journées et ellipses, cinématique, campagne, scrutin, popularité de
  départ, défis secrets, pause déjeuner.
- `tools/godot.sh partie-journee1` (en CI) : hôte et client jouent la journée 1 par les vraies mécaniques
  (cinématique passée, tracts dans les boîtes aux lettres, le client convainc trois habitants et fait voter les
  électeurs par le réseau, dépouillement), jusqu'à « Six mois plus tard… » et la journée 2 ; même journée, même quête
  et même popularité des deux côtés. `SERIE=dossier` : 6 captures, envoyées à l'auteur.
- Correction vue sur la série : le défi secret arrivait pendant la cinématique ; il attend qu'elle soit finie.
- Tickets du palier P7 créés : #90 (lobby), #91 (répartition des rôles), #92 (pouvoirs exclusifs), #93 (solo et
  stagiaire), #94 (sauvegarde), #95 (clôture).

**Décisions notables**
- Le critère « à 2 ou 4 » est vérifié à 2 ; à 4, ce sera avec le lobby (#95 joue la partie à 1, 2, 3 et 4).

## 29/11/2026 · Pause déjeuner jouable : pétanque et boulettes de papier (ticket #38)

**Fait**
- De 12h à 13h30 (guichet fermé) : une caisse de 6 boules et un cochonnet sortent près du banc. On lance les boules
  avec le lancer habituel ; quand les 6 ont été lancées et se sont arrêtées, le point va au joueur dont la boule est
  la plus proche du cochonnet (ardoise sur son pied, statistique `points_petanque`). À 13h30, la caisse rentre, les
  boules restent, et la secrétaire générale annonce la réouverture.
- Boulettes : à la ramette (bout de la table du conseil), « Froisser une feuille » ; une boulette dans la corbeille de
  l'accueil est un panier (statistique `paniers`).
- Nouveaux objets ronds (boule, cochonnet, boulette) : ils roulent, et le gravier les freine (une sphère seule
  roulait sans fin). Les postes du décor (bureau de vote, ramette) passent par un groupe « station ».
- Trophées « Carreau ! » (3 points de pétanque) et « Corbeille d'or » (10 paniers).
- Tests : la caisse ne sort que pendant la pause, le point à la boule la plus proche, la boulette et la corbeille.
  Test de coop (petite partie à part dans `coop-test`) : une boule au même endroit et la même ardoise chez l'hôte et
  le client. Capture `40-petanque`.

## 29/11/2026 · Défis secrets entre coéquipiers (ticket #37)

**Fait**
- `data/defis.json` : 8 défis bêtes (« Tamponne un collègue. L'air de rien. », « Traverse la mairie en chaise à
  roulettes. »…), chacun vérifié par un compteur des statistiques (il doit monter dans la journée) ou un PNJ tamponné.
- Nœud `Defis` : chaque matin, l'hôte tire un défi par joueur (jamais deux fois le même dans la partie ; en solo,
  seulement les défis sans collègue) et ne l'envoie qu'à ce joueur. Post-it rose sous l'éphéméride, visible par lui
  seul ; réussi : coché, barré, confettis. Raté : rien. L'hôte garde l'historique pour le bilan (P13).
- Tests : catalogue valide, pas de répétition, solo, détection par les statistiques. Test de coop : le client voit le
  défi que l'hôte a tiré pour lui (`DEFI_TEST`). Capture `39-defi-secret`.

**Décisions notables**
- Pas encore « Pose 3 chemises sur la tête de quelqu'un » ni « Fais tomber la pile de quelqu'un sans le bousculer » :
  aucune statistique ne les mesure pour l'instant.

## 29/11/2026 · Popularité de départ calculée par la campagne (ticket #80)

**Fait**
- Barème de la campagne dans `data/depart.json` (fiche 01, « Jauges ») : habitant convaincu +0,5, promesse épinglée +1,
  brochure montrée au journaliste +2, tracts imprimés à la mairie −5. Un effet de quête peut citer une action du
  barème (`"effet": {"popularite": "habitant_convaincu"}`).
- La journée 1 part de 50 % ; à l'ouverture du bureau de vote, la popularité de départ est bornée entre 50 et 65 %
  (action de quête `popularite_de_depart`) ; elle donne l'écart de la victoire au dépouillement.
- Tests : barème, bornes, 3 habitants convaincus → 51,5 %. Test de coop : même popularité chez l'hôte et le client
  (`POPULARITE_TEST`).

**Décisions notables**
- Promesses épinglées, journaliste et photocopieuse : leurs lignes du barème sont prêtes, les objets et personnages
  viendront plus tard (ce sont de nouveaux éléments du jeu).

## 29/11/2026 · Journée 1, dimanche : bureau de vote, dépouillement, installation (ticket #79)

**Fait**
- La quête `campagne` continue le dimanche 15 mars 2026 (même journée de jeu, l'éphéméride change de date) :
  poser la liste d'émargement au bureau de vote, faire voter 5 électeurs (« A voté ! »), dépouiller à l'urne bulletin
  par bulletin (tableau des voix sur un chevalet), puis « Élus ! » : Jean-Pierre Opposant, « Un rond-point. On verra
  bien. », et le carton « Six mois plus tard… » mène à la journée 2.
- La salle des fêtes au bord de la RD 12 (préau ouvert, table, urne transparente, isoloirs). Nœud `Scrutin` mené par
  l'hôte et synchronisé (ouverture, votes, bulletins, voix). On gagne toujours ; l'écart suit la popularité.
- La journée 1 est complète : la partie commence maintenant à la journée 1 (cinématique, campagne, scrutin).
- Tests : on gagne toujours, plus largement avec plus de popularité ; le dimanche se joue jusqu'à l'installation.
  Captures `37-bureau-de-vote`, `38-depouillement`.

**Décisions notables**
- L'élection du maire par le conseil (`election-maire-par-conseil`) n'est pas encore sourcée (les sites officiels ne
  sont pas joignables d'ici) : l'installation ne présente pas cette règle comme vraie, elle sera ajoutée une fois
  vérifiée.
- Pas de mini-jeu de rythme « A voté ! » ni de rappel à l'ordre pour un badge de campagne pour l'instant.

## 29/11/2026 · Journée 1, samedi : la campagne (ticket #78)

**Fait**
- Quête `campagne` (journée 1, fiche 01) : distribuer des tracts dans les boîtes aux lettres (3), convaincre des
  habitants en leur tendant un tract (3, +0,5 de popularité chacun, jamais deux fois le même), coller les affiches
  sur les panneaux électoraux (2), tamponner les cartes électorales en attente (3). Au début de l'étape : 6 tracts sur
  le banc, 2 affiches sur la place, 3 cartes au secrétariat, la brochure « 20 ans de réussite » sur la table du conseil
  (« C'est vrai ? » : `promotion-6-mois`).
- Village : une boîte aux lettres jaune devant chaque maison, deux panneaux électoraux à droite de la mairie, deux
  électeurs de plus, et Jean-Pierre Opposant, maire sortant, devant la mairie (« Un rond-point ? C'est une mode. »).
- Moteur de quêtes : `nombre` et `effet` sur les conditions, avancement « 0/3 » sur le pense-bête dès le début,
  remise à un habitant (`pnj: "habitant"`), actions `au_debut` et `poser_documents`.
- Tests : la campagne se termine par un chemin scripté ; un tract dans une boîte aux lettres est distribué (village
  réel). Captures `34-campagne-tracts`, `35-campagne-panneaux`, `36-campagne-brochure`.

**Décisions notables**
- Pas encore de journaliste (montrer la brochure, +2) ni de photocopieuse (tracts imprimés à la mairie, −5) : ce sont
  de nouveaux personnages ou objets, à voir avec la popularité de départ (#80). La règle de neutralité des agents n'est
  pas sourcée : rien n'est affiché.
- Nom de la liste des candidats non inventé : « Tract de campagne : un rond-point pour Bourg-les-Dossiers ».

## 29/11/2026 · Cinématique d'ouverture dans la voiture (ticket #77)

**Fait**
- Lundi 2 février 2026, 7h52 (carton) : la voiture des quatre amis au STOP de la VC 3, dans le brouillard ; un tracteur,
  un camion, un autre tracteur passent sur la RD 12. Les 7 répliques de la fiche 01, reprises telles quelles, en bulles
  tapées à la machine, l'une après l'autre ; caméra sur celui qui parle (par la vitre). Silence : tout le monde se
  tourne vers la secrétaire. Klaxon derrière eux, carton titre « LE ROND-POINT », puis « Six semaines plus tard… ».
- Jouée chez chacun au début d'une partie qui commence à la journée 1 (l'hôte la lance, l'horloge attend), une seule
  fois ; maintenir E la passe, appuyer accélère les bulles. Le joueur ne bouge pas, la papeterie se range.
- « C'est vrai ? » pendant la journée 1 : l'inéligibilité des agents (Code électoral, art. L231) et le mandat de 6 ans
  (`regles` de la journée dans `data/journees.json`).
- Tests : elle se termine (toutes les répliques), rend la caméra et lève le brouillard ; elle se passe ; règle sourcée.
  Captures `31-cinematique-stop`, `32-cinematique-secretaire`, `33-cinematique-titre`.

**Décisions notables**
- Dialogue repris mot pour mot de la fiche (indicatif) : à retravailler avec l'auteur si besoin.
- La partie commence toujours à la journée 2 tant que la journée 1 n'a pas de contenu ; la cinématique se voit avec
  `--jour=1`.

## 29/11/2026 · Système de journées : horloge, guichet, ellipses (tickets #76 et #24)

**Fait**
- `data/journees.json` : les 10 journées du calendrier de la fiche 00 (date, saison, quête, carton d'ellipse).
  L'hôte fait tourner l'horloge (35 s par heure de jeu : une journée de 8h30 à 17h dure 5 minutes, comme le cadrage) ;
  l'éphéméride suit (date, heure, guichet ouvert / pause déjeuner / fermé).
- 17h : carton kraft « 3 jours francs plus tard… » avec le petit bilan (budget, popularité), puis la journée suivante
  (date, saison, 8h30) ; la quête de la journée commence si aucune n'est en cours (une quête pas finie continue).
- Le facteur passe à 8h30 et 13h30 (le courrier arrive à son passage) ; `--courrier-delai` garde un délai fixe pour
  les tests.
- `--jour=N` (date, saison et quête ensemble), `--fin-de-journee=T`, `--horloge-arretee` (l'heure ne tourne jamais
  pendant une capture). Les captures 07, 08, 09 utilisent `--jour=` (#24) : la réception affiche « novembre 2027 ».
- Tests : chaque journée a une date du mois de sa saison et les bons jours de la semaine ; l'horloge, l'ellipse et la
  journée suivante ; les passages du facteur. Test de coop : même journée chez l'hôte et le client (`JOUR_TEST`).
  Capture `30-ellipse`.

**Décisions notables**
- Provisoire : la partie commence à la journée 2 (quête DETR) tant que la journée 1 n'a pas de contenu (#78, #79).

## 29/11/2026 · Clôture du palier P5, tickets du palier P6 (ticket #66)

**Fait**
- P5 « Documents et quêtes en données » terminé : documents à cases, vue rapprochée, mini-jeux, quêtes en données,
  courrier et lettres de retour, « C'est vrai ? », pense-bête et indices, quête DETR jouable de bout en bout (vérifiée
  en CI par `tools/godot.sh partie-detr`).
- Captures de référence du palier : `19` à `29` (document, mini-jeux, remise, lettre de retour, courrier,
  « C'est vrai ? », indice, plateforme, accusé de réception).
- `SERIE=dossier tools/godot.sh partie-detr` : série de 4 captures de la partie DETR à deux (M. Calculo, session
  expirée, lettre de retour, accusé de réception), envoyée à l'auteur.
- La plateforme ne parle plus à chaque pièce déposée (les bulles s'empilaient) : le pense-bête montre l'avancement,
  elle annonce seulement le dossier complet.
- Tickets du palier P6 créés : #76 (journées), #77 (cinématique), #78 (campagne), #79 (scrutin et installation),
  #80 (popularité de départ), #81 (clôture) ; déjà rattachés : #24, #37, #38.

## 29/11/2026 · La quête DETR en données, jouable de bout en bout (ticket #65)

**Fait**
- `data/quetes/detr.json`, quête par défaut de la partie (fiche 02, étapes 1 et 8) : montrer le plan de situation à
  M. Calculo ; il « affine » 30 s, puis donne l'estimation et l'échéancier (« 1 030 000 € HT. À affiner. ») ;
  déposer les 7 pièces du dossier sur la plateforme ; l'accusé de réception arrive par le courrier et finit la quête.
  Règles citées : `detr-pieces`, `participation-20`, `non-commencement`, `deliberation-executoire`, `arrete-attributif`.
- La plateforme de la préfecture : un document posé sur le bureau de l'ordinateur est déposé en ligne. Première fois :
  « Votre session a expiré » (seul gag systématique). Une délibération y est d'abord transmise au contrôle de légalité.
- Nouvelle condition `dossier` : pièces déposées une à une (avancement « 3/7 » sur le pense-bête) ; le dossier part
  quand il est complet, et revient en entier avec la lettre de la première pièce qui ne va pas.
- Pour que toutes les cases puissent se remplir : le stylo écrit la date du jour dans une case « date », le tampon
  dateur date aussi. Note explicative posée sur le bureau du maire. L'accusé de réception est une vraie lettre de la
  préfecture (tampon « REÇU »).
- `tools/godot.sh partie-detr` (en CI) : hôte + client ; le client montre le plan à M. Calculo par le réseau ; le
  dossier revient (attestation sans tampon, lettre qui le cite), on tamponne, il passe, accusé de réception ; même
  étape des deux côtés. Tests : plateforme, dossier, règles de la quête. Captures `28-plateforme`, `29-accuse-reception`.

**Décisions notables**
- Délibération simplifiée tant que le conseil n'existe pas (P9) : signature du maire + transmission (ni vote ni tampon
  exigés). Pas d'étape « convocation » ni « convention » ici : elles viendront avec le conseil et le Département.
- Le facteur rapporte le courrier au bout de 30 s, en attendant les journées (P6).

## 29/11/2026 · Pense-bête alimenté par la quête, indices de la secrétaire générale (ticket #64)

**Fait**
- Le post-it suit la quête en cours : les objectifs de l'étape (3 au plus), cochés quand ils sont faits (même
  animation) ; à l'étape suivante, ce qui restait est coché et les nouveaux objectifs arrivent. `data/pense_bete.json`
  (données de test) est retiré. F7 (hôte) fait passer à l'étape suivante.
- Indices : sans progrès pendant 90 s (`--indice-delai`), la secrétaire générale donne l'indice suivant de l'étape,
  du plus vague au plus précis (`indices` de la quête), dès qu'un joueur est à portée de voix. La première fois, elle
  rappelle son titre : « Secrétaire GÉNÉRALE de mairie, depuis la loi du 30 décembre 2023 » (règle `secretaire-general`).
- L'hôte commence la quête d'exemple par défaut (en attendant la quête DETR, #65) ; `--quete=aucune` pour rien.
- Tests : le post-it suit l'étape ; indices dans l'ordre après le délai, remis à zéro par un progrès. Capture `27-indice`.

**Décisions notables**
- L'indice attend qu'un joueur soit près de la secrétaire (sinon personne ne l'entendrait) : aller la voir quand on
  est perdu, c'est le geste naturel.

## 29/11/2026 · « C'est vrai ? » : la fiche bristol des règles réelles (ticket #63)

**Fait**
- Touche « C'est vrai ? » (C, bouton Select/Back) : fiche bristol en bas à gauche (planche, section 3) : titre bleu,
  lignes bleues et marge rouge, la règle en une ou deux phrases, la référence exacte, tampon « VRAI » de travers.
  Règles du document regardé ou du dessus de la pile (ou de la lettre de retour), puis de l'étape de quête en cours ;
  plusieurs règles : la même touche passe à la suivante (« 1/2 »), puis range la fiche. Le jeu ne s'arrête pas.
- Seules les règles affichables apparaissent (statut `verifie` ou `source_officielle` ET au moins une source) ;
  sinon « On vérifie et on vous dit. »
- Statistique « C'est vrai ? consultés » (pour le bilan), comptée par l'hôte.
- Tests : une règle `a_verifier` citée par une quête n'apparaît jamais ; chaque règle affichée a une source et une
  référence ; défilement ; la fiche n'arrête pas le jeu. Capture `26-cest-vrai`.

## 29/11/2026 · Courrier, envois et lettres de retour (ticket #62)

**Fait**
- Meuble du courrier au bout du comptoir de la mairie (« COURRIER ») : bannette « départ » devant, « arrivée »
  derrière. Un document posé dans la bannette « départ » ou sur la boîte aux lettres de la place part au courrier ;
  le facteur le rapporte au bout de 30 s (réglable, `--courrier-delai`) dans la bannette « arrivée ».
- Nouvelle condition de quête `envoyer` : juste, la réponse prévue arrive (accusé de réception) et l'objectif est
  fait ; incomplet ou faux, le document revient tel quel avec une **lettre de retour** (chemise rouge), popularité −1 ;
  attendu par personne, il revient avec la lettre « destinataire inconnu ».
- `data/lettres.json` : lettres reprises de la fiche 10 (pièces complémentaires, délibération non exécutoire,
  participation minimale) et deux génériques ; la plus précise est choisie, elle cite les cases manquantes ou la
  valeur fausse écrite. Vue rapprochée d'une lettre : expéditeur, objet, corps à la machine, « À RENVOYER », tampon
  « RETOUR ». La quête d'exemple a une 3e étape : envoyer l'attestation de non-commencement.
- Tests : document incomplet → lettre qui cite ses cases ; document complet → accusé de réception ; bannette ;
  choix de la lettre ; règles citées existantes. Captures `24-lettre-retour`, `25-courrier`.

**Décisions notables**
- Une case « de travers » compte comme remplie (comme pour les tampons) : elle ne fait pas revenir un document.
- Le facteur n'est pas encore un personnage : il passera à heures fixes avec le système de journées (P6).
- Textes nouveaux (lettres génériques « mention erronée », « destinataire inconnu ») écrits dans le ton de la fiche 10 :
  à relire par l'auteur.

## 29/11/2026 · Quêtes en données et moteur de quêtes (ticket #61)

**Fait**
- Format `data/quetes/<id>.json` décrit dans `docs/quetes.md` : étapes (titre), objectifs (texte du pense-bête,
  condition), règles citées, indices, actions de fin. Conditions : remettre un document à un PNJ (toutes les cases, ou
  seulement certaines), document complet, document posé quelque part, événement nommé, délai. Actions : donner un
  document, faire dire une réplique, popularité, budget, événement.
- `QuestEngine` (nœud « Quetes ») : l'hôte vérifie les objectifs et passe les étapes ; quête, étape et objectifs faits
  synchronisés. Validation au chargement (conditions, documents, répliques et règles inconnus) : avertissement dans le
  journal, la quête est refusée sans planter.
- Remettre un document : face à un PNJ qui a un rôle, document en haut de la pile, la touche d'action affiche
  « Remettre … ». L'hôte vérifie, le PNJ répond (merci / « Il manque : … » / « Ce n'est pas pour moi »), et garde
  le document s'il l'accepte. Répliques communes dans `data/dialogues.json` ; en-têtes des PNJ du village ajoutés.
- Quête d'exemple (`exemple`) : le plan de situation à M. Calculo, qui donne l'estimation ; tamponnée « reçu », à la
  secrétaire générale. Tests : chemin scripté jusqu'à la fin, quête mal écrite, conditions ; test de coop (l'étape
  est la même chez l'hôte et le client, `QUETE_TEST`). Capture `23-remettre`.

**Décisions notables**
- En-têtes de bulle sans prénom inventé (« La secrétaire générale · mairie », « Le maire sortant · mairie ») en
  attendant les noms des personnages.
- Le test de coop compte maintenant 19 objets : l'hôte fait avancer la quête d'exemple, qui donne l'estimation.

## 29/11/2026 · Mini-jeux courts : signer, tamponner, remplir (ticket #60)

**Fait**
- Sur la feuille ouverte (V), avec l'outil tenu, la touche « utiliser » (T) lance le mini-jeu de la première case à
  remplir, sans quitter le jeu (2 à 5 s) :
  - **signer** (stylo) : maintenir, la plume trace ; relâcher dans la zone verte, sinon la signature est illisible
    (remplie quand même, « de travers ») ;
  - **tamponner la bonne case** (tampon) : un curseur balaie les cadres du bas ; au centre de la case : bien ; près du
    bord : de travers ; à côté : la case reste vide ; au bout de 5 s, le tampon s'abat tout seul ;
  - **remplir un champ** (stylo) : trois propositions tapées à la machine sur une petite fiche (gauche / droite,
    T pour écrire) ; une proposition fausse remplit la case en « faux » (le document reviendra).
- Propositions et bonnes réponses dans `data/documents.json` (ex. part de la commune : 0 % est faux, au moins 20 %,
  règle `participation-20`). Pendant un mini-jeu, les flèches choisissent au lieu de faire marcher.
- Réseau : le joueur demande à l'hôte de remplir la case (`Props.request_fill`), l'hôte vérifie qu'il porte le
  document. Test de coop : la signature du client apparaît chez l'hôte. Captures `20-signer`, `21-tamponner`,
  `22-remplir`.

**Décisions notables**
- Signature : tout le monde peut signer pour l'instant ; seul le maire le pourra avec les rôles (P7).
- Le nom en signature dépend de la place du joueur (« J. Bouchon » pour J1, comme sur la planche) en attendant le
  prénom choisi au lobby (P7).

## 29/11/2026 · Vue rapprochée d'un document (ticket #59)

**Fait**
- Touche « examiner » (V, bouton Y) : le document du dessus de la pile s'affiche en grand, comme une feuille posée sur
  l'écran (planche, section 4) : bandeau de la couleur de la chemise, « COMMUNE DE BOURG-LES-DOSSIERS » et numéro,
  titre tapé à la machine, champs remplis à l'encre bleue, cadres du bas (signature manuscrite avec paraphe, ovale
  du tampon qui rétrécit son texte pour tenir, transmission). Case manquante hachurée en rouge ; contenu faux barré ;
  « de travers » se voit.
- Le jeu ne s'arrête pas : la feuille se range quand on marche, qu'on tombe, ou qu'on ne tient plus le document ;
  elle se redessine quand une case est remplie.
- Capture `19-document` (délibération à moitié remplie). Arguments `--examiner=id` et `--remplir` à plusieurs cases.

## 29/11/2026 · Modèle de document : type, chemise, cases (ticket #58)

**Fait**
- `data/documents.json` : 9 types de documents de la fiche 02 (estimation, convocation, délibération, plan de
  financement, plan de situation, échéancier, note explicative, attestation de non-commencement, accusé de réception),
  avec leur chemise, leurs cases (champ, signature, tampon, date, agrafe, mention) et les règles citées (identifiants de
  `data/regles.json`, vérifiés par un test).
- Une chemise peut contenir un document (`Prop.doc_type`) ; l'état de ses cases (`Prop.boxes` : vide, ok, de travers,
  faux, qui, quoi) est tenu par l'hôte et synchronisé. « De travers » compte comme rempli (planche, section 4) ;
  « faux » fera revenir le document.
- Le tampon remplit la case qui l'attend (le dateur ou « REÇU LE » pour une case « REÇU LE », le tampon officiel pour la
  case de la mairie) ; un coup trop penché est « de travers ». Le mauvais tampon laisse juste sa marque.
- Cinq chemises du village contiennent maintenant un document ; nouveau **tampon officiel** (« MAIRIE DE
  BOURG-LES-DOSSIERS ») posé au secrétariat, en attendant le tiroir de la secrétaire générale (P7).
- Test de coop : la signature remplie chez l'hôte est la même chez le client.

## 29/11/2026 · Partie à deux et clôture du palier P4 (ticket #33)

**Fait**
- **Partie scriptée à deux** (`tools/godot.sh partie-a-deux`, en CI ; `scripts/core/scenario.gd`) : les deux joueurs
  côte à côte ; le client fait une passe à l'hôte, qui l'attrape ; l'hôte le tamponne puis le bouscule ; les
  statistiques des deux joueurs sont identiques des deux côtés. L'hôte mène la partie et dit au client quand agir.
  `SERIE=dossier` : l'hôte joue avec un écran et prend une capture à chaque étape (pour juger si c'est drôle).
- Captures de référence du palier : objets de la mairie, porter, viser, pile penchée, bousculade, tampon, chaise,
  émotes (`tools/captures.json`, 18 vues).
- Bugs trouvés par la partie à deux, corrigés :
  - le point de départ d'un lancer était calculé par l'hôte avec l'orientation du lanceur reçue en retard : la passe
    partait du mauvais côté. Le lanceur envoie maintenant son point de départ (accepté s'il est près de lui) ;
  - la marque de tampon d'un collègue restait en l'air quand il tombait : les marques sont collées au corps
    (`PersonModel.mark_anchor`), qui suit la chute. Test ajouté.
- **Palier P4 clos**, P5 en cours. Tickets P5 créés dans le jalon : #58 modèle de document, #59 vue rapprochée,
  #60 mini-jeux, #61 quêtes en données, #62 courrier et lettres de retour, #63 « C'est vrai ? », #64 pense-bête et
  indices, #65 quête DETR, #66 clôture.

**Décisions notables**
- Le critère « c'est drôle » ne se teste pas automatiquement : la série de captures de la partie à deux est envoyée
  à l'auteur.

## 29/11/2026 · Émotes et klaxon (ticket #36)

**Fait**
- 4 émotes, touches 1 à 4 et croix de la manette : **applaudir** (fier), **râler** (bras croisés, on tape du pied,
  petit nuage noir, énervé), **montrer du doigt** (bras tendu ; un repère post-it jaune et une flèche bleue apparaissent
  là où l'on montre, au sol ou sur un mur, 4 s, chez tous), **klaxon** de vélo (« POUET POUET » peint au-dessus de la
  tête, son provisoire fabriqué par le code en attendant P15).
- Réseau : chaque joueur joue son émote (il fait autorité sur son personnage) ; les autres la reçoivent par un compteur
  synchronisé, avec le point montré. Utilisable même au sol ou assis.
- Statistiques : nombre d'émotes par type (idée de trophée « Râleur professionnel »).
- Test de coop : l'émote « montrer » du client est vue chez l'hôte, repère au même endroit. Capture `18-emotes`.

**Décisions notables**
- Touches directes (1 à 4, croix de la manette) plutôt qu'une roue : plus rapide en pleine bêtise ; une roue pourra
  venir avec les options (P18) si on ajoute d'autres émotes.

## 29/11/2026 · Chaises de bureau à roulettes (ticket #35)

**Fait**
- Nouvel objet « chaise » (`PropModels`) : piétement en étoile, roulettes, vérin, assise et dossier ; 8 kg, roule
  presque sans frottement, ralentit doucement et ne se renverse pas. Trois chaises : l'accueil, derrière le bureau du
  maire, et une sortie prendre l'air sur la place.
- Touche d'action : « S'asseoir » / « Se lever ». Assis, on suit l'assise (jambes tendues, pose visible chez tous) et on
  se pousse avec les pieds (lent, 1,3 m/s au plus). Un collègue qui marche dans la chaise l'envoie 1,6 fois plus vite
  que lui ; elle file en roue libre. On peut s'asseoir en portant une pile : elle vacille avec la vitesse.
- Chocs (chez l'hôte) au-delà de 2,6 m/s : un piéton percuté est renversé ; contre un mur ou un bureau, le passager est
  éjecté et tombe en poupée de chiffon. Renversé sur sa chaise, on en tombe aussi.
- Statistiques : mètres parcourus en chaise, éjections de chaise.
- Test de coop : l'hôte s'assoit sur la chaise de la place, elle est poussée ; même position chez l'hôte et le client,
  l'hôte toujours assis dessus. Capture `17-chaise`. Arguments `--assis=id`, `--pousser-chaise=SECONDES`.

## 29/11/2026 · Statistiques de chaos pour les trophées (ticket #32)

**Fait**
- `Stats` (nœud « Statistiques ») : compteurs par joueur tenus par l'hôte et envoyés à tous : lancers, passes
  réussies, chutes, bousculades données, piles tombées, documents perdus, coups de tampon par cible (document,
  collègue, PNJ avec son rôle, décor).
- Branchés sur des signaux des objets (`thrown`, `caught`, `toppled`) et du tampon (`stamped`) ; une bousculade, vue par
  le coureur, lui est signalée par RPC.
- `data/trophees.json` : les 6 trophées de la fiche 11 qui reposent sur ces compteurs (Tamponneur fou, Lèse-majesté
  républicaine, Bermudes de l'administration, Passe décisive, Poupée de chiffon, Bulldozer), avec leurs seuils ;
  `Stats.earned` dit lesquels sont mérités. L'écran des trophées viendra avec le bilan (P13).
- F3 : les compteurs du joueur local ; F8 : tous les compteurs.
- Test de coop : les compteurs du client sont identiques chez l'hôte et chez lui.
- Correction (échec en CI) : une passe pouvait rebondir sur le corps du receveur (contact à 46 cm) avant d'entrer
  dans la zone d'attrape (50 cm), selon le pas de calcul. Zone d'attrape portée à 60 cm : l'attrape passe toujours avant.

**Décisions notables**
- « Documents perdus » = documents tombés d'une pile (pile renversée ou joueur bousculé). On pourra affiner en
  « tombés et jamais repris » quand le bilan existera.

## 29/11/2026 · Le tampon : tamponner n'importe quoi (ticket #31)

**Fait**
- Touche « utiliser » (T, bouton X) : avec un tampon en main, « tchac » (le bras s'abat), et une **marque d'encre**
  apparaît sur ce qui est devant soi : chemise, mur, bureau, sol, collègue, PNJ. L'étiquette propose « Tamponner ».
- Marques (`StampMark`) : texte du tampon encadré, à l'encre, un peu de travers, collé sur la cible et qui la suit.
  Tampons : « VU » (tampon du maire), tampon dateur « REÇU LE 14 MARS 2026 » (date de l'éphéméride, nouveau tampon
  sur le comptoir du secrétariat) ; « COPIE CONFORME » et « REÇU LE » prêts pour les données.
- Réseau (`Stamps`, nœud « Tampons ») : le joueur vise et demande, l'hôte vérifie qu'il tient un tampon et envoie la
  marque à tous. Un collègue tamponné s'énerve 1,5 s ; la marque reste 30 s sur lui. 40 marques au plus : la plus
  ancienne s'efface. Signal `stamped` prêt pour les statistiques (#32).
- Test de coop : le client prend le tampon dateur et tamponne l'hôte ; la marque est visible chez les deux.
  Capture `16-tampon` (« VU » sur le front de M. Calculo, comme le « A VOTÉ » de la fiche 01).

**Décisions notables**
- Marques en texte 3D à plat plutôt qu'en décalques (`Decal`), que le rendu Compatibility ne gère pas.
- L'hôte ne vérifie pas la distance au collègue tamponné (jeu entre amis) ; il vérifie seulement le tampon en main.
- Un joueur qui rejoint en cours de partie ne voit pas les marques posées avant son arrivée.

## 27/11/2026 · Courir et bousculer : chute en poupée de chiffon (ticket #30)

**Fait**
- Courir (Maj, stick gauche enfoncé ou gâchette gauche) : 5,6 m/s au lieu de 3,2. On ne bouscule qu'en courant
  (`Bump` : plus de 4,3 m/s, en fonçant vers l'autre, à moins de 62 cm).
- Le coureur détecte le choc et prévient celui qu'il percute (il fait autorité sur son personnage) : chute en poupée de
  chiffon 2 s (bascule autour des pieds, petit rebond, grosse tête qui rebondit, bras et jambes qui s'agitent), puis il
  se relève, énervé 1,5 s. Il lâche tout : la pile et l'outil volent en éventail (demandé à l'hôte, `Props.scatter`).
  Le coureur trébuche 0,6 s et garde ce qu'il porte.
- Les PNJ aussi se font renverser (chez tout le monde : message réseau du village), paniquent puis râlent.
- La chute est purement visuelle : le corps de collision reste debout, le personnage ne peut pas rester coincé dans
  le sol ou un mur. Au sol, on ne prend, ne pose et ne lance rien.
- Test de coop : l'hôte bouscule le client ; le client tombe et lâche ce qu'il porte, vu des deux côtés, et l'objet
  lâché est au même endroit chez les deux. Capture `15-bousculade`. Argument `--tomber=SECONDES`.

**Décisions notables**
- Le test de coop vérifie que l'expression de l'autre joueur est arrivée **à un moment** de la partie (une chute la
  change ensuite), et non plus à l'instant du rapport.
- Pas de vraie physique de poupée de chiffon (corps reliés) : une culbute animée suffit en rendu Compatibility, reste
  identique chez tous les joueurs et ne coince personne.

## 27/11/2026 · La pile qui vacille et qui tombe (ticket #29)

**Fait**
- `StackMath` : la pile est un ressort amorti, poussé par les accélérations du porteur (démarrer, freiner, tourner) ;
  plus elle est haute, plus elle penche (au carré du nombre de documents) ; au-delà d'environ 35°, elle tombe.
  Réglé par simulation de la marche du joueur : 3 chemises tiennent tout ; 6 tiennent en ligne droite et dans un
  virage à 90° mais tombent dans un demi-tour ; 7 tombent au moindre virage.
- Affichage : la pile penche autour de son pied (les mains), les chemises du haut glissent un peu plus que les autres.
  Le porteur calcule l'inclinaison et l'envoie aux autres joueurs (propriété synchronisée du personnage).
- Chute : le porteur demande à l'hôte (`Props.topple`) ; les documents redeviennent des objets physiques et
  s'éparpillent en éventail du côté où la pile penchait, ceux du haut plus loin ; l'outil reste dans la main.
  Le personnage panique 1,2 s.
- Test de coop : la pile du client tombe, le document tombé est au même endroit chez l'hôte et le client.
  Capture `14-pile-penchee`. Arguments `--pencher=x,z` et `--renverser=SECONDES`.

**Décisions notables**
- Foncer dans un mur avec une grosse pile la fait tomber (le choc est une accélération brutale) : c'est voulu.

## 27/11/2026 · Retrait de la galerie de captures des PR (ticket #50)

**Fait**
- Décision de l'auteur après essai : la galerie de captures des PR (ticket #47) était « plus galère qu'autre chose ».
  Retirés : l'action « Captures », la publication sur la branche `captures` (supprimée), le lien du `README.md` et les
  consignes associées.
- Gardé pour le travail de l'agent : `tools/captures.json`, `tools/godot.sh captures` et les captures déterministes
  (temps à pas fixe, même hasard). `tools/captures.py` ne fait plus que lister et prendre les captures.

## 27/11/2026 · Galerie de captures à chaque PR (ticket #47)

**Fait**
- Demande de l'auteur : voir à chaque PR où en est le jeu, visuellement. Nouvelle action **« Captures »** : elle prend
  toutes les captures de référence sur `main` (avant) et sur la PR (après), en parallèle, les compare et commente la PR
  avec les captures modifiées (avant / après, et où ça change en rose). Galerie complète publiée sur la branche
  `captures` (dossier `pr-<numéro>/`), page `index.html` avec curseur avant / après dans l'artefact « galerie ».
  Sur `main`, la galerie de la dernière version (dossier `main/`), liée depuis `docs/plan.md`.
- La liste des captures passe dans `tools/captures.json` (nom, titre, description, arguments) ; `tools/captures.py`
  les prend et les compare ; `tools/godot.sh captures` l'utilise.
- **Captures déterministes** : temps du jeu à pas fixe (`--fixed-fps 10`) et même hasard (`seed`) pendant les
  captures. Avant : jusqu'à 0,38 % de pixels différents entre deux séries du même code (animations) ; après : 0 %.
  Le seuil « modifiée » descend à 0,05 % des pixels.

**Décisions notables**
- Dépôt privé sans GitHub Pages : la galerie se regarde dans le commentaire de la PR et sur la branche `captures`
  (GitHub affiche les images d'un `README.md`) ; la page HTML avec curseur est dans l'artefact à télécharger.
- Galerie permanente de la dernière version de `main` (dossier `main/`), liée en tête du `README.md` du dépôt, à la
  demande de l'auteur (« voir n'importe quand où on en est »). Les galeries des 15 dernières PR fusionnées restent
  (historique) ; celles des PR abandonnées sont retirées. La branche `captures` ne garde qu'un commit, réécrit à chaque
  publication : les images remplacées ne s'accumulent pas dans le dépôt.

## 27/11/2026 · Lancer un objet, passe à un coéquipier (ticket #28)

**Fait**
- Touche « lancer » (R, gâchette RB) : maintenir pour viser et charger (force selon la durée, plafonnée en 0,9 s),
  relâcher pour lancer l'objet du dessus de la pile, ou l'outil. L'étiquette dit « Lancer la chemise rose » [R].
- Visée (`AimPreview`, seulement chez celui qui vise) : pointillés à l'encre bleue le long de la trajectoire et un
  post-it jaune là où l'objet va tomber ; la trajectoire s'arrête au premier obstacle (bureau, mur, toit).
- Aide à la visée (`ThrowMath.assist`) : un coéquipier dans un cône de 22° devant soi attire le lancer, de 6° au plus.
- Réseau : le lanceur envoie la vitesse à l'hôte, qui la **plafonne** et lâche l'objet ; la trajectoire n'est calculée
  que chez l'hôte. Attraper : un objet lancé qui passe à moins de 50 cm d'un joueur est attrapé si sa main droite est
  libre (bras vides ou une pile : la passe va sur la pile) ; avec un outil en main, il lui rebondit dessus. On ne
  rattrape pas ce qu'on vient de lancer.
- Pas de téléportation « de sécurité » : un objet lancé sur un toit y reste (testé).
- Test de coop : le client prend deux chemises et en lance une par-dessus le comptoir ; `coop-test` compare sa position
  finale chez l'hôte et le client (écart 0,000 m). Capture `13-viser.png`, argument `--face=RADIANS` pour orienter le
  joueur dans les captures.
- Ticket #47 créé à la demande de l'auteur : une galerie de captures avant / après sur chaque PR, pour repérer les bugs
  visuels sans lancer le jeu.

**Décisions notables**
- Pointillés de visée en bleu encre plutôt qu'en papier blanc : le blanc disparaissait sur la pierre de la place.
- Pour attraper, il faut la main droite libre : c'est la lecture de « bras libres ou une pile » du ticket.

## 27/11/2026 · La pile traverse le visage, le tampon flotte (ticket #45)

**Fait**
- Signalé par l'auteur : à partir de la 4ᵉ chemise, la pile rentrait dans la grosse tête, et avec une pile le tampon
  flottait à côté de la main. Pile avancée (centre à 0,41 m devant le corps) : elle passe devant le visage. Avec une
  pile et un outil, le bras gauche porte la pile et le bras droit tient l'outil le long du corps (`PersonModel.hold` = 3).
- Test géométrique : avec 7 chemises et un tampon, aucune chemise ne touche la tête et le tampon est dans la main.

## 27/11/2026 · Prendre, porter, poser (ticket #27)

**Fait**
- Touche d'action (E, bouton A) : prendre l'objet visé, le plus proche juste devant soi, au sol ou sur un bureau.
  Touche « poser » (F, bouton B) : l'objet du dessus de la pile, ou l'outil quand la pile est vide.
- Un **outil** (tampon, stylo) dans la main droite : en prendre un autre pose le premier. Les **chemises** s'empilent
  dans les bras, sans limite (la limite, ce sera la pile qui tombe, ticket #29).
- L'**hôte décide** : le joueur demande (`Props.request_pick` / `request_drop`, RPC vers l'hôte), l'hôte vérifie que
  l'objet est libre et à portée. Deux demandes pour le même objet : le premier arrivé l'a. Un joueur qui part lâche tout.
- Objet porté : sans collision ni physique, collé à la main ou aux bras du personnage, calculé sur chaque ordinateur
  (rien à envoyer tant qu'il est porté, et pas de retard). Bras tendus sous la pile, bras levé avec un outil.
- Poser face à un bureau : l'objet se pose dessus (rayon vers le bas), sinon par terre devant soi.
- Étiquette d'action : « Prendre la chemise verte » [E], « Poser le tampon » [F] ; la touche affichée suit l'action.
- Indicateur « Dans les bras » de la planche : une pastille par chemise et « 3/6 » (en rouge au-delà de 6).
- Test de coop : le client prend une chemise du comptoir, l'hôte la voit dans ses bras. Capture `12-porter.png`.
- Arguments : `--porter=id,id` (le joueur porte déjà ces objets, pour les captures), `--prendre=SECONDES`.
- Correction du test de coop (échec en CI) : `--autowalk` et `--prendre` comptaient le temps depuis le lancement, pas
  depuis l'apparition du personnage. Sur la CI, plus lente à se connecter, le client marchait moins loin et n'atteignait
  pas le comptoir. Les deux comptent maintenant depuis l'apparition du joueur local.

**Décisions notables**
- Deux touches séparées pour prendre et poser : avec une seule, on ne pourrait jamais poser sa pile à côté d'autres
  objets (la touche prendrait toujours le voisin).
- Avec une pile dans les bras, l'outil dépasse sur le côté droit pour rester visible (remplacé par le ticket #45).

## 25/11/2026 · Objets physiques synchronisés (ticket #26)

**Fait**
- `Prop` (`scripts/objects/prop.gd`) : objet physique dont l'**hôte fait autorité**. La physique n'est calculée que chez
  lui ; il publie position et rotation seulement quand elles changent (20 envois par seconde au plus, rien quand l'objet
  dort). Chez les clients, l'objet est figé et glisse vers la position reçue. Un joueur qui rejoint en cours de partie
  reçoit la position actuelle.
- `Props` (nœud « Objets ») : crée les objets de `data/objets.json` chez l'hôte (13 objets : chemises des 8 familles,
  2 tampons et stylos… dans la mairie, sur la place, près de la boîte aux lettres et du carrefour) et les réplique par
  un `MultiplayerSpawner`. Les chemises, le tampon et le stylo peints à la main sur les bureaux du village sont
  remplacés par ces objets.
- Chemises du code couleur avec leur **pictogramme** (portage des icônes SVG de la planche, `FolderArt`), tampon
  encreur, stylo bille (`PropModels`).
- Les joueurs ne butent pas sur les objets (calque à part) : chez l'hôte, un joueur qui marche dans un objet le pousse
  devant lui (`Prop.push_velocity`, testé), qu'il soit local ou distant.
- Surfaces des objets (`Village.prop_floor`) : la place, le plancher, les routes et le comptoir dépassent un peu du sol ;
  les objets s'y posent au lieu de s'y enfoncer.
- F3 : nombre d'objets et autorité. F8 : position de chaque objet.
- Test de coop : l'hôte pousse une chemise de la place ; elle est au même endroit chez l'hôte et le client
  (`tools/godot.sh coop-test` compare les deux positions, écart < 0,3 m). Capture `11-objets-mairie.png`.

**Décisions notables**
- **Moteur physique Jolt** (intégré à Godot 4.5) au lieu de Godot Physics : avec Godot Physics, une chemise fine
  retombée sur la place tremblait sans fin, à moitié enfoncée. Avec Jolt, elle se pose à plat et s'endort. Tolérance de
  pénétration réduite à 2 mm (2 cm par défaut, trop pour une chemise de 4 cm d'épaisseur).
- Les chemises un peu plus grandes que prévu (38 × 29 cm) et le pictogramme sur les deux tiers de la couverture : à la
  distance de la caméra, la couleur et le pictogramme se lisent.

## 25/11/2026 · Décisions : courir, défis secrets, pause déjeuner, chaises, émotes

**Fait**
- PR #34 fusionnée. Le ticket #10 est resté ouvert parce que c'est encore l'ancienne version de l'action qui a fusionné
  (`workflow_run` lit l'action sur `main`) : fermé à la main. La correction s'applique dès la prochaine fusion.
- Décisions de l'auteur notées dans `cadrage.md` et tickets créés : chaises à roulettes (#35) et émotes (#36) en P4 ;
  défis secrets entre coéquipiers (#37) et pause déjeuner jouable (#38) en P6 (ils ont besoin du système de journées).

**Décisions notables**
- On peut courir ; on ne bouscule qu'en courant.
- Non retenus pour ne pas surcharger : l'employé du mois au mur, le café de la secrétaire.

## 25/11/2026 · Captures de référence et clôture du palier P3 (ticket #10)

**Fait**
- PR #22 (menu, ticket #9) vérifiée : fusionnée, tests verts.
- **Tickets restés ouverts** : les tickets #2 à #9 n'avaient pas été fermés par la fusion de leur PR, alors que la PR
  contenait bien `Closes #N`. Cause : une fusion faite avec le jeton de l'action (`github-actions[bot]`) ne ferme pas
  les tickets liés. Fermés à la main ; l'action « Fusion automatique » lit désormais les tickets liés de la PR et les ferme
  elle-même après la fusion (droit `issues: write`).
- Captures de référence regénérées (`tools/godot.sh captures`) et comparées à la planche de DA (rendue section par
  section avec le navigateur) : les 4 rôles, les 5 expressions, le menu, l'interface et les 3 ambiances sont proches de
  la planche. Nouvelle capture `10-interface.png` : bulle de M. Calculo, objectif coché, étiquette d'action
  (maquette de la section 3).
- Écarts restants en tickets : ombres trop sombres et à bord net en fin d'après-midi, ciel presque blanc (#23) ;
  l'éphéméride reste en mars 2026 quand on choisit une autre saison (#24, avec le système de journées en P6) ;
  logo badge et icône de la fenêtre (#25). La pluie (#15) passe aussi en P18.
- **Palier P3 clos**, P4 en cours. Tickets P4 créés dans le jalon : #26 socle des objets synchronisés, #27 prendre /
  porter / poser, #28 lancer et passe (avec le test « même position chez l'hôte et le client »), #29 pile qui vacille,
  #30 courir et bousculer, #31 tampon, #32 statistiques, #33 clôture.

**Décisions notables**
- Les écarts de DA restants ne bloquent pas P3 : ils sont en P18 (finitions) ou en P6 (journées) selon ce qui les
  résout naturellement.
- **Courir** : le document dit « un joueur qui court percute quelqu'un ». Il n'y avait pas de course dans le jeu ; le
  ticket #30 ajoute une touche « courir » et ne fait tomber qu'en courant, pour qu'un simple frôlement ne renverse
  personne.
- Les éléments de la planche encore absents qui relèvent de paliers suivants ne sont pas des écarts : indicateur
  « Dans les bras » (#27), fiche bristol « C'est vrai ? » (P5), guirlandes de l'inauguration (P13).

## 25/11/2026 · Menu : logo panneau et style papeterie (ticket #9)

**Fait**
- `RoundaboutSign` : logo « sens giratoire » dessiné par le code (portage de `signSVG` de la planche) : rond bleu
  bordé de blanc, trois flèches dans le sens inverse des aiguilles d'une montre. Il tourne doucement sur l'écran titre,
  dans le sens des flèches.
- Menu refait : chemise cartonnée kraft à onglet (`FolderPanel`) avec une feuille dedans, logo horizontal de la planche
  (panneau + « LE / ROND- / POINT » en Barlow Condensed + « BOURG-LES-DOSSIERS »), boutons façon étiquettes
  (papier blanc, bord noir, ombre décalée, jaune post-it quand ils sont sélectionnés), adresse en champ de formulaire.
- Navigation explicite (haut, bas, gauche, droite) entre les boutons et le champ d'adresse.
- Correction : le bouton A de la manette n'était branché ni sur `ui_accept` ni B sur `ui_cancel` (le moteur ne le fait
  pas) : impossible de valider un bouton du menu à la manette. Ajoutés dans `controls.gd`.

## 25/11/2026 · Bulles de dialogue tapées à la machine (ticket #8)

**Fait**
- `SpeechBubble` : bulle blanche à bord noir, ombre décalée, en-tête « NOM · FONCTION » en IBM Plex Mono bleu, texte en
  Special Elite tapé lettre par lettre (40 lettres/s, réglable), pointe vers le personnage. Elle suit sa tête à l'écran
  quand la caméra tourne, reste dans l'écran, se cache s'il passe derrière la caméra.
- `Dialogue` (nœud « Dialogues ») : `Dialogue.say(personnage, texte, en-tête)` et `Dialogue.say_line(personnage, id)`
  (répliques dans `data/dialogues.json`). File d'attente par personnage ; touche d'action : finir la frappe, puis
  réplique suivante ; fermeture seule après un temps de lecture. Signal `letter_typed` prêt pour le charabia (P15).
- M. Calculo (fiche 02) et sa camionnette « Calculo & Associés » sur la place ; `TalkZone` le fait parler quand un
  joueur arrive à moins de 2 m.
- Test de coop : l'hôte fait parler M. Calculo, le client vérifie qu'il a reçu la réplique.

**Décisions notables**
- **Bulles chez tous les joueurs proches** (à 8 m ou moins du personnage), pas seulement chez celui qui a déclenché :
  en coop, tout le monde autour de la camionnette entend M. Calculo, c'est plus drôle et plus simple à suivre.
  L'hôte fait parler les PNJ (il fait autorité sur eux) et envoie la réplique à tous ; la frappe et la touche d'action
  restent locales à chaque ordinateur.

## 24/11/2026 · Post-it du pense-bête et étiquette d'action (ticket #7)

**Fait**
- `PostIt` en haut à droite : « Aujourd'hui » et 3 objectifs au plus, en Caveat, retour à la ligne si besoin.
  Cocher un objectif dessine la coche puis barre le texte (0,6 s), l'objectif reste 2,5 s puis laisse sa place au
  suivant. Données de test dans `data/pense_bete.json` (textes de la fiche 01) en attendant le moteur de quêtes (P5).
- `ActionLabel` : étiquette Dymo en bas au centre, `Interface.show_action(texte)` / `Interface.hide_action()`.
  La touche affichée suit le dernier appareil utilisé (touche du clavier selon sa disposition, ou bouton A).
- Animations : le post-it se colle à l'apparition de l'interface, l'étiquette glisse depuis le bas.
- F7 coche l'objectif suivant (débogage) ; arguments de capture `--cocher=N` et `--action="…"`.

## 24/11/2026 · Éphéméride et fiche cartonnée (ticket #6)

**Fait**
- `GameState` (nœud « EtatPartie ») : date, heure, budget, popularité, synchronisés par l'hôte. Valeurs de départ dans
  `data/depart.json` (fiche 00 : 14 mars 2026, 8h30, 260 000 €, seuil de réélection 50 % ; fiche 03 : 1 cube = 10 000 €),
  jour de la semaine calculé, état du guichet (ouvert, pause déjeuner, fermé) selon les horaires de la fiche 00.
- Éphéméride en haut à gauche et fiche cartonnée à droite, dessinées par le code aux proportions de la planche
  (papier ligné, cubes pleins = budget disponible, cubes vides = dépensé, barre de popularité rouge sous le seuil).
- L'encart réseau disparaît : le mode réseau et l'adresse de l'hôte passent dans l'affichage F3, et l'adresse s'affiche
  quelques secondes au lancement d'une partie hébergée.
- La lumière suit l'heure de la partie (celle de l'hôte chez les clients). F5 avance l'heure sur l'hôte.
- Fenêtre en mode d'étirement `canvas_items` : l'interface garde ses proportions en 1920 × 1080.
- Test de coop : le client vérifie qu'il reçoit le budget de l'hôte. `SHOT_SIZE=1920x1080` pour les captures.

**Décisions notables**
- Popularité de départ provisoire à 58 % (valeur de la planche) : la fiche 01 la calculera selon la campagne (P6).

## 24/11/2026 · Polices libres (ticket #5)

**Fait**
- Polices de la planche téléchargées depuis le dépôt officiel Google Fonts (`assets/fonts/`, suivies par Git LFS) :
  Barlow Condensed, Archivo, Caveat, Special Elite, IBM Plex Mono. Licences vérifiées et copiées,
  tableau dans `assets/fonts/LICENCES.md`.
- `Fonts` (`scripts/core/fonts.gd`) : une fonction par usage (titre, enseigne, texte, manuscrit, machine à écrire,
  étiquette), graisse réglée dans les polices variables, repli sur la police du moteur avec avertissement.
- Archivo devient la police de toute l'interface (police de secours et thème par défaut du moteur : le thème de la
  fenêtre ne descend pas sous les `CanvasLayer`).
- Menu : titre en Barlow Condensed, sous-titre en IBM Plex Mono. Panneaux du village et étiquettes des joueurs en
  Barlow Condensed ; affichage F3 en IBM Plex Mono.
- CI : récupération des fichiers Git LFS (`lfs: true`), sinon les polices n'arriveraient pas.

**Décisions notables**
- Special Elite est sous licence Apache 2.0 (et non OFL comme prévu dans le ticket) : usage commercial permis,
  licence à joindre au jeu. Gardée.

**En suspens**
- Joindre les licences au jeu exporté (écran Crédits ou fichier), à faire en P18.

## 24/11/2026 · Lumière selon l'heure, couleurs selon la saison (ticket #4)

**Fait**
- `data/ambiances.json` : les 7 ambiances de la planche (élections, projet, budget, marché, travaux, réception,
  inauguration) et 3 moments (matin 8h30, midi 12h30, fin d'après-midi 16h45), avec leurs couleurs.
- Nœud `Ambiance` (remplace l'environnement fixe de `main.gd`) : soleil (hauteur et direction selon l'heure, couleur
  teintée par le moment, plus doux par temps couvert), ciel dégradé, lumière ambiante, brouillard.
  L'heure glisse vers sa cible (au plus 1,5 h de jeu par seconde) : jamais de saut de lumière.
- Le village se recolore : sol, feuillage (avec ses nuances), fleurs ou fruits de saison sur les arbres, arbres nus en
  novembre (branches).
- Arguments `--saison=automne` (ou `--saison=travaux`) et `--heure=16:45`. F5 : +1 h, F6 : saison suivante (débogage).
- Captures 07 à 09 dans `tools/godot.sh captures` (matin aux élections, fin d'après-midi aux travaux, midi en novembre).

**Décisions notables**
- Le fond beige uni laisse la place au ciel de la saison (planche, section 5).
- Reflets du ciel désactivés : ils délavaient la matière peinte à midi.
- La pluie (ambiance « budget ») fait l'objet du ticket #15 (jalon P9), comme le permettait le ticket #4.

**En suspens**
- L'ambiance est réglée sur chaque ordinateur ; l'horloge de partie (P6) la pilotera depuis l'hôte.

## 24/11/2026 · Visages peints (ticket #3)

**Fait**
- `FaceArt` : portage de la fonction `face` de la planche, dessinée pixel par pixel dans une `Image` (bords adoucis,
  même matière peinte que le reste). 5 expressions : content, énervé, endormi, paniqué, fier ; options lunettes et
  moustache ; peau en paramètre ; textures en cache par combinaison.
- Le visage est un plan collé sur la face avant de la tête (`Visage`). `PersonModel.set_expression(nom)` ; nom inconnu :
  repli sur « content » et avertissement dans le journal.
- Animations : endormi (tête penchée + « Z » qui monte), paniqué (tremblement, bras qui s'agitent), énervé, fier
  (poing levé de côté : celui de la planche passait derrière la tête), content (léger balancement).
- Réseau : `net_expression` synchronisée. Le test de coop vérifie que l'expression de chaque joueur arrive chez l'autre.
- F4 : expression suivante pour le joueur local (débogage). Gérard Pinçon (conseil) dort, comme dans la fiche 02.
- Capture `06-expressions.png` (`--vitrine=expressions`).
- Lanceur de tests : un test qui plante compte maintenant en échec (avant, une méthode typée qui plantait renvoyait ""
  et passait pour réussie). Une image est attendue avant les tests, pour que `_ready` soit appelé.

**En suspens**
- La moustache grise du maire se voit peu sur une peau claire (fidèle à la planche).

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
