class_name FaceArt
extends RefCounted
## Visages peints : texture de la face avant de la tête, une par expression.
## Portage de la fonction `face` de la planche de DA (prototypes/web/da/rond-point-da.html),
## dessinée pixel par pixel dans une Image Godot (bords adoucis), mise en cache par combinaison.

const SIZE := 128
const EXPRESSIONS := ["content", "enerve", "endormi", "panique", "fier"]
const DEFAULT := "content"
const INK := Color("2a2118")
const MOUTH := Color("7a3b33")
const BLUSH := Color(0.9, 0.43, 0.43, 0.35)
const TEAR := Color("7fc3ee")
const FRAME := Color("3a2d22")

static var _textures: Dictionary = {}

var _img: Image
var _k := 1.0  ## rapport entre la taille de l'image et les cotes de la planche (256)


## Texture (en cache) pour une combinaison de peau, d'expression et d'options.
static func texture(skin: Color, expression: String, glasses := false, moustache := false,
		hair := Color.BLACK) -> ImageTexture:
	var key := "%s|%s|%s|%s|%s" % [skin.to_html(false), expression, glasses, moustache,
		hair.to_html(false) if moustache else ""]
	if not _textures.has(key):
		var art := FaceArt.new()
		_textures[key] = ImageTexture.create_from_image(art.paint(skin, expression, glasses, moustache, hair))
	return _textures[key]


static func is_known(expression: String) -> bool:
	return expression in EXPRESSIONS


func paint(skin: Color, expression: String, glasses := false, moustache := false, hair := Color.BLACK) -> Image:
	_k = SIZE / 256.0
	_img = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var grain := Painted.make_image(SIZE, 11)  # même matière peinte que le reste du personnage
	for y in SIZE:
		for x in SIZE:
			var v := grain.get_pixel(x, y).r / 0.9
			_img.set_pixel(x, y, Color(skin.r * v, skin.g * v, skin.b * v))
	var eyes := [Vector2(84, 112), Vector2(172, 112)]
	match expression:
		"panique":
			for e: Vector2 in eyes:
				_ellipse(e, Vector2(22, 22), Color.WHITE)
				_ring(e, 22, 4, INK)
				_ellipse(e, Vector2(5, 5), INK)
			_drop(Vector2(214, 70), Vector2(214, 104), 13, TEAR)
		"endormi", "fier":
			for e: Vector2 in eyes:
				if expression == "fier":
					_arc(e + Vector2(0, 8), 14, PI * 1.15, PI * 1.85, 7, INK)
				else:
					_arc(e - Vector2(0, 6), 14, PI * 0.15, PI * 0.85, 7, INK)
		_:
			for e: Vector2 in eyes:
				_ellipse(e, Vector2(10, 15), INK)
				_ellipse(e + Vector2(3, -5), Vector2(3.5, 3.5), Color.WHITE)
	if expression == "enerve":
		_line([Vector2(58, 78), Vector2(106, 94)], 9, INK)
		_line([Vector2(198, 78), Vector2(150, 94)], 9, INK)
	match expression:
		"content":
			_arc(Vector2(128, 166), 30, PI * 0.15, PI * 0.85, 7, INK)
		"enerve":
			_line([Vector2(96, 184), Vector2(110, 174), Vector2(124, 184), Vector2(138, 174),
				Vector2(152, 184), Vector2(162, 176)], 7, INK)
		"endormi":
			_ellipse(Vector2(128, 180), Vector2(10, 8), MOUTH)
		"panique":
			_ellipse(Vector2(128, 184), Vector2(22, 26), MOUTH)
		_:  # fier : grand sourire ouvert
			_polygon(_quad(Vector2(84, 160), Vector2(128, 222), Vector2(172, 160)), MOUTH)
	for b: Vector2 in [Vector2(58, 150), Vector2(198, 150)]:
		_ellipse(b, Vector2(18, 11), BLUSH)
	if expression == "enerve":
		_rect(Vector2(40, 40), Vector2(216, 70), Color(0.86, 0.24, 0.2, 0.35))
	if glasses:
		for g: Vector2 in [Vector2(84, 114), Vector2(172, 114)]:
			_line([g + Vector2(-30, -24), g + Vector2(30, -24), g + Vector2(30, 24), g + Vector2(-30, 24),
				g + Vector2(-30, -24)], 6, FRAME)
		_line([Vector2(114, 108), Vector2(142, 108)], 6, FRAME)
	if moustache:
		var pts: Array[Vector2] = []
		pts.append_array(_quad(Vector2(128, 150), Vector2(98, 138), Vector2(78, 160)))
		pts.append_array(_quad(Vector2(78, 160), Vector2(102, 156), Vector2(128, 162)))
		pts.append_array(_quad(Vector2(128, 162), Vector2(154, 156), Vector2(178, 160)))
		pts.append_array(_quad(Vector2(178, 160), Vector2(158, 138), Vector2(128, 150)))
		_polygon(pts, hair)
	_img.generate_mipmaps()
	return _img


# ---------------------------------------------------------------- dessin
# Coordonnées de la planche (256 × 256), agrandies de 1,3 autour de (128, 140) comme dans la planche.

func _p(v: Vector2) -> Vector2:
	return ((v - Vector2(128, 140)) * 1.3 + Vector2(128, 140)) * _k


func _w(width: float) -> float:
	return width * 1.3 * _k


## Pose une couleur avec une couverture de 0 à 1 (bords adoucis).
func _blend(x: int, y: int, color: Color, coverage: float) -> void:
	if coverage <= 0.0 or x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	var a := clampf(coverage, 0.0, 1.0) * color.a
	var base := _img.get_pixel(x, y)
	_img.set_pixel(x, y, Color(lerpf(base.r, color.r, a), lerpf(base.g, color.g, a), lerpf(base.b, color.b, a)))


## Parcourt les pixels d'un rectangle et applique `coverage(centre_du_pixel) -> float`.
func _fill(from: Vector2, to: Vector2, color: Color, coverage: Callable) -> void:
	for y in range(maxi(int(from.y) - 1, 0), mini(int(to.y) + 2, SIZE)):
		for x in range(maxi(int(from.x) - 1, 0), mini(int(to.x) + 2, SIZE)):
			_blend(x, y, color, coverage.call(Vector2(x + 0.5, y + 0.5)))


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var c := _p(center)
	var r := radius * 1.3 * _k
	_fill(c - r, c + r, color, func(q: Vector2) -> float:
		var d := ((q - c) / r).length()
		return (1.0 - d) * minf(r.x, r.y) + 0.5)


func _ring(center: Vector2, radius: float, width: float, color: Color) -> void:
	var c := _p(center)
	var r := radius * 1.3 * _k
	var hw := _w(width) / 2.0
	_fill(c - Vector2.ONE * (r + hw), c + Vector2.ONE * (r + hw), color, func(q: Vector2) -> float:
		return hw - absf((q - c).length() - r) + 0.5)


## Arc de cercle épais à bouts ronds (angles dans le sens de l'image : y vers le bas).
func _arc(center: Vector2, radius: float, a0: float, a1: float, width: float, color: Color) -> void:
	var pts: Array[Vector2] = []
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	_line(pts, width, color)


## Ligne brisée épaisse à bouts ronds.
func _line(points: Array[Vector2], width: float, color: Color) -> void:
	var pts: Array[Vector2] = []
	for v in points:
		pts.append(_p(v))
	var hw := _w(width) / 2.0
	var lo := pts[0]
	var hi := pts[0]
	for v in pts:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	_fill(lo - Vector2.ONE * hw, hi + Vector2.ONE * hw, color, func(q: Vector2) -> float:
		var d := INF
		for i in pts.size() - 1:
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])))
		return hw - d + 0.5)


func _rect(from: Vector2, to: Vector2, color: Color) -> void:
	_polygon([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)], color)


## Polygone plein (règle pair-impair), bords adoucis sur un demi-pixel.
func _polygon(points: Array[Vector2], color: Color) -> void:
	var pts := PackedVector2Array()
	for v in points:
		pts.append(_p(v))
	var lo := pts[0]
	var hi := pts[0]
	for v in pts:
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
	_fill(lo, hi, color, func(q: Vector2) -> float:
		var d := INF
		for i in pts.size():
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[(i + 1) % pts.size()])))
		return (0.5 + d) if Geometry2D.is_point_in_polygon(q, pts) else (0.5 - d))


## Goutte de sueur : pointe en haut, ventre rond en bas.
func _drop(top: Vector2, bottom: Vector2, half_width: float, color: Color) -> void:
	var pts: Array[Vector2] = []
	pts.append_array(_quad(top, Vector2(top.x + half_width * 1.2, bottom.y - 4), bottom))
	pts.append_array(_quad(bottom, Vector2(top.x - half_width * 1.2, bottom.y - 4), top))
	_polygon(pts, color)


## Courbe de Bézier quadratique échantillonnée (comme quadraticCurveTo).
func _quad(a: Vector2, ctrl: Vector2, b: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in 11:
		var t := i / 10.0
		out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return out
