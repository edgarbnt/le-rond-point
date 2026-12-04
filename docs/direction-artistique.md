# Direction artistique · Notre patte

> **Charte de l'image, version 2 (04/12/2026, ticket #331).** Ce document dit *à quoi ressemble* le jeu, comme le
> [GDD](gdd.md) dit *ce qu'il est*. Il fait autorité sur l'image : modèles, matières, couleurs, lumière, mise en scène,
> interface. Seul le GDD l'emporte sur lui. Chaque nouveau modèle, chaque nouvel écran se juge à ses règles.
> Version 1 (24/11/2026, cubes et visages peints) : remplacée par la nouvelle image (`systemes/13-nouvelle-image.md`).

## 1. Notre patte en une phrase

**Un village du Nord chaleureux, peuplé de grosses têtes caricaturales, rendu de façon réaliste et douce dans une
lumière de fin d'après-midi, où chaque geste est joué comme une petite scène et où l'administration inventée se lit
partout dans le décor.**

« Patte » veut dire notre main, notre identité. Ce n'est pas un rendu « pâte à modeler » (malentendu corrigé le
04/12/2026).

## 2. Les références et comment juger

| Image | Ce qu'elle fixe |
|---|---|
| `da/maquettes/place_grosses_tetes.png` | La vue de jeu : la Grand-Place, la mairie à beffroi, la densité du décor, la lumière |
| `da/maquettes/rapproche_grosses_tetes.png` | Le plan rapproché : les visages, les matières, l'échelle des personnages devant les façades |
| `da/maquettes/personnages.png` (colonne de droite) | Les quatre rôles et leurs signes |

**Juger une image** : on la pose à côté de la référence au même cadrage. On regarde, dans l'ordre :
1. la silhouette (lisible en ombre chinoise ?) ;
2. les volumes (doux, pleins, sans arête vive ?) ;
3. la chaleur (couleurs et lumière dans la plage de la charte ?) ;
4. la densité (autant de choses à regarder ?) ;
5. l'humour (un détail fait-il sourire ?).

Une image qui perd sur un de ces points n'est pas finie.

## 3. Les règles

Chaque règle a sa vérification. « Test » renvoie à un test automatique ; « planche » à une image regardée par Claude
puis par l'auteur.

### 3.1 Formes : des volumes doux

| Règle | Vérification |
|---|---|
| Aucune arête vive : tout est arrondi (biseau d'au moins 1 cm sur un petit objet, 2 cm sur un meuble, 3 cm sur une façade) | Test du kit : angle et rayon des arêtes |
| Des formes généreuses et lisibles : un objet se reconnaît à sa silhouette, à 10 m | Planche en ombre chinoise |
| Une pièce, pas des blocs collés : les volumes d'un personnage ou d'un meuble se fondent | Test du kit : maillage fermé, sans volume qui en traverse un autre |
| Rien de parfaitement droit dans le vieux bâti : une légère irrégularité (corniche, pavés, tuiles), tirée d'un hasard fixé | Planche |

### 3.2 Proportions

Une seule table (`scripts/core/proportions.gd`, ticket #312) pour le jeu et le kit : personnage de 1,30 m, tête de
0,51 m, main à 0,45 m, table à 0,55 m, porte de 1,9 m. Aucune cote ailleurs. Vérification : `test_proportions`.

### 3.3 Personnages

| Règle | Vérification |
|---|---|
| Grosse tête (≈ 40 % de la hauteur), corps court et rond | Test du générateur |
| Caricature : gros nez, oreilles, sourcils et moustaches en relief, yeux ronds en volume (blanc et pupille) | Planche des visages |
| Un signe par rôle, visible de loin : écharpe tricolore (maire), badge et lunettes (adjoint), dossier et lunettes (secrétaire), gilet orange et casquette (agent) | Planche des rôles, 4 angles |
| Chaque habitant est différent (coiffure, nez, ventre, couleurs), décrit en données (`data/apparences.json`) | Test : deux habitants n'ont jamais la même apparence |
| Le visage joue : sourcils, paupières et bouche disent l'humeur | Planche des expressions |

### 3.4 Architecture : le village du Nord

| Règle | Vérification |
|---|---|
| Brique rouge-brun à joints clairs ; chaînages d'angle et encadrements en pierre claire ; ardoise ou tuile mécanique | Planche des façades |
| Portes peintes de couleur franche (vert, bleu, rouge), une par maison | Test : deux maisons voisines n'ont pas la même porte |
| La mairie à beffroi flamand (tourelles, bulbe, lanternon, horloge) : le repère du village, visible de partout | Capture de la place |
| Chaque façade a ses détails : gouttière, appui de fenêtre, jardinière, plaque, numéro, soupirail | Test : au moins 4 détails par façade de maison |

### 3.5 Matières : réalistes et douces

| Règle | Vérification |
|---|---|
| Les modèles ne portent ni couleur ni texture, seulement un **nom de matière** (`brique`, `pierre`, `ardoise`, `pave`, `bois_peint`, `peau`, `tissu`, `cheveux`, `metal`, `verre`, `papier`…) ; Godot habille d'après ce nom, avec une seule bibliothèque (`scripts/core/painted.gd`) | Test : chaque surface de chaque modèle a un nom connu |
| Les matières répétitives (brique, pavé, ardoise, tuile) sont calculées dans l'espace du monde : pas de couture, pas d'étirement, une brique fait la même taille partout | Test : densité constante sur deux murs de tailles différentes |
| Rendu réaliste mais doux : forte rugosité, peu de reflets ; la peau laisse passer un peu de lumière | Planche sous la lumière de référence |
| Chaque instance varie un peu (teinte, usure), selon un hasard fixé par sa position | Planche : pas d'effet copier-coller sur une rangée |
| Le bas des murs est un peu plus sombre et vécu ; ombre de contact au pied des murs et sous les meubles | Planche |
| Usure : **un peu vécu**, jamais délabré (décision de l'auteur, 04/12/2026) : un peu de mousse au pied des murs, des volets un peu passés, une marche usée ; pas de fissure, de crépi tombé ni de saleté | Planche |

### 3.6 Couleurs

- Les couleurs viennent de `scripts/core/palette.gd`, jamais écrites ailleurs.
- **Chaudes** : brique, pierre crème, bois, jaune panneau. **Accents francs, rares** : bleu et vert des portes, tricolore, orange
  chantier, les couleurs des chemises.
- Ni noir ni blanc purs : luminance de 4 % à 90 %, saturation sous 75 %. Vérification : test sur la palette et les
  matières.
- Le code couleur des chemises reste (section 5) : on reconnaît un document de loin.

### 3.7 Lumière

- **La référence : fin d'après-midi dorée.** Soleil rasant, ombres longues et douces, ciel du Nord avec des nuages,
  occlusion au pied des murs. Toutes les planches sont jugées sous cette lumière.
- Le cycle du jour et les saisons (`data/ambiances.json`) gardent cette chaleur : la nuit est bleutée mais lisible.
- Vérification : captures `70` à `74` (heures) et capture de référence de la place.

### 3.8 Densité et humour du décor

- **Chaque rue a quelque chose à regarder** : fanions, vélos, pigeons, terrasse de l'estaminet, camionnette, pots de
  fleurs, affiches. Vérification : le contrôle du décor compte les objets de vie par zone.
- **L'administration se lit dans le décor** : panneaux (« ICI, BIENTÔT : UN ROND-POINT »), affiches, avis, plaques.
  Toujours inventée, jamais une vraie loi (`cadrage.md`).
- **Le village garde la trace de ce qu'on fait** : une affiche posée, un passage piéton repeint, une première pierre.

### 3.9 Mouvement et petites scènes

- **Chaque geste qui compte est une petite scène** : 1,5 à 3 secondes, **sans changement de caméra**, où les deux
  personnages jouent. Celui qui tend avance le bras, l'autre tend la main, prend, regarde, réagit (visage, petit
  son). L'objet passe vraiment de main en main (`systemes/12-personnages-vivants.md`, « Les petites scènes », #332).
- Les corps ont du poids : élan, rebond, titube sous la pile (#296).
- Une scène ratée ou interrompue a une suite drôle, jamais un blocage.

### 3.10 Interface

- **Décision de l'auteur (04/12/2026), après les maquettes : piste C, « tout dans le monde »**, avec ses filets : le
  monde dit, le papier retient (l'ordre de mission, touche A maintenue), le jeu rattrape (aide graduée). Les papiers
  de la piste A pour l'ordre de mission et le carnet ; la pastille de touche de la piste B pour les actions.
  Détail : `systemes/03-interface.md`, « Version 2 ».
- Ce qui ne change pas : un écran propre (`systemes/03-interface.md`), rien qui n'apparaisse d'un coup, rien qui se
  chevauche ; **rien qui fasse « application web »** (pas de cadre à liseré, pas de bouton plat d'application).
- Le monde parle d'abord (habitants, cloche, beffroi, panneaux) ; ce qui reste à l'écran est un vrai objet du jeu.

### 3.11 Son et musique

Fanfare et bal musette (accordéon, cuivres, clarinette ; le tempo monte en cas d'urgence). Voix en charabia, une
hauteur par personnage, texte dans la bulle. Détail dans `systemes/07-son.md`.

### 3.12 Nos signatures (choix de l'auteur, 04/12/2026)

Parmi les propositions faites à l'auteur, celles qu'il garde comme marques de « notre patte » :

| Signature | Ce que ça veut dire | Comment on le vérifie |
|---|---|---|
| **Le tampon** | Les titres, les débuts d'étape et les grands moments arrivent comme un coup de tampon : encre un peu baveuse, un peu de travers, avec le bruit. C'est aussi le logo du jeu | Planche ; capture du début d'étape |
| **Plein de choses de travers** | Il y a des choses droites (les murs, la mairie tient debout), mais beaucoup penchent : panneaux, cadres, affiches tenues par un bout de scotch, piles de dossiers qui menacent de tomber. L'administration tient avec trois fois rien, et ça se voit, sans un mot | Planche : sur une rue ou un bureau, plusieurs choses de travers, jamais toutes |
| **L'heure dorée** | Le village est le plus beau en fin d'après-midi : lumière dorée, ombres longues. Les grands moments (inauguration, fête) tombent à cette heure-là | Capture de référence à l'heure dorée |
| **Le village raconte ses habitants** | Linge qui sèche, vélo contre un mur, chat sur un rebord, chaise devant une porte : chaque maison montre qui y vit. Va avec les petites scènes (3.9) | Planche : devant chaque maison, au moins un signe de son habitant |
| **Un détail par habitant** | Chaque habitant a un objet ou un geste à lui (lunettes au bout du nez, cabas, chien, montre qu'il vérifie) : on le reconnaît de loin, avant de voir son visage. L'auteur ne reconnaissait pas les gens dans l'ancienne version : c'est une priorité du générateur de personnages (#313) | Test : deux habitants n'ont jamais la même silhouette ; planche des habitants vus de la caméra de jeu |
| **Une couleur par habitant, en touche discrète** | Chaque habitant a sa couleur, qu'on retrouve sur lui et chez lui (volets, porte, pot de fleurs) : on relie les gens à leur maison. Mais **une touche, pas un uniforme** : la couleur ne domine ni la personne ni la maison, et la rue garde l'harmonie de la palette (l'auteur ne veut pas de couleurs trop marquées ni qui monopolisent l'image) | Planche d'une rue : chaque maison a sa touche, aucune ne crie ; test : la couleur d'un habitant reste dans la palette |
| **Les plaques de rue émaillées** | Plaques bleues émaillées à la française, aux noms inventés et drôles (« Rue du Formulaire Perdu », « Impasse de la Pièce Manquante ») ; elles servent aussi de repères | Test : chaque rue a sa plaque, lisible de la caméra de jeu ; noms dans un fichier de données |
| **Le monde bouge au vent** | Linge, drapeaux, feuilles, papiers, herbe : rien n'est tout à fait immobile, même quand personne ne bouge | Test : sur la place, des choses bougent sans joueur ni habitant |
| **Des animaux qui réagissent** | Les pigeons de la place s'envolent quand on court dedans, un chat suit le joueur puis se lasse ; drôle, jamais bloquant | Test d'expérience : courir dans les pigeons les fait s'envoler |
| **Les fenêtres le soir** | Les lumières s'allument fenêtre par fenêtre, une silhouette derrière un rideau, une télé qui clignote ; intérieur chaud, dehors bleuté | Capture de référence du soir |
| **Des visages lisibles de loin** | Sourcils et bouches marqués : de la caméra de jeu, on lit qu'un habitant est content ou fâché avant sa bulle | Planche des expressions vues de la caméra de jeu |
| **Le village garde la mémoire de la partie** | Ce que les joueurs ont fait reste : passage piéton repeint, affiche du projet qui se délave, plans scotchés à la vitre de la mairie ; le village de fin de chapitre ne ressemble plus à celui du début | Test : après chaque étape, ses traces sont dans le décor ; capture début et fin de chapitre |

Écartées pour l'instant : le papier comme fil rouge du décor, les couleurs de la papeterie, le jeu de sons « bureau de mairie », le flou de maquette sur les bords de l'image.

## 4. Ce qu'on ne fait pas

| On ne veut plus | À la place |
|---|---|
| Des cubes empilés, des visages plats et figés | Des volumes fondus, des visages en relief qui jouent |
| Un aplat uniforme, du plastique brillant | Des matières réalistes et douces, qui varient un peu |
| Une texture étirée, une couture, une brique deux fois plus grande sur un mur | Des matières calculées dans l'espace du monde |
| Deux surfaces qui scintillent l'une sur l'autre ; un objet qui flotte ou s'enfonce | Contrôles du kit et du décor ; objets posés sur leur surface (#312) |
| Une place vide, une rue sans rien | La densité du décor (3.8) |
| Un geste instantané, un objet qui se téléporte dans la main | Une petite scène (3.9) |
| Une interface d'application web | L'interface repensée avec l'auteur (3.10) |

## 5. Ce qui reste de la version 1

**Le code couleur des chemises**

| Couleur | Famille | Exemples |
|---|---|---|
| Vert | Actes de la commune | Délibérations, arrêtés, convocations |
| Rose | Argent | Devis, estimations, budget, factures |
| Bleu | Courrier de l'État | Préfecture, subvention, accusés de réception |
| Jaune | Département et voirie | Convention, règlement de voirie |
| Orange | Chantier et technique | Plans, déclaration aux réseaux, comptes rendus |
| Violet | État civil | Naissances, mariages |
| Kraft | Demandes des habitants | Doléances, formulaires, pétitions |
| Rouge | Lettres de retour | Tout ce qui revient : à traiter vite |

**Le logo** : panneau routier, rond bleu « sens giratoire », trois flèches blanches, lettrage condensé.

**Les documents** : chemises de couleur avec leur pictogramme, visibles de loin ; vrai formulaire avec ses cases de
près.

**Les typographies** (planche de 2026) : condensée façon signalisation (Barlow Condensed), texte (Archivo), manuscrite
(Caveat), machine à écrire (Special Elite). Toutes sous licence libre OFL. À revoir avec l'interface.

## 6. Fabriquer sans bug

| Étape | Règle |
|---|---|
| Source unique | Tout est généré par le kit Blender (`tools/kit/`), en code ; aucun modèle retouché à la main |
| Déterministe | Même script, même fichier exporté : un modèle qui change, c'est qu'on l'a voulu ; les comparaisons de captures restent fiables |
| Mesures | Tirées de la table des proportions et d'une grille de pose (briques, fenêtres, corniches) |
| Export | Le kit refuse un modèle ouvert, à faces retournées ou superposées, hors d'échelle, sans pied au sol, sans nom de matière, ou au-delà de son budget de polygones |
| Import | Godot vérifie que chaque matière existe ; niveaux de détail automatiques ; le contrôle du décor vérifie que rien ne se traverse |
| Planche | Chaque ticket d'image produit sa planche, à côté de la référence, sous la lumière de référence ; Claude la regarde. **L'auteur valide en détail, avant que le travail commence, les personnages de base et les lieux iconiques** (la mairie, la place, le carrefour du rond-point) ; le reste (objets, meubles, décor courant), il le juge au build de fin de chantier (décision de l'auteur, 04/12/2026) |
| Performance | Temps d'image mesuré sur la place la plus chargée : 60 i/s en « haut » (RX 5600 XT), 30 i/s en « bas » (Zenbook) |

## 7. Questions ouvertes

- D'autres signatures pourront s'ajouter à 3.12 au fil des builds.
