class_name CutsceneCast
extends Node3D
## Les acteurs d'une cinématique (ticket #262) : véhicules, files de voitures, personnages assis dedans, construits
## d'après la liste « acteurs » d'un fichier de data/cinematiques/ (voir CutsceneData), et les actions qu'on leur fait
## faire : avancer, aller quelque part, regarder, changer d'expression, faire un geste ou une émote, klaxonner.
##
## Les déplacements sont calculés d'après le temps de la cinématique (`update(t)`), pas par des tweens : on peut
## sauter en avant (passer, captures) et retrouver exactement la même scène.

const VEHICLE_SCALE := 1.45  ## tracteurs, camions : à l'échelle des personnages de 1,4 m (ticket #116)
const CAR_SCALE := 1.2  ## les voitures : une par voie (ticket #233 ; 1,95 m de large)
const WORLD_EDGE := 26.0  ## au-delà, plus de sol : un véhicule qui sort du village disparaît (et réapparaît en revenant)
const TURN_TIME := 0.35  ## (regarder) le buste se tourne
const TURN_WEIGHT := 0.6  ## (regarder) on se tourne aux trois cinquièmes : le buste, pas tout le corps

var actors: Dictionary = {}  ## id -> Node3D
var groups: Dictionary = {}  ## id d'une file -> [ids de ses véhicules]
var hidden: Dictionary = {}  ## acteur -> vrai : caché par la cinématique (le bord du monde ne le montre pas)
var _moves: Array[Dictionary] = []  ## {node, from, to, start, length, curve}
var _turns: Array[Dictionary] = []  ## {node, from, to, start}
var _rest_yaw: Dictionary = {}  ## personne -> son orientation de départ (regarder « devant »)
var _stand_ins: Array[String] = []  ## les PNJ du village que jouent des acteurs (cachés pendant la cinématique)
var _hidden_npcs: Dictionary = {}  ## PNJ caché -> sa visibilité d'avant


func _init() -> void:
	name = "Acteurs"


## Construit les acteurs (dans l'ordre : un passager après sa voiture).
func build(specs: Array) -> void:
	for a: Dictionary in specs:
		var id := str(a.get("id", ""))
		match str(a.get("type", "")):
			"file":
				var list: Array = []
				var start := CutsceneData.vec(a.get("position"))
				var step := CutsceneData.vec(a.get("pas"), Vector3(0, 0, 3.6))
				var types: Array = a.get("types", ["voiture"])
				var colors: Array = a.get("couleurs", ["c8553d"])
				var drivers: Array = a.get("conducteurs", [""])
				for k in int(a.get("nombre", 0)):
					var vid := "%s_%d" % [id, k]
					_vehicle(vid, str(types[k % types.size()]), Color(str(colors[k % colors.size()])), start + step * k,
						str(a.get("cap", "-z")), str(drivers[k % drivers.size()]), true)
					list.append(vid)
				groups[id] = list
			"personne":
				_person(id, a)
			var type:
				_vehicle(id, type, Color(str(a.get("couleur", "2d55a5"))), CutsceneData.vec(a.get("position")),
					str(a.get("cap", "-z")), str(a.get("conducteur", "")), a.has("conducteur"))
				if not bool(a.get("visible", true)):
					set_shown(id, false)


## (Après `build`, si les acteurs sont déjà dans l'arbre.)
func hide_stand_ins() -> void:
	_hide_stand_ins(true)


## Les acteurs que désigne un évènement : un id, une file, une liste, ou « tous ».
func resolve(who: Variant) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var ids: Array = []
	if who is Array:
		ids = who
	elif str(who) == "tous":
		ids = actors.keys()
	else:
		ids = [who]
	for id: Variant in ids:
		if groups.has(str(id)):
			for g: String in groups[str(id)]:
				out.append(actors[g])
		elif actors.has(str(id)):
			out.append(actors[str(id)])
	return out


func actor(id: String) -> Node3D:
	return actors.get(id) as Node3D


## Montre ou cache un acteur (ou une file).
func set_shown(who: Variant, on: bool) -> void:
	for n in resolve(who):
		hidden[n] = not on
		n.visible = on and _inside(n)


## Fait avancer (droit devant lui) de `distance` mètres, à partir de l'instant `start`, en `length` secondes.
func advance(who: Variant, distance: float, start: float, length: float, curve := "lineaire") -> void:
	for n in resolve(who):
		var forward := -n.global_basis.z
		forward.y = 0.0
		_move(n, n.position + forward.normalized() * distance, start, length, curve)


## Fait aller jusqu'à ce point.
## `turn` : il se tourne dans le sens de la marche (la première voiture qui fait le tour du rond-point, ticket #291).
func go_to(who: Variant, to: Vector3, start: float, length: float, curve := "douce", turn := false) -> void:
	for n in resolve(who):
		_move(n, to, start, length, curve, turn)


func _move(n: Node3D, to: Vector3, start: float, length: float, curve: String, turn := false) -> void:
	var from := n.position
	_moves = _moves.filter(func(m: Dictionary) -> bool: return m["node"] != n)  # le nouveau mouvement remplace l'ancien
	_moves.append({"node": n, "from": from, "to": to, "start": start, "length": maxf(length, 0.001), "curve": curve,
		"turn": turn})


## Une personne se tourne vers un acteur (« devant » : reprend sa place) ; une voiture ne se tourne pas.
func look(who: Variant, target: String, start: float) -> void:
	for n in resolve(who):
		var p := n as PersonModel
		if p == null:
			continue
		if not _rest_yaw.has(p):
			_rest_yaw[p] = p.rotation.y
		var rest: float = _rest_yaw[p]
		var goal := rest
		var other := actor(target)
		if target != "devant" and other != null:
			var to := other.global_position - p.global_position
			var world := atan2(to.x, to.z)  # (un personnage regarde vers +z)
			var parent_yaw := (p.get_parent() as Node3D).global_rotation.y if p.get_parent() is Node3D else 0.0
			goal = rest + angle_difference(rest, world - parent_yaw) * TURN_WEIGHT
		_turns = _turns.filter(func(m: Dictionary) -> bool: return m["node"] != p)
		_turns.append({"node": p, "from": p.rotation.y, "to": goal, "start": start})


func set_expression(who: Variant, expression: String) -> void:
	for n in resolve(who):
		if n is PersonModel:
			(n as PersonModel).set_expression(expression)


func gesture(who: Variant, gesture_name: String) -> void:
	for n in resolve(who):
		if n is PersonModel:
			(n as PersonModel).play_gesture(gesture_name)


func emote(who: Variant, emote_name: String) -> void:
	for n in resolve(who):
		if n is PersonModel:
			(n as PersonModel).play_emote(emote_name)


## Un klaxon : le son, dans l'espace, et son onomatopée qui saute au-dessus du véhicule (ticket #218 : on comprend
## sans lire). `sound` "" : l'onomatopée seule (« … »).
func honk(who: Variant, text: String, sound: String, pitch := 1.0) -> void:
	for n in resolve(who):
		var at := n.global_position
		if sound != "" and Sounds.named(sound) != null:
			var horn := AudioStreamPlayer3D.new()
			horn.stream = Sounds.named(sound)
			horn.pitch_scale = pitch
			horn.unit_size = 8.0
			add_child(horn)
			horn.global_position = at + Vector3(0, 1, 0)
			horn.play()
			horn.finished.connect(horn.queue_free)
		if text == "":
			continue
		var l := Label3D.new()
		l.text = text
		l.font = Fonts.title()
		l.font_size = 96
		l.pixel_size = 0.006
		l.modulate = Palette.RED
		l.outline_size = 20
		l.outline_modulate = Color.WHITE
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		add_child(l)
		l.global_position = at + Vector3(0, 2.3, 0)
		l.scale = Vector3.ONE * 0.3
		var t := l.create_tween()
		t.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(l, "position:y", l.position.y + 0.6, 1.0)
		t.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_ease(Tween.EASE_IN)
		t.tween_callback(l.queue_free)


## Pose les acteurs à l'instant `t` de la cinématique (déplacements, regards).
func update(t: float) -> void:
	var done: Array[Dictionary] = []
	for m in _moves:
		var n: Node3D = m["node"]
		if not is_instance_valid(n) or t < float(m["start"]):
			continue
		var k := (t - float(m["start"])) / float(m["length"])
		n.position = (m["from"] as Vector3).lerp(m["to"], CutsceneData.ease(str(m["curve"]), k))
		var dir: Vector3 = (m["to"] as Vector3) - (m["from"] as Vector3)
		if bool(m.get("turn", false)) and Vector2(dir.x, dir.z).length() > 0.01:
			n.rotation.y = atan2(dir.x, dir.z) if n is PersonModel else atan2(-dir.x, -dir.z)
		if k >= 1.0:
			done.append(m)
		_show_if_inside(n)
	for m in done:
		_moves.erase(m)
	for m in _turns:
		var p: Node3D = m["node"]
		if is_instance_valid(p) and t >= float(m["start"]):
			var k := CutsceneData.ease("douce", (t - float(m["start"])) / TURN_TIME)
			p.rotation.y = lerp_angle(float(m["from"]), float(m["to"]), k)


# ---------------------------------------------------------------- construction

func _vehicle(id: String, type: String, color: Color, pos: Vector3, heading: String, driver: String, with_driver: bool) -> void:
	var v := Node3D.new()
	v.name = id
	v.position = pos
	var dir: Vector3 = CutsceneData.HEADINGS.get(heading, Vector3(0, 0, -1))
	v.rotation.y = atan2(-dir.x, -dir.z)  # l'avant (-z) vers le cap
	add_child(v)
	var body := Node3D.new()
	v.add_child(body)
	match type:
		"tracteur", "camion":
			body.scale = Vector3.ONE * VEHICLE_SCALE
			body.rotation.y = PI / 2.0  # (leurs modèles regardent vers +x) l'avant vers -z, comme les voitures
			if type == "tracteur":
				VehicleStyle.tractor(body, color)
			else:
				VehicleStyle.truck(body, color)
		_:
			body.scale = Vector3.ONE * CAR_SCALE
			VehicleStyle.car(body, color)
	actors[id] = v
	if with_driver and type == "voiture":
		var p := PersonModel.new()
		p.name = "Conducteur"
		p.sitting = true
		p.set_expression(driver if FaceArt.is_known(driver) else FaceArt.DEFAULT)
		p.position = _seat(0)
		p.rotation.y = PI  # face à la route
		v.add_child(p)
		actors[id + "_conducteur"] = p
	_show_if_inside(v)


func _person(id: String, a: Dictionary) -> void:
	var p := PersonModel.new()
	p.name = id
	if str(a.get("role", "")) != "":
		p.apply_role(str(a["role"]))
	if a.has("pnj"):
		_dress_as(p, str(a["pnj"]))
	p.rotation.y = float(a.get("angle", 0.0))
	if a.has("expression"):
		p.set_expression(str(a["expression"]))
	var parent := actor(str(a.get("dans", "")))
	if parent != null:
		p.sitting = true
		p.position = _seat(int(a.get("place", 0)))
		p.rotation.y = PI
		parent.add_child(p)
	else:
		p.position = CutsceneData.vec(a.get("position"))
		add_child(p)
	actors[id] = p


## Un habitant du village (data/habitants.json) joué par un acteur : son apparence ; le vrai se cache (ticket #288).
func _dress_as(p: PersonModel, npc_role: String) -> void:
	var h := Residents.by_npc(npc_role)
	if h.is_empty():
		Log.warn("cinematique", "Habitant inconnu : " + npc_role)
		return
	var look: Dictionary = h.get("apparence", {})
	var o := Residents.look_options(h)
	p.look = str(PersonModel.LOOK_OF.get(str(h["id"]), str(h["id"])))  # son apparence de la fabrique (#314)
	p.body_color = Color(str(look.get("corps", "2d55a5")))
	p.hair_color = Color(str(look.get("cheveux", "5a3f2c")))
	p.hair_style = str(o.get("hair_style", p.hair_style))
	p.expression = str(o.get("expression", p.expression))
	p.helmet = bool(o.get("helmet", false))
	p.vest = bool(o.get("vest", false))
	p.glasses = bool(o.get("glasses", false))
	if o.has("pants"):
		p.pants_color = o["pants"]
	_stand_ins.append(npc_role)


## Les vrais PNJ que jouent des acteurs se cachent pendant la cinématique, et reviennent après.
func _enter_tree() -> void:
	_hide_stand_ins(true)


func _exit_tree() -> void:
	_hide_stand_ins(false)


func _hide_stand_ins(hide: bool) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village == null:
		return
	for role: String in _stand_ins:
		var npc: Node3D = village.npcs.get(role, null)
		if npc != null:
			if hide and not _hidden_npcs.has(npc):
				_hidden_npcs[npc] = npc.visible
				npc.visible = false
				npc.set_meta("en_scene", true)  # (les emplois du temps le laissent caché)
			elif not hide and _hidden_npcs.has(npc):
				npc.visible = bool(_hidden_npcs[npc])
				npc.remove_meta("en_scene")


## La place d'un passager dans une voiture (0 conducteur, 1 passager, 2 et 3 à l'arrière), hanches sur l'assise.
static func _seat(k: int) -> Vector3:
	var seat: Vector2 = VehicleStyle.CAR_SEATS[clampi(k, 0, 3)] * CAR_SCALE
	return Vector3(seat.x, VehicleStyle.CAR_SEAT_TOP * CAR_SCALE - PersonDetails.HIP * PersonModel.SCALE, seat.y)


func _inside(n: Node3D) -> bool:
	if not n.is_inside_tree():
		return Vector2(n.position.x, n.position.z).length() < WORLD_EDGE
	return Vector2(n.global_position.x, n.global_position.z).length() < WORLD_EDGE


func _show_if_inside(n: Node3D) -> void:
	if n is PersonModel:
		return
	n.visible = not bool(hidden.get(n, false)) and _inside(n)
