class_name Pigeons
extends Node3D
## Les pigeons de la Grand-Place (ticket #317, docs/systemes/13-nouvelle-image.md, « vie du décor »).
##
## Posés sur les pavés, ils marchent en hochant la tête et picorent. Qu'un joueur ou un habitant approche à moins de
## `SCARE` mètres (`SCARE_RUN` s'il court, ou si c'est Pompon qui chasse, ticket #300) : celui-là s'envole dans un bruit
## d'ailes, et ses voisins avec lui, un peu après (une volée, pas un oiseau à la fois). Ils
## vont se percher (le faîtage de la mairie, le toit des panneaux, le monument), attendent, puis redescendent en vol
## plané sur un coin de la place où personne ne se tient. Décor seulement : chaque ordinateur a les siens (rien sur le
## réseau), sans collision ; le hasard a sa graine (les mêmes pigeons partout, les captures stables).

const COUNT := 7
const SCARE := 1.4  ## (mètres) un passant plus près : il s'envole
const SCARE_RUN := 3.2  ## (mètres) un passant qui court (ou le chat qui chasse) : de bien plus loin (ticket #300)
const RUNNING := 4.0  ## (m/s) au-delà, le passant court (marche : 3,2 ; course : 5,6)
const FLOCK := 1.6  ## (mètres) les voisins d'un pigeon qui s'envole s'envolent aussi
const CALM := 2.6  ## (mètres) on ne se pose pas si près d'un passant
const WALK := 0.22  ## (m/s)
const FLY := 3.4  ## (m/s)
const SCALE := 1.15
const GROUND_Y := 0.04  ## le dessus des pavés
## (x, z, demi-largeur x, demi-profondeur z) : là où l'on ne marche pas (monument, bancs, jardinières, panneaux)
const OBSTACLES := [[-3.6, -2.2, 0.75, 0.75], [3.4, -1.2, 0.8, 0.45], [-1.7, 0.6, 0.8, 0.45], [-1.6, -3.55, 0.55, 0.35],
	[1.6, -3.55, 0.55, 0.35], [4.3, -3.5, 1.3, 0.3]]

var area := Rect2(-4.3, -3.2, 8.6, 4.0)  ## (x, z) la place, là où ils se posent
var perches: Array[Vector3] = []
var birds: Array[Dictionary] = []
var scarers: Callable  ## () -> Array : les passants, Vector3 ou Vector4 (w : vitesse) (par défaut : joueurs, habitants, Pompon)
var wing_sounds := 0  ## combien de volées sont parties dans un bruit d'ailes (tests)
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Pigeons"
	_rng.seed = 317
	for x: float in [-2.7, -2.0, 2.0, 2.7]:  # le faîtage de la mairie (le beffroi au milieu)
		perches.append(Vector3(x, 4.61, -6.5))
	for x: float in [3.55, 5.05]:  # le petit toit des panneaux d'affichage
		perches.append(Vector3(x, 2.02, -3.52))
	for c: Vector2 in [Vector2(-0.32, 0.32), Vector2(0.32, -0.32)]:  # la corniche du monument
		perches.append(Vector3(-3.6 + c.x, 0.91, -2.2 + c.y))


func _ready() -> void:
	for i in COUNT:
		var spot := _ground_spot([])
		birds.append(_make_bird(spot))


func _make_bird(at: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "Pigeon%d" % birds.size()
	root.scale = Vector3.ONE * SCALE
	add_child(root)
	var model := Models.instance("pigeon", false)
	root.add_child(model)
	var pivots := {}
	# les pièces qui bougent : la tête (au cou), les ailes (aux épaules)
	for piece: Array in [["tete", Vector3(0.06, 0.15, 0.0)], ["aile_g", Vector3(0.02, 0.14, -0.045)],
			["aile_d", Vector3(0.02, 0.14, 0.045)]]:
		var mi := model.find_child(piece[0], true, false) as Node3D
		var pv := Node3D.new()
		pv.name = "Pivot_" + str(piece[0])
		pv.position = piece[1]
		model.add_child(pv)
		if mi != null:
			mi.get_parent().remove_child(mi)
			pv.add_child(mi)
			mi.position -= piece[1]
		pivots[piece[0]] = pv
	root.position = at
	root.rotation.y = _rng.randf() * TAU
	return {"node": root, "head": pivots["tete"], "wing_g": pivots["aile_g"], "wing_d": pivots["aile_d"],
		"state": "sol", "timer": _rng.randf_range(0.3, 2.0), "goal": at, "from": at, "t": 0.0, "dur": 1.0,
		"peck": 0.0, "phase": _rng.randf() * TAU}


## Un point des pavés, hors des obstacles, loin des passants (`avoid`).
func _ground_spot(avoid: Array) -> Vector3:
	var best := Vector3(area.get_center().x, GROUND_Y, area.get_center().y)
	for k in 24:
		var p := Vector3(_rng.randf_range(area.position.x, area.end.x), GROUND_Y, _rng.randf_range(area.position.y, area.end.y))
		if _blocked(p):
			continue
		var ok := true
		for raw: Variant in avoid:
			var a := _pos(raw)
			if Vector2(a.x - p.x, a.z - p.z).length() < CALM:
				ok = false
		best = p
		if ok:
			break
	return best


func _blocked(p: Vector3) -> bool:
	for o: Array in OBSTACLES:
		if absf(p.x - float(o[0])) < float(o[2]) + 0.1 and absf(p.z - float(o[1])) < float(o[3]) + 0.1:
			return true
	return false


func _passers() -> Array:
	if scarers.is_valid():
		return scarers.call()
	var out: Array = []
	for p in get_tree().get_nodes_in_group("player"):
		var body := p as CharacterBody3D
		var at := (p as Node3D).global_position
		var speed := Vector2(body.velocity.x, body.velocity.z).length() if body != null else 0.0
		out.append(Vector4(at.x, at.y, at.z, speed))
	var v := get_parent() as Village
	if v != null:
		for n: PersonModel in v.all_npcs:
			if is_instance_valid(n) and n.is_visible_in_tree():
				out.append(n.global_position)
	var cat := Pompon.current()
	if cat != null and cat.is_hunting():  # Pompon qui se promène sur la place : les pigeons ne l'attendent pas
		var c := cat.cat_position()
		out.append(Vector4(c.x, c.y, c.z, RUNNING + 1.0))
	return out


func _process(delta: float) -> void:
	step(delta)


## Un pas de simulation (public : les tests avancent le temps eux-mêmes).
func step(delta: float) -> void:
	var passers := _passers()
	for b: Dictionary in birds:
		var node := b["node"] as Node3D
		match str(b["state"]):
			"sol":
				if _scared(node.position, passers):
					_take_off(b, 0.0)
					_wings(node.global_position)
					for o: Dictionary in birds:  # la volée : les voisins suivent, chacun un peu après
						if o != b and o["state"] == "sol" and (o["node"] as Node3D).position.distance_to(node.position) < FLOCK:
							_take_off(o, _rng.randf_range(0.08, 0.35))
					continue
				_walk(b, delta)
			"envol":
				b["timer"] = float(b["timer"]) - delta
				_flap(b, delta, 0.6)
				if float(b["timer"]) <= 0.0:
					_fly_to(b, perches[_rng.randi() % perches.size()], "vol")
			"vol", "retour":
				_fly(b, delta, passers)
			"perche":
				b["timer"] = float(b["timer"]) - delta
				_fold(b, delta)
				(b["head"] as Node3D).rotation.y = sin(float(b["phase"]) + Time.get_ticks_msec() * 0.0007) * 0.5
				if float(b["timer"]) <= 0.0:
					var spot := _ground_spot(passers)
					if not _near(spot, passers, CALM):
						_fly_to(b, spot, "retour")
					else:
						b["timer"] = 2.0


## Un passant (Vector3, ou Vector4 avec sa vitesse en w) à moins de `r` mètres.
func _near(p: Vector3, passers: Array, r: float) -> bool:
	for a: Variant in passers:
		var at := _pos(a)
		if Vector2(at.x - p.x, at.z - p.z).length() < r and absf(at.y - p.y) < 2.0:
			return true
	return false


## Un passant assez près pour faire peur : `SCARE` mètres s'il marche, `SCARE_RUN` s'il court.
func _scared(p: Vector3, passers: Array) -> bool:
	for a: Variant in passers:
		var at := _pos(a)
		var r := SCARE_RUN if a is Vector4 and (a as Vector4).w > RUNNING else SCARE
		if Vector2(at.x - p.x, at.z - p.z).length() < r and absf(at.y - p.y) < 2.0:
			return true
	return false


static func _pos(a: Variant) -> Vector3:
	if a is Vector4:
		return Vector3((a as Vector4).x, (a as Vector4).y, (a as Vector4).z)
	return a as Vector3


## Le bruit d'ailes de la volée : un seul par volée (le premier qui part), pas un par oiseau.
func _wings(at: Vector3) -> void:
	wing_sounds += 1
	Audio.play("ailes", at + Vector3.UP * 0.3)


## Au sol : quelques pas en hochant la tête, puis on picore.
func _walk(b: Dictionary, delta: float) -> void:
	var node := b["node"] as Node3D
	var head := b["head"] as Node3D
	_fold(b, delta)
	var to: Vector3 = b["goal"]
	var d := Vector3(to.x - node.position.x, 0, to.z - node.position.z)
	b["phase"] = float(b["phase"]) + delta
	if d.length() > 0.03:
		node.position += d.normalized() * minf(WALK * delta, d.length())
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-d.z, d.x), minf(1.0, delta * 8.0))
		head.position.x = 0.06 + sin(float(b["phase"]) * 14.0) * 0.012  # la tête qui va et vient, à chaque pas
		head.rotation.z = 0.0
		return
	b["timer"] = float(b["timer"]) - delta
	b["peck"] = maxf(0.0, float(b["peck"]) - delta)
	head.position.x = 0.06
	head.rotation.z = -0.9 * sin(clampf(float(b["peck"]) / 0.25, 0.0, 1.0) * PI)  # un coup de bec
	if float(b["peck"]) <= 0.0 and _rng.randf() < delta * 1.5:
		b["peck"] = 0.25
	if float(b["timer"]) <= 0.0:
		var goal := node.position + Vector3(_rng.randf_range(-0.7, 0.7), 0, _rng.randf_range(-0.7, 0.7))
		if area.has_point(Vector2(goal.x, goal.z)) and not _blocked(goal):
			b["goal"] = goal
		b["timer"] = _rng.randf_range(0.8, 2.5)


func _take_off(b: Dictionary, delay: float) -> void:
	b["state"] = "envol"
	b["timer"] = delay
	(b["head"] as Node3D).rotation.z = 0.0


func _fly_to(b: Dictionary, to: Vector3, state: String) -> void:
	var node := b["node"] as Node3D
	b["from"] = node.position
	b["goal"] = to
	b["t"] = 0.0
	b["dur"] = maxf(0.8, node.position.distance_to(to) / FLY)
	b["state"] = state
	var d := to - node.position
	node.rotation.y = atan2(-d.z, d.x)


func _fly(b: Dictionary, delta: float, passers: Array) -> void:
	var node := b["node"] as Node3D
	b["t"] = float(b["t"]) + delta / float(b["dur"])
	var k := clampf(float(b["t"]), 0.0, 1.0)
	var from: Vector3 = b["from"]
	var to: Vector3 = b["goal"]
	var lift := sin(k * PI) * (0.5 + from.distance_to(to) * 0.12)
	var ease := k * k * (3.0 - 2.0 * k)
	node.position = from.lerp(to, ease) + Vector3.UP * lift
	node.rotation.z = (0.25 if to.y > from.y else -0.15) * sin(k * PI)  # le corps se cabre en montant, plonge en planant
	var gliding := str(b["state"]) == "retour" and k > 0.25 and k < 0.85
	if gliding:
		_glide(b, delta)
	else:
		_flap(b, delta, 1.0)
	if k >= 1.0:
		node.rotation.z = 0.0
		if str(b["state"]) == "vol":
			b["state"] = "perche"
			b["timer"] = _rng.randf_range(6.0, 16.0)
		else:
			b["state"] = "sol"
			b["timer"] = _rng.randf_range(0.5, 1.5)
			if _scared(node.position, passers):
				_take_off(b, 0.2)


func _flap(b: Dictionary, delta: float, strength: float) -> void:
	b["phase"] = float(b["phase"]) + delta * TAU * 7.0
	var a := (0.35 + sin(float(b["phase"])) * 0.95) * strength
	(b["wing_g"] as Node3D).rotation.x = a
	(b["wing_d"] as Node3D).rotation.x = -a


func _glide(b: Dictionary, delta: float) -> void:
	for w: Array in [[b["wing_g"], 1.0], [b["wing_d"], -1.0]]:
		var n := w[0] as Node3D
		n.rotation.x = move_toward(n.rotation.x, 1.2 * float(w[1]), delta * 6.0)


func _fold(b: Dictionary, delta: float) -> void:
	for key: String in ["wing_g", "wing_d"]:
		var n := b[key] as Node3D
		n.rotation.x = move_toward(n.rotation.x, 0.0, delta * 8.0)


## Combien sont en l'air (tests, F3).
func flying() -> int:
	var n := 0
	for b: Dictionary in birds:
		if str(b["state"]) != "sol":
			n += 1
	return n
