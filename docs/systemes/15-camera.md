# 15 · La caméra vivante

> Ticket #347, chantier Q5a. Demande et décisions de l'auteur du 08/12/2026 : « que la caméra soit vivante, que ce ne
> soit pas juste un point fixe : en fonction des interactions elle change de point de vue ; par défaut plutôt haut ».

## Ce que vit le joueur

- **Par défaut, haut** : la caméra suit son personnage de derrière et d'en haut (6 m de haut, 7,5 m en arrière : on
  voit la place, les autres joueurs et ce qui se passe autour ; les grosses têtes restent lisibles). La molette
  l'approche ou l'éloigne, entre deux bornes (×0,7 à ×1,3) ; le réglage est retenu.
- **Elle vit** : elle ne change jamais de plan d'un coup. Elle **glisse** d'un cadrage à l'autre, sans coupure, et
  rend toujours la main tout de suite : tourner la caméra (souris, stick) marche à tout instant.
- **Les cadrages**, du plus fort au plus faible (le plus fort l'emporte ; quand il cesse, on revient au suivant) :

| Situation | Cadrage | Entrée / sortie |
|---|---|---|
| **Dans un bâtiment** (vue en coupe) | Plus haut et plus près, au-dessus des murs abaissés (5,8 m, 5,4 m) | comme avant |
| **Petite scène** (tendre, se pencher pour prendre ou poser, enfoncer un tract, tamponner, signer) | Un léger rapprochement sur les mains et le visage : −25 % de distance, un peu plus bas, le regard sur les mains | 0,35 s pour venir, 0,9 s pour repartir |
| **Conversation** (le joueur parle à un habitant) | Plus bas et plus près, **de biais** : la caméra se place sur le côté pour cadrer les deux visages, le regard entre les deux | 0,8 s ; on remonte à la fin |
| **Arrivée dans un lieu** (la Grand-Place, le chantier, l'église, la boulangerie, le café, la salle des fêtes, la cabane de TP Dubéton) | Elle s'élargit un instant (plus haut, plus loin, le regard un peu vers le lieu) pour le montrer, puis revient | 2,4 s en tout, une fois par lieu et par minute |
| **Allure** | En courant elle recule un peu (+10 %) ; immobile plus de 2 s, elle se rapproche doucement (−10 %, un peu plus bas) ; elle se penche vers où l'on va (le regard en avant, jusqu'à 1 m) | lissé, en continu |
| **Toujours** | Une respiration légère (quelques centimètres, lente) | — |

- **Ce qu'elle ne fait jamais** : passer sous un toit ou dans un mur (les masques existants cachent arbres, maisons
  et préau qui se mettent entre elle et le joueur) ; bouger plus vite qu'un seuil (une transition se sent, elle ne
  saute pas) ; voler la main au joueur (le biais de conversation s'ajoute à l'angle choisi par le joueur, il ne
  l'impose pas ; s'il tourne la caméra pendant la conversation, le biais s'efface).
- **En coop**, chaque joueur a sa caméra (rien sur le réseau). Les cinématiques gardent la leur
  (`08-mise-en-scene.md`) et rendent la main en douceur.
- **La charte** (`direction-artistique.md`, 3.9) : les petites scènes se jouent « sans changement de caméra » ; c'est
  toujours vrai : pas de coupure, pas de nouveau plan, seulement ce glissement léger.

## Comment c'est fait

- **`CameraShots`** (`scripts/player/camera_shots.gd`) : le calcul pur. À partir du contexte du joueur local
  (`{dedans, scene, interlocuteur, arrivee, lieu, vitesse, immobile, direction, zoom, yaw, tourne}`), il donne le cadrage voulu :
  `{hauteur, distance, regard (point visé, relatif au joueur), biais (angle ajouté), temps (de transition)}`.
  Testé sans scène.
- **`CameraRig`** (`scripts/player/camera_rig.gd`) : lit le contexte à chaque image (le joueur suivi, l'écran de
  conversation, le geste en cours, le lieu), demande le cadrage et le rejoint par une approche exponentielle (`approach`),
  la vitesse de chaque grandeur bornée. La secousse (`Feel.shake`) s'ajoute par-dessus, comme avant.
- **Les lieux** : `data/lieux.json` (nom, centre, rayon) ; on « arrive » quand on entre dans un rayon après en être
  sorti depuis plus d'une minute.
- **La molette** : rien pendant une visée (la molette y dose la force du lancer), ni sur un écran ouvert.

## Tests

- `tests/test_camera_shots.gd` : par défaut plus haute qu'avant ; la conversation est plus basse, plus proche et de
  biais, et ses deux visages tiennent à l'écran ; la petite scène se rapproche sans changer de côté ; l'arrivée
  s'élargit puis revient ; la course recule, l'immobilité rapproche ; le cadrage le plus fort l'emporte.
- La caméra ne bouge jamais plus vite que son seuil : on simule une conversation qui commence et finit, aucun pas ne
  dépasse la vitesse permise.
- Captures : `01-place` (la hauteur par défaut), `110-camera-conversation`.
