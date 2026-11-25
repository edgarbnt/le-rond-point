class_name FolderArt
extends RefCounted
## Pictogrammes des chemises de couleur, dessinés par le code (portage des icônes SVG de la planche de DA,
## section 4 « Les documents »). Formes blanches et traits encre sur fond transparent, posées sur la chemise.
## Les coordonnées reprennent la boîte 72 × 64 des icônes de la planche.

const VIEW := Vector2(72, 64)
const SCALE := 2  ## pixels de texture par unité de la planche
const SUBSAMPLES := 3  ## anticrénelage : 3 × 3 échantillons par pixel

## Famille -> pictogramme (planche : delib, euro, etat, route, casque, alliance, maison, urgent).
const ICONS := {
	"vert": "delib", "rose": "euro", "bleu": "etat", "jaune": "route",
	"orange": "casque", "violet": "alliance", "kraft": "maison", "rouge": "urgent",
}

static var _cache: Dictionary = {}


static func texture(family: String) -> ImageTexture:
	if not _cache.has(family):
		_cache[family] = ImageTexture.create_from_image(make_image(family))
	return _cache[family]


static func make_image(family: String) -> Image:
	var icon: String = ICONS.get(family, "maison")
	var w := int(VIEW.x) * SCALE
	var h := int(VIEW.y) * SCALE
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := SUBSAMPLES * SUBSAMPLES
	for y in h:
		for x in w:
			var acc := Color(0, 0, 0, 0)
			for sy in SUBSAMPLES:
				for sx in SUBSAMPLES:
					var p := Vector2((x + (sx + 0.5) / SUBSAMPLES) / SCALE, (y + (sy + 0.5) / SUBSAMPLES) / SCALE)
					var c := _sample(icon, p)
					acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			if acc.a > 0.0:
				img.set_pixel(x, y, Color(acc.r / acc.a, acc.g / acc.a, acc.b / acc.a, acc.a / n))
	img.generate_mipmaps()
	return img


## Couleur du pictogramme au point p (unités de la planche), transparent hors des formes.
static func _sample(icon: String, p: Vector2) -> Color:
	var white := Color(1, 1, 1, 1)
	var ink := Palette.INK
	var none := Color(0, 0, 0, 0)
	match icon:
		"delib":  # page à coin corné, trois lignes, cachet rouge
			if _ring(p, Vector2(44, 48), 6, 2.5):
				return Palette.STAMP_INK
			if _seg(p, Vector2(26, 28), Vector2(46, 28), 2.5) or _seg(p, Vector2(26, 34), Vector2(46, 34), 2.5) \
					or _seg(p, Vector2(26, 40), Vector2(40, 40), 2.5):
				return ink
			if _poly(p, [Vector2(20, 8), Vector2(44, 8), Vector2(52, 16), Vector2(52, 56), Vector2(20, 56)]) \
					or _disc(p, Vector2(44, 48), 7.25):
				return white
		"euro":  # pièce blanche, symbole euro
			var arc := _ring(p, Vector2(42, 34), 10, 3.0) and p.x < 46.0
			if arc or _seg(p, Vector2(24, 31), Vector2(40, 31), 3.0) or _seg(p, Vector2(24, 37), Vector2(38, 37), 3.0):
				return ink
			if _disc(p, Vector2(36, 34), 20):
				return white
		"etat":  # fronton, colonnes, marche
			if _poly(p, [Vector2(14, 26), Vector2(36, 14), Vector2(58, 26)]) or _rect(p, 18, 28, 54, 32) \
					or _rect(p, 20, 32, 24, 48) or _rect(p, 30, 32, 34, 48) or _rect(p, 40, 32, 44, 48) \
					or _rect(p, 48, 32, 52, 48) or _rect(p, 16, 48, 56, 53):
				return white
		"route":  # route en perspective, tirets
			if _seg(p, Vector2(36, 20), Vector2(36, 26), 2.5) or _seg(p, Vector2(36, 32), Vector2(36, 38), 2.5) \
					or _seg(p, Vector2(36, 44), Vector2(36, 50), 2.5):
				return ink
			if _poly(p, [Vector2(28, 54), Vector2(34, 14), Vector2(38, 14), Vector2(44, 54)]):
				return white
		"casque":  # casque de chantier
			if _seg(p, Vector2(36, 26), Vector2(36, 40), 2.5):
				return ink
			var dome := p.y <= 44.0 and pow((p.x - 36.0) / 20.0, 2) + pow((p.y - 44.0) / 18.0, 2) <= 1.0
			if dome or _rect(p, 12, 44, 60, 50):
				return white
		"alliance":  # deux anneaux
			if _ring(p, Vector2(30, 36), 11, 5) or _ring(p, Vector2(44, 36), 11, 5):
				return white
		"maison":  # maison, porte
			if _rect(p, 31, 40, 41, 54):
				return ink
			if _poly(p, [Vector2(16, 34), Vector2(36, 18), Vector2(56, 34), Vector2(56, 54), Vector2(16, 54)]):
				return white
		"urgent":  # panneau danger, point d'exclamation
			if _seg(p, Vector2(36, 26), Vector2(36, 40), 4) or _disc(p, Vector2(36, 46), 2.6):
				return ink
			if _poly(p, [Vector2(36, 12), Vector2(60, 54), Vector2(12, 54)]):
				return white
	return none


static func _rect(p: Vector2, x0: float, y0: float, x1: float, y1: float) -> bool:
	return p.x >= x0 and p.x <= x1 and p.y >= y0 and p.y <= y1


static func _disc(p: Vector2, c: Vector2, r: float) -> bool:
	return p.distance_to(c) <= r


## Anneau de rayon r (milieu du trait) et d'épaisseur w, comme un cercle SVG avec « stroke-width ».
static func _ring(p: Vector2, c: Vector2, r: float, w: float) -> bool:
	return absf(p.distance_to(c) - r) <= w / 2.0


## Trait de largeur w entre a et b (bouts carrés, comme le SVG par défaut).
static func _seg(p: Vector2, a: Vector2, b: Vector2, w: float) -> bool:
	var ab := b - a
	var t := (p - a).dot(ab) / ab.length_squared()
	if t < 0.0 or t > 1.0:
		return false
	return p.distance_to(a + ab * t) <= w / 2.0


static func _poly(p: Vector2, pts: Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array(pts))
