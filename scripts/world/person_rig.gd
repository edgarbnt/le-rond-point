class_name PersonRig
extends RefCounted
## Les personnages de la fabrique dans le jeu (tickets #313, #314 ; docs/systemes/13-nouvelle-image.md).
##
## Le modèle (`assets/personnages/<apparence>.glb`, exporté par `tools/kit/personnages_jeu.py`) a un squelette
## simple : racine, buste, tete, bras_g/d, avant_bras_g/d, cuisse_g/d, tibia_g/d. L'animation du jeu ne change pas :
## `PersonModel` anime toujours ses pivots (marcher, porter, s'asseoir, gestes, chute) ; ici, chaque os suit son pivot
## comme s'il y était attaché : le déplacement du pivot depuis le repos, mesuré dans le repère du personnage,
## s'applique à l'os depuis son propre repos. L'ancien modèle à cubes reste en place, invisible (les pivots, les
## attributs et les tests s'en servent).

const PATH := "res://assets/personnages/%s.glb"
## os -> le pivot de PersonModel qui le mène (d : la droite du personnage, arms[0] ; g : sa gauche, arms[1])
const BONES := ["racine", "buste", "tete", "bras_d", "avant_bras_d", "bras_g", "avant_bras_g", "cuisse_d", "tibia_d",
	"cuisse_g", "tibia_g"]

## Les expressions du jeu -> le visage de la fabrique (#315 ; décision de l'auteur du 07/12/2026 : neutre, content,
## fâché, étonné, endormi, gêné, méfiant, ennuyé, ébloui). Les anciens noms du jeu y mènent aussi.
const FACE_OF := {"neutre": "neutre", "content": "content", "fache": "fache", "etonne": "etonne", "endormi": "endormi",
	"gene": "gene", "mefiant": "mefiant", "ennuye": "ennuye", "ebloui": "ebloui",
	"enerve": "fache", "panique": "etonne", "surpris": "etonne", "fier": "content", "hesitant": "gene"}
const FACES := ["neutre", "content", "fache", "etonne", "endormi", "gene", "mefiant", "ennuye", "ebloui"]
const BLINK := 0.13  ## un clignement (s)
const BLINK_EVERY := Vector2(2.5, 6.0)  ## au hasard entre ces deux durées (jamais en même temps que le voisin)

var face := ""  ## le visage montré
var _faces := {}  ## visage -> [[pièce, MeshInstance3D], …]
var _pending := ""
var mouth_open := false  ## la bouche ouverte sur une syllabe (Lips, #369) : la peau « bouche ouverte » est montrée
var _lids_closed := false
var _blink := -1.0  ## temps écoulé dans le clignement (-1 : yeux ouverts)
var _next_blink := 0.0
var model: PersonModel
var scene: Node3D
var skeleton: Skeleton3D
var _bones: Array[int] = []
var _pivots: Array[Node3D] = []
var _pivot_rest: Array[Transform3D] = []  ## le pivot au repos, dans le repère du personnage
var _bone_rest: Array[Transform3D] = []  ## l'os au repos, dans le repère du squelette
var _to_skel := Transform3D.IDENTITY  ## du repère du personnage à celui du squelette


static func path_of(look: String) -> String:
	return PATH % look


static func exists(look: String) -> bool:
	return look != "" and ResourceLoader.exists(path_of(look))


## Pose le modèle de l'apparence sur le personnage ; null s'il n'y en a pas (l'ancien modèle reste alors visible).
static func attach(m: PersonModel, look: String) -> PersonRig:
	if not exists(look):
		return null
	var packed := load(path_of(look)) as PackedScene
	if packed == null:
		return null
	var r := PersonRig.new()
	r.model = m
	r.scene = packed.instantiate() as Node3D
	r.scene.name = "Fabrique"
	m.add_child(r.scene)
	r.skeleton = r.scene.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D \
		if not r.scene.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if r.skeleton == null:
		r.scene.queue_free()
		return null
	r._bind()
	return r


func _pivot_of(bone: String) -> Node3D:
	match bone:
		"racine": return model._root
		"buste": return model._body
		"tete": return model.head
		"bras_d": return model.arms[0]
		"bras_g": return model.arms[1]
		"avant_bras_d": return model.elbows[0]
		"avant_bras_g": return model.elbows[1]
		"cuisse_d": return model.legs[0]
		"cuisse_g": return model.legs[1]
		"tibia_d": return model.knees[0]
		"tibia_g": return model.knees[1]
	return null


func _model_space(n: Node3D) -> Transform3D:
	var t := model.global_transform.affine_inverse() * n.global_transform if model.is_inside_tree() \
		else _local_chain(n)
	return Transform3D(t.basis.orthonormalized(), t.origin)


func _local_chain(n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != model:
		t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## Au repos : les pivots tels que PersonModel les a construits, les os tels que la fabrique les a exportés.
func _bind() -> void:
	_to_skel = _local_chain(skeleton).affine_inverse()
	for b: String in BONES:
		var i := skeleton.find_bone(b)
		var p := _pivot_of(b)
		if i < 0 or p == null:
			Log.warn("personnages", "Os « %s » absent du modèle (%s)" % [b, scene.scene_file_path])
			continue
		_bones.append(i)
		_pivots.append(p)
		_pivot_rest.append(_model_space(p))
		_bone_rest.append(skeleton.get_bone_global_rest(i))
	_vertex_colors()
	for mi: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var parts := String(mi.name).split("__")
		if parts.size() >= 2:
			if not _faces.has(parts[1]):
				_faces[parts[1]] = []
			(_faces[parts[1]] as Array).append([parts[0], mi])
	_next_blink = randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	_recolor()
	# l'ancien modèle s'efface (il garde ses pivots, ses attributs et ses nœuds, pour l'animation et les tests)
	for mi: Node in model._root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	for l: Node in model._root.find_children("*", "Label3D", true, false):
		pass  # (le « Z » du sommeil reste)
	update()


## La bouche (creusée dans la peau) et l'écharpe tricolore ont leurs couleurs par sommet : la matière les prend.
func _vertex_colors() -> void:
	for mi: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for k in mesh.get_surface_count():
			var mat := mesh.surface_get_material(k) as BaseMaterial3D
			if mat != null and (mesh.surface_get_format(k) & Mesh.ARRAY_FORMAT_COLOR) != 0:
				mat.vertex_color_use_as_albedo = true


static var _looks: Dictionary = {}


## L'apparence (data/apparences.json), {} si inconnue.
static func look_data(look: String) -> Dictionary:
	if _looks.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/apparences.json"))
		if d is Dictionary:
			for a: Dictionary in (d as Dictionary).get("personnages", []):
				_looks[str(a["id"])] = a
	return _looks.get(look, {})


## La couleur de tenue choisie au salon (un joueur) teint le haut du modèle : les matières « tissu_<couleur du haut> ».
## Et chaque pièce prend sa matière (`Matters`, ticket #316) d'après le nom de sa matière dans le fichier :
## peau_, tissu_ (et l'écharpe tricolore), cheveux_, lisse_ (chaussures, yeux) ; la bouche garde sa couleur unie.
func _recolor() -> void:
	var outfit := PersonModel.role_outfit(model.role)
	var tinted := not outfit.is_empty() and not (outfit["body"] as Color).is_equal_approx(model.body_color)
	var top := "tissu_" + str(look_data(model.look_id()).get("haut", "-"))
	for mi: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for k in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(k) as BaseMaterial3D
			if mat == null:
				continue
			var nm := mat.resource_name
			var color := model.body_color if tinted and nm.begins_with(top) else mat.albedo_color
			var kind := matter_of(nm)
			if kind != "":
				m.set_surface_override_material(k, Matters.material(kind, color))
			elif tinted and nm.begins_with(top):
				var c := mat.duplicate() as BaseMaterial3D
				c.albedo_color = color
				m.set_surface_override_material(k, c)


## La matière d'une pièce d'après le nom de sa matière dans le fichier de la fabrique ("" : la garder).
static func matter_of(material_name: String) -> String:
	if material_name.begins_with("peau_bouche") and material_name.ends_with("_1"):
		return ""  # (l'intérieur de la bouche)
	for prefix: String in ["peau", "tissu", "cheveux", "lisse"]:
		if material_name.begins_with(prefix + "_"):
			return prefix
	if material_name.begins_with("tricolore") or material_name.begins_with("gilet"):
		return "tissu"
	if material_name in ["oeil", "pupille"]:
		return "lisse"
	return ""


## Le visage d'une expression du jeu ; il change pendant un clignement (on ne voit jamais le visage sauter).
func set_face(expression: String, now := false) -> void:
	var f := str(FACE_OF.get(expression, "content"))
	if not _faces.has(f):
		f = "neutre" if _faces.has("neutre") else face
	if f == face and _pending == "":
		return
	if now or face == "":
		face = f
		_pending = ""
		_show(false)
		return
	_pending = f
	_blink = 0.0


## Montre le visage `face` ; `closed` : les paupières du visage endormi, sans pupilles, par-dessus (le clignement).
func _show(closed: bool) -> void:
	_lids_closed = closed
	var skin := speaking_face() if mouth_open else face  # (la peau porte la bouche : seule elle change en parlant)
	for f: String in _faces:
		for pm: Array in _faces[f]:
			var part := str(pm[0])
			var mi := pm[1] as MeshInstance3D
			var lid := part == "paupiere" or part == "pupille"
			if part == "tete_peau":
				mi.visible = f == skin
			else:
				mi.visible = (f == face and not (closed and lid)) or (closed and f == "endormi" and part == "paupiere")


## Le visage dont la peau a la bouche ouverte : « parle » si la fabrique l'a fait, sinon la bouche ronde de l'étonné.
func speaking_face() -> String:
	for f: String in ["parle", "etonne"]:
		if _faces.has(f):
			return f
	return face


## Ouvre ou ferme la bouche (une syllabe, Lips) ; endormi, elle reste fermée.
func set_mouth(open: bool) -> void:
	open = open and face != "endormi"
	if open == mouth_open or _faces.is_empty():
		return
	mouth_open = open
	_show(_lids_closed)


func _blink_step(delta: float) -> void:
	if _faces.is_empty() or delta <= 0.0:
		return
	if _blink < 0.0:
		_next_blink -= delta
		if _next_blink <= 0.0 and face != "endormi":
			_blink = 0.0
		return
	if _blink == 0.0:
		_show(true)
	_blink += delta
	if _pending != "" and _blink >= BLINK * 0.5:  # (au milieu du clignement : le nouveau visage)
		face = _pending
		_pending = ""
		_show(true)
	if _blink >= BLINK:
		_blink = -1.0
		_next_blink = randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
		_show(false)


## Chaque image, après l'animation de PersonModel : les os suivent leurs pivots (les parents d'abord : BONES), le
## visage cligne.
func update(delta := 0.0) -> void:
	_blink_step(delta)
	var globals := {}
	for k in _bones.size():
		var i := _bones[k]
		var now := _model_space(_pivots[k])
		var move := now * _pivot_rest[k].affine_inverse()  # le mouvement du pivot depuis le repos
		var g := (_to_skel * move * _to_skel.affine_inverse()) * _bone_rest[k]
		globals[i] = g
		var parent := skeleton.get_bone_parent(i)
		var local := g
		if parent >= 0:
			var pg: Transform3D = globals.get(parent, skeleton.get_bone_global_pose(parent))
			local = pg.affine_inverse() * g
		skeleton.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_position(i, local.origin)


## Le creux de la main droite, dans le repère du monde (là où se tient l'outil).
func right_hand() -> Transform3D:
	var i := skeleton.find_bone("main_d")
	return skeleton.global_transform * skeleton.get_bone_global_pose(i)


## Le creux de la main gauche (ticket #298 : le carnet, le journal à deux mains).
func left_hand() -> Transform3D:
	var i := skeleton.find_bone("main_g")
	return skeleton.global_transform * skeleton.get_bone_global_pose(i)
