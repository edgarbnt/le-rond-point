class_name OccupationPlayer
extends RefCounted
## Joue l'occupation d'un habitant (ticket #298) : la pose en boucle (`Occupations.pose`), l'objet dans la main, les
## sons. Tout se fait en douceur : la pose entre et sort en BLEND secondes, un objet paraît et disparaît en grandissant
## ou en rétrécissant (jamais d'un coup), et quand on lui parle, l'habitant pose son objet (il se penche, l'objet
## descend jusqu'au sol, « poser »), puis le reprend quand on s'en va.
## Porté par `PersonModel` (`occupation`) ; ce qu'il fait se décide avec l'heure de la partie (`Schedules`), donc pareil
## sur tous les ordinateurs ; la pause d'une conversation reste locale, comme la conversation.

const BLEND := 0.35  ## (s) la pose entre ou sort
const DROP := 0.5  ## (s) l'objet descend se poser, ou remonte dans la main
const SWAP := 0.3  ## (s) un objet paraît ou disparaît
const FLOOR := 0.3  ## un objet posé plus bas que ça est par terre : on se penche pour le poser

var wanted := ""  ## l'activité demandée (par l'heure ; "" : aucune)
var current := ""  ## l'activité jouée (elle change quand l'objet d'avant a disparu)
var paused := false  ## on lui parle : il pose son objet et se tourne
var weight := 0.0  ## part de la pose de l'activité (0 à 1)
var drop := 0.0  ## 0 : l'objet en main ; 1 : posé
var time := 0.0  ## temps dans la boucle
var offset := 0.0  ## décalage de la boucle (deux habitants ne balaient pas en mesure)
var tool: Node3D  ## l'objet tenu
var decor: Node3D  ## ce qui va avec (le pot de fleurs de Monique)
var _size := 0.0  ## taille de l'objet (0 à 1)
var _ground := Transform3D.IDENTITY  ## où il est posé (monde), choisi au moment de le poser
var _dropping := false
var _pose := {}  ## la pose de cet instant (l'objet s'incline avec elle)


func activity() -> Dictionary:
	return Occupations.activity(current)


## Un pas de temps : `can_pose` : rien d'autre n'occupe ses bras (il ne marche pas, ne tombe pas, ne fait pas de geste) ;
## `walking` : il marche (l'objet se range le temps du trajet : un balai entre les jambes, non). Rend la pose à
## appliquer (vide : aucune) ; `weight` dit sa part.
func step(model: PersonModel, delta: float, can_pose: bool, walking := false) -> Dictionary:
	if wanted != current:
		# l'objet d'avant disparaît d'abord (et la pose s'efface), puis le nouveau paraît
		weight = move_toward(weight, 0.0, delta / BLEND)
		_size = move_toward(_size, 0.0, delta / SWAP)
		if _size <= 0.0 and weight <= 0.0:
			_switch(model)
	else:
		var a := activity()
		var target := 1.0 if current != "" and can_pose and not paused and drop <= 0.0 else 0.0
		weight = move_toward(weight, target, delta / BLEND)
		_size = move_toward(_size, 1.0 if current != "" and (not walking or drop > 0.0) else 0.0, delta / SWAP)
		_step_drop(model, delta, a)
	if weight > 0.0:
		time += delta
		if model.is_inside_tree() and model.is_visible_in_tree() and weight > 0.5:
			for s: Array in Occupations.sounds_between(current, time + offset, delta):
				Audio.play(s[0], model.global_position + Vector3.UP * 0.5, s[1])
	if decor != null:
		decor.scale = Vector3.ONE * maxf(_ease(_size), 0.001)
	if weight <= 0.0 or current == "":
		_pose = {}
		return {}
	_pose = Occupations.pose(current, time + offset)
	return _pose


## Pendant une conversation : l'objet descend se poser à côté de lui, puis remonte quand on s'en va.
func _step_drop(model: PersonModel, delta: float, a: Dictionary) -> void:
	var want := 1.0 if paused and current != "" and a.has("au_sol") else 0.0
	if want > 0.0 and weight > 0.05:
		return  # d'abord il quitte la pose
	if want > 0.0 and drop <= 0.0 and not _dropping:
		_dropping = true
		var spot: Dictionary = a["au_sol"]
		_ground = model.global_transform.orthonormalized() * Transform3D(Basis.from_euler(Occupations.euler(spot.get("rotation"))),
			Occupations.euler(spot.get("position")))
		if _ground.origin.y < FLOOR:
			model.play_gesture("pencher")
	if want <= 0.0 and drop >= 1.0 and _dropping:
		_dropping = false
		if _ground.origin.y < FLOOR:
			model.play_gesture("pencher")
		if model.is_inside_tree():
			Audio.play("prendre", _ground.origin, -16.0)
	var before := drop
	drop = move_toward(drop, want, delta / DROP)
	if before < 1.0 and drop >= 1.0 and model.is_inside_tree():
		Audio.play("poser", _ground.origin, -16.0)


func _switch(model: PersonModel) -> void:
	if tool != null:
		tool.queue_free()
		tool = null
	if decor != null:
		decor.queue_free()
		decor = null
	current = wanted
	time = 0.0
	drop = 0.0
	_dropping = false
	var a := activity()
	if current == "" or a.is_empty():
		return
	var model_name := str(a.get("objet", ""))
	if model_name != "" and Models.exists(model_name):
		tool = Models.instance(model_name, false)
		tool.name = "Occupation"
		tool.top_level = true
		tool.scale = Vector3.ONE * 0.001
		model.add_child(tool)
	if a.has("decor") and model.is_inside_tree():
		var d: Dictionary = a["decor"]
		if Models.exists(str(d.get("modele", ""))):
			decor = Models.instance(str(d["modele"]))
			decor.name = "OccupationDecor"
			decor.top_level = true
			model.add_child(decor)
			decor.global_transform = model.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Occupations.euler(d.get("position")))
			decor.scale = Vector3.ONE * 0.001


## Place l'objet : dans la main (ou les deux), ou posé ; appelé après la pose et le squelette.
func place(model: PersonModel) -> void:
	if tool == null:
		return
	var a := activity()
	var grip: Dictionary = a.get("en_main", {})
	var hand := str(a.get("main", "droite"))
	var frame := str(a.get("repere", "corps" if hand == "deux" else "main"))
	var tilt := Basis(Vector3.RIGHT, float(_pose.get("incline", 0.0)) * weight)
	var held := hand_frame(model, hand, frame) * Transform3D(
		Basis.from_euler(Occupations.euler(grip.get("rotation"))) * tilt, Occupations.euler(grip.get("position")))
	var at := held
	if drop > 0.0:
		var k := smoothstep(0.0, 1.0, drop)
		var origin := held.origin.lerp(_ground.origin, k) + Vector3.UP * sin(k * PI) * 0.08
		at = Transform3D(Basis(held.basis.get_rotation_quaternion().slerp(_ground.basis.get_rotation_quaternion(), k)), origin)
	tool.global_transform = at.orthonormalized().scaled_local(Vector3.ONE * maxf(_ease(_size), 0.001))


## Le repère de la main (monde) : à la main droite, à la gauche, ou entre les deux ; l'objet tourne avec l'avant-bras
## (« main »), le buste (« corps ») ou le personnage seul (« debout » : l'arrosoir pend droit, la tasse reste à plat).
static func hand_frame(model: PersonModel, hand: String, frame := "main") -> Transform3D:
	var at := model.right_hand().origin
	if hand == "deux":
		at = (model.right_hand().origin + model.left_hand().origin) / 2.0
	elif hand == "gauche":
		at = model.left_hand().origin
	var basis := model.global_basis.orthonormalized()
	if frame == "corps":
		basis = (model.global_transform * model.body_frame()).basis.orthonormalized()
	elif frame == "main":
		basis = model.elbows[1 if hand == "gauche" else 0].global_basis.orthonormalized()
	return Transform3D(basis, at)


static func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func free_nodes() -> void:
	for n: Node3D in [tool, decor]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	tool = null
	decor = null
