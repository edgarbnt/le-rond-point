class_name MapIcons
extends RefCounted
## Les pictogrammes de la carte (ticket #367, docs/systemes/16-la-carte.md) : de petits signes pleins, dessinés en
## formes simples (pas d'image), lisibles à 8 pixels de rayon comme à 20, d'une seule couleur posée sur la pastille.
## Chacun tient dans un disque de rayon « size » autour de « at ». Les noms viennent du « picto » de data/lieux.json et
## de la sorte du point (mission, quete, moment, habitant).

const KNOWN := ["mission", "quete", "moment", "mairie", "eglise", "pain", "cafe", "fete", "outils", "place", "carrefour",
	"boite", "habitant"]


## Dessine le pictogramme « picto » ; un nom inconnu donne un simple point (jamais rien).
static func draw(ci: CanvasItem, picto: String, at: Vector2, size: float, color: Color, p := {}) -> void:
	var s := size
	match picto:
		"mission", "moment":
			ci.draw_colored_polygon(_star(at, s, s * 0.45, 5), color)
		"quete":  # un point d'exclamation
			ci.draw_rect(Rect2(at + Vector2(-s * 0.16, -s * 0.95), Vector2(s * 0.32, s * 1.2)), color)
			ci.draw_circle(at + Vector2(0, s * 0.72), s * 0.2, color)
		"mairie":  # un drapeau sur son mât
			ci.draw_rect(Rect2(at + Vector2(-s * 0.55, -s * 0.9), Vector2(s * 0.18, s * 1.8)), color)
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.4, -s * 0.9),
				at + Vector2(s * 0.8, -s * 0.6), at + Vector2(-s * 0.4, -s * 0.2)]), color)
		"eglise":  # une croix
			ci.draw_rect(Rect2(at + Vector2(-s * 0.15, -s * 0.95), Vector2(s * 0.3, s * 1.9)), color)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.6, -s * 0.5), Vector2(s * 1.2, s * 0.3)), color)
		"pain":  # une baguette, de biais, et ses grignes
			var dir := Vector2(1, -0.6).normalized()
			var n := dir.orthogonal()
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(at + dir * cos(a) * s * 0.95 + n * sin(a) * s * 0.34)
			ci.draw_colored_polygon(pts, color)
			for i in 3:
				var c := at + dir * (i - 1) * s * 0.5
				ci.draw_line(c - n * s * 0.12 - dir * s * 0.1, c + n * s * 0.12 + dir * s * 0.1, Color(0, 0, 0, 0.25 * color.a),
					maxf(s * 0.1, 1.0), true)
		"cafe":  # une tasse et son anse
			ci.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.45), Vector2(s * 1.05, s * 0.95)), color)
			ci.draw_arc(at + Vector2(s * 0.42, 0), s * 0.28, -PI / 2.0, PI / 2.0, 10, color, maxf(s * 0.16, 1.2), true)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.9, s * 0.6), Vector2(s * 1.5, s * 0.16)), color)
		"fete":  # une guirlande de fanions
			ci.draw_line(at + Vector2(-s, -s * 0.55), at + Vector2(s, -s * 0.55), color, maxf(s * 0.1, 1.0), true)
			for i in 3:
				var x := -s * 0.95 + i * s * 0.68
				ci.draw_colored_polygon(PackedVector2Array([at + Vector2(x, -s * 0.55),
					at + Vector2(x + s * 0.55, -s * 0.55), at + Vector2(x + s * 0.27, s * 0.55)]), color)
		"outils":  # un plot de chantier
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.18, -s * 0.95), at + Vector2(s * 0.18, -s * 0.95),
				at + Vector2(s * 0.55, s * 0.6), at + Vector2(-s * 0.55, s * 0.6)]), color)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.85, s * 0.6), Vector2(s * 1.7, s * 0.3)), color)
		"place":  # une fontaine : un bassin et son jet
			ci.draw_rect(Rect2(at + Vector2(-s * 0.85, s * 0.2), Vector2(s * 1.7, s * 0.5)), color)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.12, -s * 0.55), Vector2(s * 0.24, s * 0.8)), color)
			ci.draw_circle(at + Vector2(0, -s * 0.7), s * 0.28, color)
		"carrefour":  # un rond-point : l'anneau et ses quatre routes
			ci.draw_arc(at, s * 0.5, 0, TAU, 20, color, maxf(s * 0.22, 1.5), true)
			for i in 4:
				var d := Vector2.RIGHT.rotated(i * PI / 2.0)
				ci.draw_line(at + d * s * 0.6, at + d * s, color, maxf(s * 0.22, 1.5))
		"boite":  # une boîte aux lettres sur son pied
			ci.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.75), Vector2(s * 1.4, s * 0.9)), color)
			ci.draw_rect(Rect2(at + Vector2(-s * 0.42, -s * 0.42), Vector2(s * 0.84, s * 0.12)), Color(0, 0, 0, 0.3 * color.a))
			ci.draw_rect(Rect2(at + Vector2(-s * 0.12, s * 0.15), Vector2(s * 0.24, s * 0.8)), color)
		"habitant":  # (en attendant son portrait) son initiale
			var nom := str(Residents.by_id(str(p.get("habitant", ""))).get("nom", p.get("nom", "?")))
			var t := nom.substr(0, 1).to_upper() if nom != "" else "?"
			var fs := int(maxf(s * 1.6, 9.0))
			var w := Fonts.heading().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(Fonts.heading(), at + Vector2(-w / 2.0, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		_:
			ci.draw_circle(at, s * 0.35, color)


## Une étoile à « branches » pointes, pointe en haut.
static func _star(at: Vector2, outer: float, inner: float, branches: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in branches * 2:
		var a := -PI / 2.0 + PI * i / branches
		pts.append(at + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return pts
