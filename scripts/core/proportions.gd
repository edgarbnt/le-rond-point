class_name Proportions
extends RefCounted
## Le monde à la taille des grosses têtes (ticket #312, docs/systemes/13-nouvelle-image.md, « Les proportions ») :
## la table unique des cotes, lue par le jeu et par le kit Blender (tools/kit/kit.py la relit telle quelle : une
## constante par ligne, « const NOM := nombre »). Les objets se règlent sur la main et sur le regard d'un personnage
## de 1,30 m à grosse tête ; aucune de ces cotes n'est écrite en dur ailleurs.
##
##   Proportions.TABLE_TOP        (le plateau d'une table, en mètres)
##   Proportions.on_table(0.04)   (le centre d'un objet de 4 cm d'épaisseur posé dessus)

# Le personnage
const CHARACTER_HEIGHT := 1.30  ## hauteur totale, cheveux compris : lisible de loin, drôle de près
const HEAD_HEIGHT := 0.51  ## la grosse tête (≈ 40 % de la hauteur)
const HAND_HEIGHT := 0.45  ## le bout des bras le long du corps : ce qu'on porte, ce qu'on tamponne
const BODY_RADIUS := 0.27  ## demi-largeur d'un personnage (sa capsule)

# Le mobilier, réglé sur la main et le regard
const TABLE_TOP := 0.55  ## plateau de table, de bureau : la pile posée reste sous le menton
const COUNTER_TOP := 0.55  ## guichet, comptoir : on se voit par-dessus, on y pose ses papiers
const CABINET_TOP := 0.66  ## meuble bas, casier du courrier, boîte aux lettres : un peu au-dessus de la table
const SEAT := 0.30  ## assise de chaise, de banc : les pieds touchent le sol

# Les ouvertures
const DOOR_HEIGHT := 1.9  ## la tête passe avec de la marge, la porte reste « une porte »
const DOOR_WIDTH := 0.95  ## porte d'une maison
const DOUBLE_DOOR_WIDTH := 1.9  ## porte à deux battants : mairie, commerces, église
const STEP := 0.12  ## une marche (on ne la voit pas comme un mur)

# Ce qu'on tient
const PAPER := 1.2  ## feuilles et dossiers agrandis : la pile reste lisible dans les bras

# Les hauteurs au sol (ticket #387, docs/systemes/18-le-jeu-qui-comprend.md §7) : deux surfaces visibles du même côté,
# à moins de LAYER_GAP l'une de l'autre, scintillent. Chaque couche a sa hauteur, du sol aux marquages.
const LAYER_GAP := 0.004  ## (m) l'écart minimal entre deux couches qui se recouvrent
const GROUND_TOP := 0.0  ## l'herbe du village
const FLOOR_TOP := 0.006  ## le plancher d'une maison, de la mairie (il affleure : on n'y voit pas une marche)
const PAVING_TOP := 0.04  ## la Grand-Place pavée, les chemins de pierre
const ROAD_CROSS_TOP := 0.046  ## la route du carrefour (nord-sud) : sous la RD 12 où elles se croisent
const ROAD_TOP := 0.05  ## l'enrobé de la RD 12
const MARKING_TOP := 0.0575  ## les pointillés, le passage piéton

const TOLERANCE := 0.02  ## l'écart permis entre une cote construite et la table


## Hauteur du centre d'un objet d'épaisseur `thickness` posé sur une table.
static func on_table(thickness: float) -> float:
	return TABLE_TOP + thickness / 2.0


## Hauteur du centre d'un objet d'épaisseur `thickness` posé sur un comptoir.
static func on_counter(thickness: float) -> float:
	return COUNTER_TOP + thickness / 2.0
