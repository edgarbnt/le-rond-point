# Document de conception du jeu (GDD)

> **Version 1.1 (02/12/2026), validée par l'auteur.** Ce document dit *ce que doit être le jeu* et *à quel niveau de
> qualité*. Il fait autorité sur tous les autres documents, `cadrage.md` compris ; les fiches restent une réserve
> d'idées. Les questions de la v1 et leurs réponses sont dans la section 15.
>
> Ce qui vient ensuite : les **documents de système** (`docs/systemes/`), un par grand système, qui disent *comment*
> chaque système fonctionne. Puis les **grands chantiers** (jalons), puis les tickets.

## 1. Le jeu en une phrase

**Entre amis (2 à 4), on devient l'équipe municipale d'un petit village et on se démène pendant une heure pour
construire le rond-point dont tout le monde rêve, dans une administration inventée, absurde et drôle.**

La promesse faite au joueur : *« Tu vas rire avec tes potes, tout de suite, sans rien lire, et le jeu ne te laissera
jamais perdu ni bloqué. »*

## 2. Ce que l'auteur a demandé (02/12/2026)

- Un jeu **de meilleure qualité**, qui ne fait pas « cheap » ni « jeu web » : **robuste, ergonomique, travaillé,
  conçu pour le joueur**.
- Un village **un peu plus grand**, mais on reste **sur le rond-point** (chapitre 1).
- Une partie d'**une petite heure**.
- On garde absolument **l'humour** et **la coop**. Le visuel peut changer, à condition d'être faisable entièrement par
  Claude, et de bonne qualité.

## 3. Les quatre piliers

Chaque décision se juge à ces quatre piliers. Une idée qui n'en sert aucun est coupée.

| Pilier | Ce que ça veut dire | Comment on le vérifie |
|---|---|---|
| **1. On rit ensemble** | L'humour vient des situations (chaos physique, administration absurde, habitants), jamais d'un mur de texte. Les bêtises sont permises et ont une conséquence drôle. | À chaque étape de la partie, au moins un moment drôle prévu, et un moment drôle *possible* né des joueurs. |
| **2. On a besoin des autres** | La coop n'est pas « quatre joueurs solo dans le même monde » : il y a des choses qu'on fait mieux ou seulement à plusieurs, et des raisons de se parler. | À chaque étape, au moins une action qui demande ou récompense le travail à deux. |
| **3. C'est fait avec soin** | Le joueur sent qu'on a pensé à lui : il sait toujours quoi faire et comment, chaque action répond, rien ne clignote, ne se chevauche ni ne traverse. | La « barre de qualité » ci-dessous, vérifiée par des tests automatiques et par les parties de l'auteur. |
| **4. Le village est vivant** | Les habitants ont une vie, se souviennent de ce qu'on leur fait, réagissent, et le village change à mesure qu'on avance. | On peut se promener sans quête et voir des choses se passer ; le carrefour change à chaque phase du chantier. |

## 4. La barre de qualité : ce qui fait « cheap » et ce qu'on fait à la place

C'est le cœur de cette version. Ce tableau devient une liste de contrôle pour chaque grand chantier.

| Ce qui fait « jeu web » | Ce qu'on fait à la place |
|---|---|
| Toute l'interface affichée tout le temps, dès la première seconde | **Écran propre** : rien à l'écran qui ne serve à l'instant. L'interface apparaît **quand on en a besoin** et **quand le tuto l'introduit**. |
| Les choses apparaissent et disparaissent d'un coup | **Tout s'anime** : fondus, glissements, petits rebonds (0,15 à 0,3 s). Aucune apparition sèche. |
| Une seule « touche suggérée » qui change au hasard | **Les actions possibles**, stables, avec la touche de chaque action, posées près de ce qu'elles visent. |
| Une forêt de boutons à l'écran | **L'action voulue** : une seule pastille dans le monde, celle que le jeu comprend que le joueur veut ou doit faire, au-dessus de sa cible ou de la tête du maire ; les autres petites actions dans une liste stable en bas à droite (décision de l'auteur du 09/12/2026 après le build 0.3.0, `systemes/18-le-jeu-qui-comprend.md`). |
| Des personnages qui parlent quand on passe à côté | **Le joueur décide** : une conversation commence quand il appuie sur E, et ne se coupe jamais sans lui. **Personne ne s'adresse au joueur sans qu'il l'ait voulu**, pas même pour l'aider ; les habitants bavardent entre eux, sans jamais lui parler. Dans une conversation, **chacun parle à son tour** : on ne répond pas avant que l'autre ait fini sa phrase. |
| Une action sans retour (on appuie, rien ne bouge) | **Chaque action répond** : un son, une animation du personnage, une petite secousse ou des particules. |
| Silence, ou des « bips » | **Le son compte pour moitié** : ambiance du village, pas, objets, voix en charabia, musique qui suit le moment. |
| Des objets qui flottent, qui traversent les murs ou le joueur | **Tout est solide** : contrôle automatique du décor (déjà fait), collisions des véhicules et des personnages, vérifiées par des tests. |
| Une caméra qui se cogne et des décors qui cachent le joueur | **Caméra soignée** : elle évite les murs, le décor qui gêne s'efface, cadrages pensés pour les moments forts. |
| Des textes longs, des consignes floues | **Ce qu'on doit faire est toujours dit en clair** : chaque étape s'annonce par une **carte d'étape** (« Étape 1 sur 5 : convaincre les habitants ») que le joueur ferme lui-même, puis une **ligne d'objectif** avec son compteur reste en haut de l'écran tant que l'étape dure ; la **carte du village** (touche M) montre où aller (décision de l'auteur du 09/12/2026). Peu de mots, des verbes d'action. |
| Des menus incomplets | **Menus complets** : options (son, image, touches, manette, langue), pause, reprise de partie, quitter proprement. |
| Une partie qui se bloque | **Jamais de blocage** : chaque étape a une sortie, chaque erreur a une conséquence drôle, la ligne d'objectif et la carte disent toujours quoi faire et où. Une partie scriptée de bout en bout vérifie tout ça en CI (existe déjà). |

## 5. Une partie, minute par minute (environ 1 heure)

Les étapes de la quête du rond-point existent déjà (`data/quetes/rond_point.json`) ; ce qui change, c'est **le rythme
et la façon de les amener**.

| Temps | Moment | Ce que vit le joueur | Interface présente |
|---|---|---|---|
| 0:00 | **Cinématique** : le bouchon | On comprend le problème sans un mot, puis les quatre amis décident de prendre la mairie en main. | Aucune |
| 2:00 | **Carton** : « Six semaines plus tard… vous êtes la nouvelle équipe municipale. » | Transition, musique, premier plan sur la mairie. | Aucune |
| 2:30 | **Premiers pas** | On bouge, on regarde autour. Les contrôles s'affichent un par un, *quand on en a besoin*. | Liste des actions seulement |
| 4:00 | **La secrétaire** nous accueille (conversation) | Elle explique la mission en trois phrases ; la première **carte d'étape** s'ouvre, on la ferme soi-même. | + Ligne d'objectif |
| 5:00 | **Faire connaître le projet** (tuto en jouant) | Prendre les feuilles, les porter, les glisser dans les boîtes, les donner en main propre. | + Ce qu'on porte |
| 12:00 | **La carte s'ouvre** pour la première fois (M) | On découvre le village vu d'en haut, les habitants à convaincre, on pose sa première destination. Le carnet (popularité, budget, habitants) suit. | + Carte et carnet (sur une touche chacun) |
| 12:00 | **Gagner le soutien** | Les quêtes des habitants : on se disperse ou on s'entraide. C'est le cœur libre de la partie. | Tout |
| 30:00 | **Le conseil municipal** | Un moment collectif et mis en scène : le vote. | Tout |
| 35:00 | **Réunir l'argent** | La fête du village, les dons. | Tout |
| 42:00 | **Le chantier** en phases | Baliser, creuser, bordures, enrobé, centre : physique, engins, à plusieurs. Le carrefour change sous nos yeux. | Tout |
| 55:00 | **L'inauguration** | Le ruban, la foule, les voitures qui tournent enfin. | Aucune (cinématique) |
| 58:00 | **Le bilan** | Note absurde, trophées individuels drôles (« A renversé 4 collègues »). | Écran de bilan |

**Q1. Les journées de 5 minutes (horloge, fermeture à 17 h)** : elles ajoutent une contrainte qu'on ne voit pas
bien en jouant. *Recommandation* : garder le jour qui passe pour l'ambiance (lumière), mais sans fin de journée imposée
pendant le chapitre 1 ; les ellipses (« Deux semaines plus tard… ») arrivent entre les étapes.

## 6. Les boucles de jeu

- **La boucle d'une seconde** : marcher, courir, prendre, porter, lancer, donner, glisser, bousculer. Elle doit être
  agréable *même sans but* (pilier 3 : réponse, son, animation).
- **La boucle d'une minute** : voir une action possible → la faire → un retour clair (son, réplique, objectif coché).
- **La boucle de dix minutes** : une quête : la découvrir (en parlant) → comprendre ce qu'il faut (carnet, carte) →
  la faire (souvent à plusieurs) → la récompense (un habitant de plus pour le projet, de l'argent, une réplique drôle).
- **La boucle de la partie** : les étapes du rond-point, et le carrefour qui se transforme.

## 7. La coop

- **2 à 4 joueurs, solo possible.** On rejoint en réseau local (Steam plus tard).
- **Rôles légers**, choisis au lobby, avec 1 ou 2 pouvoirs exclusifs (signer, ordinateur, engins…).
- **Des actions à plusieurs** : porter une charge lourde, tenir une échelle, guider l'engin pendant que l'autre
  conduit, se passer les dossiers.
- **Se parler** : vocal externe (Discord), plus les émotes et le « ping » (montrer du doigt) du jeu.
- **Le chaos entre amis** est une récompense, pas une erreur : bousculer, tamponner un copain, le pousser sur une
  chaise à roulettes.

**Q2. Les rôles.** Ils existent, mais on les sent peu. *Recommandation* : les garder, et donner à chaque rôle **un
moment fort par étape** (le maire préside le conseil, l'agent conduit la pelleteuse…), sans jamais bloquer un joueur
seul (en solo ou à deux, on cumule).

## 8. Les grands systèmes

Chacun aura son document dans `docs/systemes/` avant d'être (re)codé. Les retours de l'auteur du 02/12 y sont
rangés : ce sont des **symptômes de systèmes qui manquaient**, pas des bugs isolés.

| Système | Ce qu'il fait | Retours de l'auteur qu'il règle |
|---|---|---|
| **Interactions** | Tout objet ou personnage déclare ses actions possibles ; une liste en bas à droite les affiche avec leurs touches, triées, sans clignoter. | « Plusieurs actions possibles mais un seul emplacement pour la touche » ; « parfois le E n'apparaît pas » |
| **Conversations** | Une conversation ne commence que sur E, ne se coupe jamais seule, a toujours une sortie claire ; dans le monde, face à face, nom en tête de bulle (décision de l'auteur du 08/12). Les petites phrases en passant sont un système à part, sans information importante. | « Les gens parlent en se rapprochant » ; « la discussion s'arrête sans qu'on puisse rien faire » |
| **Interface et prise en main** | Un écran propre au départ ; chaque élément d'interface apparaît, animé, quand le tuto l'introduit ; ensuite, il ne s'affiche que quand il sert. | « Pas d'interface avant le tuto, chaque chose arrive progressivement avec les explications » |
| **Carnet et carte** | La **carte** est un écran à part (touche M) et un point central du jeu : le village illustré vu d'en haut, les points des quêtes plus ou moins grands selon leur importance, une fiche pour chaque habitant, lieu ou chose qu'on clique, une destination et son itinéraire (`systemes/16-la-carte.md`). Le carnet du maire (Tab) garde la popularité, le budget, les habitants, les quêtes, les options. | « Une minimap… popularité et budget quand elle s'ouvre… les boîtes aux lettres sur la carte » |
| **Guidage** | Carte d'étape à fermer soi-même, ligne d'objectif avec compteur, itinéraire au sol vers la destination choisie, flèche au bord de l'écran (`systemes/17-clarte.md`). | « On ne comprend pas s'il faut donner le tract ou s'approcher » |
| **Mise en scène** | Cinématiques, cartons (« Six semaines plus tard… »), transitions, caméra des moments forts. | « Il manque une explication : six semaines plus tard on est maire » |
| **Retours et sensations** | Sons, animations, particules, petites secousses : une bibliothèque commune que tous les autres systèmes utilisent. | (le « pas cheap » en général) |
| **Son et musique** | Ambiance par lieu et par heure, bruitages de chaque action, voix en charabia, musique qui suit le moment. | (le « pas cheap » en général) |
| **Quêtes, relations, budget** | Existent déjà (moteur de quêtes, moteur de relations) ; à relire avec la barre de qualité. | — |
| **Menus et options** | Menu principal, lobby, pause, options complètes, reprise, manette. | — |

## 9. Le village

- **Un peu plus grand** que maintenant, mais **dense** : chaque rue a quelque chose à voir ou à faire. On préfère un
  petit village plein à un grand village vide.
- Des **lieux reconnaissables** de loin (le clocher, le château d'eau, la mairie, le café), pour s'orienter sans carte.
- Le **carrefour au centre**, visible de partout, puisque c'est lui qui change.

**Q3. Les quêtes secondaires.** Il y en a 17 aujourd'hui. *Recommandation* : en garder **8**, les meilleures, et les
**finir vraiment** (mise en scène, sons, répliques, coop), plutôt que d'en avoir 17 moyennes. Les autres reviennent
plus tard.

## 10. Le visuel

Contrainte : tout est fait par Claude (modèles Blender générés par script, matières et lumière dans Godot). On garde
le style actuel (**volumes simples, couleurs chaudes, sans contour**), qui se fabrique bien, et on gagne en qualité là
où l'effort rapporte le plus :

1. **La lumière et l'image** : c'est le levier n° 1. Aujourd'hui le jeu utilise le rendu le plus simple de Godot
   (« Compatibility ») ; le rendu complet (« Forward+ ») apporte l'occlusion ambiante, des ombres plus douces, la
   lumière rebondie, un léger brouillard de distance, un bloom doux, un étalonnage des couleurs. Le même village
   paraîtra beaucoup plus riche.
2. **L'animation** : des personnages qui marchent, se penchent, attrapent, tombent avec du poids. Ça se fait par
   code (déjà en partie).
3. **Les détails qui font vivre** : herbe qui bouge, feuilles, oiseaux, fumée des cheminées, linge qui sèche.
4. **L'interface** : le thème « papeterie administrative » déjà décidé (post-it, éphéméride, étiquettes), poussé
   jusqu'au bout et animé.

**Q4. Le rendu.** Décidé : **rendu complet (Forward+)**, avec des **réglages de qualité** (bas, moyen, haut) choisis
automatiquement au premier lancement. Les ordinateurs de l'équipe : un Mac M4, un PC avec une Radeon RX 5600 XT, un
Zenbook à carte graphique intégrée (réglage « bas »). Détail : [`systemes/05-image.md`](systemes/05-image.md).

## 11. Jeux de référence

Retenus par l'auteur (02/12/2026) : **GTA VI**, la référence principale, et **Untitled Goose Game**. Les autres
propositions (Overcooked, A Short Hike, Animal Crossing…) ne lui parlaient pas : on ne les cite plus.

| Jeu | Ce qu'on lui prend |
|---|---|
| **GTA VI** | La **liste des actions possibles** en bas à droite ; la **carte** avec les objectifs de la mission ; un écran propre, sans jauges permanentes ; les **cinématiques** et les cartons qui posent l'histoire ; un monde qui vit autour du joueur ; l'humour satirique ; la finition générale (lumière, sons, animations). |
| **Untitled Goose Game** | La **liste de choses à faire** qu'on raye avec plaisir (notre pense-bête) ; l'humour né de la situation et des bêtises ; un petit village qu'on connaît par cœur ; presque aucun texte ; un bouton qui ne sert qu'à rire (notre klaxon). |

## 12. Ce qu'on ne fait pas (chapitre 1)

- Pas d'autre grand chantier que le rond-point.
- Pas de législation réelle, ni de vraie personne ou de vrai parti politique (inchangé).
- Pas de mode « partie libre » sans fin pour l'instant : la partie d'une heure d'abord, bien faite.
- Pas de répliques générées par un modèle de langage pour l'instant.
- Pas de nouvelles quêtes avant que celles qu'on garde soient finies.

**Q5. Les véhicules conduisibles** (vélo, voiture sans permis, tracteur) : *recommandation* : garder **le vélo** et
**les engins du chantier** (qui servent la quête), mettre les autres de côté.

## 13. Pas d'échéance

**Q6.** Décidé (02/12/2026) : **l'échéance du dimanche 06/12 est abandonnée.** On se concentre sur la refonte,
chantier par chantier, avec un build à tester (Windows, Mac, Linux) à la fin de chacun.

## 14. Comment on travaille (proposé le 02/12/2026)

| Niveau | Contenu | Qui valide |
|---|---|---|
| **Ce document (GDD)** | Vision, piliers, barre de qualité, déroulé d'une partie | L'auteur, une fois, puis à chaque grand changement |
| **Documents de système** (`docs/systemes/`) | Comment marche chaque système, une ou deux pages | L'auteur, en lecture rapide, avant le code |
| **Grands chantiers** (jalons GitHub) | Un système de bout en bout, sur plusieurs sessions | L'auteur, en jouant le build de fin de chantier |
| **Tickets** | Une étape technique d'une session | Claude seul (fusion automatique) |

- Devant un retour, Claude cherche d'abord **le système qui manque** ; une rustine n'est permise qu'une fois pour un
  même genre de problème.
- Claude peut **jeter et refaire** un système entier.
- Une fonctionnalité est **finie quand elle est soignée** (barre de qualité), pas quand elle fonctionne.
- L'auteur renvoie ses retours en deux colonnes : **ce que j'ai ressenti** / **ce qui est cassé**.

## 15. Réponses de l'auteur (02/12/2026)

| Question | Décision |
|---|---|
| Q1. Journées de 5 minutes | Recommandation adoptée par défaut : le jour passe pour la lumière, pas de fin de journée imposée ; ellipses entre les étapes. |
| Q2. Les rôles | Recommandation adoptée par défaut : gardés, avec un moment fort par rôle et par étape, jamais bloquants. |
| Q3. Quêtes secondaires | Recommandation adoptée par défaut : 8 quêtes, finies vraiment ; les autres plus tard. |
| Q4. Le rendu | **Forward+** avec réglages de qualité (Mac M4, RX 5600 XT, Zenbook à carte intégrée). |
| Q5. Véhicules | Recommandation adoptée par défaut : le vélo et les engins du chantier. |
| Q6. Échéance | **Abandonnée** : priorité à la refonte. |
| Références | **GTA VI** (principale) et **Untitled Goose Game**. |

« Adoptée par défaut » : l'auteur n'a pas répondu à cette question et laisse Claude libre ; il peut revenir dessus.

## 16. Décisions de l'auteur après le build de Q5b (09/12/2026)

Après avoir joué le build 0.2.0 : « ce n'est vraiment pas clair ce qu'on doit faire ; ça fait très brouillon avec
toutes les interactions affichées et les bulles des gens ». Le chantier **Q5c · Clarté et carte** passe avant Q6.

| Question | Décision |
|---|---|
| Les quêtes | **Dites très explicitement** : une carte d'étape qu'on ferme soi-même (on l'a donc lue), puis une ligne d'objectif avec compteur. Revient sur « le reste se montre » : désormais, on le dit **et** on le montre. |
| Les actions à l'écran | Une seule à la fois ; ce qu'on sait faire ne s'affiche plus. |
| La parole | Chacun son tour dans une conversation ; personne ne parle au joueur sans qu'il l'ait voulu (la « réplique de rattrapage » d'un habitant proche disparaît). |
| La carte | **Point central du jeu**, inspirée de GTA VI : plan illustré en 3D du vrai village, écran à part sur M, points hiérarchisés selon l'importance de la quête, survol et clic animés qui ouvrent une fiche (habitants, choses, lieux), destination et itinéraire. |
| Dans le monde | Pas de minicarte : un itinéraire discret au sol et une flèche au bord de l'écran. |

## 17. Décisions de l'auteur après le build de Q5c (09/12/2026)

Après avoir joué le build 0.3.0 : « il y a toujours trop d'interactions » ; la carte ne s'ouvre pas avec M ; « je ne
sais pas comment les convaincre » ; « ils enchaînent à me demander des choses » ; « les PNJ disent toujours la même
chose » ; des voitures passent à travers les personnages ; des textures scintillent. Le chantier **Q5d · Le jeu qui
comprend** passe avant Q6 (`systemes/18-le-jeu-qui-comprend.md`).

| Question | Décision |
|---|---|
| Les actions à l'écran | Proposition de l'auteur : un système qui comprend l'action que le joueur veut ou devrait faire, proposée au-dessus de la chose voulue ou de la tête du maire ; les autres petites actions **toujours affichées en bas à droite**. Remplace « ce qu'on a appris ne s'affiche plus ». |
| Convaincre | Le jeu dit **clairement** quand une nouvelle personne est convaincue ; le compteur ne bouge pas sans raison dite. |
| Les demandes des habitants | **Une régulation** : les demandes arrivent au fur et à mesure qu'on en réussit, pas toutes à la fois. |
| Les dialogues | Plus riches ; chaque habitant a sa façon de parler, deux habitants ne disent pas la même chose. |
| Les voitures | Elles évitent les personnages au lieu de les traverser. |

## 18. Décisions de l'auteur après le build de Q5d (10/12/2026)

Après avoir joué le build 0.4.0 : « pour le nombre d'interactions c'est un peu mieux, mais c'est toujours pas ça ; il
faudrait pas que toutes les interactions soient possibles au début, peut-être pour y aller crescendo ». Sur
proposition (ce que font *Untitled Goose Game*, *Overcooked*, *Breath of the Wild*, *Red Dead Redemption 2*),
l'auteur valide (« ok on tente ça ») le chantier **Q5e · Trois touches** (`systemes/19-trois-touches.md`), avant Q6.

| Question | Décision |
|---|---|
| Les touches d'action | **Trois** : Faire (E : la chose sensée avec ce qui est devant, selon ce qu'on tient), Poser, Lancer (maintenir). Lire devient automatique. |
| Les actions à l'écran | Rien en marchant ; **une étiquette au plus**, au-dessus de ce qui est juste devant, quand on s'arrête. La liste en bas à droite disparaît. Remplace la décision du 09/12 (« petites actions toujours affichées »). |
| Le crescendo | Chaque verbe arrive avec un petit moment porté par un personnage ; sa touche s'affiche ses trois premières fois. **Rien n'est verrouillé** : le jeu montre sans interdire (on peut lancer dès la première seconde). |

