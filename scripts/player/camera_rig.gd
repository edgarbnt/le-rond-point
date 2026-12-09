class_name CameraRig
extends Node3D
## Caméra 3e personne : suit le joueur, tourne en glissant la souris (ou au stick droit). La caméra vivante (ticket
## #347, docs/systemes/15-camera.md) : haute par défaut, elle glisse d'un cadrage à l'autre selon ce que fait le
## joueur (conversation, petite scène, arrivée dans un lieu, allure), sans jamais couper ; le calcul est dans
## `CameraShots`. Dans un bâtiment en vue en coupe, elle monte au-dessus des murs abaissés.

const GROUP_OCCLUDER := "masque_camera"
const META_HIDDEN := "cache_par_la_camera"
const SETTINGS_ZOOM := "zoom_camera"  ## (user://reglages.cfg, section « affichage ») la molette, retenue
const SCENE_GESTURES := ["pencher", "tendre", "enfoncer"]  ## les gestes qui font une petite scène (et le tampon)
const ARRIVE_AGAIN := 60.0  ## (s) on ne refait pas l'arrivée dans un lieu quitté depuis moins que ça
const TURN_MEMORY := 1.5  ## (s) le joueur a tourné la caméra il y a moins que ça : pas de biais de conversation
const BREATH := 0.03  ## (m) la respiration de la caméra
const BREATH_PERIOD := 5.0  ## (s)

var target: Node3D
var yaw := 0.0
var indoor := false
var camera: Camera3D
var zoom := 1.0  ## la molette (CameraShots.ZOOM_MIN à ZOOM_MAX)
var current := {}  ## le cadrage actuel (CameraShots), lissé
var context := {}  ## le dernier contexte lu (tests, F3)
var trauma := 0.0  ## secousse en cours (0 à 1), voir Feel.shake (ticket #252)
var _shake_time := 0.0
var _idle := 0.0
var _turned := 100.0  ## (s) depuis que le joueur a tourné la caméra
var _time := 0.0
var _places: Array = []  ## data/lieux.json
var _in_place := ""
var _left_at := {}  ## lieu -> temps où on l'a quitté
var _arrive_t := -1.0  ## (s) l'élargissement d'arrivée en cours (-1 : aucun)
var _arrive_at := Vector3.ZERO

const SHAKE_MOVE := 0.16  ## déplacement le plus fort de la caméra (mètres), à secousse 1
const SHAKE_ROLL := 0.035  ## et sa bascule (radians)
const SHAKE_DECAY := 1.8  ## la secousse s'éteint en un peu plus d'une demi-seconde


func _ready() -> void:
	add_to_group("camera_rig")
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	zoom = clampf(float(cfg.get_value("affichage", SETTINGS_ZOOM, 1.0)), CameraShots.ZOOM_MIN, CameraShots.ZOOM_MAX)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/lieux.json"))
	if d is Dictionary:
		_places = ((d as Dictionary).get("lieux", []) as Array).filter(func(l: Dictionary) -> bool:
			return bool(l.get("camera", true)))  # (un lieu seulement écrit sur la carte : la caméra l'ignore, #366)
	current = CameraShots.shot({"zoom": zoom})


func set_indoor(value: bool) -> void:
	indoor = value


const MOUSE_SPEED := 0.004  ## radians par pixel de souris (souris capturée, ticket #275)


func _unhandled_input(event: InputEvent) -> void:
	if InputMode.modal_open():
		return  # un écran ouvert garde la souris pour lui
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= motion.relative.x * MOUSE_SPEED
		if absf(motion.relative.x) > 1.0:
			_turned = 0.0
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		yaw -= drag.relative.x * 0.006
		_turned = 0.0
		return
	var b := event as InputEventMouseButton
	if b != null and b.pressed and (b.button_index == MOUSE_BUTTON_WHEEL_UP or b.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var hands := target.get_node_or_null("Mains") as Hands if is_instance_valid(target) else null
		if hands != null and hands.aiming:
			return  # (pendant une visée, la molette dose la force du lancer)
		set_zoom(zoom + (-1.0 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * CameraShots.ZOOM_STEP)


## La molette : approcher ou éloigner la caméra (retenu pour les prochaines parties).
func set_zoom(value: float, remember := true) -> void:
	zoom = clampf(value, CameraShots.ZOOM_MIN, CameraShots.ZOOM_MAX)
	if remember:
		var cfg := ConfigFile.new()
		cfg.load(Controls.SETTINGS)
		cfg.set_value("affichage", SETTINGS_ZOOM, zoom)
		cfg.save(Controls.SETTINGS)


func _process(delta: float) -> void:
	var turn := Input.get_axis("camera_left", "camera_right")
	yaw -= turn * 2.2 * delta
	if absf(turn) > 0.2:
		_turned = 0.0
	_turned += delta
	_time += delta
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var p := target.get_global_transform_interpolated().origin
	context = read_context(p, delta)
	CameraShots.approach(current, CameraShots.shot(context), delta)
	var look: Vector3 = p + (current["regard"] as Vector3) + Vector3.UP * sin(_time * TAU / BREATH_PERIOD) * BREATH
	camera.global_position = p + CameraShots.eye(current, yaw)
	camera.look_at(look, Vector3.UP)
	_hide_occluders(camera.global_position, p + Vector3(0, 0.8, 0))
	_apply_shake(delta)


## Le contexte du joueur suivi (docs/systemes/15-camera.md) : ce qu'il fait, à qui il parle, où il arrive.
func read_context(p: Vector3, delta: float) -> Dictionary:
	var ctx := {"zoom": zoom, "yaw": yaw, "dedans": indoor, "tourne": _turned < TURN_MEMORY}
	var vel := Vector3.ZERO
	if target is CharacterBody3D:
		vel = (target as CharacterBody3D).velocity
	vel.y = 0.0
	ctx["vitesse"] = vel.length()
	ctx["direction"] = vel.normalized() if vel.length() > 0.3 else Vector3.ZERO
	_idle = _idle + delta if vel.length() < 0.3 else 0.0
	ctx["immobile"] = _idle
	var model: PersonModel = target.get("model") if target is Player else null
	if model != null and (model.gesture in SCENE_GESTURES or model.stamp_time > 0.0 or model.scene_weight > 0.0):
		ctx["scene"] = true
	var hands := target.get_node_or_null("Mains") as Hands
	if hands != null and not hands.game.is_empty():
		ctx["scene"] = true  # (signer, remplir : la feuille en main)
	var focus := DialogueFocus.current()
	if focus != null and focus.is_open() and focus.speaker.is_inside_tree():
		ctx["interlocuteur"] = focus.speaker.global_position - p
	_track_places(p, delta)
	if _arrive_t >= 0.0:
		ctx["arrivee"] = _arrive_t / CameraShots.ARRIVE_TIME
		ctx["lieu"] = _arrive_at - p
	return ctx


## L'arrivée dans un lieu (data/lieux.json) : entrer dans son rayon, si on l'a quitté depuis plus d'une minute.
func _track_places(p: Vector3, delta: float) -> void:
	if _arrive_t >= 0.0:
		_arrive_t += delta
		if _arrive_t >= CameraShots.ARRIVE_TIME:
			_arrive_t = -1.0
	var here := ""
	var center := Vector3.ZERO
	for l: Dictionary in _places:
		var c: Array = l["centre"]
		if Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < float(l["rayon"]):
			here = str(l["id"])
			center = Vector3(float(c[0]), 0, float(c[1]))
	if here == _in_place:
		return
	if _in_place != "":
		_left_at[_in_place] = _time
	if here != "" and _time - float(_left_at.get(here, -INF)) > ARRIVE_AGAIN and _time > 3.0 and not indoor:
		_arrive_t = 0.0  # (pas au tout début de la partie : on y est déjà)
		_arrive_at = center
	_in_place = here


## Feel.shake : la secousse s'ajoute (au plus 1) et s'éteint toute seule.
func add_shake(strength: float) -> void:
	trauma = clampf(trauma + strength, 0.0, 1.0)


## Secousse : la caméra bouge un peu de côté, en haut et bascule, de plus en plus doucement. Temps réel (elle continue
## pendant un micro-arrêt).
func _apply_shake(delta: float) -> void:
	if trauma <= 0.0:
		return
	var real := delta / maxf(Engine.time_scale, 0.001)
	_shake_time += real
	var o := shake_offset(trauma, _shake_time)
	camera.global_position += camera.global_basis.x * o.x + camera.global_basis.y * o.y
	camera.rotate_object_local(Vector3.FORWARD, o.z)
	trauma = maxf(trauma - SHAKE_DECAY * real, 0.0)


## Décalage de la caméra pour une secousse `trauma` à l'instant t : (côté, haut, bascule). Le carré de la secousse :
## une petite secousse reste discrète, une grosse se sent. Pur calcul (testé).
static func shake_offset(amount: float, t: float) -> Vector3:
	var k := clampf(amount, 0.0, 1.0)
	k *= k
	return Vector3(sin(t * 47.0) * 0.6 + sin(t * 83.0) * 0.4, sin(t * 59.0 + 1.3) * 0.6 + sin(t * 97.0) * 0.4,
		sin(t * 37.0 + 2.1)) * Vector3(SHAKE_MOVE, SHAKE_MOVE, SHAKE_ROLL) * k


## Ticket #243 : un décor du groupe « masque_camera » (le préau, les arbres, les maisons) qui se met entre la caméra
## et le joueur disparaît le temps qu'il le cache. Sa boîte (repère du monde) : sa méta « boite », ou celle de ses
## maillages. Effet local (ce joueur seulement).
func _hide_occluders(from: Vector3, to: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(GROUP_OCCLUDER):
		var node := n as Node3D
		if node == null or not node.is_inside_tree():
			continue
		if not node.has_meta("boite"):
			node.set_meta("boite", box_of(node))  # (calculée une fois : ces décors ne bougent pas)
		var hide := occludes(node.get_meta("boite"), from, to)
		# on ne réaffiche que ce qu'on a caché soi-même : un toit caché par la vue en coupe reste caché (ticket #279)
		if hide and node.visible:
			node.visible = false
			node.set_meta(META_HIDDEN, true)
		elif not hide and node.has_meta(META_HIDDEN):
			node.visible = true
			node.remove_meta(META_HIDDEN)


## La boîte d'un décor, dans le repère du monde : celle de tous ses maillages.
static func box_of(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## La boîte coupe-t-elle le segment caméra → joueur ? (pur)
static func occludes(box: AABB, from: Vector3, to: Vector3) -> bool:
	return box.intersects_segment(from, to) != null


## Place la caméra immédiatement (sans lissage), utile au démarrage.
func snap() -> void:
	current = CameraShots.shot({"zoom": zoom, "dedans": indoor})
