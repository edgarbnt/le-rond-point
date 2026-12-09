class_name MapRender
extends Node
## Le rendu de la carte (ticket #366, docs/systemes/16-la-carte.md) : le vrai village vu d'en haut, comme une maquette
## légèrement inclinée, dans une `SubViewport` qui partage le monde du jeu. Deux images :
##   le fond : tout le village, rendu une fois à l'ouverture (`render_background`) ;
##   le net  : la partie visible, rendue à la taille de l'écran quand on ne bouge plus (`render_detail`).
## On ne rend jamais le monde deux fois à chaque image. Ce qui n'a rien à faire sur une carte (les noms en 3D au-dessus
## des pièces, des habitants) est sur la couche `HIDDEN_LAYER`, que sa caméra ne voit pas ; les nuages sont dans le ciel
## du jeu, que son environnement à elle n'a pas.
##
## Le repère du plan : des pixels du fond (0 à SIZE), le nord en haut. `world_to_map` et `map_to_world` (purs) passent
## de l'un à l'autre.

const TILT := 0.349  ## (20°) l'inclinaison de la vue sur la verticale : on voit un peu les façades, comme une maquette
const EXTENT := 72.0  ## (m) le côté du fond : le village (±27 m) et ses champs
const SIZE := 1600  ## (pixels) le côté du fond
const HIDDEN_LAYER := 20  ## la couche que la caméra de la carte ne voit pas (noms en 3D)
const DISTANCE := 150.0  ## (m) la caméra, loin au-dessus (vue orthogonale : la distance ne change pas la taille)
const DAY_SKY := Color("f3ecdc")  ## le fond de la vue, sous les champs (couleur du papier : jamais de bord du monde)

var background: Texture2D  ## le fond rendu ; null tant qu'il ne l'est pas (ou sans écran : tests, serveur)
var detail: Texture2D  ## la dernière image nette
var detail_rect := Rect2()  ## la partie du plan qu'elle couvre (repère du plan)
var _viewport: SubViewport
var _camera: Camera3D
var _env: Environment
var _busy := false


## Le monde vers le plan (pur) : x vers la droite, le nord (-z) vers le haut, la hauteur remonte un peu l'image.
static func world_to_map(p: Vector3, size := float(SIZE), extent := EXTENT, tilt := TILT) -> Vector2:
	var u := p.x / extent
	var v := (p.y * sin(tilt) - p.z * cos(tilt)) / extent
	return Vector2((u + 0.5) * size, (0.5 - v) * size)


## Le plan vers le monde, au sol à la hauteur `y` (pur) : l'inverse de `world_to_map`.
static func map_to_world(px: Vector2, y := 0.0, size := float(SIZE), extent := EXTENT, tilt := TILT) -> Vector3:
	var u := px.x / size - 0.5
	var v := 0.5 - px.y / size
	return Vector3(u * extent, y, (y * sin(tilt) - v * extent) / cos(tilt))


## La caméra de la carte, cadrée sur `rect` (repère du plan) : la base, inclinée, et sa position (pur).
static func camera_transform(rect: Rect2, size := float(SIZE), extent := EXTENT, tilt := TILT) -> Transform3D:
	var basis := Basis(Vector3.RIGHT, -(PI / 2.0 - tilt))
	var c := rect.get_center()
	var right := basis.x
	var up := basis.y
	var forward := -basis.z
	var at := right * (c.x / size - 0.5) * extent + up * (0.5 - c.y / size) * extent
	return Transform3D(basis, at - forward * DISTANCE)


func _init() -> void:
	name = "RenduCarte"
	process_mode = Node.PROCESS_MODE_ALWAYS  # (la carte se rend même le jeu en pause, en solo)


func _ensure() -> bool:
	if _viewport != null:
		return true
	var main := get_viewport()
	if main == null or main.world_3d == null:
		return false
	_viewport = SubViewport.new()
	_viewport.name = "VueCarte"
	_viewport.world_3d = main.world_3d  # le même monde : la carte dit la vérité
	_viewport.own_world_3d = false
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	return true


## La lumière de la carte : le jour doux, quelle que soit l'heure (le soleil du jeu éclaire encore ; la nuit, il manque,
## et la carte prend une teinte bleutée, comme le veut le document).
static func day_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DAY_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6e6")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = false
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	return env


## Range les noms en 3D sur la couche cachée (les noms des pièces, des habitants : la carte écrit les siens).
func hide_overlays() -> void:
	for l in get_tree().root.find_children("*", "Label3D", true, false):
		var label := l as Label3D
		if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED or label.no_depth_test:
			label.layers = 1 << (HIDDEN_LAYER - 1)


## Rend tout le village dans le fond (une fois ; quelques images plus tard, `background` est prêt).
func render_background() -> void:
	if _busy or not _ensure():
		return
	hide_overlays()
	await _render(Rect2(0, 0, SIZE, SIZE), Vector2i(SIZE, SIZE))
	var img := _viewport.get_texture().get_image() if _viewport != null else null
	if img != null and not img.is_empty():
		background = ImageTexture.create_from_image(img)
	Log.info("carte", "Fond de la carte rendu" if background != null else "Fond de la carte : pas de rendu (sans écran)")


## Rend la partie `rect` du plan, à `pixels` (la taille qu'elle a à l'écran) : l'image nette.
func render_detail(rect: Rect2, pixels: Vector2i) -> void:
	if _busy or not _ensure() or pixels.x < 8 or pixels.y < 8:
		return
	await _render(rect, pixels)
	if _viewport == null:
		return
	var img := _viewport.get_texture().get_image()
	if img != null and not img.is_empty():
		detail = ImageTexture.create_from_image(img)
		detail_rect = rect


func _render(rect: Rect2, pixels: Vector2i) -> void:
	_busy = true
	_viewport.size = pixels
	# une caméra neuve à chaque rendu, réglée avant d'entrer dans la vue (une caméra déjà en place gardait son cadrage)
	if _camera != null:
		_camera.queue_free()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = EXTENT * rect.size.y / SIZE  # (la hauteur ; la largeur suit le rapport de l'image)
	_camera.near = 1.0
	_camera.far = DISTANCE * 2.5
	_camera.cull_mask = 0xFFFFF & ~(1 << (HIDDEN_LAYER - 1))
	if _env == null:
		_env = day_environment()
	_camera.environment = _env
	_camera.transform = camera_transform(rect)
	_viewport.add_child(_camera)
	_camera.make_current()
	await get_tree().process_frame  # (la nouvelle taille d'image et la caméra prises en compte avant le rendu)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_busy = false


func is_busy() -> bool:
	return _busy
