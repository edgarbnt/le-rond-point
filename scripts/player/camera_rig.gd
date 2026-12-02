class_name CameraRig
extends Node3D
## Caméra 3e personne : suit le joueur, tourne en glissant la souris
## (ou au stick droit), monte quand on entre dans un bâtiment en vue en coupe.

const GROUP_OCCLUDER := "masque_camera"
const OUT_HEIGHT := 4.4  ## (ticket #116) au-dessus des toits des maisons (3,6 m), personnages de 1,4 m
const OUT_DIST := 6.8
const IN_HEIGHT := 5.8
const IN_DIST := 5.4

var target: Node3D
var yaw := 0.0
var indoor := false
var camera: Camera3D
var _height := OUT_HEIGHT
var _dist := OUT_DIST
var _dragging := false


func _ready() -> void:
	add_to_group("camera_rig")
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()


func set_indoor(value: bool) -> void:
	indoor = value


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_dragging = button.pressed
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		yaw -= motion.relative.x * 0.006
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
		node.visible = not occludes(node.get_meta("boite"), from, to)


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
