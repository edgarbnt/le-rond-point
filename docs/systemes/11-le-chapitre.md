# Système · Le chapitre de bout en bout

> Chantier Q5 (tickets #286 à #295). Le GDD (section 5) donne le déroulé d'une heure ; ce document dit comment on
> le tient : **pas de temps mort, toujours savoir quoi faire, et voir le village changer grâce à soi**.

## Le principe

Une étape du rond-point est une petite histoire : **un début** (on l'annonce : carton, scène, épingle), **un milieu
jouable** (des choses à faire, souvent à plusieurs, guidées par la carte), **une fin célébrée** (une scène, un son,
le carrefour qui change). Entre deux étapes, une ellipse (« Trois jours plus tard… ») coupe ce qui serait ennuyeux.

## Le rythme visé

| Étape | Durée visée | Début | Ce qu'on fait | Fin |
|---|---|---|---|---|
| Faire connaître le projet | 8 min | Tuto, la secrétaire | Boîtes, remise en main propre | Le carnet s'ouvre |
| Gagner le soutien | 15 min | La carte montre les habitants indécis | Quêtes des habitants (au choix) | « Le village est prêt » : le maire convoque le conseil |
| Le conseil | 3 min | Carton « Le soir même, salle du conseil » | Présider, convaincre les derniers | Scène du vote (#288) |
| Financer | 7 min | Carton, l'affiche de la fête | La fête du village (#289) | Le montant réuni |
| Le chantier (5 phases) | 15 min | Carton d'ellipse par phase | Engins, bordures, enrobé, décor, à plusieurs | Accéléré du carrefour (#290) |
| L'inauguration | 2 min | Le village rassemblé | Couper le ruban | Scène (#291), puis le bilan (#292) |

**Seuil de qualité** : jamais plus de **2 minutes** de jeu sans progrès ni chose nouvelle à voir. Le joueur virtuel
le mesure (#286).

## Le carrefour vivant (#287, fait : `world/crossroads_traffic.gd`)

Le problème du chapitre se voit depuis la place, et il disparaît grâce aux joueurs. C'est la récompense visible.

| Étape | Le carrefour |
|---|---|
| Avant le chantier | File de voitures au STOP de la VC 3, plus longue à 8 h et à 17 h ; un tracteur ; des klaxons, un conducteur qui râle (onomatopée) |
| Pendant le chantier | Déviation : cônes, panneau « Route barrée (un peu) », les voitures font demi-tour en râlant ; la file se reforme ailleurs |
| Après l'inauguration | Plus de file : les voitures tournent autour du rond-point, un conducteur fait deux tours pour le plaisir |

Construit chez l'hôte à partir de **l'heure de la partie et de l'étape** (déjà synchronisées) : chaque ordinateur
calcule les mêmes voitures aux mêmes places, sans flux réseau continu (comme le tracteur de `TrafficCount`).

## Les moments forts

Tous joués par le lecteur de cinématiques commun (`08-mise-en-scene.md`), écrits en données, passables à plusieurs :
le conseil (#288), la fête (#289), les ellipses et accélérés du chantier (#290), l'inauguration (#291).

**Un moment fort par rôle et par étape** (#295), sans jamais bloquer : en solo ou à deux, on cumule les rôles.

| Étape | Maire | Adjoint | Secrétaire | Agent |
|---|---|---|---|---|
| Faire connaître | Remettre en main propre | Les boîtes du haut du village | Imprimer les feuilles | Le comptage du trafic |
| Soutien | Convaincre Jean-Pierre | Les quêtes des habitants | Le registre perdu | Les nids-de-poule |
| Conseil | Présider, le marteau | Compter les voix | Le procès-verbal, le tampon | Installer la salle |
| Financer | Le discours de la fête | Le stand | La caisse | La tombola |
| Chantier | Poser la première pierre | Guider l'engin | Les autorisations | Conduire l'engin |
| Inauguration | Couper le ruban | Le discours d'avant | Le carton d'invitation | La première voiture |

### Comment c'est construit (#295)

Un moment est un **poste réservé à un rôle** (le mécanisme des quêtes secondaires : un endroit, un texte, un geste,
souvent une réplique, un décor qui reste), regroupé par étape dans une **quête de moments**
(`data/quetes/moments_<étape>.json`, `"moments": true`) découverte quand le rond-point arrive à cette étape. Quand
l'étape a son mécanisme propre (le stand de la fête, guider l'engin), la quête de moments n'en double pas : elle
l'annonce.

- **Annoncé à chacun** : au début de l'étape, chaque joueur lit **son** moment (« Votre moment : présider la séance »),
  une notification à son nom ; la carte et le carnet le montrent comme une cible de quête.
- **Jamais bloquant** : aucun moment n'est un objectif du rond-point. Quand l'étape passe, sa quête de moments se
  range sans bruit (ni « quête ratée », ni rappel) ; un moment manqué est simplement manqué.
- **Les rôles cumulés** : en solo ou à deux, on a plusieurs rôles (`Roster.roles_of`) ; on a donc plusieurs moments
  par étape, tous à soi.
- **Une récompense visible** : une réplique ou une réaction, un décor qui reste (le procès-verbal tamponné, la
  première pierre), parfois un peu de popularité ; le bilan compte les moments vécus par joueur.

## La fête du village (#289)

L'étape « Financer » se joue à la fête : la quête de la fête (`data/quetes/fete_du_village.json`) se découvre dès
que le rond-point en est à « financer » (déclencheur `{"type": "etape", "etape": "financer"}` ; hors du chapitre,
elle reste une fête du week-end).

| Moment | Ce qu'on voit, ce qu'on fait |
|---|---|
| Début | Scène `fete_debut` : carton « Le samedi suivant… », la place, Monique en sous-titre (pas de bulle) |
| Préparer | Tables et guirlandes **à deux**, le podium (l'agent) |
| La fête | Un stand par rôle : le discours (maire), les gaufres (adjoint), la caisse (secrétaire), la tombola (agent) ; chaque stand rapporte 5 000 € ; en solo, on cumule les rôles |
| Fin | Scène `fete_fin` : la place applaudit, carton du budget du rond-point, la secrétaire a compté la recette |

Avec les dons des habitants qui sont pour (2 500 € chacun quand on les croise), la fête paie le rond-point.
Les quêtes peuvent lancer une scène (`{"type": "cinematique", "id"}` dans `au_debut` ou `a_la_fin`) ; une scène
lancée pendant une autre attend son tour.

## Le chantier mis en scène (#290)

Entre deux phases, une seule scène (`data/cinematiques/chantier.json`, un modèle complété par `ChantierCutscene`
d'après `{fini, suivante}`), lancée par la quête au début de chaque phase :

| Plan | Ce qu'on voit |
|---|---|
| L'accéléré (si une phase vient de finir) | Vu d'en haut, la caméra tourne lentement ; le carrefour refait la phase finie sous nos yeux, emplacement par emplacement (évènement `{"chantier": "rejouer"}` : `Chantier.show_replay`, local), sur une horloge qui s'emballe ; puis le carrefour d'aujourd'hui (`{"chantier": "maintenant"}`) |
| Le carton (si une phase commence) | « Trois jours plus tard… » et un sous-titre propres à la phase (`data/chantier.json`, « ellipse ») |
| La découverte | La caméra de la phase (`camera`) montre la nouvelle tâche : les cônes livrés, la pelleteuse (le moment de l'agent), les bordures, le rouleau, les jardinières ; carton de lieu avec le titre de la phase |

La première phase n'a pas d'accéléré ; la dernière n'a que le sien, juste avant l'inauguration.
**À deux** : pendant une phase d'engin, un joueur à pied tout près de l'emplacement travaillé **guide l'engin** et
la phase va deux fois plus vite (`aide` dans `data/chantier.json`) ; tout le monde lit qui guide. Les bordures se
portent à plusieurs depuis le Q2 (chacun la sienne) ; les moments propres à chaque rôle viennent avec #295.

## L'inauguration mise en scène (#291)

Quand un joueur coupe le ruban, la scène `inauguration` se joue chez tout le monde (une quarantaine de secondes,
`data/cinematiques/inauguration.json`, complétée par `InaugurationCutscene` d'après l'avis de chaque habitant et les
rôles de la partie), **puis** le bilan.

| Plan | Ce qu'on voit, ce qu'on entend |
|---|---|
| Arrivée | Le rond-point fini, ruban tendu ; tout le village des deux côtés de la route, tourné vers le ruban (la route reste libre) ; carton de lieu ; murmure |
| Discours | Le maire (le prénom du joueur sous la réplique) ; les rôles absents de la partie ne sont pas là |
| Boudeurs | Seulement s'il y a des opposants : au fond, de dos, fâchés ; l'un d'eux bougonne |
| Le ruban | Les ciseaux, le ruban tombe, **confettis**, fanfare, la foule acclame et applaudit |
| La première voiture | Vue d'en haut : elle fait le tour du rond-point (dans le bon sens), klaxonne, repart ; les officiels se sont écartés |
| Fin | Applaudissements, encore des confettis, fondu ; puis le bilan |

Musique `musique_inauguration`. Nouveaux évènements de cinématique : `{"confettis": [x, y, z]}`,
`{"chantier": "ruban"}` (le rond-point fini, ruban tendu) et `"tourner": true` sur « aller ».
`--sans-cinematique` (essais, captures du jeu seul) : aucune scène de quête ne se joue, le bilan vient tout de suite.

## Le bilan (#292)

Un rapport de mission administratif : un tampon « CHAPITRE CLOS », une note absurde (« 17,5/20 · Rond, mais
perfectible »), les chiffres de la partie (`Stats`), **un trophée drôle par joueur** (en données), et la photo
souvenir du ruban coupé.

- **Données** : `data/bilan.json` (en-tête, barème de la note, mentions, une observation par critère, trophées de
  secours) ; `ChapterSummary` le construit chez l'hôte, `Chantier.report` l'envoie (JSON), `ReportView` l'affiche.
- **La note** : sur 20, au demi-point, d'après la popularité, la fontaine, le budget restant, les documents perdus
  et les chutes ; la mention suit la note.
- **Trophées** : ceux de `data/trophees.json` mérités (3 au plus) ; sinon celui de ce que le joueur a le plus fait
  (« Bras armé de la République : a lancé 7 choses… ») ; sinon « Témoin de l'histoire ». Personne n'en a zéro.
- **La photo** : prise pendant l'inauguration, juste après les confettis (évènement `photo`) ; sans la scène,
  « (photo égarée par le service) ».
- **À l'écran** : la feuille entre comme toute l'interface, le tampon s'abat 0,7 s après (son du tampon), le reste
  de l'interface se range ; Entrée ou Échap la range chez soi ; elle part seule après 25 s.

## Les quêtes secondaires (#293, #294)

Huit quêtes, au niveau de l'étape 1 : découverte en parlant (sur E), cible sur la carte, au moins une action à
plusieurs, récompense visible (un habitant de plus pour le projet, de l'argent, un objet), une fin drôle.
Les huit : chat de Monique, poules de Sylvie, café de Jean-Pierre, registre perdu, statue du fondateur, mariage de
Kévin, nids-de-poule, cloche de 13 h 12. Les autres restent dans le jeu, sans être mises en avant.
Fait pour les huit (#293, #294) : `tests/test_quetes_secondaires.gd` vérifie ces critères pour chacune et en joue
quatre de bout en bout (café, registre, cloche, nids-de-poule). Une découverte peut avoir plusieurs chemins
(`"ou"`) : la cloche s'entend depuis la place à 13 h 12, ou Gérard la raconte l'après-midi (il l'a réglée, en
1987). Un poste « à deux » réservé à un rôle sert au nom du joueur qui a ce rôle (l'autre aide).

## Le joueur virtuel : se déplacer et renoncer (#326)

Le joueur virtuel (`core/playtest.gd`) ne fait que ce qu'un joueur peut faire (la liste des actions, l'épingle, le
pense-bête, des touches). Pour qu'il mesure le **jeu** et pas ses propres maladresses, son déplacement suit trois
règles :

1. **Le chemin arrive d'où l'on voit la cible.** La grille des chemins (`core/nav_grid.gd`) élargit meubles et
   habitants d'une demi-largeur de corps : une salle pleine (le conseil, ses chaises et ses conseillers) peut n'avoir
   aucune case libre. La case d'arrivée est alors la plus proche **d'où l'on voit la cible** (pas de mur entre les
   deux, `Hands.sight_clear`), jamais celle de l'autre côté de la façade ; si aucune n'est atteignable, le chemin est
   vide. L'épingle de la carte suit la même règle (au plus près, s'il n'y a rien).
   De même, **le chemin part d'où l'on peut aller tout droit** : coincé dans un recoin, la case libre la plus
   proche peut être derrière une chaise, et chaque chemin l'y ramenait.
2. **Une cible sans chemin, on s'en approche par une place.** Un habitant qu'aucun chemin n'atteint (assis au fond
   de la table) : il cherche une place à portée de voix, comme s'il était déjà à côté.
3. **Une seule règle d'abandon** (`core/patience.gd`) : il renonce à une cible quand il ne s'en rapproche plus
   (d'au moins 0,5 m) **et** que rien n'avance dans la partie depuis 40 s, quelle qu'en soit la cause. Faire autre
   chose entre deux ne remet pas le compte à zéro. Les délais propres à une tâche (une place d'où parler, une feuille
   à prendre, un conseiller à convaincre) choisissent une autre façon de faire ; seule la patience fait renoncer à
   une cible de la mission.

## Tests

- **Joueur virtuel sur tout le chapitre** (`tools/godot.sh essai-chapitre`, en CI) : il suit l'épingle et le
  pense-bête ; le rapport donne la durée de chaque étape et **le plus long temps sans progrès** (un progrès : un
  objectif, un compteur, une quête d'habitant, le budget, un habitant qui change d'avis sur le projet, un sujet de conversation nouveau : un habitant dit
  ce qu'il veut, une promesse) ; échec au-delà de
  120 s, au premier défaut d'interface, si le chapitre n'est pas fini, ou si le village parle sans qu'on demande plus
  d'une fois toutes les 3 minutes (le régulateur d'attention, `10-attention.md` : une rumeur de temps en temps est
  voulue ; ce qui répond à un progrès ou à un indice ne compte pas).
- **Deux profils** : « appliqué » (il suit la mission) et « distrait » (`PROFIL=distrait`, ticket #337 : il ne lit
  rien, n'ouvre pas le carnet, et après un progrès part parfois se promener en oubliant ce qu'il faisait). Pour le
  distrait, le seuil mesure ce dont le jeu est responsable (ticket #373) : **le rattrapage** (du dernier progrès au
  moment où le jeu le remet sur la voie, par le repère de la cible) doit venir en **moins de 75 s** (le repère vient à
  60 s) ; puis les **120 s** sans progrès comptent **depuis ce rattrapage**. Sa promenade, tirée au hasard, n'entre
  donc plus dans le seuil (elle le faisait échouer une fois sur deux à quelques secondes près).
- **Reproductible** : la graine (`GRAINE=7`, 1 par défaut) est écrite dans le rapport ;
  `PROFIL=distrait GRAINE=7 tools/godot.sh essai-chapitre` rejoue la même partie (le hasard du jeu et celui du
  joueur virtuel en viennent tous les deux).
- **Ce qui bouche sans être un corps** compte dans sa grille des chemins : les voitures arrêtées du carrefour poussent
  le joueur hors de leur emprise ; elles sont dans le groupe `obstacle_mobile` (`nav_footprints`), comme les
  habitants immobiles (et, comme eux, absentes du plan de la carte).
- Chaque scène se joue jusqu'au bout (adoptée et rejetée pour le conseil).
- Moments par rôle : à 1, 2, 3 et 4 joueurs, chaque joueur a au moins un moment par étape (d'après ses rôles), chaque
  moment est faisable par lui seul ; une étape qui passe range sa quête de moments sans bloquer.
- Le joueur virtuel passe la porte de la mairie jusqu'aux places du conseil ; un chemin n'arrive jamais derrière un
  mur ; il renonce à une cible où il ne se rapproche plus (`test_essai_porte`, `test_essai_degage`).
- Le carrefour : file visible depuis la place à 8 h avant le projet ; déviation pendant le chantier ; aucune file
  après l'inauguration.
- Captures : le carrefour avant, pendant, après ; un plan de chaque scène ; le bilan.
