# Système · La nouvelle image

> Chantier Q5a (décision de l'auteur du 03/12/2026, ticket #302 et suivants). L'auteur trouvait que l'image ne
> rendait pas hommage aux systèmes : personnages trop simples, décor vide ou plat, un air de « jeu web ». Après des
> maquettes (`docs/da/maquettes/`, script `tools/da/maquettes.py`), il a choisi **les grosses têtes** dans un rendu
> **réaliste et doux**, en **village du Nord chaleureux** (« notre patte » : la charte `../direction-artistique.md` fait
> autorité sur l'image ; le mot « pâte à modeler » venait d'un malentendu, corrigé le 04/12/2026). Placé après #286 et **avant Q5b** : on anime les
> nouveaux personnages, pas les anciens.

## La cible

Les images de référence sont `docs/da/maquettes/place_grosses_tetes.png` (vue de jeu),
`rapproche_grosses_tetes.png` (plan de dialogue) et `personnages.png` (planche ; la colonne de droite fait foi).
Une capture du jeu se juge **à côté de la maquette** : même lecture des volumes, même chaleur, même densité.

| Sujet | Ce qu'on veut | Ce qu'on ne veut plus |
|---|---|---|
| Personnages | Grosse tête (≈ 40 % de la hauteur, 1,3 m en tout), corps court et rond, volumes **fondus** (une pièce, pas des cubes collés) ; nez, oreilles, sourcils de caricature ; un signe par rôle (écharpe, lunettes et dossier, casquette, cabas) | Des blocs empilés, des visages plats |
| Visages | Yeux en volume (blanc, pupille), sourcils et moustaches en relief ; les expressions jouent sur les sourcils, les paupières et la bouche (#297) | Un visage peint qui ne bouge pas |
| Matière | Réaliste et douce : couleur franche, rugosité forte, peu de reflets, un peu de transluscence sur la peau ; un nom de matière par surface, les matières répétitives calculées dans l'espace du monde (charte, 3.5) | Le plastique lisse, l'aplat uniforme |
| Architecture | Brique rouge-brun à joints clairs, chaînages et encadrements de pierre, ardoise et tuile mécanique, portes peintes (vert, bleu, rouge) ; la mairie à **beffroi flamand** (tourelles, bulbe, lanternon, horloge) | Des murs d'une seule couleur, des boîtes |
| Végétation | Tilleuls taillés : houppier de touffes bosselées, branches visibles | Les boules lisses |
| Vie du décor | Fanions entre les arbres, pigeons, terrasse de l'estaminet, vélo, camionnette, panneaux et affiches drôles | Une place vide |
| Lumière | Fin d'après-midi dorée, soleil rasant, ombres longues et douces, ciel du Nord avec nuages ; occlusion au pied des murs | La lumière neutre de midi, le ciel blanc |

## Les proportions (le monde à la taille des grosses têtes)

Les personnages passent de 1,4 m à 1,3 m, mais la tête grossit et les bras raccourcissent : **les objets se
règlent sur la main et sur le regard**, dans une table unique (`scripts/core/proportions.gd`), lue par le kit et
par le jeu.

| Cote | Valeur visée | Pourquoi |
|---|---|---|
| Hauteur d'un personnage | 1,30 m (tête 0,51 m) | Lisible de loin, drôle de près |
| Main (bras le long du corps) | 0,45 m du sol | Ce qu'on porte, ce qu'on tamponne |
| Plateau de table, guichet | 0,55 m | La pile posée reste sous le menton |
| Assise de chaise, banc | 0,30 m | Les pieds touchent le sol |
| Porte | 1,9 m × 0,95 m | La tête passe avec de la marge, la porte reste « une porte » |
| Marche | 0,12 m | On ne la voit pas comme un mur |
| Feuille, dossier tenu | ×1,2 | La pile reste lisible dans les bras |

### Comment c'est construit (#312)

- **Une table, une seule** : `scripts/core/proportions.gd` (une constante par ligne). Le kit la relit telle quelle
  (`COTES` dans `tools/kit/kit.py`) ; le jeu l'emploie partout où une cote de meuble, de porte ou de personnage
  apparaissait. En plus du tableau : `CABINET_TOP` (meuble bas, casier, boîte aux lettres : 0,66 m),
  `DOUBLE_DOOR_WIDTH` (mairie, église : 1,9 m ; maisons et commerces : une porte simple), `BODY_RADIUS`.
- **Le personnage actuel** est déjà mis aux cotes, en attendant le générateur (#313) : sa hauteur et sa tête se
  déduisent de la table (`PersonModel.SCALE`, `HEAD_SCALE`), les bras raccourcissent pour que la main tombe à 0,45 m.
  La pile se tient bras tendus, posée par son bord arrière sur les mains, devant le visage.
- **Les meubles à plateau** se construisent par `Village._desk()` : collision, modèle du kit et surface de pose à la
  même cote ; chaque meuble est rangé dans le groupe `meubles` avec sa cote (`plateau` ou `assise`).
- **Les objets de départ** (`data/objets.json`) n'ont plus de hauteur : `[x, z]` et leur rang dans une pile ; ils se
  posent sur la surface sous eux (`Village.surface_top`).

## Comment on fabrique

- **Personnages** : la fabrique des planches (`tools/da/tete.py`), exportée en glTF par le kit
  (`tools/kit/personnages_jeu.py`) avec des **os simples** (bassin, buste, tête, bras, avant-bras, jambes) pour
  l'animation procédurale de Q5b. Un modèle par rôle et par habitant, en données
  (`data/apparences.json` : couleurs, coiffure, nez, ventre, signe).
- **Matières** : `scripts/core/painted.gd` gagne les matières des personnages (peau, tissu, cheveux), la brique à joints,
  l'ardoise, le pavé ; une seule bibliothèque, réglée en qualité (`05-image.md`).
- **Décor** : la place refaite autour de la mairie à beffroi ; les maisons du kit reçoivent briques, chaînages et
  encadrements ; tilleuls refaits ; petits objets de vie.
- **Lumière** : un réglage « fin d'après-midi » de référence dans la lumière par heure, nuages dans le ciel,
  occlusion ambiante.

### Décisions de l'auteur (07/12/2026)

- **Personnages** : la fabrique validée sur les planches (`14-fabrique-des-personnages.md`, `tools/da/tete.py`)
  remplace les métaballes ; le générateur du jeu la reprend telle quelle (une seule surface pour la tête, rien ne
  flotte), avec les os simples ci-dessus.
- **Habitants dessinés un à un** : chaque habitant nommé a son apparence choisie à la main dans
  `data/apparences.json`, accordée à son caractère ; seuls les figurants anonymes sont tirés au hasard (graine fixe :
  la même tête d'une partie à l'autre). Les douze des planches (`da/planches/`) tels quels ; **Brigitte** reprend
  l'apparence du rôle de secrétaire ; **M. Dubéton**, le patron de chantier (grand ventre, visage rougeaud, grosse
  moustache, gilet orange fluo sur chemise à carreaux, casque jaune sous le bras, crayon sur l'oreille) ; les deux
  conseillers sans lubie sont des figurants tirés au hasard.
- **Expressions** : neutre, content, fâché, étonné, endormi, plus **gêné** (sourire crispé, sourcils relevés au
  milieu) et **méfiant** (un sourcil levé, yeux plissés).
- **Bâtiments « vécus », chaleureux** (ils étaient trop propres sur les maquettes) : briques irrégulières, joints
  inégaux, peinture des portes un peu passée, traces de pluie sous les fenêtres, mousse au pied des murs, gouttières
  légèrement tordues, affiches à moitié décollées. Un village habité et entretenu, pas abîmé (ni fissures ni
  rafistolages).
- **Ordre** : les personnages d'abord (étapes 2 à 4), puis les matières, la mairie et le village, puis la lumière.

### Comment c'est construit (#313, #314)

- **L'export** : `tools/godot.sh kit personnages_jeu` (`tools/kit/personnages_jeu.py`) construit chaque apparence de
  `data/apparences.json` par la fabrique des planches, en pose de repos et sans objet en main (le jeu pose les objets
  dans les mains ; les signes portés restent : écharpe, gilet, badge), allège le maillage (6 000 faces pour la tête et
  ce qui la coiffe, 5 000 pour le corps, environ 18 000 avec les petites pièces), cuit les couleurs lues dans un
  attribut (bouche, bandes de l'écharpe et du gilet) en une matière par couleur, et exporte
  `assets/personnages/<id>.glb` avec son squelette : racine, buste, tete, bras, avant_bras, main (sans poids : là où
  l'on tient un objet), cuisse, tibia, à gauche (g) et à droite (d).
- **Les poids** : chaque sommet du corps va à l'os dont il est le plus près **en proportion de l'épaisseur du
  membre** (un sommet du flanc reste au buste même si le bras le frôle), avec un fondu aux articulations ; la tête et
  tout ce qui la coiffe vont à l'os de la tête d'un bloc ; une petite pièce à part (chaussure, bouton) suit d'un bloc
  l'os le plus proche de son centre.
- **Dans le jeu** (`PersonRig`) : `PersonModel` garde ses pivots et toute son animation (marcher, porter, s'asseoir,
  gestes, chute) ; chaque image, chaque os suit son pivot comme s'il y était attaché (le mouvement du pivot depuis le
  repos, dans le repère du personnage, s'applique à l'os depuis son repos). L'ancien modèle à cubes reste en place,
  invisible. L'apparence : celle demandée (`look`), sinon celle de l'habitant (Brigitte : la secrétaire), sinon celle
  du rôle. La couleur de tenue choisie au salon teint le haut. Les conseillers sans lubie sont des figurants tirés
  dans un type de la fabrique, graine fixe.
- **Tests** (`tests/test_person_rig.gd`) : chaque rôle et chaque habitant a son modèle ; plus aucun cube visible ; la
  main suit le bras levé, du bon côté ; debout, les pieds au sol et la hauteur de la table.
- **Les visages (#315)** : chaque personnage porte ses neuf visages (neutre, content, fâché, étonné, endormi, gêné,
  méfiant, ennuyé, ébloui), faits par la même fabrique (`tools/da/tete.py` : bouche, sourcils, paupières) ; seules les
  pièces qui changent sont en double (peau du visage, sourcils, moustache, barbe, paupières, pupilles ; endormi n'a
  pas de pupilles, elles dépassaient de la paupière fermée). Dans le fichier, une pièce s'appelle
  `<pièce>__<visage>__<n>`. `PersonRig.set_face` montre le visage d'une expression du jeu (les anciens noms y mènent :
  énervé → fâché, panique → étonné, fier → content) ; **il change pendant un clignement**, jamais d'un coup. Chacun
  cligne aussi tout seul, au hasard toutes les 2,5 à 6 s (respiration et clignements : `12-personnages-vivants.md`).
  Tests : les neuf visages, un seul à la fois, le bon après le clignement.

### Comment c'est construit (#316)

- **Les matières** (`Matters`, `scripts/core/matters.gd`) : peau (un peu translucide, grain fin), tissu (mat, une
  trame en relief), cheveux (mèches, reflet étiré), lisse (chaussures, yeux), brique (rouge-brun, joints clairs en
  creux, briques irrégulières aux teintes qui varient), ardoise et tuile (rangs de plaques qui se chevauchent ; les
  côtes de la tuile mécanique), pavé. Toutes générées par le code (cartes de couleur et de relief, raccordables,
  projetées en triplanaire), partagées par matière et couleur. En qualité « bas » : ni relief ni translucidité (prises
  au chargement de la matière : un changement de qualité vaut à la partie suivante).
- **Personnages** : chaque pièce prend sa matière d'après le nom de sa matière dans le fichier de la fabrique
  (`PersonRig.matter_of` : peau_, tissu_, cheveux_, lisse_ ; l'intérieur de la bouche garde sa couleur).
- **Kit** : une couleur du kit peut nommer sa matière (`"a0533c:brique"` dans `tools/kit/*.py` → « c_a0533c_brique »
  → `Models.paint`). Les six maisons sont en brique, toits en tuile ou en ardoise ; la mairie et le reste du village
  suivent (#317, #318), avec le vécu (pluie, mousse au pied des murs).
- **Tests** (`tests/test_matters.gd`) : la brique a des joints clairs en creux et des teintes qui varient ; chaque
  matière existe et suit la qualité ; les pièces des personnages prennent la bonne matière.


### La mairie à beffroi et la Grand-Place (ticket #317)

- **La mairie** (`tools/kit/batiments.py`) : brique du Nord à joints clairs dehors, enduit clair dedans (la vue en
  coupe montre des murs clairs) ; chaînages, encadrements de fenêtres à clé, piliers à bossages, cordon et linteau en
  pierre blanche ; imposte bleue au-dessus de la porte ; toit d'ardoise, fronton de pierre à œil-de-bœuf.
- **Le beffroi** (pièce « beffroi » du toit : il se soulève avec lui quand on entre) : tour de brique sur le faîtage,
  chaînes d'angle et cordons de pierre, l'horloge face à la place, l'abat-son (deux baies à lames par face), quatre
  tourelles en encorbellement coiffées d'ardoise, le tambour, le bulbe d'ardoise, le lanternon à colonnettes et sa
  cloche dorée, un petit bulbe, la flèche, la boule et la girouette. Sommet vers 12 m (le clocher de l'église : 10 m).
  Hors du contrôle géométrique du décor (planté dans le toit exprès ; son enveloppe convexe coûtait des minutes).
- **La place** (`GrandPlace`, `scripts/world/grand_place.gd`) : les pavés (matière « pave », fixe dans le monde) ;
  quatre guirlandes de fanions, de la façade aux lampadaires et à l'arbre de l'ouest, toujours à plus de 1,9 m (on
  passe dessous), qui se balancent au vent chacune à son rythme ; un lampadaire de plus, en pendant de celui de
  l'ouest ; un vélo garé contre le lampadaire des panneaux ; les affiches drôles sur les feuilles des panneaux
  d'affichage et l'ardoise de l'estaminet (le café-tabac) devant sa terrasse, textes dans `data/affiches.json`.
- **Les pigeons** (`Pigeons`, `scripts/world/pigeons.gd`) : sept, posés sur les pavés ; ils marchent en hochant la
  tête et picorent. Un joueur ou un habitant à moins de 1,4 m : il s'envole, ses voisins avec lui, chacun un peu
  après (une volée) ; ils se perchent (faîtage de la mairie, toit des panneaux, corniche du monument), puis
  redescendent en vol plané là où personne ne se tient. Décor local à chaque ordinateur, sans collision, graine fixe.
- **Capture de référence** : `01b-grand-place`, au cadrage de `place_grosses_tetes.png` (option `--vue` : une caméra
  fixe, à hauteur d'homme).
- **Tests** (`tests/test_grand_place.gd`) : le beffroi domine la place ; on passe sous les fanions ; les pigeons
  s'envolent en volée quand on approche et redescendent tous sur les pavés, hors des obstacles ; chaque affiche a son
  titre et son texte.

### Les maisons, les tilleuls et le reste du village (ticket #318)

Consigne de l'auteur (08/12) : « voir très grand », un rendu de très grande qualité. Ce qui manque aujourd'hui : des
murs d'une seule couleur (église, boulangerie, café, préau), des arbres en boules lisses, des maisons basses à
fenêtres en arche qui ne disent pas « Nord », un sol et des routes en aplat, et un monde qui s'arrête au bord d'un
disque. L'auteur (08/12) compare la maquette `place_grosses_tetes.png` à une capture du jeu : **la maquette est la
cible**, pour sa lumière et ses couleurs (neutres, ciel gris-bleu, verts sourds, seule la brique est chaude ; le jeu
est noyé sous un voile jaune, son herbe trop saturée, ses contrastes mous), pour ses fronts bâtis continus de deux ou
trois niveaux (brique et enduit crème mêlés, fenêtres à petits bois) et pour ses matières fines partout. Six
chantiers, dans cet ordre :

0. **L'étalonnage** (une première passe avant #319, pour juger les matières sous la bonne lumière) : lumière du
   soleil et du ciel plus neutres, saturation et teinte de l'herbe et des feuillages ramenées vers la maquette,
   contraste et tonemapping (ACES) de la maquette ; l'heure dorée reste une teinte, pas un filtre.

1. **Le vécu, dans la matière** (un système, pas des pièces collées) : les matières du bâti (brique, pierre, enduit,
   bois peint, ardoise, tuile) passent par un seul shader, `assets/shaders/bati.gdshader`, en triplanaire dans le
   monde. Il ajoute partout, sans rien modeler : l'humidité et la **mousse au pied des murs** (bande irrégulière de
   0 à 0,5 m, verdâtre tout en bas), des **coulures de pluie** légères (traînées verticales, plus marquées sous les
   corniches et les appuis : on les lit dans la hauteur de la pièce), et **une variation par bâtiment** (teinte et
   usure, selon un hasard tiré de sa position : pas d'effet copier-coller). En qualité « bas » : la matière simple,
   sans relief ni vécu. Nouvelles matières : `pierre` (blocs clairs, grain), `enduit` (crépi fin), `bois` (planches
   peintes, un peu passées), `verre` (vitre sombre, reflet du ciel, rideau derrière), `zinc` (gouttières), `enrobe`
   (routes : granulats, raccords, usure au milieu des voies), `terre` (labours).
2. **Les maisons de ville du Nord** (`tools/kit/maisons.py`, refait) : un rez-de-chaussée et un étage (murs de
   3,7 m ; la porte reste celle de la table des cotes), brique à joints clairs ou enduit crème (comme la maquette)
   sur un soubassement de pierre ;
   **fenêtres à petits bois** (châssis blanc, appui et linteau de pierre à clé) au lieu des arches ; frise de briques
   en dents de scie sous la corniche ; **porte peinte** (vert, bleu, rouge, jamais la même que la voisine) avec son
   imposte vitrée, son numéro, sa sonnette et une marche usée ; **gouttière et descente en zinc** (un coude un peu de
   travers) ; soupirail grillagé ; toit de tuile ou d'ardoise, cheminée de brique et ses mitrons, lucarne sur
   certaines. Chaque maison raconte son habitant (charte 3.12) : linge, vélo, chaise, chat sur un rebord, pots. Le
   détail de chaque maison est en données en tête du script (`HOUSES`), une ligne par maison. Le chat de Mme Clocher
   monte avec le faîtage (`data/quetes/chat_monique.json`).
3. **Les tilleuls taillés** (`tools/kit/nature.py`, refait) : un générateur d'arbre (graine fixe) : tronc à
   l'écorce noueuse qui se divise en **branches visibles**, chacune portant une **touffe bosselée** (un volume déformé
   par un bruit, jamais une sphère lisse) ; le feuillage (`feuillage.gdshader`) gagne un relief de feuilles, une
   ombre au cœur du houppier (couleur des sommets) et la lumière qui passe à travers en contre-jour. Le buisson, les
   haies et l'arbre fruitier suivent la même méthode.
4. **Le reste du village au même niveau** (`tools/kit/batiments.py`, même langue que les maisons : il en reprend la
   fenêtre à guillotine et les ancres) : **l'église** en brique, chaînes, encadrements et portail de pierre blanche
   (archivolte, tympan, colonnettes), contreforts à larmiers, fenêtres hautes à vitrail au plomb, rosace à rayons,
   soubassement et parvis de pierre bleue, battants de chêne à pentures, ardoise ; **le clocher** en brique, l'abat-son
   et l'horloge sur ses quatre faces, la flèche d'ardoise octogonale et ses lucarnes, le coq doré ; **la boulangerie**
   (brique, devanture bordeaux) et **l'estaminet** (enduit crème à chaînes de brique, devanture vert bouteille) :
   pilastres, soubassements à panneaux, vitrines à imposte et petits bois, pains en vitrine ou brise-bise sur leur
   tringle de laiton, stores rayés à lambrequin festonné, enseigne à filet de laiton, gouttières et descentes de zinc,
   souches de cheminée ; dedans, l'enduit clair (vue en coupe) ; **la salle des fêtes** (murets de brique, couvertine
   de pierre bleue, poteaux de chêne sur dés, sol pavé, fronton peint, lampions de tissu sur leur fil) ; **la
   cabane** (bardage de planches, bandeau bleu, tuile). Les routes du village sont en enrobé, comme celles des champs
   (`Countryside.ASPHALT`) ; les pointillés restent.
5. **Les champs, jusqu'à l'horizon** (`Countryside`, `scripts/world/countryside.gd`) : le village n'est plus un
   disque posé dans le vide. Autour, la campagne du Nord en damier : labours, blé, betteraves en rangs, prairies,
   séparés par des haies et des rangées de peupliers ; une ferme en brique, un clocher lointain, un terril à
   l'horizon. Hors de portée du joueur (le bord du monde ne bouge pas), peu coûteux (instances multiples, pas de
   collision, densité réglée par la qualité).

Tests d'expérience : aucun mur visible d'une seule couleur (chaque surface du bâti porte une matière) ; aucune
« boule lisse » (chaque touffe de feuillage est déformée) ; deux maisons voisines n'ont pas la même porte ; au moins
quatre détails par façade de maison (charte 3.4) ; le sol ne s'arrête pas avant l'horizon dans la vue de jeu.
Captures : deux rues, la place, les champs depuis le bord du village (`--vue`), regardées à côté de la maquette.

**La passe finale, à côté de la maquette (08/12).**
- **Briques plus fines** : environ 13 rangs par mètre (`Matters.SCALE["brique"]` = 1,65), comme la maquette.
  Sur un modèle mis à l'échelle, la matière suit l'échelle de l'objet (`obj_scale` dans `bati.gdshader`).
- **Vitres claires** qui reflètent le ciel (`verre` : bleu-gris, très lisse, à demi métallique), au lieu de trous
  sombres.
- **Brume de beau temps allégée** (`Ambiance` : densité 0,002, peu sur le ciel) : les champs ne sont plus délavés.
- **Enseignes en lettres dorées** ombrées, posées sur le bandeau de bois du kit, au lieu d'une affiche de papier.
- **Une vitrine de boulangerie qui se lit** : panier d'osier, baguettes grignées, miches, croissants.
- **Une vigne grimpante** au coin de deux maisons : feuilles à trois lobes en trois verts, plus dense en bas, jamais
  sur une fenêtre.
- **Des houppiers en chou-fleur** : chaque bouquet est assez subdivisé pour que sa silhouette reste ronde de près.
  Son relief ne descend pas sous la maille, sinon des facettes apparaissent. Chaque sommet garde son ombre de
  houppier, calculée dans le kit (couleur de sommet `ao`, lue par `feuillage.gdshader`) : sombre au cœur et
  dessous, claire au bord.

## Les étapes (un ticket chacune)

1. Les proportions : la table, les cotes du mobilier et des portes, le test.
2. Le générateur de personnages et les quatre rôles, avec leur planche.
3. Les habitants (données d'apparence) et le remplacement dans le jeu (réseau, porter, s'asseoir inchangés).
4. Les visages en volume et leurs expressions de base.
5. Les matières : peau, tissu, cheveux, brique, ardoise, pavé.
6. La mairie à beffroi et la Grand-Place (fanions, terrasse, pigeons posés).
7. Les maisons, les tilleuls et le reste du village.
8. (Fait, #319 : `05-image.md`, la lumière de référence et le banc de mesure.) La lumière de référence, les nuages,
   l'occlusion ; vérification des performances (60 i/s en « haut » sur la
   RX 5600 XT, 30 i/s en « bas » sur le Zenbook).

## Tests

- **Proportions** : chaque meuble et chaque porte respecte la table ; un personnage passe toutes les portes ; les
  mains tombent sur les objets qu'on prend.
- **Personnages** : la planche de chaque rôle (4 angles) ; aucun volume qui traverse un autre ; la tête reste dans
  le cadre de la caméra de jeu à toutes les distances.
- **Image** : captures du jeu aux cadrages des maquettes, regardées à côté de la référence ; audit d'interface
  inchangé.
- **Performance** : temps d'image mesuré sur la place la plus chargée, en « haut » et en « bas ».
