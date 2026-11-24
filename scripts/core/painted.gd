class_name Painted
extends RefCounted
## Matière « peinte à la main » (piste B), entièrement générée par le code :
## grandes taches de pinceau + grain fin, texture raccordable, projetée en triplanaire.

static var _texture: ImageTexture
static var _materials: Dictionary = {}


static func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(make_image(256, 7))
	return _texture


static func make_image(size: int, seed_value: int) -> Image:
	var blotch := FastNoiseLite.new()
	blotch.seed = seed_value
	blotch.frequency = 0.012
	blotch.fractal_octaves = 3
	var grain := FastNoiseLite.new()
	grain.seed = seed_value + 1
	grain.frequency = 0.35
	var a := blotch.get_seamless_image(size, size)
	var b := grain.get_seamless_image(size, size)
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 0.9 + (a.get_pixel(x, y).r - 0.5) * 0.16 + (b.get_pixel(x, y).r - 0.5) * 0.05
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return img


## world = true : la texture reste fixe dans le monde (décor immobile).
## world = false : elle suit l'objet (personnages, objets qu'on déplace).
static func material(color: Color, world := true) -> StandardMaterial3D:
	var key := color.to_html(false) + ("w" if world else "o")
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = texture()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3(0.35, 0.35, 0.35) if world else Vector3(1.5, 1.5, 1.5)
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials[key] = m
	return m
