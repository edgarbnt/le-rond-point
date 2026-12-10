class_name PropModels
extends RefCounted
## Apparence des objets qu'on manipule : le kit Blender (ticket #214), sauf la chemise et les boules.
## Tailles à l'échelle des personnages à grosse tête : une chemise doit se lire à la distance de la caméra.

const KINDS := ["chemise", "tampon", "stylo", "chaise", "boule", "cochonnet", "boulette", "tuyau", "echelle", "chat", "cone", "bordure", "fleurs", "poule", "ballon"]
const VEHICLES := ["chaise"]  ## on ne les porte pas : on s'assoit dessus (ticket #35)
const TOOLS := ["tampon", "stylo", "boule", "cochonnet", "boulette", "tuyau", "echelle", "ballon"]  ## dans une main ; le reste : la pile dans les bras
const BALLS := ["boule", "cochonnet", "boulette", "ballon"]  ## (ballon : celui de Kévin, ticket #404)
const NO_THROW := ["chat", "poule"]  ## on ne lance pas Pompon : il saute des bras et retombe sur ses pattes (ticket #128)  ## objets ronds : ils roulent (pause déjeuner, ticket #38)
const DEFAULT_FAMILY := "kraft"

## Boîte de collision de chaque type d'objet (mètres).
const SIZES := {
	"chemise": Vector3(0.38 * Proportions.PAPER, 0.04, 0.29 * Proportions.PAPER),  ## (agrandie : Proportions.PAPER)
	"tampon": Vector3(0.12, 0.16, 0.08),
	"stylo": Vector3(0.24, 0.03, 0.03),
	"chaise": Vector3(0.5, Proportions.SEAT, 0.5),  ## pied et assise, jusqu'au dessus de l'assise ; le dossier dépasse (sans collision)
	"boule": Vector3(0.16, 0.16, 0.16),  ## diamètre (une sphère)
	"cochonnet": Vector3(0.07, 0.07, 0.07),
	"boulette": Vector3(0.11, 0.11, 0.11),
	"ballon": Vector3(0.22, 0.22, 0.22),
	"tuyau": Vector3(0.06, 0.05, 1.7),  ## le tuyau compteur de trafic, roulé… déroulé (ticket #106)
	"echelle": Vector3(0.42, 0.07, 2.0),  ## l'échelle de l'agent (quête du chat, ticket #128)
	"chat": Vector3(0.36, 0.24, 0.18),  ## Pompon, le chat de Mme Clocher
	"cone": Vector3(0.3, 0.5, 0.3),  ## un cône de chantier (ticket #175)
	"bordure": Vector3(0.56, 0.14, 0.16),  ## une bordure de béton (ticket #176)
	"fleurs": Vector3(0.28, 0.3, 0.28),  ## une jardinière fleurie pour l'îlot (ticket #176)
	"poule": Vector3(0.3, 0.26, 0.18),  ## une poule de Sylvie, échappée (ticket #205)
}
const MASSES := {"chemise": 0.4, "tampon": 0.35, "stylo": 0.05, "chaise": 8.0, "boule": 0.7, "cochonnet": 0.05,
	"boulette": 0.02, "tuyau": 0.6, "echelle": 4.0, "chat": 3.5, "cone": 1.2, "bordure": 5.0, "fleurs": 3.0, "poule": 2.0, "ballon": 0.43}
const SEAT_HEIGHT := Proportions.SEAT  ## dessus de l'assise, depuis le sol


static func size(kind: String) -> Vector3:
	return SIZES.get(kind, SIZES["chemise"])


static func mass(kind: String) -> float:
	return MASSES.get(kind, 0.3)


static func is_hand_tool(kind: String) -> bool:
	return TOOLS.has(kind)


## Peut-on le prendre dans ses mains ? (pas une chaise)
static func is_carriable(kind: String) -> bool:
	return not VEHICLES.has(kind)


## Adjectif de couleur accordé avec « chemise » (féminin).
const FAMILY_ADJECTIVES := {
	"vert": "verte", "rose": "rose", "bleu": "bleue", "jaune": "jaune",
	"orange": "orange", "violet": "violette", "kraft": "kraft", "rouge": "rouge",
}


## Nom de l'objet pour l'étiquette d'action : « la chemise verte », « le tampon ».
static func display_name(kind: String, family := DEFAULT_FAMILY) -> String:
	match kind:
		"tampon":
			return "le tampon"
		"stylo":
			return "le stylo"
		"chaise":
			return "la chaise"
		"boule":
			return "la boule"
		"cochonnet":
			return "le cochonnet"
		"boulette":
			return "la boulette"
		"ballon":
			return "le ballon"
		"tuyau":
			return "le tuyau compteur"
		"echelle":
			return "l'échelle"
		"chat":
			return "Pompon"
		"cone":
			return "le cône"
		"bordure":
			return "la bordure"
		"fleurs":
			return "la jardinière"
		"poule":
			return "la poule"
	return "la chemise " + FAMILY_ADJECTIVES.get(family, "kraft")


static func family_color(family: String) -> Color:
	return Palette.FOLDER_FAMILIES.get(family, Palette.FOLDER_FAMILIES[DEFAULT_FAMILY])


## Le modèle de l'objet, centré sur sa boîte de collision. Le volume principal s'appelle « Corps ».
## Les objets faits dans le kit Blender (tools/kit/objets.py, chantier.py) : type -> modèle.
const KIT := {"tampon": "objet_tampon", "stylo": "objet_stylo", "chaise": "objet_chaise", "tuyau": "objet_tuyau",
	"echelle": "objet_echelle", "chat": "objet_chat", "poule": "objet_poule", "cone": "cone", "bordure": "bordure",
	"fleurs": "jardiniere_ilot"}


static func build(kind: String, family := DEFAULT_FAMILY) -> Node3D:
	var root := Node3D.new()
	root.name = "Modele"
	if KIT.has(kind):
		var s := size(kind)
		var body := _box(root, "Corps", s, Vector3.ZERO, Palette.WOOD)  # la boîte de référence (invisible)
		body.visible = false
		var m := Models.instance(KIT[kind], false)
		m.position.y = -s.y / 2.0  # le modèle est posé sur z = 0 : on le centre sur sa boîte
		root.add_child(m)
	elif kind in BALLS:
		_build_ball(root, kind)
	else:
		_build_folder(root, family)
	return root


## Boule de pétanque (métal), cochonnet (bois), boulette de papier : des cubes un peu arrondis (piste H).
static func _build_ball(root: Node3D, kind: String) -> void:
	var d := size(kind).x
	var color: Color = {"boule": Palette.METAL.lightened(0.35), "cochonnet": Palette.ORANGE, "boulette": Palette.PAPER,
		"ballon": Palette.RED}[kind]
	var mesh := SphereMesh.new()
	mesh.radius = d / 2.0
	mesh.height = d
	mesh.radial_segments = {"boulette": 6, "ballon": 16}.get(kind, 8)  # une boulette, c'est froissé ; un ballon, rond
	mesh.rings = 8 if kind == "ballon" else 4
	var m := MeshInstance3D.new()
	m.name = "Corps"
	m.mesh = mesh
	m.material_override = Painted.material(color)
	root.add_child(m)


## Chemise cartonnée : couverture de la couleur de la famille, onglet, feuilles qui dépassent, pictogramme.
static func _build_folder(root: Node3D, family: String) -> void:
	var s := size("chemise")
	var color := family_color(family)
	_box(root, "Corps", s, Vector3.ZERO, color)
	_box(root, "Feuilles", Vector3(s.x - 0.03, s.y * 0.5, s.z - 0.02), Vector3(0.022, 0, 0.004), Palette.PAPER)
	_box(root, "Onglet", Vector3(s.x * 0.42, s.y * 0.7, 0.035), Vector3(-s.x * 0.22, -s.y * 0.15, -s.z / 2.0 - 0.016), color)
	var picto := MeshInstance3D.new()
	picto.name = "Pictogramme"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.25, 0.25 * FolderArt.VIEW.y / FolderArt.VIEW.x) * Proportions.PAPER  # environ les deux tiers de la chemise : lisible de loin
	picto.mesh = quad
	picto.rotation.x = -PI / 2.0  # à plat sur le dessus, lisible depuis la caméra
	picto.position = Vector3(0, s.y / 2.0 + 0.002, 0.01)
	var m := StandardMaterial3D.new()
	m.albedo_texture = FolderArt.texture(family)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picto.material_override = m
	picto.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(picto)


static func _box(parent: Node3D, label: String, box_size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = label
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = Painted.material(color, false)
	mi.position = pos
	parent.add_child(mi)
	return mi
