class_name PropModels
extends RefCounted
## Apparence des objets qu'on manipule (piste H : volumes cubiques, matière peinte, sans contour).
## Tailles à l'échelle des personnages à grosse tête : une chemise doit se lire à la distance de la caméra.

const KINDS := ["chemise", "tampon", "stylo", "chaise", "boule", "cochonnet", "boulette", "tuyau", "echelle", "chat", "cone", "bordure", "fleurs", "poule"]
const VEHICLES := ["chaise"]  ## on ne les porte pas : on s'assoit dessus (ticket #35)
const TOOLS := ["tampon", "stylo", "boule", "cochonnet", "boulette", "tuyau", "echelle"]  ## dans une main ; le reste : la pile dans les bras
const BALLS := ["boule", "cochonnet", "boulette"]
const NO_THROW := ["chat", "poule"]  ## on ne lance pas Pompon : il saute des bras et retombe sur ses pattes (ticket #128)  ## objets ronds : ils roulent (pause déjeuner, ticket #38)
const DEFAULT_FAMILY := "kraft"

## Boîte de collision de chaque type d'objet (mètres).
const SIZES := {
	"chemise": Vector3(0.38, 0.04, 0.29),
	"tampon": Vector3(0.12, 0.16, 0.08),
	"stylo": Vector3(0.24, 0.03, 0.03),
	"chaise": Vector3(0.5, 0.5, 0.5),  ## pied et assise ; le dossier dépasse (sans collision)
	"boule": Vector3(0.16, 0.16, 0.16),  ## diamètre (une sphère)
	"cochonnet": Vector3(0.07, 0.07, 0.07),
	"boulette": Vector3(0.11, 0.11, 0.11),
	"tuyau": Vector3(0.06, 0.05, 1.7),  ## le tuyau compteur de trafic, roulé… déroulé (ticket #106)
	"echelle": Vector3(0.42, 0.07, 2.0),  ## l'échelle de l'agent (quête du chat, ticket #128)
	"chat": Vector3(0.36, 0.24, 0.18),  ## Pompon, le chat de Mme Clocher
	"cone": Vector3(0.3, 0.5, 0.3),  ## un cône de chantier (ticket #175)
	"bordure": Vector3(0.56, 0.14, 0.16),  ## une bordure de béton (ticket #176)
	"fleurs": Vector3(0.28, 0.3, 0.28),  ## une jardinière fleurie pour l'îlot (ticket #176)
	"poule": Vector3(0.3, 0.26, 0.18),  ## une poule de Sylvie, échappée (ticket #205)
}
const MASSES := {"chemise": 0.4, "tampon": 0.35, "stylo": 0.05, "chaise": 8.0, "boule": 0.7, "cochonnet": 0.05,
	"boulette": 0.02, "tuyau": 0.6, "echelle": 4.0, "chat": 3.5, "cone": 1.2, "bordure": 5.0, "fleurs": 3.0, "poule": 2.0}
const SEAT_HEIGHT := 0.48  ## dessus de l'assise, depuis le sol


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
static func build(kind: String, family := DEFAULT_FAMILY) -> Node3D:
	var root := Node3D.new()
	root.name = "Modele"
	match kind:
		"tampon":
			_build_stamp(root)
		"stylo":
			_build_pen(root)
		"chaise":
			_build_chair(root)
		"boule", "cochonnet", "boulette":
			_build_ball(root, kind)
		"tuyau":
			_build_hose(root)
		"echelle":
			_build_ladder(root)
		"chat":
			_build_cat(root)
		"cone":
			_build_cone(root)
		"bordure":
			_piece(root, size("bordure"), Vector3.ZERO, Palette.STONE.lightened(0.2)).name = "Corps"
		"fleurs":
			_build_planter(root)
		"poule":
			_build_hen(root)
		_:
			_build_folder(root, family)
	return root


## Le tuyau compteur : un long boudin noir, un petit boîtier orange au bout.
static func _build_hose(root: Node3D) -> void:
	var s := size("tuyau")
	var m := MeshInstance3D.new()
	m.name = "Corps"
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = Painted.material(Color("2a2118"))
	root.add_child(m)
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.09, 0.12)
	b.mesh = bm
	b.material_override = Painted.material(Palette.ORANGE)
	b.position = Vector3(0, 0.02, s.z / 2.0)
	root.add_child(b)


## L'échelle : deux montants et des barreaux, en bois.
static func _build_ladder(root: Node3D) -> void:
	var s := size("echelle")
	var body := _piece(root, Vector3(s.x, 0.02, s.z), Vector3(0, -0.02, 0), Palette.WOOD)
	body.name = "Corps"
	body.visible = false  # « Corps » : la boîte de référence ; on voit les montants et les barreaux
	for x: float in [-s.x / 2.0 + 0.03, s.x / 2.0 - 0.03]:
		_piece(root, Vector3(0.05, s.y, s.z), Vector3(x, 0, 0), Palette.WOOD)
	for i in 7:
		_piece(root, Vector3(s.x - 0.06, 0.03, 0.04), Vector3(0, 0, -s.z / 2.0 + 0.2 + i * (s.z - 0.4) / 6.0), Palette.WOOD_DARK)


## Une jardinière : un bac de terre cuite, du feuillage, trois fleurs (comme celles de l'îlot, Chantier).
static func _build_planter(root: Node3D) -> void:
	var s := size("fleurs")
	_piece(root, Vector3(s.x, 0.16, s.z), Vector3(0, -s.y / 2.0 + 0.08, 0), Palette.ROOF).name = "Corps"
	_piece(root, Vector3(s.x - 0.04, 0.1, s.z - 0.04), Vector3(0, -s.y / 2.0 + 0.2, 0), Palette.LEAVES[0])
	var colors := [Palette.RED, Palette.YELLOW, Palette.WHITE]
	for k in 3:
		var a := TAU * k / 3.0
		_piece(root, Vector3(0.07, 0.07, 0.07), Vector3(cos(a) * 0.07, -s.y / 2.0 + 0.27, sin(a) * 0.07), colors[k])


## Un cône de chantier : un socle noir, le cône orange arrondi, une bande blanche (comme ceux du carrefour).
static func _build_cone(root: Node3D) -> void:
	var s := size("cone")
	var base := _piece(root, Vector3(s.x, 0.04, s.z), Vector3(0, -s.y / 2.0 + 0.02, 0), Color("2a2118"))
	base.name = "Corps"
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03
	mesh.bottom_radius = 0.13
	mesh.height = s.y - 0.04
	mesh.radial_segments = 12
	cone.mesh = mesh
	cone.material_override = Painted.material(Palette.ORANGE)
	cone.position = Vector3(0, 0.02, 0)
	root.add_child(cone)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.075
	bm.bottom_radius = 0.09
	bm.height = 0.07
	bm.radial_segments = 12
	band.mesh = bm
	band.material_override = Painted.material(Palette.WHITE)
	band.position = Vector3(0, 0.06, 0)
	root.add_child(band)


## Pompon, le chat de Mme Clocher : un corps, une tête, deux oreilles, une queue (cubes peints).
static func _build_cat(root: Node3D) -> void:
	var fur := Palette.ORANGE.lightened(0.1)
	var body := _piece(root, Vector3(0.26, 0.15, 0.16), Vector3(-0.03, -0.02, 0), fur)
	body.name = "Corps"
	_piece(root, Vector3(0.14, 0.13, 0.14), Vector3(0.14, 0.05, 0), fur)  # tête
	_piece(root, Vector3(0.02, 0.06, 0.1), Vector3(0.215, 0.04, 0), Palette.WHITE)  # museau
	for z: float in [-0.04, 0.04]:
		_piece(root, Vector3(0.04, 0.05, 0.03), Vector3(0.14, 0.135, z), fur.darkened(0.1))  # oreilles
		_piece(root, Vector3(0.012, 0.025, 0.02), Vector3(0.212, 0.075, z), Palette.INK)  # yeux
	for x: float in [-0.12, 0.06]:
		for z: float in [-0.05, 0.05]:
			_piece(root, Vector3(0.04, 0.06, 0.04), Vector3(x, -0.1, z), fur)  # pattes
	var tail := _piece(root, Vector3(0.04, 0.16, 0.04), Vector3(-0.17, 0.06, 0), fur.darkened(0.1))
	tail.rotation.z = 0.5


## Une poule (ticket #205) : un corps blanc, une crête rouge, un bec jaune, de petites pattes.
static func _build_hen(root: Node3D) -> void:
	var body := _piece(root, Vector3(0.22, 0.16, 0.16), Vector3(-0.02, -0.02, 0), Palette.WHITE)
	body.name = "Corps"
	_piece(root, Vector3(0.1, 0.12, 0.1), Vector3(0.1, 0.08, 0), Palette.WHITE)  # tête
	_piece(root, Vector3(0.06, 0.05, 0.02), Vector3(0.1, 0.16, 0), Palette.RED)  # crête
	_piece(root, Vector3(0.05, 0.03, 0.04), Vector3(0.17, 0.07, 0), Palette.YELLOW)  # bec
	_piece(root, Vector3(0.012, 0.02, 0.012), Vector3(0.155, 0.1, 0.035), Palette.INK)  # œil
	_piece(root, Vector3(0.012, 0.02, 0.012), Vector3(0.155, 0.1, -0.035), Palette.INK)
	var tail := _piece(root, Vector3(0.06, 0.1, 0.12), Vector3(-0.14, 0.05, 0), Palette.WHITE.darkened(0.08))
	tail.rotation.z = -0.5
	for z: float in [-0.04, 0.04]:
		_piece(root, Vector3(0.02, 0.05, 0.02), Vector3(0.0, -0.11, z), Palette.YELLOW)  # pattes


static func _piece(root: Node3D, s: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	root.add_child(m)
	return m


## Boule de pétanque (métal), cochonnet (bois), boulette de papier : des cubes un peu arrondis (piste H).
static func _build_ball(root: Node3D, kind: String) -> void:
	var d := size(kind).x
	var color: Color = {"boule": Palette.METAL.lightened(0.35), "cochonnet": Palette.ORANGE, "boulette": Palette.PAPER}[kind]
	var mesh := SphereMesh.new()
	mesh.radius = d / 2.0
	mesh.height = d
	mesh.radial_segments = 8 if kind != "boulette" else 6  # une boulette, c'est froissé
	mesh.rings = 4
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
	quad.size = Vector2(0.25, 0.25 * FolderArt.VIEW.y / FolderArt.VIEW.x)  # environ les deux tiers de la chemise : lisible de loin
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


## Tampon encreur : semelle en caoutchouc encrée, socle, col et pommeau en bois.
static func _build_stamp(root: Node3D) -> void:
	var s := size("tampon")
	var bottom := -s.y / 2.0
	_box(root, "Encre", Vector3(s.x - 0.01, 0.014, s.z - 0.01), Vector3(0, bottom + 0.007, 0), Palette.STAMP_INK)
	_box(root, "Corps", Vector3(s.x, 0.045, s.z), Vector3(0, bottom + 0.036, 0), Palette.WOOD_DARK)
	_box(root, "Col", Vector3(0.035, 0.05, 0.035), Vector3(0, bottom + 0.083, 0), Palette.WOOD)
	_box(root, "Pommeau", Vector3(0.075, 0.055, 0.065), Vector3(0, bottom + 0.133, 0), Palette.WOOD)


## Chaise de bureau à roulettes : piétement en étoile, roulettes, vérin, assise et dossier rembourrés.
static func _build_chair(root: Node3D) -> void:
	var bottom := -size("chaise").y / 2.0
	var fabric := Palette.BLUE.darkened(0.25)
	for a in [0.0, PI / 2.5, PI * 2 / 2.5, PI * 3 / 2.5, PI * 4 / 2.5]:  # cinq branches
		var branch := _box(root, "Branche", Vector3(0.05, 0.04, 0.26), Vector3(0, bottom + 0.07, 0), Palette.METAL)
		branch.rotation.y = a
		branch.position += Vector3(sin(a), 0, cos(a)) * 0.13
		_box(root, "Roulette", Vector3(0.05, 0.05, 0.05), Vector3(sin(a) * 0.24, bottom + 0.025, cos(a) * 0.24), Palette.INK)
	_box(root, "Verin", Vector3(0.05, 0.26, 0.05), Vector3(0, bottom + 0.22, 0), Palette.METAL)
	_box(root, "Corps", Vector3(0.48, 0.09, 0.48), Vector3(0, bottom + SEAT_HEIGHT - 0.045, 0), fabric)
	_box(root, "Dossier", Vector3(0.44, 0.42, 0.08), Vector3(0, bottom + SEAT_HEIGHT + 0.25, -0.22), fabric)
	_box(root, "Tige", Vector3(0.05, 0.1, 0.04), Vector3(0, bottom + SEAT_HEIGHT + 0.02, -0.2), Palette.METAL)


## Stylo à bille : corps bleu, capuchon plus foncé, pointe métal.
static func _build_pen(root: Node3D) -> void:
	var s := size("stylo")
	_box(root, "Corps", Vector3(s.x * 0.72, s.y, s.z), Vector3(-s.x * 0.06, 0, 0), Palette.PEN_BLUE)
	_box(root, "Capuchon", Vector3(s.x * 0.22, s.y * 1.1, s.z * 1.1), Vector3(s.x * 0.39, 0, 0), Palette.PEN_BLUE.darkened(0.35))
	_box(root, "Pointe", Vector3(s.x * 0.06, s.y * 0.6, s.z * 0.6), Vector3(-s.x * 0.45, 0, 0), Palette.METAL)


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
