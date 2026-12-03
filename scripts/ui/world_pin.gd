class_name WorldPin
extends Control
## L'épingle (ticket #274, docs/systemes/04-carnet-et-carte.md) : la cible choisie sur la carte du carnet (ou celle de
## l'étape du tuto) est montrée dans le monde par un repère qui flotte au-dessus d'elle, avec la distance ; hors du
## champ de la caméra, une flèche au bord de l'écran dit de quel côté aller. Une seule épingle par joueur ; elle
## s'efface quand on y arrive ou quand la cible est faite. Effet local (ce joueur).
##
##   WorldPin.current().pin(position, "Boîte aux lettres")      WorldPin.current().clear()

const COLOR := Color("e0a92e")
const ARRIVE := 1.6  ## (mètres) on y est : l'épingle s'efface
const EDGE := 46.0  ## (pixels) la flèche reste à cette distance du bord
const LIFT := 2.1  ## (mètres) le repère flotte au-dessus du sol

var target := Vector3.INF
var label := ""
var follow_quest := true  ## s'efface quand la cible n'est plus dans les cibles de la mission (faite)
var _marker: Label3D
var _t := 0.0
var _arrow := {}  ## {at: Vector2, angle: float} quand la cible est hors champ, sinon {}


func _init() -> void:
	name = "Epingle"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.set_shapes(self, func() -> Array:
		return [Rect2(_arrow["at"] - Vector2(22, 22), Vector2(44, 44))] if not _arrow.is_empty() else [])


func _ready() -> void:
	add_to_group("epingle")


static func current() -> WorldPin:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("epingle") as WorldPin if tree != null else null


func pin(at: Vector3, text := "", from_quest := true) -> void:
	if target != Vector3.INF and target.distance_to(at) < 0.3 and text == label:
		return
	target = Vector3(at.x, 0, at.z)
	label = text
	follow_quest = from_quest
	_t = 0.0
	Log.info("carte", "Épingle : %s (%.1f ; %.1f)" % [text, at.x, at.z])


func clear() -> void:
	target = Vector3.INF
	_arrow = {}
	if _marker != null:
		_marker.visible = false
	queue_redraw()


## Épingle la cible de mission la plus proche (du premier objectif qui en a). Vrai si une cible a été trouvée.
func pin_nearest() -> bool:
	var q := QuestEngine.current()
	var me := _me()
	if q == null or me == null:
		return false
	for o: Dictionary in q.current_step().get("objectifs", []):
		var id := str(o.get("id", ""))
		if q.done.has(id) or not q.targets.has(id):
			continue
		var best := Vector3.INF
		for at: Vector3 in q.targets[id]:
			if Vector2(at.x - me.global_position.x, at.z - me.global_position.z).length() < ARRIVE:
				continue
			if best == Vector3.INF or me.global_position.distance_to(at) < me.global_position.distance_to(best):
				best = at
		if best != Vector3.INF:
			pin(best, str(o.get("texte", "")))
			return true
	return false


func has_pin() -> bool:
	return target != Vector3.INF


func _process(delta: float) -> void:
	_t += delta
	if target == Vector3.INF:
		return
	var me := _me()
	if me == null:
		return
	var d := Vector2(target.x - me.global_position.x, target.z - me.global_position.z).length()
	if follow_quest and (d < ARRIVE or not _still_a_target()):
		clear()
		pin_nearest()  # la suite, tout de suite : le joueur sait toujours où aller (ticket #274)
		return
	if d < ARRIVE:  # (épingle du tuto) on y est : le repère se cache, l'étape dira la suite
		if _marker != null:
			_marker.visible = false
		_arrow = {}
		queue_redraw()
		return
	_show_marker(d)
	_update_arrow()
	queue_redraw()


func _still_a_target() -> bool:
	var q := QuestEngine.current()
	if q == null:
		return true
	for id: String in q.targets:
		for at: Vector3 in q.targets[id]:
			if Vector2(at.x - target.x, at.z - target.z).length() < 0.5:
				return true
	return false


func _show_marker(distance: float) -> void:
	if _marker == null:
		_marker = Label3D.new()
		_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_marker.no_depth_test = true
		_marker.font = Fonts.heading()
		_marker.font_size = 64
		_marker.pixel_size = 0.0045
		_marker.outline_size = 16
		_marker.outline_modulate = Color(0.15, 0.12, 0.08)
		_marker.modulate = COLOR
		get_tree().current_scene.add_child(_marker)
	_marker.visible = true
	_marker.text = "▼\n%d m" % roundi(distance) if distance > 4.0 else "▼"
	_marker.global_position = target + Vector3(0, LIFT + 0.12 * sin(_t * 3.0), 0)
	var a := clampf(_t / UiMotion.ENTER_TIME, 0.0, 1.0)
	_marker.modulate.a = a
	_marker.outline_modulate.a = a


## La flèche au bord : seulement quand la cible n'est pas dans le champ de la caméra.
func _update_arrow() -> void:
	_arrow = {}
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := target + Vector3(0, 1.0, 0)
	var screen := get_viewport_rect().size
	var behind := cam.is_position_behind(at)
	var p := cam.unproject_position(at)
	if not behind and Rect2(Vector2.ZERO, screen).grow(-EDGE).has_point(p):
		return
	var center := screen / 2.0
	var dir := (p - center) * (-1.0 if behind else 1.0)
	if dir.length() < 1.0:
		dir = Vector2(0, -1)
	var half := center - Vector2(EDGE, EDGE)
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	_arrow = {"at": center + dir * k, "angle": dir.angle()}


func _draw() -> void:
	if _arrow.is_empty():
		return
	var at: Vector2 = _arrow["at"]
	var ang: float = _arrow["angle"]
	var pulse := 1.0 + 0.08 * sin(_t * 5.0)
	var pts := PackedVector2Array([Vector2(18, 0), Vector2(-10, -13), Vector2(-4, 0), Vector2(-10, 13)])
	var xf := Transform2D(ang, at).scaled_local(Vector2(pulse, pulse))
	draw_colored_polygon(xf * PackedVector2Array([Vector2(22, 0), Vector2(-13, -17), Vector2(-6, 0), Vector2(-13, 17)]), Color(0.15, 0.12, 0.08, 0.9))
	draw_colored_polygon(xf * pts, COLOR)


func _me() -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null
