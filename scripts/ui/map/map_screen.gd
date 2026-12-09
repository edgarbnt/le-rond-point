class_name MapScreen
extends Control
## La carte du village en plein écran (ticket #366, docs/systemes/16-la-carte.md), touche M (manette : Select) : le
## vrai village rendu vu d'en haut (MapRender), posé sur une grande feuille au bord frangé, avec son cartouche, sa rose
## des vents et son échelle ; les noms des lieux et des rues selon le zoom ; zoom à la molette centré sur le curseur,
## déplacement au glisser ou aux touches, avec un peu d'inertie ; C recentre sur soi. En solo, le jeu attend.
##
## Les points (la mission, les joueurs) sont dessinés simplement ici ; leurs niveaux, le survol et les fiches viennent
## avec le ticket #367, la destination et l'itinéraire avec le #368.

const GROUP := "carte_du_village"
const ENTER := 0.35  ## (s) l'arrivée : le jeu se floute, la carte s'ouvre depuis le joueur
const LEAVE := 0.25
const CASCADE := 0.02  ## (s) l'écart entre deux points qui arrivent
const MARGIN := Vector2(34, 30)  ## la feuille, depuis le bord de l'écran
const FRINGE := 7.0  ## (pixels) le bord frangé de la feuille
const ZOOM_MIN_FIT := 0.92  ## au plus loin : le village entier tient dans la feuille (en part de sa hauteur)
const ZOOM_MAX := 3.2  ## au plus près : une rue (pixels d'écran par pixel du plan)
const ZOOM_STEP := 1.18  ## un cran de molette
const ZOOM_SPEED := 14.0  ## le zoom rejoint sa cible (lissé)
const PAN_SPEED := 900.0  ## (pixels d'écran par seconde) aux touches et au stick
const FRICTION := 6.0  ## l'inertie du glisser s'éteint à ce rythme
const STILL := 0.15  ## (s) sans bouger : on rend l'image nette
const VILLAGE_RADIUS := 27.0  ## (m) au-delà, les champs s'estompent dans le papier
const PAPER := Color("f3ecdc")
const PAPER_DARK := Color("e3d7bd")
const INK := Color("2b2a26")
const MUTED := Color("6d5f4d")
const BLUE_INK := Color("1d4fa0")
const GOLD := Color("e0a92e")
const SHADE := Color(0.05, 0.06, 0.09, 0.55)
const PLAYER_COLORS: Array[Color] = [Color("2d55a5"), Color("c8372d"), Color("3f8a4f"), Color("d9a441")]
const HELP := "Molette : zoomer · Glisser : déplacer · C : me retrouver · M : fermer"
const LIEUX_PATH := "res://data/lieux.json"

var render: MapRender
var zoom := 1.0  ## pixels d'écran par pixel du plan
var center := Vector2(MapRender.SIZE / 2.0, MapRender.SIZE / 2.0)  ## le point du plan au centre de la feuille
var _zoom_target := 1.0
var _zoom_anchor := Vector2.INF  ## le point de l'écran qui reste sous le curseur pendant le zoom
var _velocity := Vector2.ZERO  ## (pixels d'écran par seconde) l'inertie du glisser
var _dragging := false
var _drag_moved := 0.0
var _still := 0.0
var _detail_view := Rect2()  ## la vue pour laquelle l'image nette a été demandée
var _detail_alpha := 0.0
var _t := 0.0  ## depuis l'ouverture
var _leave_t := -1.0  ## depuis le début de la sortie (-1 : pas en train de sortir)
var _paused := false
var _from := Vector2.ZERO  ## (écran) d'où la carte s'ouvre : le joueur
var _places: Array = []  ## [{nom, centre: Vector2 (x, z), niveau}]
var _streets: Array = []  ## [{nom, de, a, niveau}]
var _inner := Rect2()  ## la partie de la feuille où l'on écrit (écran)
var _reserved: Array[Rect2] = []  ## les cadres fixes
var _hits: Array = []  ## [{rect, monde, texte}] : les cibles de la mission (clic : épingler, en attendant #368)
var _fallback: ImageTexture  ## sans rendu (tests, serveur) : le plan des murs
var _backdrop: ColorRect


func _init() -> void:
	name = "Carte"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS  # (le jeu en pause derrière elle, en solo)
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	add_to_group(GROUP)
	add_to_group(InputMode.GROUP_MODAL)  # le curseur revient, la caméra ne tourne pas
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'elle soit refermée
	_backdrop = ColorRect.new()  # le jeu derrière, flouté et assombri
	_backdrop.name = "Voile"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = _blur_shader()
	_backdrop.material = mat
	add_child(_backdrop)
	render = MapRender.new()
	add_child(render)
	_read_places()


static func current() -> MapScreen:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as MapScreen if tree != null else null


## La carte est-elle ouverte (ou en train de s'ouvrir ou de se fermer) ?
static func is_open() -> bool:
	var m := current()
	return m != null and m.visible


static func _blur_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, amount * 3.5).rgb;
	c = mix(c, c * vec3(0.42, 0.44, 0.5), amount);
	COLOR = vec4(c, 1.0);
}"""
	return s


func _read_places() -> void:
	var f := FileAccess.open(LIEUX_PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return
	for l: Dictionary in (d as Dictionary).get("lieux", []):
		var c: Array = l.get("centre", [0, 0])
		_places.append({"nom": str(l.get("nom", "")), "centre": Vector2(float(c[0]), float(c[1])),
			"niveau": int(l.get("niveau", 1))})
	for r: Dictionary in (d as Dictionary).get("rues", []):
		var a: Array = r.get("de", [0, 0])
		var b: Array = r.get("a", [0, 0])
		_streets.append({"nom": str(r.get("nom", "")), "de": Vector2(float(a[0]), float(a[1])),
			"a": Vector2(float(b[0]), float(b[1])), "niveau": int(r.get("niveau", 2))})


# ---------------------------------------------------------------- ouvrir, fermer

func toggle() -> void:
	if visible and _leave_t < 0.0:
		close()
	else:
		open()


## Peut-on ouvrir la carte maintenant ? (En jeu, interface visible ; pas pendant une conversation, une cinématique,
## une carte d'étape ou une feuille ouverte.)
func may_open() -> bool:
	var ui := get_tree().get_first_node_in_group("interface") as Interface if is_inside_tree() else null
	if ui == null or not ui.visible or ui.hud_hidden or StepCard.blocks() or _me() == null:
		return false
	var focus := DialogueFocus.current()
	var cs := Cutscenes.current()
	return not ((focus != null and focus.is_open()) or (cs != null and cs.playing != "") or ui.document_view.is_shown()
		or (ui.notebook != null and ui.notebook.visible) or ui.report_view.visible)


func open() -> void:
	if visible and _leave_t < 0.0:
		return
	var me := _me()
	_from = me.get_viewport().get_camera_3d().unproject_position(me.global_position) \
		if me != null and me.get_viewport().get_camera_3d() != null else size / 2.0
	visible = true
	_t = 0.0
	_leave_t = -1.0
	_velocity = Vector2.ZERO
	_dragging = false
	_detail_alpha = 0.0
	_detail_view = Rect2()
	zoom = fit_zoom() * 1.6
	_zoom_target = zoom
	_zoom_anchor = Vector2.INF
	center = MapRender.world_to_map(me.global_position) if me != null else Vector2(MapRender.SIZE, MapRender.SIZE) / 2.0
	_clamp_center()
	Audio.play("papier")
	if StepCard.pause_solo() and is_inside_tree() and multiplayer.get_peers().is_empty() and not get_tree().paused:
		get_tree().paused = true  # en solo, le jeu attend (pas pendant les captures et les tests)
		_paused = true
	if me != null and me.model != null and me.model.gesture == "":
		me.model.play_gesture("regarder_papier")  # (en coop, les autres le voient consulter son plan)
	Log.info("carte", "Carte ouverte")
	render.render_background()
	queue_redraw()


func close() -> void:
	if not visible or _leave_t >= 0.0:
		return
	_leave_t = 0.0
	Audio.play("ui_sortie")
	if _paused:
		get_tree().paused = false
		_paused = false
	Log.info("carte", "Carte fermée")


func _exit_tree() -> void:
	if _paused and get_tree() != null:
		get_tree().paused = false


## Où en est l'entrée (0 à 1 ; elle redescend pendant la sortie).
func shown() -> float:
	if _leave_t >= 0.0:
		return 1.0 - UiMotion.ease_in(clampf(_leave_t / LEAVE, 0.0, 1.0))
	return UiMotion.ease_out(clampf(_t / ENTER, 0.0, 1.0))


# ---------------------------------------------------------------- le cadre et le repère

## La feuille, à l'écran.
func sheet_rect() -> Rect2:
	return Rect2(MARGIN, size - MARGIN * 2.0)


## Le zoom où le village entier tient dans la feuille.
func fit_zoom() -> float:
	var village := MapRender.world_to_map(Vector3(0, 0, -VILLAGE_RADIUS)).distance_to(
		MapRender.world_to_map(Vector3(0, 0, VILLAGE_RADIUS)))
	return maxf(sheet_rect().size.y * ZOOM_MIN_FIT / village, 0.05)


## Le plan vers l'écran (avec l'entrée : la feuille s'ouvre depuis le joueur).
func map_to_screen(p: Vector2) -> Vector2:
	return sheet_rect().get_center() + (p - center) * zoom


func screen_to_map(s: Vector2) -> Vector2:
	return center + (s - sheet_rect().get_center()) / zoom


static func view_rect_of(center_px: Vector2, zoom_k: float, sheet: Vector2) -> Rect2:
	return Rect2(center_px - sheet / zoom_k / 2.0, sheet / zoom_k)


## La partie du plan visible dans la feuille.
func view_rect() -> Rect2:
	return view_rect_of(center, zoom, sheet_rect().size)


func _clamp_center() -> void:
	var lo := MapRender.world_to_map(Vector3(-VILLAGE_RADIUS, 0, -VILLAGE_RADIUS))
	var hi := MapRender.world_to_map(Vector3(VILLAGE_RADIUS, 0, VILLAGE_RADIUS))
	center = Vector2(clampf(center.x, minf(lo.x, hi.x), maxf(lo.x, hi.x)), clampf(center.y, minf(lo.y, hi.y), maxf(lo.y, hi.y)))


## Recentre sur le joueur local (C).
func recenter() -> void:
	var me := _me()
	if me == null:
		return
	_velocity = Vector2.ZERO
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "center", MapRender.world_to_map(me.global_position), 0.35)
	Audio.play("onglet")


# ---------------------------------------------------------------- les entrées

func _input(event: InputEvent) -> void:
	if not visible:
		if event.is_action_pressed("carte") and may_open():
			open()
			get_viewport().set_input_as_handled()
		return
	if _leave_t >= 0.0:
		return
	if StepCard.blocks():
		return  # (une carte d'étape arrive : elle d'abord)
	if event.is_action_pressed("carte") or event.is_action_pressed("ui_cancel"):
		close()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_C:
		recenter()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(mb.position, ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(mb.position, 1.0 / ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_dragging = true
			_drag_moved = 0.0
			_velocity = Vector2.ZERO
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_dragging = false
			if _drag_moved < 6.0:
				_click(mb.position)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		center -= mm.relative / zoom
		_drag_moved += mm.relative.length()
		_velocity = -mm.velocity
		_clamp_center()
		_still = 0.0
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT and jm.axis_value > 0.5:
			zoom_at(sheet_rect().get_center(), ZOOM_STEP)
		elif jm.axis == JOY_AXIS_TRIGGER_LEFT and jm.axis_value > 0.5:
			zoom_at(sheet_rect().get_center(), 1.0 / ZOOM_STEP)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


## Zoome d'un cran (`factor`), le point sous `at` (écran) restant en place.
func zoom_at(at: Vector2, factor: float) -> void:
	_zoom_target = clampf(_zoom_target * factor, fit_zoom(), ZOOM_MAX)
	_zoom_anchor = at
	_still = 0.0


## Fixe le zoom tout de suite, sans glisser (captures, ouverture).
func set_zoom(k: float) -> void:
	zoom = clampf(k, fit_zoom(), ZOOM_MAX)
	_zoom_target = zoom
	_zoom_anchor = Vector2.INF
	_clamp_center()


## Le zoom et le centre de l'image suivante pour qu'un point de l'écran reste sous le curseur (pur).
static func zoom_step(center_px: Vector2, zoom_k: float, target: float, anchor: Vector2, sheet_center: Vector2,
		k: float) -> Dictionary:
	var z := lerpf(zoom_k, target, k)
	if anchor == Vector2.INF:
		return {"zoom": z, "center": center_px}
	var under := center_px + (anchor - sheet_center) / zoom_k  # le point du plan sous le curseur
	return {"zoom": z, "center": under - (anchor - sheet_center) / z}


func _click(at: Vector2) -> void:
	for h: Dictionary in _hits:  # une cible de la mission : l'épingler (ou la désépingler)
		if (h["rect"] as Rect2).has_point(at) and WorldPin.current() != null:
			var pin := WorldPin.current()
			if pin.has_pin() and pin.target.distance_to(h["monde"]) < 0.5:
				pin.clear()
			else:
				pin.pin(h["monde"], str(h["texte"]))
			Audio.play("epingle")
			return


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _leave_t >= 0.0:
		_leave_t += delta
		if _leave_t >= LEAVE:
			visible = false
			_leave_t = -1.0
			return
	# le zoom (lissé, autour du curseur) ; le déplacement (touches, stick, inertie)
	if not is_equal_approx(zoom, _zoom_target):
		var step := zoom_step(center, zoom, _zoom_target, _zoom_anchor, sheet_rect().get_center(),
			minf(delta * ZOOM_SPEED, 1.0))
		zoom = float(step["zoom"])
		center = step["center"]
		if absf(zoom - _zoom_target) < 0.001:
			zoom = _zoom_target
		_still = 0.0
	var pad := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if pad != Vector2.ZERO and _leave_t < 0.0:
		center += pad * PAN_SPEED * delta / zoom
		_velocity = Vector2.ZERO
		_still = 0.0
	elif not _dragging and _velocity.length() > 5.0:
		center += _velocity * delta / zoom
		_velocity = _velocity.lerp(Vector2.ZERO, minf(delta * FRICTION, 1.0))
		_still = 0.0
	_clamp_center()
	_still += delta
	# l'image nette de la partie visible, quand on ne bouge plus
	var view := view_rect()
	if _detail_view != view:
		_detail_alpha = maxf(_detail_alpha - delta * 8.0, 0.0) if not _matches(view) else _detail_alpha
	if _still >= STILL and _detail_view != view and not render.is_busy() and render.background != null \
			and _leave_t < 0.0 and _t >= ENTER:
		_detail_view = view
		var px := Vector2i(roundi(sheet_rect().size.x), roundi(sheet_rect().size.y))
		render.render_detail(Rect2(view.position - view.size * 0.05, view.size * 1.1),  # (un peu plus large : on glisse)
			Vector2i(roundi(px.x * 1.1), roundi(px.y * 1.1)))
	if _matches(view):
		_detail_alpha = minf(_detail_alpha + delta * 5.0, 1.0)
	(_backdrop.material as ShaderMaterial).set_shader_parameter("amount", shown())
	queue_redraw()


## L'image nette couvre-t-elle cette vue, à peu près au même zoom ?
func _matches(view: Rect2) -> bool:
	var r := render.detail_rect
	return render.detail != null and r.encloses(view) and r.size.x < view.size.x * 1.3


# ---------------------------------------------------------------- le dessin

func _draw() -> void:
	var k := shown()
	if k <= 0.0:
		return
	var sheet := sheet_rect()
	draw_set_transform_matrix(enter_transform())
	var a := clampf(k * 1.4, 0.0, 1.0)
	_inner = sheet.grow(-14.0)
	_reserved = [_compass_rect(sheet), _scale_rect(sheet), _cartouche_rect(sheet), _step_rect(sheet), _help_rect(sheet)]
	draw_rect(Rect2(sheet.position + Vector2(5, 7), sheet.size), Color(0, 0, 0, 0.3 * a))
	var paper := _fringe(sheet, 7)
	draw_colored_polygon(paper, Color(PAPER, a))
	draw_rect(sheet.grow(-FRINGE * 0.5 - 1.0), Color(PAPER, a))  # (le plein : la frange ne fait que le bord)
	_draw_plan(sheet, a)
	_draw_fields_fade(sheet, a)
	draw_polyline(paper + PackedVector2Array([paper[0]]), Color(PAPER_DARK.darkened(0.15), a), 1.5)
	_draw_points(k)
	_draw_names(a)
	_draw_compass(_compass_rect(sheet).get_center() + Vector2(0, 10), a)
	_draw_scale(_scale_rect(sheet).position + Vector2(8, 24), a)
	_draw_cartouche(sheet, a)
	_draw_step(sheet, a)
	_draw_help(sheet, a)
	draw_set_transform(Vector2.ZERO)


## L'aide, au pied de la feuille, entre l'échelle et le cartouche.
func _draw_help(sheet: Rect2, a: float) -> void:
	var r := _help_rect(sheet)
	draw_rect(r, Color(PAPER, 0.88 * a))
	draw_string(Fonts.mono(), r.position + Vector2(12, 17), HELP, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, 0.8 * a))


# ---------------------------------------------------------------- la mise en page de la feuille
# Les cadres fixes (boussole, échelle, cartouche, étape, aide) ; un nom ou un point ne passe jamais dessous, ni hors
# de la feuille (docs/systemes/03-interface.md : deux éléments ne se chevauchent jamais).

func _help_rect(sheet: Rect2) -> Rect2:
	var w := Fonts.mono().get_string_size(HELP, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	return Rect2(Vector2(sheet.get_center().x - w / 2.0 - 12, sheet.end.y - 39), Vector2(w + 24, 26))


func _compass_rect(sheet: Rect2) -> Rect2:
	return Rect2(Vector2(sheet.end.x - 100, sheet.position.y + 22), Vector2(72, 92))


## L'échelle : une longueur ronde qui fait entre 60 et 170 pixels à ce zoom.
func scale_meters() -> float:
	var per_m := MapRender.SIZE * zoom / MapRender.EXTENT
	var best := 1.0
	for m: float in [1.0, 2.0, 5.0, 10.0, 20.0, 50.0]:
		if m * per_m <= 170.0:
			best = m
	return best


func _scale_rect(sheet: Rect2) -> Rect2:
	var px := scale_meters() / MapRender.EXTENT * MapRender.SIZE * zoom
	return Rect2(Vector2(sheet.position.x + 18, sheet.end.y - 58), Vector2(px + 52, 34))


func _cartouche_rect(sheet: Rect2) -> Rect2:
	return Rect2(sheet.end - Vector2(300, 98), Vector2(276, 76))


## Un rectangle (écran) où l'on peut écrire : dans la feuille, hors des cadres.
func is_free(r: Rect2) -> bool:
	if not _inner.encloses(r):
		return false
	for f: Rect2 in _reserved:
		if f.has_area() and f.intersects(r):
			return false
	return true


## Le contour frangé de la feuille : de petites dents irrégulières, toujours les mêmes (pur sur le rectangle).
static func _fringe(r: Rect2, seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var p0: Vector2 = corners[i]
		var p1: Vector2 = corners[(i + 1) % 4]
		var n := (p1 - p0).orthogonal().normalized()
		var count := int(p0.distance_to(p1) / 14.0)
		for j in count:
			var t := float(j) / count
			pts.append(p0.lerp(p1, t) + n * rng.randf_range(-FRINGE, 0.0) * 0.5)
	return pts


func _draw_plan(sheet: Rect2, a: float) -> void:
	var inner := sheet.grow(-10.0)
	var view := view_rect()
	var tex := render.background
	if tex == null:
		tex = _fallback_plan()
	if tex != null:  # le fond : tout le village, coupé à la feuille
		var src := Rect2(screen_to_map(inner.position), inner.size / zoom)
		var full := Rect2(Vector2.ZERO, Vector2(MapRender.SIZE, MapRender.SIZE))
		var clip := src.intersection(full)
		if clip.has_area():
			var dst := Rect2(map_to_screen(clip.position), clip.size * zoom)
			var scale_src := Vector2(tex.get_width(), tex.get_height()) / float(MapRender.SIZE)
			draw_texture_rect_region(tex, dst, Rect2(clip.position * scale_src, clip.size * scale_src), Color(1, 1, 1, a))
	if render.detail != null and _detail_alpha > 0.0:  # le net, fondu par-dessus
		var r := render.detail_rect
		var src2 := Rect2(screen_to_map(inner.position), inner.size / zoom).intersection(r)
		if src2.has_area():
			var dst2 := Rect2(map_to_screen(src2.position), src2.size * zoom)
			var px := Vector2(render.detail.get_width(), render.detail.get_height()) / r.size
			draw_texture_rect_region(render.detail, dst2, Rect2((src2.position - r.position) * px, src2.size * px),
				Color(1, 1, 1, a * _detail_alpha))
	var _unused := view


## Sans rendu (tests, serveur sans écran) : le plan des murs (la grille des chemins), comme l'ancien carnet.
func _fallback_plan() -> Texture2D:
	if _fallback != null:
		return _fallback
	var village := get_tree().get_first_node_in_group("village") if is_inside_tree() else null
	if village == null:
		return null
	var nav := NavGrid.build(village, false)
	var plan := nav.plan_image(MUTED)
	var img := Image.create(MapRender.SIZE / 4, MapRender.SIZE / 4, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	for y in img.get_height():
		for x in img.get_width():
			var w := MapRender.map_to_world(Vector2(x, y) * 4.0)
			var c := nav.cell_of(w)
			if c.x >= 0 and c.y >= 0 and c.x < plan.get_width() and c.y < plan.get_height() and plan.get_pixel(c.x, c.y).a > 0.5:
				img.set_pixel(x, y, MUTED)
	_fallback = ImageTexture.create_from_image(img)
	return _fallback


## Au-delà du village, les champs s'estompent dans le papier : on ne voit jamais le bord du monde. Un anneau en dégradé
## (transparent dedans, papier dehors), puis le papier plein jusqu'au bord du plan ; tout est coupé au rectangle du plan.
func _draw_fields_fade(sheet: Rect2, a: float) -> void:
	var inner := sheet.grow(-10.0)
	var c := map_to_screen(MapRender.world_to_map(Vector3.ZERO))
	var r_in := VILLAGE_RADIUS * 0.92 / MapRender.EXTENT * MapRender.SIZE * zoom
	var r_out := r_in * 1.22
	var clear := Color(PAPER, 0.0)
	var full := Color(PAPER, a)
	var n := 120
	for i in n:
		var d0 := Vector2.RIGHT.rotated(TAU * i / n)
		var d1 := Vector2.RIGHT.rotated(TAU * (i + 1) / n)
		var e0 := _ray_to_rect(c, d0, inner)
		var e1 := _ray_to_rect(c, d1, inner)
		if e0 <= 0.0 or e1 <= 0.0:
			continue
		var a0 := minf(r_in, e0)
		var a1 := minf(r_in, e1)
		var b0 := minf(r_out, e0)
		var b1 := minf(r_out, e1)
		var mid0 := full.lerp(clear, (r_out - b0) / (r_out - r_in))  # (coupé avant la fin de l'anneau : sa couleur là)
		var mid1 := full.lerp(clear, (r_out - b1) / (r_out - r_in))
		if b0 > a0 or b1 > a1:
			draw_polygon(PackedVector2Array([c + d0 * a0, c + d0 * b0, c + d1 * b1, c + d1 * a1]),
				PackedColorArray([clear, mid0, mid1, clear]))
		if e0 > b0 or e1 > b1:
			var outer := PackedVector2Array([c + d0 * b0, c + d0 * e0])
			for corner: Vector2 in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end,
					Vector2(inner.position.x, inner.end.y)]:  # (un coin du plan entre les deux rayons : il en fait partie)
				var to := corner - c
				if d0.cross(to) > 0.0 and to.cross(d1) > 0.0:
					outer.append(corner)
			outer.append(c + d1 * e1)
			outer.append(c + d1 * b1)
			var cols := PackedColorArray()
			cols.resize(outer.size())
			cols.fill(full)
			draw_polygon(outer, cols)


## La distance de `from` au bord de `r` dans la direction `dir` (0 si `from` est dehors) (pur).
static func _ray_to_rect(from: Vector2, dir: Vector2, r: Rect2) -> float:
	if not r.has_point(from):
		return 0.0
	var t := INF
	if dir.x > 0.0001:
		t = minf(t, (r.end.x - from.x) / dir.x)
	elif dir.x < -0.0001:
		t = minf(t, (r.position.x - from.x) / dir.x)
	if dir.y > 0.0001:
		t = minf(t, (r.end.y - from.y) / dir.y)
	elif dir.y < -0.0001:
		t = minf(t, (r.position.y - from.y) / dir.y)
	return t


func _draw_names(a: float) -> void:
	var view := view_rect()
	var level := 1 if zoom < fit_zoom() * 1.5 else (2 if zoom < fit_zoom() * 2.6 else 3)
	for s: Dictionary in _streets:  # les rues, le long de leur tracé
		if int(s["niveau"]) > level:
			continue
		var p0 := MapRender.world_to_map(Vector3(s["de"].x, 0, s["de"].y))
		var p1 := MapRender.world_to_map(Vector3(s["a"].x, 0, s["a"].y))
		var mid := (p0 + p1) / 2.0
		if not view.has_point(mid):
			mid = Geometry2D.get_closest_point_to_segment(view.get_center(), p0, p1)
		var ang := (p1 - p0).angle()
		if ang > PI / 2.0 or ang < -PI / 2.0:
			ang += PI
		var text := str(s["nom"]).to_upper()
		var fs := 13
		var w := Fonts.heading().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := map_to_screen(mid)
		var box := Transform2D(ang, at) * Rect2(-w / 2.0 - 4, -12, w + 8, 20)
		if not is_free(box):
			continue
		draw_set_transform_matrix(enter_transform() * Transform2D(ang, at))
		draw_string_outline(Fonts.heading(), Vector2(-w / 2.0, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(PAPER, 0.85 * a))
		draw_string(Fonts.heading(), Vector2(-w / 2.0, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(MUTED, a))
	draw_set_transform_matrix(enter_transform())
	for p: Dictionary in _places:  # les lieux, en belles lettres (les grands d'abord)
		if int(p["niveau"]) > level:
			continue
		var at := map_to_screen(MapRender.world_to_map(Vector3(p["centre"].x, 0, p["centre"].y)))
		var fs := 22 if int(p["niveau"]) == 1 else 17
		var text := str(p["nom"])
		var font := Fonts.title()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if not is_free(Rect2(at + Vector2(-w / 2.0 - 4, -14 - fs), Vector2(w + 8, fs + 8))):
			continue  # (un nom coupé ou caché ne s'écrit pas : on le lit en déplaçant la carte)
		draw_string_outline(font, at + Vector2(-w / 2.0, -14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(PAPER, 0.9 * a))
		draw_string(font, at + Vector2(-w / 2.0, -14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, a))


## Le repère de l'entrée : la feuille grandit depuis le joueur (l'identité, une fois ouverte).
func enter_transform() -> Transform2D:
	var k := shown()
	var sheet := sheet_rect()
	var s := lerpf(0.55, 1.0, k)
	var origin := _from.lerp(sheet.get_center(), k)
	return Transform2D(0.0, Vector2(s, s), 0.0, origin - sheet.get_center() * s)


## Les points de cette version : les cibles de la mission (épinglables) et les joueurs ; ils arrivent après le plan,
## en petite cascade.
func _draw_points(k: float) -> void:
	_hits = []
	var n := 0
	var pin := WorldPin.current()
	var q := QuestEngine.current()
	if q != null:
		for o: Dictionary in q.current_step().get("objectifs", []):
			var id := str(o.get("id", ""))
			if q.done.has(id) or not q.targets.has(id):
				continue
			for at: Vector3 in q.targets[id]:
				var c := _cascade(n)
				n += 1
				if c <= 0.0:
					continue
				var p := map_to_screen(MapRender.world_to_map(at))
				if not is_free(Rect2(p - Vector2(12, 12), Vector2(24, 24))):
					continue
				var pinned := pin != null and pin.has_pin() and Vector2(pin.target.x - at.x, pin.target.z - at.z).length() < 0.5
				var big := clampf((zoom / fit_zoom() - 1.0) / 1.5, 0.0, 1.0)  # (plus petits quand on voit tout le village)
				var r := (lerpf(7.0, 11.0, big) + 1.2 * sin(_t * 3.5 + n)) * UiMotion.ease_out_back(c)
				draw_circle(p, r + 6.0, Color(GOLD, 0.25 * c))  # le halo qui respire
				draw_circle(p, r + 2.5, Color(Color.WHITE, c))
				draw_circle(p, r, Color(GOLD, c))
				if pinned:
					draw_arc(p, r + 6.0, 0, TAU, 32, Color(INK, c), 2.5, true)
				var hit := Rect2(p - Vector2(r + 4, r + 4), Vector2(r + 4, r + 4) * 2.0)
				_hits.append({"rect": _to_screen(hit), "monde": at, "texte": str(o.get("texte", ""))})
	for spot: Dictionary in side_spots():  # les demandes des habitants (bleu), ses moments à lui (orange)
		var c := _cascade(n)
		n += 1
		if c <= 0.0:
			continue
		var p := map_to_screen(MapRender.world_to_map(spot["monde"]))
		if not is_free(Rect2(p - Vector2(9, 9), Vector2(18, 18))):
			continue
		var r := 7.0 * UiMotion.ease_out_back(c)
		draw_circle(p, r + 2.0, Color(Color.WHITE, c))
		draw_circle(p, r, Color(BLUE_INK if spot["sorte"] == "quete" else Color("e8712a"), c))
	for pl in get_tree().get_nodes_in_group("player"):
		var player := pl as Player
		if player == null:
			continue
		var c := _cascade(n)
		n += 1
		if c <= 0.0:
			continue
		var p := map_to_screen(MapRender.world_to_map(player.global_position))
		p = p.clamp(_inner.position + Vector2(16, 16), _inner.end - Vector2(16, 16))  # (hors de la vue : au bord)
		var yaw: float = player.model.global_rotation.y if player.model != null else 0.0
		var dir := Vector2(-sin(yaw), -cos(yaw) * cos(MapRender.TILT)).normalized()  # (le sens où il regarde)
		var color: Color = PLAYER_COLORS[player.slot % PLAYER_COLORS.size()]
		var tri := PackedVector2Array([p + dir * 13.0, p + dir.rotated(2.5) * 10.0, p + dir.rotated(-2.5) * 10.0])
		draw_circle(p, 12.0 * c, Color(Color.WHITE, c))
		draw_colored_polygon(tri, Color(color, c))
		if player.is_local():
			draw_string_outline(Fonts.heading(), p + Vector2(14, 5), "VOUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(PAPER, c))
			draw_string(Fonts.heading(), p + Vector2(14, 5), "VOUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, c))


## Les lieux des quêtes des habitants découvertes et des moments de son rôle (ticket #295) : [{monde, texte, sorte}].
static func side_spots() -> Array:
	var out := []
	var side := SideQuests.current()
	if side == null:
		return out
	for id: String in side.targets:
		var moments := SideQuests.is_moments(side.defs.get(id, {}))
		for oid: String in side.targets[id]["cibles"]:
			if moments and not Notebook._side_objective_mine(side, id, oid):
				continue
			for at: Vector3 in side.targets[id]["cibles"][oid]:
				out.append({"monde": at, "texte": str(side.targets[id]["titre"]), "sorte": "moment" if moments else "quete"})
	return out


## (Un rectangle du repère de l'entrée vers l'écran : la feuille ouverte, c'est le même.)
func _to_screen(r: Rect2) -> Rect2:
	return r


func _cascade(i: int) -> float:
	return clampf((_t - ENTER * 0.6 - i * CASCADE) / 0.18, 0.0, 1.0) if _leave_t < 0.0 else shown()


func _draw_compass(at: Vector2, a: float) -> void:
	var ink := Color(INK, 0.85 * a)
	draw_circle(at, 30.0, Color(PAPER, 0.85 * a))
	draw_arc(at, 30.0, 0, TAU, 48, Color(MUTED, 0.6 * a), 1.2, true)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI / 2.0)
		var side := d.orthogonal() * 6.0
		var tip := at + d * (26.0 if i == 0 else 20.0)
		draw_colored_polygon(PackedVector2Array([tip, at + side, at - side]), Color(BLUE_INK, a) if i == 0 else ink)
	draw_string(Fonts.title(), at + Vector2(-6, -34), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(BLUE_INK, a))


func _draw_scale(at: Vector2, a: float) -> void:
	var meters := scale_meters()
	var px := meters / MapRender.EXTENT * MapRender.SIZE * zoom
	var ink := Color(INK, 0.85 * a)
	draw_rect(Rect2(at + Vector2(-8, -24), Vector2(px + 52, 34)), Color(PAPER, 0.8 * a))
	draw_rect(Rect2(at, Vector2(px / 2.0, 5)), ink)
	draw_rect(Rect2(at + Vector2(px / 2.0, 0), Vector2(px / 2.0, 5)), Color(PAPER, a))
	draw_rect(Rect2(at, Vector2(px, 5)), ink, false, 1.2)
	draw_string(Fonts.mono(), at + Vector2(0, -6), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
	draw_string(Fonts.mono(), at + Vector2(px - 4, -6), "%d m" % int(meters), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)


func _draw_cartouche(sheet: Rect2, a: float) -> void:
	var r := _cartouche_rect(sheet)
	draw_rect(r, Color(PAPER, 0.94 * a))
	draw_rect(r, Color(INK, 0.8 * a), false, 1.6)
	draw_rect(r.grow(-4.0), Color(INK, 0.5 * a), false, 0.8)
	var title := "PLAN DU VILLAGE"
	var fw := Fonts.title().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(Fonts.title(), Vector2(r.get_center().x - fw / 2.0, r.position.y + 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(BLUE_INK, a))
	var sub := "Mairie · service technique"
	var sw := Fonts.hand().get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(Fonts.hand(), Vector2(r.get_center().x - sw / 2.0, r.position.y + 60), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(INK, 0.8 * a))


## En haut à gauche : l'étape en cours, comme la ligne d'objectif en jeu.
func _step_rect(sheet: Rect2) -> Rect2:
	var q := QuestEngine.current()
	if q == null or q.quest.is_empty() or q.is_finished():
		return Rect2()
	var title := str(q.current_step().get("titre", "")).to_upper()
	var rows := ObjectiveStrip.lines(q.current_step(), q.progress, q.done)
	var w := Fonts.mono().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ObjectiveStrip.TITLE_SIZE).x + 40.0
	for row: Dictionary in rows:
		w = maxf(w, Fonts.text().get_string_size(str(row["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 112.0)
	w = clampf(w, 300.0, sheet.size.x * 0.45)
	return Rect2(sheet.position + Vector2(22, 22), Vector2(w, 44.0 + 24.0 * rows.size()))


func _draw_step(sheet: Rect2, a: float) -> void:
	var r := _step_rect(sheet)
	if not r.has_area():
		return
	var q := QuestEngine.current()
	var title := str(q.current_step().get("titre", "")).to_upper()
	var rows := ObjectiveStrip.lines(q.current_step(), q.progress, q.done)
	var w := r.size.x
	PaperSlip.draw_slip(self, r, a)
	draw_string(Fonts.mono(), r.position + Vector2(16, 24), title, HORIZONTAL_ALIGNMENT_LEFT, w - 30, ObjectiveStrip.TITLE_SIZE, Color(MUTED, a))
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := r.position.y + 48.0 + 24.0 * i
		var color := Color(ObjectiveStrip.DONE if bool(row["fait"]) else INK, a)
		PaperSlip.draw_box(self, Vector2(r.position.x + 16, y - PaperSlip.BOX + 1.0), bool(row["fait"]), 1.0, a)
		draw_string(Fonts.text(), Vector2(r.position.x + 38, y), str(row["texte"]), HORIZONTAL_ALIGNMENT_LEFT, w - 96, 15, color)
		draw_string(Fonts.text_bold(), Vector2(r.end.x - 52, y), str(row["compte"]), HORIZONTAL_ALIGNMENT_RIGHT, 40, 15, Color(BLUE_INK, a))


func _me() -> Player:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null
