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

- **Personnages** : un générateur dans le kit Blender (`tools/kit/personnages.py`), à partir des volumes des
  maquettes (métaballes), **converti en maillage** et exporté en glTF avec des **os simples** (bassin, buste, tête,
  bras, avant-bras, jambes) pour l'animation procédurale de Q5b. Un modèle par rôle et par habitant, en données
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

## Les étapes (un ticket chacune)

1. Les proportions : la table, les cotes du mobilier et des portes, le test.
2. Le générateur de personnages et les quatre rôles, avec leur planche.
3. Les habitants (données d'apparence) et le remplacement dans le jeu (réseau, porter, s'asseoir inchangés).
4. Les visages en volume et leurs expressions de base.
5. Les matières : peau, tissu, cheveux, brique, ardoise, pavé.
6. La mairie à beffroi et la Grand-Place (fanions, terrasse, pigeons posés).
7. Les maisons, les tilleuls et le reste du village.
8. La lumière de référence, les nuages, l'occlusion ; vérification des performances (60 i/s en « haut » sur la
   RX 5600 XT, 30 i/s en « bas » sur le Zenbook).

## Tests

- **Proportions** : chaque meuble et chaque porte respecte la table ; un personnage passe toutes les portes ; les
  mains tombent sur les objets qu'on prend.
- **Personnages** : la planche de chaque rôle (4 angles) ; aucun volume qui traverse un autre ; la tête reste dans
  le cadre de la caméra de jeu à toutes les distances.
- **Image** : captures du jeu aux cadrages des maquettes, regardées à côté de la référence ; audit d'interface
  inchangé.
- **Performance** : temps d'image mesuré sur la place la plus chargée, en « haut » et en « bas ».
