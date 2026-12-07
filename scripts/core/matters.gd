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
## La couleur donnée teinte la matière (brique, ardoise… ont leur teinte de base et la gardent si la couleur est "").
## (Le vécu du village, pluie et mousse selon la hauteur, viendra avec #318.)

const KINDS := ["peau", "tissu", "cheveux", "lisse", "brique", "ardoise", "tuile", "pave"]
const SIZE := 256
## Les murs et les toits : une teinte de base (la couleur du kit la nuance)
const BASE := {"brique": Color("a0533c"), "ardoise": Color("4f5a66"), "tuile": Color("b4603f"), "pave": Color("8a8578")}

static var _textures := {}  ## "matière:albedo|normal|rough" -> Texture2D
static var _materials := {}


static func is_kind(kind: String) -> bool:
	return kind in KINDS


## La matière `kind` à la couleur `color` ; world : la texture reste fixe dans le monde (décor), sinon elle suit
## l'objet (personnages, objets portés).
static func material(kind: String, color: Color, world := false) -> StandardMaterial3D:
	var rich := Quality.level() != "bas"
	var key := "%s|%s|%s|%s" % [kind, color.to_html(false), world, rich]
	if _materials.has(key):
		return _materials[key]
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
		_:  # les matières du bâti : une texture en couleurs, teintée par la couleur donnée
			m.albedo_color = Color.WHITE.lerp(color, 0.35) if color != Color.WHITE else Color.WHITE
			m.albedo_texture = _texture(kind, "albedo")
			m.roughness = 0.85 if kind != "ardoise" else 0.6
			m.uv1_scale = Vector3.ONE * (0.5 if kind in ["brique", "pave"] else 0.7)
			if rich:
				m.normal_enabled = true
				m.normal_texture = _texture(kind, "normal")
				m.normal_scale = 0.9
	_materials[key] = m
	return m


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
