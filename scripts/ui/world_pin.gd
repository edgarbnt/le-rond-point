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
var _arrow := {}
var _arrived_at := Vector3.INF  ## la dernière destination atteinte (on attend que sa tâche soit faite)
var _line: MeshInstance3D
var _line_t := 0.0
var avoid: Array[Control] = []  ## éléments que la flèche du bord ne recouvre jamais (les post-its)
const ARROW_CLEAR := 26.0
const LINE_WIDTH := 0.09  ## une fine ligne jaune au sol (retour de l'auteur, 03/12)
const LINE_LIFT := 0.06  ## {at: Vector2, angle: float} quand la cible est hors champ, sinon {}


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
	if from_quest:
		Audio.play("epingle")
	follow_quest = from_quest
	_t = 0.0
	Log.info("carte", "Épingle : %s (%.1f ; %.1f)" % [text, at.x, at.z])


func clear() -> void:
	target = Vector3.INF
	_arrow = {}
	_hide_line()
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
	var me := _me()
	if me == null:
		return
	if target == Vector3.INF:
		_watch_arrival(me)
		_hide_line()
		return
	var d := Vector2(target.x - me.global_position.x, target.z - me.global_position.z).length()
	if follow_quest and not _still_a_target():  # la cible est faite (par un autre joueur, par exemple)
		clear()
		pin_nearest()
		return
	if follow_quest and d < ARRIVE:
		# arrivé (retour de l'auteur, 03/12) : une courte notification, et ce n'est plus la destination ; quand la tâche
		# d'ici sera faite, la suivante sera proposée (_watch_arrival)
		Notifications.push("Vous y êtes : %s" % label if label != "" else "Vous y êtes.", 2.5)
		Audio.play("arrivee")
		_arrived_at = target
		clear()
		return
	if d < ARRIVE:  # (épingle du tuto) on y est : le repère se cache, l'étape dira la suite
		if _marker != null:
			_marker.visible = false
		_arrow = {}
		_hide_line()
		queue_redraw()
		return
	_show_marker(d)
	_update_arrow()
	_update_line(me, delta)
	queue_redraw()


## Après une arrivée : quand la tâche de cet endroit est faite, la suivante devient la destination (on reste guidé) ;
## si le joueur s'éloigne sans la faire, on n'insiste pas.
func _watch_arrival(me: Player) -> void:
	if _arrived_at == Vector3.INF:
		return
	if Vector2(_arrived_at.x - me.global_position.x, _arrived_at.z - me.global_position.z).length() > 8.0:
		_arrived_at = Vector3.INF
		return
	target = _arrived_at
	var still := _still_a_target()
	target = Vector3.INF
	if not still:
		_arrived_at = Vector3.INF
		pin_nearest()


# ---------------------------------------------------------------- la ligne jaune au sol

## Le chemin jusqu'à la destination, en fine ligne jaune posée au sol (grille des chemins ; recalculé quand on bouge).
func _update_line(me: Player, delta: float) -> void:
	_line_t += delta
	if _line_t < 0.3 and _line != null and _line.visible:
		return
	_line_t = 0.0
	var village := get_tree().get_first_node_in_group("village")
	if village == null:
		return
	# (ticket #326) le chemin arrive d'où l'on voit la cible, pas derrière un mur ; s'il n'y en a pas, au plus près
	var nav := NavGrid.for_root(village)
	var space := me.get_world_3d().direct_space_state
	var to := target
	var points := nav.path(me.global_position, to, true, func(p: Vector3) -> bool: return Hands.sight_clear(space, p, to))
	if points.is_empty():
		points = nav.path(me.global_position, to)
	if points.size() < 2:
		_hide_line()
		return
	points[0] = Vector3(me.global_position.x, 0, me.global_position.z)
	if _line == null:
		_line = MeshInstance3D.new()
		_line.name = "LigneEpingle"
		_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(COLOR, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_line.material_override = m
		get_tree().current_scene.add_child(_line)
	_line.mesh = line_mesh(points, LINE_WIDTH, LINE_LIFT)
	_line.visible = true


func _hide_line() -> void:
	if _line != null:
		_line.visible = false


## Un ruban plat qui suit ces points, au ras du sol (pur).
static func line_mesh(points: Array[Vector3], width: float, lift: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3(-dir.z, 0, dir.x) * width / 2.0
		var y := Vector3(0, lift, 0)
		for v in [a - side + y, a + side + y, b + side + y, a - side + y, b + side + y, b - side + y]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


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
	_arrow = {"at": _clear_of(center + dir * k, screen), "angle": dir.angle()}


## La flèche glisse le long du bord pour ne jamais passer sur un autre élément d'interface (les post-its ; l'essai du
## chapitre la voyait sur le défi secret, ticket #286, puis sur une notification, #349) : tous les éléments que voit
## l'audit (UiAudit), sauf les bulles des habitants (elles s'écartent d'elles-mêmes) ; sous l'élément s'il y a la
## place, sinon au-dessus, sinon à côté.
func _clear_of(at: Vector2, screen: Vector2) -> Vector2:
	var rects: Array[Rect2] = []
	for c in avoid:
		if c != null and c.is_visible_in_tree() and c.modulate.a > 0.05:
			rects.append(c.get_global_rect())
	for e: Dictionary in UiAudit.collect(get_viewport(), -1.0):
		if str(e["type"]) != UiAudit.BUBBLE and not str(e["nom"]).contains(name):
			rects.append(UiAudit.bounds(e["coins"]))
	for _pass in 3:  # (en glissant, elle peut arriver sur un voisin)
		var moved := false
		for r0 in rects:
			var r := r0.grow(ARROW_CLEAR)
			if not r.has_point(at):
				continue
			moved = true
			if r.end.y < screen.y - EDGE:
				at.y = r.end.y
			elif r.position.y > EDGE:
				at.y = r.position.y
			else:
				at.x = r.position.x if at.x > screen.x / 2.0 else r.end.x
		if not moved:
			break
	return at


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
