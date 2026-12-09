class_name PortraitCache
extends Node
## Les portraits des habitants pour les fiches de la carte (ticket #367) : le vrai visage, rendu une fois dans une
## `SubViewport` à part (son propre petit monde : un fond doux, une lumière de face), puis gardé. Le personnage du
## portrait est une copie du modèle de l'habitant (mêmes réglages : tenue, coiffure, apparence de la fabrique).
## Sans écran (tests, serveur) : pas de portrait, la fiche montre ses initiales.

const SIZE := 192  ## (pixels) le côté de l'image
const BACKDROP := Color("dfe8ee")  ## le ciel pâle derrière le visage

var _cache := {}  ## habitant -> Texture2D
var _queue: Array[String] = []
var _busy := false


func _init() -> void:
	name = "Portraits"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Le portrait de cet habitant, s'il est déjà rendu (null sinon).
func get_portrait(who: String) -> Texture2D:
	return _cache.get(who, null)


## Demande son portrait (rendu dans quelques images).
func request(who: String) -> void:
	if _cache.has(who) or _queue.has(who) or DisplayServer.get_name() == "headless":
		return
	_queue.append(who)
	if not _busy:
		_next()


func _next() -> void:
	if _queue.is_empty():
		_busy = false
		return
	_busy = true
	var who: String = _queue.pop_front()
	var tex := await _render(who)
	if tex != null:
		_cache[who] = tex
	_next()


func _render(who: String) -> Texture2D:
	var source := _source(who)
	if source == null:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKDROP
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3e2")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	vp.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.35, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var m := copy_of(source)
	vp.add_child(m)
	var head := PersonModel.HEAD_Y * PersonModel.SCALE
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.12, head + 0.05, 1.35), Vector3(0, head - 0.04, 0))
	cam.make_current()
	add_child(vp)
	await get_tree().process_frame
	await get_tree().process_frame  # (le modèle de la fabrique se charge, le visage prend son expression)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(round_crop(img))


## L'image découpée en rond (le médaillon de la fiche), au bord adouci (pur).
static func round_crop(img: Image) -> Image:
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var c := Vector2(img.get_width(), img.get_height()) / 2.0
	var r := minf(c.x, c.y)
	for y in img.get_height():
		for x in img.get_width():
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var col := img.get_pixel(x, y)
			col.a = clampf(r - d, 0.0, 1.0)
			out.set_pixel(x, y, col)
	return out


## Le modèle de l'habitant dans le village (null s'il n'y est pas).
func _source(who: String) -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village == null:
		return null
	for npc: PersonModel in village.all_npcs:
		if str(npc.get_meta("habitant", "")) == who:
			return npc
	return null


## Un nouveau personnage aux mêmes réglages que `m` (ses propriétés de script : tenue, couleurs, coiffure, apparence),
## de face, l'air content.
static func copy_of(m: PersonModel) -> PersonModel:
	var c := PersonModel.new()
	for prop: Dictionary in m.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(prop["usage"]) & PROPERTY_USAGE_STORAGE:
			c.set(prop["name"], m.get(prop["name"]))
	c.extra_roles = m.extra_roles.duplicate()
	for key in m.get_meta_list():
		if str(key) in ["habitant", "look"]:
			c.set_meta(key, m.get_meta(key))
	c.expression = "content"
	c.position = Vector3.ZERO
	c.rotation = Vector3.ZERO
	return c
