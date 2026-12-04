# Système · La mise en scène

> Chantiers Q2 (ouverture) et Q5 (moments forts). Référence : les cinématiques et les cartons de GTA VI.

## Les moments mis en scène du chapitre 1

| Moment | Forme | Durée |
|---|---|---|
| **Ouverture** : le bouchon | Cinématique : plans larges d'une longue file, klaxons, chaleur ; puis la voiture des quatre amis ; « Il faudrait un rond-point. » → « Et si on s'en occupait nous-mêmes ? » | 60 à 90 s |
| **Carton** : « Six semaines plus tard… » | Écran noir, lettrage condensé, musique ; puis « Bourg-les-Dossiers a une nouvelle équipe municipale. » et le nom des joueurs comme un générique | 6 s |
| **Arrivée à la mairie** | Plan qui descend sur la mairie, les joueurs apparaissent sur le perron, la secrétaire sort | 5 s, puis le joueur a la main |
| **Le conseil municipal** | Plans de la salle, les conseillers qui lèvent la main un par un, le résultat | 20 s |
| **Chaque phase du chantier** | Carton « Trois jours plus tard… » + accéléré du carrefour qui change | 8 s |
| **L'inauguration** | La foule, le ruban, la première voiture qui tourne, les applaudissements | 40 s |
| **Le bilan** | La note, les trophées des joueurs | Au rythme des joueurs |

## Les règles

- **Passer** : maintenir Échap (ou B) 1 s ; en coop, la cinématique se passe quand **tous** les joueurs ont maintenu
  (une pastille par joueur montre qui veut passer). La première fois qu'on lance le jeu, on ne peut pas passer
  l'ouverture avant le carton (elle explique l'histoire).
- **Bandes noires** (format cinéma) pendant les cinématiques ; aucune interface de jeu.
- Les répliques des cinématiques sont des **sous-titres** en bas, avec le nom de qui parle ; plus de bulles.
- Les plans sont **écrits en données** (`data/cinematiques/*.json` : plans, mouvements de caméra, répliques,
  attentes, sons), joués par un lecteur commun, pour qu'on puisse les retoucher sans toucher au code.

## Comment c'est construit

Fait au ticket #262 :

- `CutsceneData` (`scripts/cinematic/cutscene_data.gd`) : lit `data/cinematiques/<id>.json`, le met à plat (plans
  bout à bout, évènements à leur instant) et le vérifie (`validate`). Le format est décrit dans l'en-tête du fichier.
  Un plan dure sa `duree`, et au moins jusqu'à la fin de ses répliques (temps de lecture : 1 s + 0,055 s par lettre).
- `CutsceneCast` (`cutscene_cast.gd`) : les acteurs (voitures, tracteurs, camions, files de voitures avec leurs
  conducteurs, personnages assis dans une voiture) et les actions réutilisables : avancer, aller, regarder (le buste se
  tourne), expression, geste, émote, klaxon (son + onomatopée). Un véhicule hors du village (au-delà de 26 m) disparaît.
- `CutscenePlayer` (`cutscene_player.gd`) : joue les plans d'après le **temps de la cinématique**, sans tweens ni
  attentes : on peut sauter en avant (passer, `--cinematique-depuis=plan`) et retrouver exactement la même scène ; les
  évènements d'avant le saut se font sans bruit. Caméra : plans fixes, mouvements `de` → `a` avec une courbe,
  travellings qui suivent un acteur, caméra « à l'épaule » (`respire`). Voile pour les fondus (noir, papier).
  À la fin, les bandes sortent et la caméra rejoint en douceur celle du jeu (1,1 s), puis `finished`.
- L'écran : `CinemaBars` (bandes noires, 11 % de la hauteur chacune, 0,9 s pour entrer), `Subtitles` (dans la bande du
  bas, le nom de qui parle en jaune au-dessus de la réplique ; le prénom du joueur qui a ce rôle, sinon le nom du
  personnage), `SkipPrompt` (anneau, pastilles), `TitleCard` (cartons « lieu », « titre », « ellipse » ; le générique
  donne le prénom et les rôles de chaque joueur). L'interface du jeu et les notifications sont cachées par `main.gd`.
- `Cutscenes` (`cutscenes.gd`, nœud « Cinematiques ») : le régisseur réseau. L'hôte lance la cinématique (`playing`,
  synchronisé), chacun la joue chez lui ; chaque joueur qui a maintenu Échap envoie son vote à l'hôte ; quand tous ont
  voté, l'hôte compte un passage (`skips`) et chaque ordinateur saute à la **reprise** suivante (un plan marqué
  `reprise` : pour l'ouverture, le carton « Six semaines plus tard… »), ou à la fin. Les votes repartent de zéro.
- La première fois sur un ordinateur (`user://reglages.cfg`, section `histoire`), on ne peut pas passer avant la
  première reprise ; l'invite le dit.
- Sons : fabriqués par le code (`Sounds.named`, en attendant Q4) : klaxons, moteurs au ralenti, « boum » du carton,
  fanfare du titre, accord de l'ellipse, porte de la mairie.
- La partie scriptée (`--scenario`) joue les cinématiques 40 fois plus vite ; elle commence quand l'ouverture est finie.

### L'ouverture (`data/cinematiques/ouverture.json`, ~90 s)

| Plans | Ce qu'on voit |
|---|---|
| Le bouchon (~30 s) | Plan large de haut sur le carrefour dans la brume, carton « Bourg-les-Dossiers · Carrefour RD 12 / VC 3 · lundi 2 février 2026, 7 h 52 », un tracteur suivi de trois voitures se traîne sur la RD 12, klaxons ; téléobjectif sur la file d'en face, un conducteur qui râle ; travelling le long des conducteurs ; leur voiture arrive au bout de la file, une autre se colle derrière ; au STOP, un camion passe (« PÔÔÔN ! ») ; la file avance d'un mètre. |
| La voiture (~40 s) | Les sept répliques, un plan par réplique ; un plan du tracteur vu à travers le pare-brise ; un silence où tout le monde se tourne vers la secrétaire. |
| Le titre et le carton (~11 s) | Grue qui monte derrière la voiture, fondu ; le titre ; « Six semaines plus tard… », la phrase, le générique. |
| L'arrivée (~6 s) | Plan qui descend sur la mairie ; la porte ; les joueurs sortent sur le perron ; la main est rendue. |

### Le conseil municipal (`data/cinematiques/conseil.json`, ~30 s, ticket #288)

Quand le projet est posé sur la table du conseil, `Council.hold_vote` compte les voix puis lance la séance chez
tout le monde, avec le vote de chacun (`Cutscenes.start("conseil", vote)` : `params` part avec `playing`, dans le
même envoi). Chaque ordinateur construit la même cinématique d'après ce vote (`CouncilCutscene.build`, pur) :

| Plans | Ce qu'on voit |
|---|---|
| La salle | Plan large en vue en coupe, carton « Salle du conseil municipal · séance extraordinaire », la salle murmure |
| La séance | Coup de marteau ; le maire (le joueur) : « La séance est ouverte. » ; Jean-Pierre demande le vote à main levée |
| Pour, contre, abstention | « Qui est pour ? » : les élus puis chaque conseiller qui a voté pour lèvent la main **un par un**, de plus en plus lentement (le suspense) ; contre : Jean-Pierre lève les deux bras ; on s'abstient en haussant les épaules (plan seulement s'il y a des abstentions) |
| Le résultat | Gérard recompte « avec les doigts », puis annonce les voix ; **adopté** : applaudissements, Jean-Pierre râle, le maire annonce la suite ; **rejeté** : Jean-Pierre applaudit tout seul, le maire promet de revenir (le projet s'envole de la table, on peut revenir convaincre) |

- Les conseillers sont des **acteurs** à la ressemblance des habitants (`"pnj"` : `data/habitants.json`) ; les vrais
  PNJ se cachent le temps de la scène (les emplois du temps les laissent cachés) et reviennent après.
- Gestes ajoutés aux personnages : `lever_main`, `lever_deux_mains`, `hausser`. Sons fabriqués : `marteau`,
  `applaudissements`, `murmure`. La musique du conseil joue pendant la séance (`"musique"` du fichier).
- On peut passer : la première reprise est au début, la suivante au résultat (on ne rate jamais le résultat).
- L'heure s'arrête pendant la séance et repart après.

## Tests

- Chaque fichier de cinématique se lit sans erreur, tous les acteurs et sons existent (`tests/test_cinematic.gd`).
- Le lecteur respecte les durées ; l'ouverture se joue jusqu'au bout (sept sous-titres, bandes, brouillard, retour de
  la caméra du jeu) ; on passe seul ; la première fois, pas avant le carton ; à deux, seulement quand les deux ont
  maintenu.
- La partie scriptée joue les cinématiques en accéléré.
- Captures : un plan de chaque cinématique, le carton, l'arrivée.
- Le conseil (`tests/test_conseil_scene.gd`) : la cinématique se lit sans erreur adoptée comme rejetée ; la fin suit
  le résultat ; les mains levées sont exactement celles du vote, dans l'ordre, de plus en plus espacées ; le plan
  attend la dernière main ; jouée jusqu'au bout, elle annonce les vraies voix et rend la caméra ; le vote la lance.
