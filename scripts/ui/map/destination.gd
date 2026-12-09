class_name Destination
extends Control
## La destination du joueur (ticket #368, docs/systemes/16-la-carte.md ; remplace l'épingle du ticket #274) : l'endroit
## choisi sur la carte (« y aller », double-clic, clic droit sur le sol), la cible de la mission ou celle de l'étape du
## tuto. Son **itinéraire** suit les rues (NavGrid, le plus court chemin libre), recalculé quand on s'en écarte.
##
## Dans le monde, pas de minicarte : de **petites marques lumineuses au sol** montrent les quinze prochains mètres du
## chemin (elles avancent doucement, naissent devant le joueur et s'effacent au bout) ; un repère flotte au-dessus de
## la destination avec la distance à pied ; hors champ, une **flèche au bord de l'écran** dit de quel côté aller.
## **Arrivé** (1,6 m) : un petit son, et tout s'efface. Une par joueur, chacun voit la sienne (effet local).
##
##   Destination.current().pin(position, "La boulangerie", Destination.FREE)      Destination.current().clear()

const COLOR := Color("e0a92e")
const GLOW := Color(1.05, 0.62, 0.08)  ## un or franc, un peu au-delà de 1 (la lueur de l'image s'en empare)
const MARK_SIZE := 1.45  ## (fois le chevron de base : 0,6 m de large)
const ARRIVE := 1.6  ## (mètres) on y est
const EDGE := 46.0  ## (pixels) la flèche reste à cette distance du bord
const LIFT := 2.1  ## (mètres) le repère flotte au-dessus du sol
const ARROW_CLEAR := 26.0
const SPACING := 1.2  ## (mètres) entre deux marques au sol
const AHEAD := 15.0  ## (mètres) les marques montrent ce bout du chemin
const FIRST := 0.9  ## (mètres) la première marque, devant les pieds
const FLOW := 0.9  ## (mètres par seconde) les marques avancent doucement vers la destination
const MARK_LIFT := 0.05
const STRAY := 3.0  ## (mètres) écarté du chemin de plus que ça : on le recalcule
const RETHINK := 2.0  ## (secondes) et de temps en temps (une porte fermée, un camion garé)
const FOLLOW_MOVE := 1.5  ## (mètres) une destination qui marche (un habitant) : on suit si elle bouge de plus

const MISSION := "mission"  ## une cible de la mission : s'efface quand elle est faite, la suivante vient seule
const TUTO := "tuto"  ## la cible de l'étape du tuto : le tuto la pose et l'enlève
const FREE := "libre"  ## choisie sur la carte

var target := Vector3.INF
var label := ""
var kind := MISSION
var follow: Node3D  ## une destination qui bouge (un habitant) ; null : fixe
var route: Array[Vector3] = []  ## l'itinéraire (au sol, du joueur à la destination)
var avoid: Array[Control] = []  ## éléments que la flèche du bord ne recouvre jamais (les post-its)
var follow_quest: bool:
	get:
		return kind == MISSION
var _marker: Label3D
var _marks: MultiMeshInstance3D
var _t := 0.0
var _flow := 0.0
var _arrow := {}
var _arrived_at := Vector3.INF  ## la dernière destination atteinte (on attend que sa tâche soit faite)
var _rethink := 0.0
var _shown := 0.0  ## (0 à 1) l'apparition des marques


func _init() -> void:
	name = "Destination"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.set_shapes(self, func() -> Array:
		return [Rect2(_arrow["at"] - Vector2(22, 22), Vector2(44, 44))] if not _arrow.is_empty() else [])


func _ready() -> void:
	add_to_group("destination")


static func current() -> Destination:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("destination") as Destination if tree != null else null


## Pose la destination. `what` : MISSION, TUTO ou FREE ; `moving` : le nœud à suivre s'il marche (un habitant).
func pin(at: Vector3, text := "", what := MISSION, moving: Node3D = null) -> void:
	if target != Vector3.INF and Vector2(target.x - at.x, target.z - at.z).length() < 0.3 and text == label and what == kind:
		return
	target = Vector3(at.x, 0, at.z)
	label = text
	kind = what
	follow = moving
	if what != TUTO:
		Audio.play("epingle")
	_t = 0.0
	_shown = 0.0
	_arrived_at = Vector3.INF
	update_route()
	Log.info("carte", "Destination (%s) : %s (%.1f ; %.1f), %d m à pied" % [what, text, at.x, at.z, roundi(distance_left())])


func clear() -> void:
	target = Vector3.INF
	follow = null
	route = []
	_arrow = {}
	if _marks != null:
		_marks.visible = false
	if _marker != null:
		_marker.visible = false
	queue_redraw()


## Pose la cible de mission la plus proche (du premier objectif qui en a). Vrai si une cible a été trouvée.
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


## La distance à pied qui reste (par l'itinéraire ; à vol d'oiseau s'il n'y en a pas).
func distance_left() -> float:
	var me := _me()
	if target == Vector3.INF or me == null:
		return 0.0
	if route.size() < 2:
		return Vector2(target.x - me.global_position.x, target.z - me.global_position.z).length()
	return route_length(route) - progress_on(route, me.global_position)


# ---------------------------------------------------------------- l'itinéraire

## Recalcule le chemin du joueur à la destination (le long des rues ; ticket #326 : il arrive d'où l'on voit la
## cible, pas derrière un mur ; s'il n'y en a pas, au plus près).
func update_route() -> void:
	_rethink = 0.0
	var me := _me()
	var village := get_tree().get_first_node_in_group("village") if is_inside_tree() else null
	if me == null or village == null or target == Vector3.INF:
		route = []
		return
	var nav := NavGrid.for_root(village)
	var space := me.get_world_3d().direct_space_state
	var to := target
	var points := nav.path(me.global_position, to, true, func(p: Vector3) -> bool: return Hands.sight_clear(space, p, to))
	if points.is_empty():
		points = nav.path(me.global_position, to)
	if points.size() < 2:
		route = [Vector3(me.global_position.x, 0, me.global_position.z), target]
		return
	points[0] = Vector3(me.global_position.x, 0, me.global_position.z)
	if Vector2(points[-1].x - target.x, points[-1].z - target.z).length() > 0.3 \
			and nav.segment_free(points[-1], target, 0.0):
		points.append(target)  # (jusqu'à la chose elle-même quand rien ne l'en sépare)
	route = points


## La longueur d'un chemin (pur).
static func route_length(points: Array[Vector3]) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += _flat(points[i]).distance_to(_flat(points[i + 1]))
	return total


## Où en est ce point le long du chemin (mètres depuis le départ ; sa projection la plus proche ; pur).
static func progress_on(points: Array[Vector3], at: Vector3) -> float:
	var best := INF
	var best_s := 0.0
	var s := 0.0
	for i in points.size() - 1:
		var a := _flat(points[i])
		var b := _flat(points[i + 1])
		var q := Geometry2D.get_closest_point_to_segment(_flat(at), a, b)
		var d := q.distance_to(_flat(at))
		if d < best:
			best = d
			best_s = s + a.distance_to(q)
		s += a.distance_to(b)
	return best_s


## La distance de ce point au chemin (pur).
static func distance_to_route(points: Array[Vector3], at: Vector3) -> float:
	var best := INF
	for i in points.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(_flat(at), _flat(points[i]), _flat(points[i + 1]))
		best = minf(best, q.distance_to(_flat(at)))
	return best


## Le point du chemin à `s` mètres du départ, et le sens du chemin là (pur).
static func point_at(points: Array[Vector3], s: float) -> Dictionary:
	var acc := 0.0
	for i in points.size() - 1:
		var a := _flat(points[i])
		var b := _flat(points[i + 1])
		var l := a.distance_to(b)
		if l > 0.0001 and (acc + l >= s or i == points.size() - 2):
			var p := a.lerp(b, clampf((s - acc) / l, 0.0, 1.0))
			return {"at": Vector3(p.x, 0, p.y), "dir": Vector3(b.x - a.x, 0, b.y - a.y) / l}
		acc += l
	return {"at": points[-1] if not points.is_empty() else Vector3.ZERO, "dir": Vector3.FORWARD}


## Les marques au sol : une tous les SPACING mètres, de devant le joueur (`from`) sur AHEAD mètres, décalées de `flow`
## (elles avancent) ; chacune naît en fondu près des pieds et s'efface au bout, ou avant d'arriver (pur).
## [{at, dir, alpha}]
static func marks_along(points: Array[Vector3], from: Vector3, flow := 0.0) -> Array:
	var out: Array = []
	if points.size() < 2:
		return out
	var s0 := progress_on(points, from)
	var total := route_length(points)
	var s := s0 + FIRST + fposmod(flow, SPACING)
	while s < minf(s0 + AHEAD, total - ARRIVE * 0.6):
		var near := clampf((s - s0 - FIRST) / SPACING, 0.0, 1.0)  # (naît devant les pieds)
		var far := clampf((s0 + AHEAD - s) / 4.0, 0.0, 1.0)  # (s'efface au bout de la vue)
		var end := clampf((total - ARRIVE * 0.6 - s) / 1.5, 0.0, 1.0)  # (et avant la destination, où brille le repère)
		var p := point_at(points, s)
		out.append({"at": p["at"], "dir": p["dir"], "alpha": near * far * end})
		s += SPACING
	return out


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# ---------------------------------------------------------------- chaque image

func _process(delta: float) -> void:
	_t += delta
	var me := _me()
	if me == null:
		return
	if target == Vector3.INF:
		_watch_arrival(me)
		return
	if follow != null and is_instance_valid(follow) and follow.is_inside_tree():
		var f := follow.global_position
		if Vector2(f.x - target.x, f.z - target.z).length() > FOLLOW_MOVE:
			target = Vector3(f.x, 0, f.z)
			update_route()
	var d := Vector2(target.x - me.global_position.x, target.z - me.global_position.z).length()
	if kind == MISSION and not _still_a_target():  # la cible est faite (par un autre joueur, par exemple)
		clear()
		pin_nearest()
		return
	if d < ARRIVE:
		if kind == TUTO:  # (le tuto) on y est : tout se cache, l'étape dira la suite
			_hide_all()
			return
		Notifications.push("Vous y êtes : %s" % label if label != "" else "Vous y êtes.", 2.5)
		Audio.play("arrivee")
		Log.info("carte", "Arrivé : %s" % label)
		if kind == MISSION:
			_arrived_at = target  # quand la tâche d'ici sera faite, la suivante sera proposée (_watch_arrival)
		clear()
		return
	_rethink += delta
	if _rethink > RETHINK or route.size() < 2 or distance_to_route(route, me.global_position) > STRAY:
		update_route()
	_shown = minf(_shown + delta / UiMotion.ENTER_TIME, 1.0)
	_flow += delta * FLOW
	_show_marker(distance_left())
	_update_marks(me)
	_update_arrow()
	queue_redraw()


func _hide_all() -> void:
	if _marker != null:
		_marker.visible = false
	if _marks != null:
		_marks.visible = false
	_arrow = {}
	queue_redraw()


## Après une arrivée sur une cible de la mission : quand sa tâche est faite, la suivante devient la destination (on
## reste guidé) ; si le joueur s'éloigne sans la faire, on n'insiste pas.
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


func _still_a_target() -> bool:
	var q := QuestEngine.current()
	if q == null:
		return true
	for id: String in q.targets:
		for at: Vector3 in q.targets[id]:
			if Vector2(at.x - target.x, at.z - target.z).length() < 0.5:
				return true
	return false


# ---------------------------------------------------------------- les marques au sol

func _update_marks(me: Player) -> void:
	var marks := marks_along(route, me.global_position, _flow)
	if _marks == null:
		_marks = MultiMeshInstance3D.new()
		_marks.name = "MarquesDestination"
		_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_marks.layers = 1 << (MapRender.HIDDEN_LAYER - 1)  # (la carte ne les voit pas)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = chevron_mesh()
		_marks.multimesh = mm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_marks.material_override = m
		get_tree().current_scene.add_child(_marks)
	var mm := _marks.multimesh
	if mm.instance_count < marks.size():
		mm.instance_count = int(AHEAD / SPACING) + 2
	mm.visible_instance_count = marks.size()
	for i in marks.size():
		var mk: Dictionary = marks[i]
		var dir: Vector3 = mk["dir"]
		var basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
		var pulse := 1.0 + 0.06 * sin(_t * 4.0 - i * 0.7)
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3(pulse, 1, pulse)), mk["at"] + Vector3(0, MARK_LIFT, 0)))
		mm.set_instance_color(i, Color(GLOW, 0.9 * float(mk["alpha"]) * _shown))
	_marks.visible = not marks.is_empty()


## Une flèche plate, en chevron, pointée vers +Z, sur un liseré sombre qui la détache du sol clair comme de l'ombre
## (pur).
static func chevron_mesh() -> ArrayMesh:
	var poly := PackedVector2Array([Vector2(0, 0.17), Vector2(0.21, -0.04), Vector2(0.13, -0.12), Vector2(0, 0.01),
		Vector2(-0.13, -0.12), Vector2(-0.21, -0.04)])
	var outline := Geometry2D.offset_polygon(poly, 0.035, Geometry2D.JOIN_MITER)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 2:
		var shape: PackedVector2Array = outline[0] if layer == 0 and not outline.is_empty() else poly
		var color := Color(0.22, 0.16, 0.07, 0.75) if layer == 0 else Color.WHITE
		for i in Geometry2D.triangulate_polygon(shape):
			st.set_normal(Vector3.UP)
			st.set_color(color)
			st.add_vertex(Vector3(shape[i].x, layer * 0.006, shape[i].y) * Vector3(MARK_SIZE, 1, MARK_SIZE))
	return st.commit()


# ---------------------------------------------------------------- le repère et la flèche du bord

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
		_marker.layers = 1 << (MapRender.HIDDEN_LAYER - 1)
		get_tree().current_scene.add_child(_marker)
	_marker.visible = true
	_marker.text = "▼\n%d m" % roundi(distance) if distance > 4.0 else "▼"
	_marker.global_position = target + Vector3(0, LIFT + 0.12 * sin(_t * 3.0), 0)
	var a := clampf(_t / UiMotion.ENTER_TIME, 0.0, 1.0)
	_marker.modulate.a = a
	_marker.outline_modulate.a = a


## La flèche au bord : seulement quand la destination n'est pas dans le champ de la caméra.
func _update_arrow() -> void:
	_arrow = {}
	var cam := get_viewport().get_camera_3d()
	if cam == null or MapScreen.is_open():  # (la carte ouverte montre déjà l'itinéraire : pas de flèche par-dessus)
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
	# toujours dans l'écran, même quand tout le bord est occupé (l'audit la voyait à 48 px dehors)
	return at.clamp(Vector2(EDGE, EDGE), screen - Vector2(EDGE, EDGE))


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
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null
