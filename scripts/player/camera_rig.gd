class_name CameraRig
extends Node3D
## Caméra 3e personne : suit le joueur, tourne en glissant la souris
## (ou au stick droit), monte quand on entre dans un bâtiment en vue en coupe.

const GROUP_OCCLUDER := "masque_camera"
const META_HIDDEN := "cache_par_la_camera"
const OUT_HEIGHT := 4.4  ## (ticket #116) au-dessus des toits des maisons (3,6 m), personnages de 1,30 m (Proportions)
const OUT_DIST := 6.8
const IN_HEIGHT := 5.8
const IN_DIST := 5.4

var target: Node3D
var yaw := 0.0
var indoor := false
var camera: Camera3D
var _height := OUT_HEIGHT
var _dist := OUT_DIST
var trauma := 0.0  ## secousse en cours (0 à 1), voir Feel.shake (ticket #252)
var _shake_time := 0.0

const SHAKE_MOVE := 0.16  ## déplacement le plus fort de la caméra (mètres), à secousse 1
const SHAKE_ROLL := 0.035  ## et sa bascule (radians)
const SHAKE_DECAY := 1.8  ## la secousse s'éteint en un peu plus d'une demi-seconde


func _ready() -> void:
	add_to_group("camera_rig")
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()


func set_indoor(value: bool) -> void:
	indoor = value


const MOUSE_SPEED := 0.004  ## radians par pixel de souris (souris capturée, ticket #275)


func _unhandled_input(event: InputEvent) -> void:
	if InputMode.modal_open():
		return  # un écran ouvert garde la souris pour lui
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= motion.relative.x * MOUSE_SPEED
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		yaw -= drag.relative.x * 0.006


func _process(delta: float) -> void:
	yaw -= Input.get_axis("camera_left", "camera_right") * 2.2 * delta
	var k := 1.0 - exp(-3.0 * delta)
	_height = lerpf(_height, IN_HEIGHT if indoor else OUT_HEIGHT, k)
	_dist = lerpf(_dist, IN_DIST if indoor else OUT_DIST, k)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var p := target.get_global_transform_interpolated().origin
	camera.global_position = p + Vector3(sin(yaw) * _dist, _height, cos(yaw) * _dist)
	camera.look_at(p + Vector3(0, 0.8, 0), Vector3.UP)
	_hide_occluders(camera.global_position, p + Vector3(0, 0.8, 0))
	_apply_shake(delta)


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
	_height = IN_HEIGHT if indoor else OUT_HEIGHT
	_dist = IN_DIST if indoor else OUT_DIST
