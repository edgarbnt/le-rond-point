class_name PersonModel
extends Node3D
## Personnage cubique « grosse tête » (joueurs et PNJ), d'après la planche de DA
## (prototypes/web/da/rond-point-da.html, section « Les personnages ») :
## tête ≈ 1/3 de la hauteur, corps cubique, jambes courtes.
##
## Les cotes sont celles de la planche, puis tout le personnage est réduit de SCALE
## pour rester à l'échelle du village (portes, bureaux).
## Un rôle (`role`) applique une tenue par défaut et un attribut fixe, reconnaissable de loin :
##   maire : écharpe tricolore · adjoint : badge · secretaire : chemise verte · agent : gilet orange + casquette.
## Les pivots des jambes, des bras et de la tête sont exposés pour l'animation.

const SCALE := 0.8
const HEAD_Y := 1.03  ## centre de la tête (cotes de la planche)
const HEAD_SIZE := Vector3(0.62, 0.58, 0.58)
const HEIGHT := (HEAD_Y + HEAD_SIZE.y / 2.0 + 0.06) * SCALE  ## hauteur totale avec les cheveux (≈ 1,1 m)
const ROLES := ["maire", "adjoint", "secretaire", "agent"]
const HAIR_STYLES := ["sides", "bob", "bun", "cap", "short"]

## Nom du nœud créé pour chaque attribut de rôle (utile aux tests et au débogage).
const ATTRIBUTE_NODES := {"maire": "Echarpe", "adjoint": "Badge", "secretaire": "ChemiseVerte", "agent": "Gilet"}

@export var role := ""  ## "" (tenue libre) ou un des ROLES
@export var body_color := Color("2d55a5")
@export var skin_color := Color("f2c8a4")
@export var hair_color := Color("5a3f2c")
@export var pants_color := Color("3c4660")
@export var hair_style := "short"  ## un des HAIR_STYLES
@export var glasses := false
@export var moustache := false
@export var sash := false  ## écharpe tricolore du maire
@export var badge := false  ## badge « Adjoint(e) au maire »
@export var folder := false  ## chemise verte à la main
@export var vest := false  ## gilet orange à bandes
@export var helmet := false  ## casque de chantier

var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var head: Node3D
var _root: Node3D
var _body: Node3D


## Tenue par défaut d'un rôle (propositions de la planche ; seuls les attributs sont fixes).
static func role_outfit(role_name: String) -> Dictionary:
	match role_name:
		"maire":
			return {"body": Palette.MAYOR_SUIT, "skin": Palette.SKINS[0], "hair": Palette.MAYOR_HAIR,
				"pants": Palette.MAYOR_SUIT, "hair_style": "sides", "moustache": true}
		"adjoint":
			return {"body": Palette.DEPUTY_CARDIGAN, "skin": Palette.SKINS[1], "hair": Color("3b2a20"),
				"pants": Palette.DEPUTY_PANTS, "hair_style": "bob", "glasses": true}
		"secretaire":
			return {"body": Palette.SECRETARY_BLOUSE, "skin": Palette.SKINS[2], "hair": Color("6b3f2a"),
				"pants": Color("3c4660"), "hair_style": "bun", "glasses": true}
		"agent":
			return {"body": Palette.AGENT_WORKWEAR, "skin": Palette.SKINS[3], "hair": Color("2a1d16"),
				"pants": Palette.AGENT_PANTS, "hair_style": "cap"}
	return {}


## Rôle des joueurs selon leur place, en attendant le lobby (P7) : J1 maire, J2 adjoint(e)…
static func role_for_slot(slot: int) -> String:
	return ROLES[posmod(slot, ROLES.size())]


## Applique la tenue par défaut et l'attribut fixe du rôle. À appeler avant l'entrée dans l'arbre.
func apply_role(role_name: String) -> void:
	role = role_name
	var o := role_outfit(role_name)
	if o.is_empty():
		if role_name != "":
			Log.warn("personnages", "Rôle inconnu : « %s », tenue libre" % role_name)
		return
	body_color = o["body"]
	skin_color = o["skin"]
	hair_color = o["hair"]
	pants_color = o["pants"]
	hair_style = o["hair_style"]
	glasses = o.get("glasses", false)
	moustache = o.get("moustache", false)


func _ready() -> void:
	# l'attribut fixe du rôle est toujours présent, même si la tenue a été personnalisée
	match role:
		"maire": sash = true
		"adjoint": badge = true
		"secretaire": folder = true
		"agent": vest = true
	_root = Node3D.new()
	_root.name = "Modele"
	_root.scale = Vector3.ONE * SCALE
	add_child(_root)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.1, 0.24, 0.0)
		_root.add_child(leg)
		_part(Vector3(0.16, 0.24, 0.18), Vector3(0, -0.12, 0), pants_color, leg)
		legs.append(leg)
	_body = Node3D.new()
	_root.add_child(_body)
	_part(Vector3(0.5, 0.5, 0.32), Vector3(0, 0.49, 0), body_color)
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.32, 0.7, 0.0)
		arm.rotation.z = s * 0.12
		_body.add_child(arm)
		_part(Vector3(0.13, 0.38, 0.14), Vector3(0, -0.17, 0), body_color, arm)
		_part(Vector3(0.12, 0.1, 0.12), Vector3(0, -0.39, 0), skin_color, arm)
		arms.append(arm)
	head = Node3D.new()
	head.name = "Tete"
	head.position.y = HEAD_Y
	_body.add_child(head)
	_part(HEAD_SIZE, Vector3.ZERO, skin_color, head)
	_build_face()
	_build_hair()
	_build_attributes()


func _build_face() -> void:
	var z := HEAD_SIZE.z / 2.0
	for x: float in [-0.12, 0.12]:
		if glasses:
			_part(Vector3(0.17, 0.13, 0.01), Vector3(x, 0.04, z + 0.005), Palette.INK, head)
			_part(Vector3(0.13, 0.09, 0.01), Vector3(x, 0.04, z + 0.012), Palette.WHITE, head)
		_part(Vector3(0.05, 0.07, 0.01), Vector3(x, 0.04, z + 0.018), Palette.INK, head)
	if moustache:
		_part(Vector3(0.26, 0.06, 0.02), Vector3(0, -0.1, z + 0.01), hair_color, head)
	_part(Vector3(0.12, 0.025, 0.01), Vector3(0, -0.16, z + 0.005), Palette.INK, head)


func _build_hair() -> void:
	var h := hair_color
	match hair_style:
		"sides":  # côtés et nuque, dessus dégarni coloré
			_part(Vector3(0.64, 0.12, 0.6), Vector3(0, 0.3, -0.02), h, head)
			_part(Vector3(0.06, 0.3, 0.5), Vector3(-0.33, 0.02, -0.04), h, head)
			_part(Vector3(0.06, 0.3, 0.5), Vector3(0.33, 0.02, -0.04), h, head)
			_part(Vector3(0.62, 0.3, 0.06), Vector3(0, 0.03, -0.31), h, head)
		"bob":  # coupe au carré
			_part(Vector3(0.66, 0.16, 0.62), Vector3(0, 0.3, 0), h, head)
			_part(Vector3(0.08, 0.46, 0.56), Vector3(-0.34, -0.02, -0.02), h, head)
			_part(Vector3(0.08, 0.46, 0.56), Vector3(0.34, -0.02, -0.02), h, head)
			_part(Vector3(0.64, 0.46, 0.08), Vector3(0, -0.02, -0.31), h, head)
		"bun":  # chignon
			_part(Vector3(0.64, 0.14, 0.6), Vector3(0, 0.3, -0.01), h, head)
			_part(Vector3(0.62, 0.36, 0.06), Vector3(0, 0.05, -0.31), h, head)
			_part(Vector3(0.24, 0.24, 0.22), Vector3(0, 0.42, -0.24), h, head)
		"cap":  # casquette orange (agent technique)
			var cap := _part(Vector3(0.66, 0.14, 0.62), Vector3(0, 0.33, 0), Palette.ORANGE, head)
			cap.name = "Casquette"
			_part(Vector3(0.5, 0.04, 0.24), Vector3(0, 0.27, 0.38), Palette.ORANGE, head)
		_:  # cheveux courts
			_part(Vector3(0.64, 0.14, 0.6), Vector3(0, 0.3, -0.01), h, head)
			_part(Vector3(0.62, 0.22, 0.06), Vector3(0, 0.12, -0.31), h, head)
	if helmet:
		_part(Vector3(0.68, 0.16, 0.64), Vector3(0, 0.36, 0), Palette.YELLOW, head)
		_part(Vector3(0.74, 0.03, 0.7), Vector3(0, 0.29, 0.02), Palette.YELLOW, head)


func _build_attributes() -> void:
	if vest:
		var v := _group("Gilet", Vector3.ZERO, _body)
		_part(Vector3(0.52, 0.4, 0.34), Vector3(0, 0.52, 0), Palette.ORANGE, v)
		for y: float in [0.42, 0.6]:
			_part(Vector3(0.53, 0.04, 0.35), Vector3(0, y, 0), Palette.VEST_STRIPE, v)
	if badge:
		var b := _group("Badge", Vector3(0.12, 0.62, 0.175), _body)
		_part(Vector3(0.17, 0.13, 0.02), Vector3.ZERO, Palette.WHITE, b)
		_part(Vector3(0.17, 0.04, 0.022), Vector3(0, 0.045, 0.001), Palette.BLUE, b)
		_part(Vector3(0.05, 0.05, 0.023), Vector3(-0.05, -0.02, 0.002), Palette.RED, b)
	if sash:
		var s := _group("Echarpe", Vector3(0, 0.5, 0.17), _body)
		s.rotation.z = 0.62
		var cols := [Palette.BLUE, Palette.WHITE, Palette.RED]
		for i in 3:
			_part(Vector3(0.06, 0.62, 0.02), Vector3((i - 1) * 0.06, 0, 0), cols[i], s)
	if folder:  # tenue dans la main droite, suit le balancement du bras
		var f := _group("ChemiseVerte", Vector3(0.05, -0.32, 0.12), arms[1])
		_part(Vector3(0.05, 0.3, 0.24), Vector3.ZERO, Palette.FOLDER_GREEN, f)
		_part(Vector3(0.04, 0.26, 0.2), Vector3(0, 0.03, 0), Palette.PAPER, f)


## Nœud de l'attribut fixe du rôle (null si le personnage n'a pas de rôle).
func role_attribute() -> Node3D:
	if not ATTRIBUTE_NODES.has(role) or _body == null:
		return null
	return _body.find_child(ATTRIBUTE_NODES[role], true, false) as Node3D


func _group(node_name: String, pos: Vector3, parent: Node3D) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	g.position = pos
	parent.add_child(g)
	return g


func _part(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = Painted.material(color, false)
	mi.position = pos
	(parent if parent != null else _body).add_child(mi)
	return mi


## phase avance avec la distance parcourue ; amount de 0 (arrêt) à 1 (pleine marche).
func animate_walk(phase: float, amount: float) -> void:
	var swing := sin(phase) * amount * 0.7
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	arms[0].rotation.x = -swing
	arms[1].rotation.x = swing
	_body.position.y = absf(sin(phase)) * 0.05 * amount
	head.rotation.z = sin(phase * 0.5) * 0.04 * amount
