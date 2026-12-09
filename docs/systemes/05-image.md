# Système · L'image

> Chantier Q1. Décision de l'auteur (02/12/2026) : rendu complet de Godot (Forward+) avec réglages de qualité.
> Le style reste celui du kit (volumes simples, couleurs chaudes, sans contour) : on gagne en qualité par la lumière,
> les matières et la vie, pas par plus de polygones.

## Les machines visées

| Machine | Réglage par défaut | Objectif |
|---|---|---|
| PC, Radeon RX 5600 XT | Haut | 60 i/s en 1080p |
| Mac M4 | Haut | 60 i/s (moteur Metal de Godot) |
| Zenbook, carte graphique intégrée | Bas | 30 i/s au moins en 1080p (rendu interne réduit + FSR) |

Le réglage est choisi **automatiquement au premier lancement** (d'après la carte graphique détectée et une mesure de
2 s sur le menu), puis modifiable dans les options.

## Les réglages

Fait (ticket #250, `scripts/core/quality.gd`). Touche **F9** : niveau suivant ; F3 affiche le niveau, les images par
seconde et le temps GPU.

| Effet | Bas | Moyen | Haut |
|---|---|---|---|
| Échelle de rendu | 0,75 (FSR) | 1 | 1 |
| Anticrénelage | FXAA | MSAA 2× | MSAA 4× |
| Ombres du soleil | 2 découpes, 2048, douceur basse | 4 découpes, 4096, douceur moyenne | 4 découpes, 4096, douceur haute |
| Ombre de contact (SSAO) | — | moyenne | haute |
| Lumière rebondie (SSIL) | — | — | oui |
| Halo doux (glow), couleurs | oui | oui | oui |
| Herbe et détails animés | moitié | 3/4 | tout |
| Modèles simplifiés au loin (seuil de LOD) | 4 px | 2 px | 1 px |
| Distance des ombres du soleil | 24 m | 30 m | 35 m |

Essayés et écartés (captures comparées, ticket #249) : la lumière globale SDFGI (ombres trop sombres et sales sur
ce style), les tonalités ACES, Filmic et AgX (image délavée ou terne avec la palette chaude) : on garde la tonalité
linéaire, un soleil plus fort et un léger gain de saturation et de contraste.

## Le banc de mesure (ticket #319)

`tools/godot.sh banc [bas,moyen,haut]`, ou le jeu lancé avec `--banc` (build : `LeRondPoint.exe -- --banc`) :
`scripts/core/bench.gd`. Synchronisation verticale coupée, il passe sur quatre vues chargées (la place au cadrage de la
maquette, la place vue d'en haut comme en jeu, le village depuis les champs, la rue de l'église), à 16h45, et mesure
pour chaque niveau : temps d'image moyen et du 1 % le plus lent, temps GPU, appels de dessin, triangles, objets. Le
verdict compare au but (60 i/s en « haut », 45 en « moyen », 30 en « bas ») ; le rapport va dans le journal (lignes
« BANC ») et dans `user://banc.txt`. Il liste aussi les plus gros consommateurs de triangles et d'appels de dessin.

Ici le rendu est logiciel : le temps d'image ne veut rien dire, mais les appels et les triangles si. Mesures du
08/12 sur la place (avec les passes d'ombre) :

| | Triangles | Appels de dessin |
|---|---|---|
| Haut, avant #319 | 5,0 M | 3 260 |
| Haut, après | 2,6 M | 3 250 |
| Bas, avant | 3,0 M | 1 850 |
| Bas, après | 1,3 M | 1 820 |

Ce qui a compté : la campagne ne projette plus d'ombre (loin, ses ombres ne se voyaient pas mais chaque haie était
redessinée dans chaque découpe), haies et peupliers moins découpés, et en « bas » les modèles simplifiés plus tôt et
des ombres moins loin. La mesure sur les vraies machines (RX 5600 XT, Zenbook) se fait sur le build de fin de Q5a.

## L'ambiance

- **Tonalité** : AgX ou ACES, exposition fixe, **étalonnage par moment de la journée** (matin doré, midi neutre,
  soir orangé, nuit bleutée) dans `data/ambiances.json`.
- **Ciel** (fait, ticket #251, `assets/shaders/ciel.gdshader`) : dégradé, soleil doux avec halo, nuages de traîne aux
  bords doux qui dérivent (plus nombreux et gris par temps couvert, dorés le soir), étoiles la nuit. Le haut du ciel
  garde son bleu (la teinte du moment n'y entre qu'au tiers) et reçoit plus de saturation, que la tonalité AgX délave
  (ticket #319).
- **Lumière de référence** (ticket #319) : la fin d'après-midi de la maquette. Le soleil du Nord monte à 55° à midi et
  n'est plus qu'à 31° à 16h45, venu de la gauche de la place : ombres longues, mairie prise de biais. Soleil ×2,8,
  ambiance ×0,45 (des ombres franches, bleutées par le ciel). L'occlusion au pied des murs est l'ombre de contact
  (SSAO) des niveaux « moyen » et « haut ».
- **Matière peinte** (`core/painted.gd`) : bruit de pinceau ; rebord éclairé (rim) sur ce qui bouge (personnages,
  objets) pour le détacher du décor (fait, #251). Pas de contour.
- **Saturation par moment** (fait, #251) : `saturation` des moments de `data/ambiances.json` (soir doré plus vif,
  nuit éteinte).
- **Vie** : herbe et feuillage qui bougent au vent (faits, #251 : `assets/shaders/feuillage.gdshader`, `world/grass.gd`
  pose ~15 000 touffes là où rien ne couvre le sol, une seule MultiMesh, densité selon la qualité) ; à venir : fumée
  des cheminées, oiseaux, feuilles qui tombent en automne, poussière du chantier.

## Les captures (vérification ici)

Le rendu de ce conteneur est logiciel. Forward+ demande Vulkan : on installe le pilote logiciel
(`mesa-vulkan-drivers`, lavapipe) pour les captures, ici et en CI. **Premier ticket du chantier : vérifier que les
captures Forward+ marchent ici et en CI.** Si c'est impossible ou trop lent, les captures restent en Compatibility
avec un rendu le plus proche possible, et l'auteur juge le rendu complet sur les builds.

## Tests

- Le réglage automatique choisit « bas » pour une carte intégrée (table de cartes connues, pur).
- Captures de référence en « haut » ; comparaison pixel à pixel avec `main` à chaque changement visuel.
- Mesure de performance dans le menu de débogage (F3) : images par seconde, temps GPU.
- Le banc : niveaux lus, 1 % lent, verdict ; le niveau « bas » allège modèles et ombres ; la campagne ne projette
  aucune ombre (`tests/test_bench.gd`).
