class_name Matters
extends RefCounted
## Les matières de la nouvelle image (ticket #316, docs/systemes/13-nouvelle-image.md, charte « notre patte ») :
## réalistes et douces, comme de la pâte à modeler peinte. Toutes générées par le code (pas d'image à part) et
## partagées par (matière, couleur) ; réglées par la qualité (`Quality`) : en « bas », ni relief ni translucidité.
##
##   peau     couleur franche, rugosité moyenne, un peu de translucidité (la lumière passe dans les oreilles), grain fin
##   tissu    mat, une trame serrée en relief
##   cheveux  un peu brillants, des mèches (reflet étiré)
##   lisse    chaussures, plastique, métal peint : lisse, un reflet doux
##   brique   rouge-brun, joints clairs en creux, briques irrégulières, teintes qui varient d'une brique à l'autre
##   ardoise  gris bleuté, plaques rectangulaires qui se chevauchent
##   tuile    tuile mécanique : des côtes, rang par rang
##   pave     pavés arrondis, joints sombres
##   pierre   pierre claire de taille : assises de blocs, joints fins, grain (#318)
##   enduit   crépi fin, crème (#318)
##   bois     planches peintes, un peu passées : le fil du bois sous la peinture (#318)
##   enrobe   l'enrobé des routes : granulats, taches (#318)
##   terre    les labours : des sillons (#318)
##   verre    une vitre : sombre, lisse, le reflet du ciel (#318)
##   zinc     gouttières, descentes : gris, un peu métallique (#318)
## La couleur donnée teinte la matière (brique, ardoise… ont leur teinte de base et la gardent si la couleur est "").
## Le bâti (BATI) passe par `assets/shaders/bati.gdshader` : triplanaire dans le monde et le **vécu** (humidité et
## mousse au pied des murs, coulures, une variation par bâtiment, mousse des toits ; ticket #318). En qualité « bas » :
## la matière simple, sans relief ni vécu.

const KINDS := ["peau", "tissu", "cheveux", "lisse", "brique", "ardoise", "tuile", "pave", "pierre", "enduit", "bois",
	"enrobe", "terre", "verre", "zinc"]
const BATI := ["brique", "ardoise", "tuile", "pave", "pierre", "enduit", "bois", "enrobe", "terre"]
## La texture prend toute la couleur donnée (texture en gris) ; les autres gardent leur teinte de base, nuancée
const FULL_TINT := ["pierre", "enduit", "bois"]
const SIZE := 256
## Les murs et les toits : une teinte de base (la couleur du kit la nuance)
const BASE := {"brique": Color("a0533c"), "ardoise": Color("4f5a66"), "tuile": Color("b4603f"), "pave": Color("8a8578"),
	"enrobe": Color("6f6b66"), "terre": Color("7a5d44")}
## Répétitions de la texture par mètre, en vrais mètres (une brique : 8 rangs par texture, 13 rangs au mètre, 7,6 cm
## le rang comme une vraie brique ; la maquette, docs/da/maquettes/place_grosses_tetes.png)
const SCALE := {"brique": 1.65, "pave": 0.5, "ardoise": 0.9, "tuile": 0.8, "pierre": 0.55, "enduit": 0.6, "bois": 0.9,
	"enrobe": 0.35, "terre": 0.25}
## Le vécu de chaque matière : [humidité et mousse au pied, coulures, mousse des toits]
const VECU := {"brique": [1.0, 1.0, 0.0], "pierre": [1.0, 1.0, 0.0], "enduit": [1.0, 1.2, 0.0], "bois": [0.0, 0.5, 0.0],
	"ardoise": [0.0, 0.0, 0.7], "tuile": [0.0, 0.0, 0.8], "pave": [0.0, 0.0, 0.0], "enrobe": [0.0, 0.0, 0.0],
	"terre": [0.0, 0.0, 0.0]}
const BATI_SHADER := preload("res://assets/shaders/bati.gdshader")

static var _textures := {}  ## "matière:albedo|normal|rough" -> Texture2D
static var _materials := {}
static var _night := 0.0  ## la part de nuit (`Ambiance`) : les vitres s'éclairent


static func is_kind(kind: String) -> bool:
	return kind in KINDS


## La matière `kind` à la couleur `color` ; world : la texture reste fixe dans le monde (décor), sinon elle suit
## l'objet (personnages, objets portés). Le bâti, hors qualité « bas » : un ShaderMaterial (le vécu).
static func material(kind: String, color: Color, world := false) -> Material:
	var rich := Quality.level() != "bas"
	var key := "%s|%s|%s|%s" % [kind, color.to_html(false), world, rich]
	if _materials.has(key):
		return _materials[key]
	if rich and kind in BATI:
		var sm := _bati(kind, color, world)
		_materials[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	match kind:
		"peau":
			m.roughness = 0.55
			m.uv1_scale = Vector3.ONE * 6.0
			if rich:
				m.normal_enabled = true
				m.normal_texture = _texture("peau", "normal")
				m.normal_scale = 0.15
				m.subsurf_scatter_enabled = true
				m.subsurf_scatter_strength = 0.25
				m.subsurf_scatter_skin_mode = true
		"tissu":
			m.roughness = 0.92
			m.uv1_scale = Vector3.ONE * 14.0
			m.albedo_texture = _texture("tissu", "albedo")
			if rich:
				m.normal_enabled = true
				m.normal_texture = _texture("tissu", "normal")
				m.normal_scale = 0.35
		"cheveux":
			m.roughness = 0.6
			m.uv1_scale = Vector3(3.0, 10.0, 3.0)
			m.albedo_texture = _texture("cheveux", "albedo")
			if rich:
				m.normal_enabled = true
				m.normal_texture = _texture("cheveux", "normal")
				m.normal_scale = 0.5
				m.anisotropy_enabled = true
				m.anisotropy = 0.45
		"lisse":
			m.roughness = 0.38
			m.uv1_scale = Vector3.ONE * 4.0
			if rich:
				m.clearcoat_enabled = true
				m.clearcoat = 0.25
				m.clearcoat_roughness = 0.4
		"verre":  # une vitre : sombre, lisse, le ciel s'y reflète ; la nuit, la lumière de la maison (`set_night`)
			# (claire et bleutée comme sur la maquette : le ciel s'y reflète franchement ; sombre et mate, la vitre
			# faisait un panneau gris, une vitrine vide)
			m.albedo_color = color.darkened(0.35).lerp(Color("7d93a8"), 0.5)
			m.roughness = 0.04
			m.metallic_specular = 0.9
			m.metallic = 0.55
			m.emission = Color("ffc864")
			m.emission_enabled = _night > 0.05
			m.emission_energy_multiplier = _night * 0.9
		"zinc":
			m.albedo_color = color
			m.roughness = 0.42
			m.metallic = 0.55
		_:  # les matières du bâti : une texture en couleurs, teintée par la couleur donnée
			m.albedo_color = _tint(kind, color)
			m.albedo_texture = _texture(kind, "albedo")
			m.roughness = 0.85 if kind != "ardoise" else 0.6
			m.uv1_scale = Vector3.ONE * float(SCALE.get(kind, 0.7))
			if rich:
				m.normal_enabled = true
				m.normal_texture = _texture(kind, "normal")
				m.normal_scale = 0.9
	_materials[key] = m
	return m


## La nuit tombe (0 le jour, 1 la nuit, `Ambiance._apply_night`) : les vitres s'allument, comme Palette.WINDOW.
static func set_night(night: float) -> void:
	_night = night
	for k: String in _materials:
		if k.begins_with("verre|") and _materials[k] is StandardMaterial3D:
			var m: StandardMaterial3D = _materials[k]
			m.emission_enabled = night > 0.05
			m.emission_energy_multiplier = night * 0.9


## La teinte appliquée à la texture : toute la couleur (texture en gris), ou une nuance de la teinte de base.
static func _tint(kind: String, color: Color) -> Color:
	if kind in FULL_TINT:
		return color
	return Color.WHITE.lerp(color, 0.35) if color != Color.WHITE else Color.WHITE


## Le bâti, avec son vécu (assets/shaders/bati.gdshader).
static func _bati(kind: String, color: Color, world: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BATI_SHADER
	m.set_shader_parameter("albedo_tex", _texture(kind, "albedo"))
	m.set_shader_parameter("height_normal", _texture(kind, "normal"))
	m.set_shader_parameter("noise_tex", noise_texture())
	m.set_shader_parameter("tint", _tint(kind, color))
	m.set_shader_parameter("tex_scale", float(SCALE.get(kind, 0.7)))
	m.set_shader_parameter("rough", {"ardoise": 0.55, "bois": 0.7, "enrobe": 0.92, "terre": 0.97}.get(kind, 0.86))
	m.set_shader_parameter("normal_strength", {"enduit": 0.6, "bois": 0.5, "terre": 1.2}.get(kind, 0.9))
	m.set_shader_parameter("specular_amount", 0.45 if kind == "ardoise" else 0.3)
	m.set_shader_parameter("world_space", world)
	var v: Array = VECU.get(kind, [0.0, 0.0, 0.0])
	m.set_shader_parameter("damp", v[0])
	m.set_shader_parameter("streaks", v[1])
	m.set_shader_parameter("roof_moss", v[2])
	m.set_shader_parameter("variation", 0.0 if kind in ["enrobe", "terre", "pave"] else 0.07)
	return m


static var _noise: ImageTexture


## Le bruit doux du vécu (raccordable) : où tombent la mousse, l'humidité, les coulures.
static func noise_texture() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 318
		n.frequency = 0.02
		n.fractal_octaves = 4
		var img := n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


## Les feuilles du feuillage (ticket #318, assets/shaders/feuillage.gdshader) : des cellules sans couture, calculées
## une fois. R : la nuance de chaque feuille ; G : 0 au creux entre deux feuilles, 1 au milieu. Et leur relief.
static func leaf_textures() -> Array[Texture2D]:
	if not _textures.has("feuilles:albedo"):
		var size := 256
		var cells := FastNoiseLite.new()
		cells.noise_type = FastNoiseLite.TYPE_CELLULAR
		cells.seed = 318
		cells.frequency = 0.06
		cells.cellular_jitter = 0.9
		cells.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		var shade := cells.get_seamless_image(size, size)
		cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		var edge := cells.get_seamless_image(size, size)
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var height := Image.create(size, size, false, Image.FORMAT_L8)
		for y in size:
			for x in size:
				var e := clampf(edge.get_pixel(x, y).r * 3.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(shade.get_pixel(x, y).r, e, 0.0))
				height.set_pixel(x, y, Color(sqrt(e), 0, 0))
		img.generate_mipmaps()
		_textures["feuilles:albedo"] = ImageTexture.create_from_image(img)
		var normal := _normal_from_height(height, 3.0)
		normal.generate_mipmaps()
		_textures["feuilles:normal"] = ImageTexture.create_from_image(normal)
	return [_textures["feuilles:albedo"], _textures["feuilles:normal"]]


static func _texture(kind: String, which: String) -> Texture2D:
	var key := kind + ":" + which
	if not _textures.has(key):
		var maps := make_maps(kind, SIZE)
		var albedo: Image = maps["albedo"]
		albedo.generate_mipmaps()
		_textures[kind + ":albedo"] = ImageTexture.create_from_image(albedo)
		var normal := _normal_from_height(maps["height"], 2.5)
		normal.generate_mipmaps()
		_textures[kind + ":normal"] = ImageTexture.create_from_image(normal)
	return _textures[key]


## Les cartes d'une matière (pur, testé) : {albedo: Image RGB, height: Image L (0 : creux, 1 : bosse)}.
static func make_maps(kind: String, size: int) -> Dictionary:
	var albedo := Image.create(size, size, false, Image.FORMAT_RGB8)
	var height := Image.create(size, size, false, Image.FORMAT_L8)
	var grain := FastNoiseLite.new()
	grain.seed = KINDS.find(kind) + 11
	grain.frequency = 0.08
	var rng := RandomNumberGenerator.new()
	rng.seed = KINDS.find(kind) + 101
	var base: Color = BASE.get(kind, Color.WHITE)
	var shades := {}  # (une teinte par brique, par plaque)
	for y in size:
		for x in size:
			var g := grain.get_noise_2d(x, y)  # -1..1
			var h := 0.5 + g * 0.15
			var c := Color(0.92 + g * 0.06, 0.92 + g * 0.06, 0.92 + g * 0.06)
			match kind:
				"peau":
					h = 0.5 + g * 0.5
				"tissu":  # une trame : fils croisés
					var w := (sin(x * 1.6) * 0.5 + 0.5) * (sin(y * 1.6 + PI * 0.5) * 0.5 + 0.5)
					h = 0.35 + w * 0.5 + g * 0.1
					c = Color(0.86 + w * 0.12, 0.86 + w * 0.12, 0.86 + w * 0.12)
				"cheveux":  # des mèches : un bruit étiré dans le sens de la pousse
					var s := grain.get_noise_2d(x * 4.0, y * 0.25)
					h = 0.5 + s * 0.5
					c = Color(0.82 + s * 0.16, 0.82 + s * 0.16, 0.82 + s * 0.16)
				"brique":  # appareil en panneresses : rangs décalés, joints clairs, briques irrégulières
					var bh := size / 8.0
					var bw := size / 4.0
					var row := int(y / bh)
					var off := bw * 0.5 if row % 2 else 0.0
					var col := int(floor((x + off) / bw))
					var lx := fposmod(x + off, bw)
					var ly := fposmod(y, bh)
					var jx := 3.0 + 1.5 * sin(row * 7.1 + col * 3.3)  # (des joints qui ne sont pas tirés au cordeau)
					var mortar := lx < jx or ly < 3.0 + 1.0 * sin(col * 5.7 + row)
					var id := row * 97 + col
					if not shades.has(id):
						shades[id] = rng.randf_range(-0.12, 0.12)
					var t: float = shades[id]
					if mortar:
						c = Color("d9cfbf").lerp(Color("b8ad9c"), 0.5 + g * 0.5)
						h = 0.1
					else:
						c = Color(base.r + t + g * 0.04, base.g + t * 0.7 + g * 0.03, base.b + t * 0.5 + g * 0.03)
						h = 0.75 + g * 0.2 - (0.15 if min(lx - jx, ly) < 4.0 else 0.0)  # (arêtes adoucies)
				"ardoise", "tuile":  # rangs de plaques qui se chevauchent (le bas de chaque rang en relief)
					var rh := size / (6.0 if kind == "ardoise" else 5.0)
					var pw := size / (5.0 if kind == "ardoise" else 4.0)
					var row := int(y / rh)
					var off := pw * 0.5 if row % 2 else 0.0
					var col := int(floor((x + off) / pw))
					var lx := fposmod(x + off, pw)
					var ly := fposmod(y, rh) / rh
					var id := row * 97 + col
					if not shades.has(id):
						shades[id] = rng.randf_range(-0.08, 0.08)
					var t: float = shades[id]
					var edge := lx < 2.0
					h = 0.25 + ly * 0.6 + g * 0.08
					if kind == "tuile":  # les côtes de la tuile mécanique
						h += 0.15 * sin(lx / pw * TAU * 2.0)
					if edge or ly > 0.96:
						h = 0.05
					var k := 0.75 + ly * 0.3
					c = Color((base.r + t) * k, (base.g + t) * k, (base.b + t) * k)
				"pave":  # pavés arrondis, joints sombres
					var cs := size / 6.0
					var row := int(y / cs)
					var off := cs * 0.5 if row % 2 else 0.0
					var col := int(floor((x + off) / cs))
					var lx := fposmod(x + off, cs) / cs - 0.5
					var ly := fposmod(y, cs) / cs - 0.5
					var d := maxf(absf(lx), absf(ly))
					var id := row * 97 + col
					if not shades.has(id):
						shades[id] = rng.randf_range(-0.1, 0.1)
					var t: float = shades[id]
					h = clampf(1.0 - pow(d * 2.0, 4.0), 0.0, 1.0) * 0.8 + g * 0.1
					var k := 0.55 + h * 0.5
					c = Color((base.r + t) * k, (base.g + t) * k, (base.b + t) * k)
				"pierre":  # pierre de taille : assises de blocs, joints fins et clairs, grain
					var bh := size / 4.0
					var bw := size / 2.0
					var row := int(y / bh)
					var off := bw * 0.5 if row % 2 else 0.0
					var col := int(floor((x + off) / bw))
					var lx := fposmod(x + off, bw)
					var ly := fposmod(y, bh)
					var id := row * 97 + col
					if not shades.has(id):
						shades[id] = rng.randf_range(-0.05, 0.05)
					var t: float = shades[id]
					var fine := grain.get_noise_2d(x * 3.0, y * 3.0)
					if lx < 2.0 or ly < 2.0:
						c = Color(0.8, 0.79, 0.76)
						h = 0.15
					else:
						var v := 0.9 + t + g * 0.05 + fine * 0.03
						c = Color(v, v * 0.99, v * 0.96)
						h = 0.7 + g * 0.15 + fine * 0.1 - (0.12 if min(lx, ly) < 5.0 else 0.0)
				"enduit":  # un crépi fin
					var fine := grain.get_noise_2d(x * 5.0, y * 5.0)
					var v := 0.9 + g * 0.04 + fine * 0.035
					c = Color(v, v, v * 0.98)
					h = 0.5 + fine * 0.45
				"bois":  # des planches verticales, le fil du bois sous une peinture un peu passée
					var pw := size / 4.0
					var lx := fposmod(x, pw)
					var plank := int(x / pw)
					var fibre := grain.get_noise_2d(x * 2.5 + plank * 40.0, y * 0.12)
					var worn := clampf((grain.get_noise_2d(x * 0.6 + 90.0, y * 0.6) - 0.35) * 3.0, 0.0, 1.0)
					var v := 0.92 + fibre * 0.05 + worn * 0.06
					c = Color(v, v * 0.98, v * 0.95)
					h = 0.6 + fibre * 0.25
					if lx < 2.0:
						c = Color(0.55, 0.53, 0.5)
						h = 0.05
				"enrobe":  # l'enrobé : des granulats clairs et sombres, des taches
					var fine := grain.get_noise_2d(x * 9.0, y * 9.0)
					var spot := grain.get_noise_2d(x * 0.5 + 300.0, y * 0.5)
					var k := 0.85 + fine * 0.18 + spot * 0.08
					if fine > 0.55:
						k += 0.25  # un granulat clair
					c = Color(base.r * k, base.g * k, base.b * k)
					h = 0.5 + fine * 0.5
				"terre":  # les labours : des sillons, des mottes
					var furrow := sin(float(y) / size * TAU * 8.0)
					var clod := grain.get_noise_2d(x * 4.0, y * 4.0)
					h = 0.5 + furrow * 0.35 + clod * 0.15
					var k := 0.78 + furrow * 0.12 + clod * 0.1
					c = Color(base.r * k, base.g * k, base.b * k)
			albedo.set_pixel(x, y, Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)))
			height.set_pixel(x, y, Color(clampf(h, 0, 1), 0, 0))
	return {"albedo": albedo, "height": height}


static func _normal_from_height(h: Image, strength: float) -> Image:
	var size := h.get_width()
	var n := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var l := h.get_pixel((x - 1 + size) % size, y).r
			var r := h.get_pixel((x + 1) % size, y).r
			var u := h.get_pixel(x, (y - 1 + size) % size).r
			var d := h.get_pixel(x, (y + 1) % size).r
			var v := Vector3((l - r) * strength, (u - d) * strength, 1.0).normalized()
			n.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5))
	return n
