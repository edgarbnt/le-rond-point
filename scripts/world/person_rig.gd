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
func _recolor() -> void:
	var outfit := PersonModel.role_outfit(model.role)
	if outfit.is_empty() or (outfit["body"] as Color).is_equal_approx(model.body_color):
		return
	var top := "tissu_" + str(look_data(model.look_id()).get("haut", "-"))
	for mi: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for k in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(k) as BaseMaterial3D
			if mat != null and mat.resource_name.begins_with(top):
				var c := mat.duplicate() as BaseMaterial3D
				c.albedo_color = model.body_color
				m.set_surface_override_material(k, c)


## Chaque image, après l'animation de PersonModel : les os suivent leurs pivots (les parents d'abord : BONES).
func update() -> void:
	var globals := {}
	for k in _bones.size():
		var i := _bones[k]
		var now := _model_space(_pivots[k])
		var delta := now * _pivot_rest[k].affine_inverse()  # le mouvement du pivot depuis le repos
		var g := (_to_skel * delta * _to_skel.affine_inverse()) * _bone_rest[k]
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
