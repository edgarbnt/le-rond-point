# Les systèmes du jeu

> Un document par grand système : **comment il marche**, vu du joueur puis vu du code. Ils découlent du
> [GDD](../gdd.md) et le respectent ; ils font autorité sur le code. On les écrit **avant** de coder, on les met à
> jour quand le système change. Une ou deux pages chacun.

| Document | Système | Grand chantier |
|---|---|---|
| [`01-interactions.md`](01-interactions.md) | Les actions possibles : pastilles de touche près de leur cible (v2, #335) | Q2 |
| [`02-conversations.md`](02-conversations.md) | Parler aux habitants : sur E seulement, jamais coupé | Q2 |
| [`03-interface.md`](03-interface.md) | Un écran propre, l'interface qui arrive avec le tuto | Q2 |
| [`04-carnet-et-carte.md`](04-carnet-et-carte.md) | Le carnet du maire : carte, mission, mairie, options | Q3 |
| [`05-image.md`](05-image.md) | Rendu complet, lumière, réglages de qualité | Q1 |
| [`06-sensations.md`](06-sensations.md) | Chaque action répond : animations, particules, secousses, mouvements d'interface | Q1 |
| [`07-son.md`](07-son.md) | Bruitages, ambiances, voix, musique | Q4 |
| [`08-mise-en-scene.md`](08-mise-en-scene.md) | Cinématiques, cartons, moments forts | Q2, Q5 |
| [`09-menus.md`](09-menus.md) | Menus, options, manette, builds | Q7 |
| [`10-attention.md`](10-attention.md) | Le monde calme : la mission d'abord, rien ne parle sans qu'on demande | Q2b |
| [`11-le-chapitre.md`](11-le-chapitre.md) | Le chapitre de bout en bout : rythme, carrefour vivant, moments forts, bilan | Q5 |
| [`12-personnages-vivants.md`](12-personnages-vivants.md) | Mouvement avec élan, visages, occupations, bêtises en chaîne, animaux | Q5b |
| [`13-nouvelle-image.md`](13-nouvelle-image.md) | Grosses têtes, rendu réaliste et doux, village du Nord (charte : `../direction-artistique.md`) | Q5a |
| [`15-camera.md`](15-camera.md) | La caméra vivante : haute par défaut, des cadrages qui glissent selon l'action (conversation, petite scène, arrivée, allure) | Q5a |
| [`16-la-carte.md`](16-la-carte.md) | La carte du village : plan illustré en 3D sur M, points hiérarchisés, fiches, destination et itinéraire | Q5c |
| [`17-clarte.md`](17-clarte.md) | Savoir quoi faire : carte d'étape et ligne d'objectif, une action à la fois, la parole en ordre | Q5c |
| [`18-le-jeu-qui-comprend.md`](18-le-jeu-qui-comprend.md) | L'action voulue et les petites actions, les touches par leur lettre, convaincre, une demande à la fois, chacun sa voix, voitures attentives, rien ne scintille | Q5d |
| [`19-trois-touches.md`](19-trois-touches.md) | Trois touches (Faire, Poser, Lancer), lire tout seul, une étiquette quand on s'arrête, le crescendo qui montre sans interdire | Q5e |

Les systèmes qui existent déjà et restent valables : quêtes (`../quetes.md`), relations et conversations en données
(`../conversations.md`), décor (`../kit.md`), qualité et journaux (`../qualite.md`).

## Les grands chantiers de la refonte

Chacun a son jalon GitHub ; chacun se termine par **un build que l'auteur joue** et un retour en deux colonnes
(*ressenti* / *cassé*). L'ordre suit ce que tout le reste utilise : l'image et les sensations d'abord (chaque système
suivant s'en sert), puis ce dont l'auteur s'est plaint en premier.

| Jalon | Contenu | Terminé quand |
|---|---|---|
| **Q1 · Image et sensations** | Rendu Forward+ et réglages de qualité ; lumière, ciel, matières ; bibliothèque de sensations et de mouvements d'interface ; tests d'interface (rien ne se chevauche, rien ne sort de l'écran). | Le village est nettement plus beau sur les captures ; le jeu tient 60 i/s sur la RX 5600 XT en « haut » et 30 i/s sur le Zenbook en « bas » ; les tests d'interface passent sur toutes les captures. |
| **Q2 · Prise en main** | Liste d'actions ; conversations sur E ; écran propre et interface progressive ; cinématique d'ouverture et carton « Six semaines plus tard » ; tuto refait. | Un joueur qui n'a jamais vu le jeu va de la cinématique à la fin de l'étape 1 sans aide extérieure, sans qu'aucun personnage ne lui parle sans qu'il l'ait voulu. |
| **Q3 · Carnet et carte** | Le carnet du maire ; la carte dessinée avec les cibles de la mission ; popularité et budget hors de l'écran ; marqueur de la cible épinglée. | Pour chaque objectif du chapitre, la carte montre où aller ; aucune jauge n'est affichée en permanence. |
| **Q4 · Son** | Bus audio, bruitages de chaque action, ambiances par lieu et par heure, voix en charabia, musique. | Aucune action sans son ; une musique par moment de la partie. |
| **Q5 · Le chapitre de bout en bout** | 8 quêtes secondaires finies ; moments forts des rôles ; conseil, fête, chantier et inauguration mis en scène ; bilan. | La partie d'une heure se joue à 2 sans accroc ni temps mort ; la partie scriptée la vérifie en CI. |
| **Q5a · La nouvelle image** | Grosses têtes dans un rendu réaliste et doux (`../direction-artistique.md`) ; proportions du monde à leur taille ; matières, brique et ardoise ; mairie à beffroi et Grand-Place ; lumière dorée et nuages (décision de l'auteur du 03/12/2026, après les maquettes). | Les captures du jeu tiennent la comparaison avec `docs/da/maquettes/` ; les performances visées sont tenues. |
| **Q5b · Personnages vivants** (ajouté le 03/12/2026) | Mouvement procédural avec élan ; visages qui réagissent ; occupations des habitants ; bêtises en chaîne ; pigeons et chat. | Aucun habitant figé sans raison ; chaque bêtise a une suite drôle ; les captures avant/après montrent des corps qui ont du poids. |
| **Q5c · Clarté et carte** (ajouté le 09/12/2026, après le build de Q5b) | Carte d'étape à fermer soi-même et ligne d'objectif ; une action à la fois ; la parole en ordre ; la carte du village, point central du jeu (plan illustré, points, fiches, itinéraire). | Un joueur qui ne connaît pas le jeu sait à tout moment ce qu'il doit faire et où ; aucun habitant ne lui parle sans qu'il l'ait voulu ; jamais plus de deux pastilles à l'écran. |
| **Q5d · Le jeu qui comprend** (ajouté le 09/12/2026, après le build de Q5c) | Une pastille pour l'action voulue, les petites actions en bas à droite ; la carte sur la lettre M ; convaincre avec un souci et un argument, soutien annoncé et acquis ; une demande à la fois ; une voix par habitant ; des voitures qui freinent ; plus de scintillement (`18-le-jeu-qui-comprend.md`). | En se promenant, une seule pastille qui ne saute pas ; chaque habitant convaincu s'annonce ; jamais plus d'une demande ouverte par joueur ; aucune voiture ne traverse personne. |
| **Q5e · Trois touches** (ajouté le 10/12/2026, après le build de Q5d) | Trois touches d'action (Faire, Poser, Lancer) ; lire tout seul ; une étiquette au plus, seulement à l'arrêt ; le crescendo : chaque verbe amené par un personnage, montré sans être interdit (`19-trois-touches.md`). | En marchant, aucune étiquette ; à l'arrêt, une seule ; le joueur virtuel finit le chapitre avec Faire, Poser et Lancer ; avant son moment, un verbe marche sans être montré. |
| **Q6 · Le village** | Village un peu plus grand et dense ; repères visibles de loin ; vie (habitants, animaux, véhicules). | Chaque rue a quelque chose à voir ou à faire. |
| **Q7 · Menus et builds** | Menus complets, options, manette, reprise ; builds Windows, Mac et Linux ; robustesse du réseau. | Les trois builds se lancent et se rejoignent en réseau local ; toutes les options sont retenues. |

## Les tests d'expérience

En plus des tests de code, chaque système apporte des tests qui vérifient **ce que vit le joueur** :

- **Interface** : sur chaque capture de référence, aucun élément visible n'en chevauche un autre ni ne sort de l'écran.
- **Interactions** : dans la partie scriptée, le robot n'agit **qu'en choisissant dans la liste d'actions**, comme un
  joueur ; si une action marche mais n'est pas listée (ou l'inverse), le test échoue.
- **Conversations** : aucune réplique d'habitant ne porte une information de quête si le joueur n'a pas appuyé sur E ;
  aucune conversation ne se ferme sans une entrée du joueur.
- **Sensations et son** : chaque action de la liste a son retour déclaré (animation, son) ; un test refuse une action
  sans retour.
