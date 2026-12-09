class_name Pompon
extends Node
## Pompon, le chat de Mme Clocher (ticket #300, docs/systemes/12-personnages-vivants.md, « Les animaux »).
##
## Un objet comme les autres (« chat_1 », data/objets.json) : on le prend, on le porte, il saute des bras. Laissé à
## lui-même, il suit ses habitudes (data/animaux.json) : il dort devant chez Monique la nuit, l'attend sur le parvis
## le matin, chasse les pigeons sur la place, fait la sieste au soleil, rentre le soir.
##
## - L'hôte le promène : l'objet est figé (cinématique) et posé le long d'un chemin de la grille (NavGrid) ; sa
##   position part sur le réseau comme celle de tout objet. Porté, lancé ou coincé par sa quête (meta « fige » : sur
##   le toit ; « attend » : descendu, il attend qu'on le porte à Monique), l'hôte le laisse faire.
## - Chaque ordinateur l'anime (pattes, queue, tête) d'après ce qu'il voit : il bouge (il marche), il est porté (il
##   pendouille et ronronne), sinon la pose de l'heure (assis ou roulé en boule). Rien d'autre sur le réseau.

const DATA_PATH := "res://data/animaux.json"
const GROUP := "pompon"
const ARRIVE := 0.08  ## (m) assez près d'un point du chemin
const WALKING := 0.12  ## (m/s) au-delà, on le voit marcher
const FLOOR_BELOW := 0.35  ## une surface plus basse que ça est un sol (pas une table)
## Les pivots des pièces qui bougent (tools/kit/objets.py, chat ; repère du jeu : x vers l'avant, y en haut).
const PIVOTS := {"tete": Vector3(0.09, 0.17, 0.0), "queue": Vector3(-0.15, 0.14, 0.0),
	"patte_av_g": Vector3(0.06, 0.08, -0.05), "patte_av_d": Vector3(0.06, 0.08, 0.05),
	"patte_ar_g": Vector3(-0.12, 0.08, -0.05), "patte_ar_d": Vector3(-0.12, 0.08, 0.05)}
const LEGS := ["patte_av_g", "patte_ar_d", "patte_av_d", "patte_ar_g"]  ## (les deux premières avancent ensemble)

static var _data := {}

var cat: Prop  ## l'objet chat (trouvé dans les objets si nul ; les tests le donnent)
var village: Village  ## (donné par main) ses sols, et sa grille des chemins
var nav: NavGrid  ## la grille des chemins (construite à la première course, sans les habitants ; les tests la donnent)
var hour_source := Callable()  ## () -> float : l'heure (par défaut : l'état de la partie)
var ground := Callable()  ## (x, z) -> float : le sol sous ce point (par défaut : les sols du village)

# (hôte) la promenade
var driving := false
var route: Array[Vector3] = []
var slot := -1  ## l'habitude en cours (rang dans « habitudes »)
var _pause := 0.0
var _rest := 0.0
var _last_point := -1
var _rng := RandomNumberGenerator.new()

# (chaque ordinateur) l'animation
var pose := "assis"  ## marche, porte, assis, dormir (tests)
var forced_pose := ""  ## (vitrine) cette pose, quoi qu'il fasse
var _rig := {}  ## pièce -> pivot
var _body: Node3D  ## le modèle du kit (tout le chat), qu'on penche et qu'on baisse
var _body_y := 0.0
var _last_pos := Vector3.INF
var _speed := 0.0
var _phase := 0.0
var _was_carried := false
var _purr := 0.0
var _groom := 0.0


func _init() -> void:
	name = "Pompon"
	_rng.seed = 300


func _ready() -> void:
	add_to_group(GROUP)


static func current() -> Pompon:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as Pompon if tree != null else null


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_data = (parsed as Dictionary).get("pompon", {}) if parsed is Dictionary else {}
	return _data


## L'habitude de cette heure : son rang dans « habitudes » (la dernière commencée).
static func slot_at(hour: float) -> int:
	var habits: Array = data().get("habitudes", [])
	var best := 0
	for i in habits.size():
		if hour >= float(habits[i].get("de", 0.0)):
			best = i
	return best


static func habit(index: int) -> Dictionary:
	var habits: Array = data().get("habitudes", [])
	return habits[clampi(index, 0, habits.size() - 1)] if not habits.is_empty() else {}


func _cat() -> Prop:
	if cat != null and is_instance_valid(cat):
		return cat
	var props := Props.current()
	cat = props.find(str(data().get("objet", "chat_1"))) if props != null else null
	return cat


func _hour() -> float:
	if hour_source.is_valid():
		return float(hour_source.call())
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	return state.hour if state != null else 12.0


func cat_position() -> Vector3:
	return cat.global_position if cat != null and is_instance_valid(cat) else Vector3.INF


## Il se promène sur la place à l'heure de la chasse : les pigeons s'envolent devant lui (Pigeons).
func is_hunting() -> bool:
	return pose == "marche" and bool(habit(slot_at(_hour())).get("chasse", false))


func _physics_process(delta: float) -> void:
	step(delta)


## Un pas (public : les tests avancent le temps eux-mêmes).
func step(delta: float) -> void:
	var c := _cat()
	if c == null:
		return
	if c.is_multiplayer_authority():
		_drive(c, delta)
	_animate(c, delta)


# ---------------------------------------------------------------- l'hôte le promène

func _drive(c: Prop, delta: float) -> void:
	if c.is_carried():  # dans les bras : il se laisse faire ; posé, il reste assis un moment
		driving = false
		route.clear()
		slot = -1
		_pause = float(data().get("pause", 6.0))
		if c.has_meta("attend"):  # descendu du toit, il attendait qu'on le prenne (quête du chat)
			c.remove_meta("attend")
		return
	if c.has_meta("fige") or c.has_meta("attend"):
		driving = false
		return
	if not driving:
		if c.is_flying() or c.linear_velocity.length() > 0.15:
			return  # il retombe sur ses pattes
		_pause -= delta
		if _pause > 0.0:
			return
		_take(c)
	var now := slot_at(_hour())
	if now != slot:
		slot = now
		_rest = 0.0
		_plan(c, habit(slot))
	if not route.is_empty():
		_walk(c, delta)
		return
	if str(habit(slot).get("faire", "")) == "flaner":
		_rest -= delta
		if _rest <= 0.0:
			var range_: Array = data().get("flane", [5.0, 11.0])
			_rest = _rng.randf_range(float(range_[0]), float(range_[1]))
			_plan(c, habit(slot))


## L'hôte le prend en main : figé (il ne roule plus, ne se renverse plus), debout, tourné comme il était.
func _take(c: Prop) -> void:
	c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	c.freeze = true
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	var f := c.global_basis.x
	var yaw := atan2(-f.z, f.x) if Vector2(f.x, f.z).length() > 0.1 else 0.0
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), _on_ground(c.global_position))
	driving = true
	slot = -1
	Log.info("animaux", "Pompon reprend sa vie en (%.2f ; %.2f ; %.2f)" % [c.global_position.x, c.global_position.y, c.global_position.z])


## Le chemin vers le lieu de l'habitude (ou, pour flâner, vers un autre de ses points).
func _plan(c: Prop, h: Dictionary) -> void:
	var to := Vector3.INF
	if h.has("ou"):
		var p: Array = h["ou"]
		to = Vector3(float(p[0]), 0, float(p[1]))
	elif h.has("points"):
		var points: Array = h["points"]
		var k := _rng.randi() % points.size()
		if k == _last_point and points.size() > 1:
			k = (k + 1) % points.size()
		_last_point = k
		to = Vector3(float(points[k][0]), 0, float(points[k][1]))
	route.clear()
	if to == Vector3.INF or Vector2(to.x - c.global_position.x, to.z - c.global_position.z).length() < 0.3:
		return
	if nav == null:
		nav = NavGrid.build(village, false) if village != null else null
	if nav == null:
		route.append(to)
		return
	for p: Vector3 in nav.path(c.global_position, to):
		route.append(p)


func _walk(c: Prop, delta: float) -> void:
	var at := c.global_position
	var to := route[0]
	var d := Vector3(to.x - at.x, 0, to.z - at.z)
	var speed := float(data().get("vitesse", 0.7))
	if d.length() <= maxf(ARRIVE, speed * delta):
		route.remove_at(0)
		c.global_position = _on_ground(Vector3(to.x, at.y, to.z))
		return
	var next := at + d.normalized() * speed * delta
	var yaw := atan2(-d.z, d.x)
	var cur := c.global_basis.x
	var turned := lerp_angle(atan2(-cur.z, cur.x), yaw, minf(1.0, delta * 8.0))
	c.global_transform = Transform3D(Basis(Vector3.UP, turned), _on_ground(next))


## Le point posé sur le sol (le centre de la boîte du chat, à sa demi-hauteur au-dessus).
func _on_ground(p: Vector3) -> Vector3:
	var y := 0.0
	if ground.is_valid():
		y = float(ground.call(p.x, p.z))
	elif village != null:
		y = village.surface_top(p.x, p.z, FLOOR_BELOW)
	return Vector3(p.x, y + PropModels.size("chat").y / 2.0, p.z)


# ---------------------------------------------------------------- chaque ordinateur l'anime

func _animate(c: Prop, delta: float) -> void:
	if _rig.is_empty() or not is_instance_valid(_body):
		_build_rig(c)
		if _rig.is_empty():
			return
	var at := c.global_position
	if _last_pos != Vector3.INF and delta > 0.0:
		var moved := Vector2(at.x - _last_pos.x, at.z - _last_pos.z).length() / delta
		_speed = lerpf(_speed, moved, minf(1.0, delta * 10.0))
	_last_pos = at
	var carried := c.is_carried()
	if carried and not _was_carried:
		Audio.play("miaou", at)  # « lâche-moi » (pour la forme)
		_purr = 1.0
	_was_carried = carried
	if forced_pose != "":
		pose = forced_pose
	elif carried:
		pose = "porte"
		_purr -= delta
		if _purr <= 0.0:
			_purr = float(data().get("ronron", 2.4))
			Audio.play("ronron", at)
	elif _speed > WALKING:
		pose = "marche"
	else:
		pose = "dormir" if str(habit(slot_at(_hour())).get("faire", "")) == "dormir" and not c.has_meta("fige") else "assis"
	_pose(delta)


## Les pièces du modèle (tête, queue, pattes) passent sous des pivots qu'on peut tourner (comme les pigeons).
func _build_rig(c: Prop) -> void:
	_rig.clear()
	if c.model == null:
		return
	for child in c.model.get_children():
		if child.name != "Corps":
			_body = child as Node3D
	if _body == null:
		return
	_body_y = _body.position.y
	for piece: String in PIVOTS:
		var mi := _body.find_child(piece, true, false) as Node3D
		if mi == null:
			continue
		var pv := Node3D.new()
		pv.name = "Pivot_" + piece
		pv.position = PIVOTS[piece]
		_body.add_child(pv)
		mi.get_parent().remove_child(mi)
		pv.add_child(mi)
		mi.position -= PIVOTS[piece]
		_rig[piece] = pv


func _pose(delta: float) -> void:
	var k := minf(1.0, delta * 7.0)
	var t := Time.get_ticks_msec() / 1000.0
	var lift := 0.0  ## le corps monte (+) ou descend (-)
	var pitch := 0.0  ## le nez monte (+)
	var legs := [0.0, 0.0, 0.0, 0.0]  ## av_g, ar_d, av_d, ar_g : vers l'avant (+)
	var head := Vector2.ZERO  ## (tourne, baisse) en radians
	var tail := Vector2(0.0, 0.0)  ## (balance de côté, abaisse)
	var reach := 1.0  ## longueur des pattes avant (assis : tendues)
	match pose:
		"marche":
			_phase += delta * (6.0 + _speed * 10.0)
			var s := sin(_phase) * 0.55
			legs = [s, s, -s, -s]
			lift = absf(cos(_phase)) * 0.008
			tail = Vector2(sin(_phase * 0.5) * 0.25, -0.1)
			head = Vector2(sin(t * 0.7) * 0.15, 0.05)
		"porte":  # il pendouille, la queue qui balaie, la tête qui regarde partout
			legs = [-0.25 + sin(t * 2.1) * 0.1, 0.3, -0.25, 0.3 + sin(t * 1.7) * 0.1]
			tail = Vector2(sin(t * 1.6) * 0.6, 0.5)
			head = Vector2(sin(t * 0.6) * 0.5, -0.1)
		"dormir":  # roulé en boule : les pattes repliées, la tête posée, la queue enroulée, il respire
			lift = -0.055 + sin(t * 1.4) * 0.003
			legs = [1.35, -1.35, 1.35, -1.35]
			head = Vector2(0.6, 0.45)
			tail = Vector2(1.3, 0.9)
		_:  # assis : il regarde passer, fait sa toilette de temps en temps
			pitch = 0.32
			lift = 0.04
			legs = [0.0, 1.25, 0.0, 1.25]
			reach = 1.55  # le devant relevé : les pattes avant tendues touchent le sol
			tail = Vector2(sin(t * 0.9) * 0.35, 0.85)
			_groom -= delta
			if _groom < -9.0:
				_groom = 2.0
			head = Vector2(0.9, 0.6) if _groom > 0.0 else Vector2(sin(t * 0.4) * 0.6, -0.15)
	_body.position.y = lerpf(_body.position.y, _body_y + lift, k)
	_body.rotation.z = lerpf(_body.rotation.z, pitch, k)
	for i in LEGS.size():
		var leg := _rig.get(LEGS[i]) as Node3D
		if leg != null:
			if str(LEGS[i]).begins_with("patte_av"):
				leg.scale.y = lerpf(leg.scale.y, reach, k)
			leg.rotation.z = lerpf(leg.rotation.z, float(legs[i]) - pitch, minf(1.0, delta * 25.0) if pose == "marche" else k)
	var h := _rig.get("tete") as Node3D
	if h != null:
		h.rotation.y = lerpf(h.rotation.y, head.x, k)
		h.rotation.z = lerpf(h.rotation.z, -head.y - pitch * 0.5, k)
	var q := _rig.get("queue") as Node3D
	if q != null:
		q.rotation.y = lerpf(q.rotation.y, tail.x, k)
		q.rotation.z = lerpf(q.rotation.z, tail.y, k)  # (+ : la queue, dressée vers l'arrière, se couche)
