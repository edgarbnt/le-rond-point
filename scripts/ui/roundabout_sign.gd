class_name RoundaboutSign
extends Control
## Logo « sens giratoire » (planche de DA, section 1) : rond bleu bordé de blanc, trois flèches blanches
## qui tournent dans le sens inverse des aiguilles d'une montre. Portage de la fonction signSVG de la planche
## (coordonnées sur 200 × 200, mises à l'échelle de la taille du nœud). Peut tourner doucement (écran titre).

const ARROWS := 3
const ARC_DEGREES := 78.0  ## longueur de chaque flèche
const ARC_WIDTH := 17.0
const HEAD_LENGTH := 20.0
const HEAD_HALF := 17.0

## Vitesse de rotation (radians par seconde), dans le sens des flèches. 0 : immobile.
var spin_speed := 0.0
var angle := 0.0  ## rotation actuelle du dessin


func _init(diameter := 120.0) -> void:
	name = "LogoGiratoire"
	custom_minimum_size = Vector2(diameter, diameter)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if spin_speed != 0.0:
		angle -= spin_speed * delta  # angle négatif : sens inverse des aiguilles d'une montre (y vers le bas)
		queue_redraw()


## Points d'une flèche (tracé de l'arc, puis triangle de la pointe), en coordonnées 200 × 200.
## Exposée pour les tests : la pointe doit avancer dans le sens inverse des aiguilles d'une montre.
static func arrow_geometry(i: int, rotation_offset := 0.0) -> Dictionary:
	var r := 50.0
	var c := Vector2(100, 100)
	var start := deg_to_rad(-90.0 + i * 120.0) + rotation_offset
	var end := start - deg_to_rad(ARC_DEGREES)
	var p_end := c + Vector2(cos(end), sin(end)) * r
	var forward := Vector2(sin(end), -cos(end))  # tangente, dans le sens de parcours
	var normal := Vector2(cos(end), sin(end))
	return {
		"start": start, "end": end,
		"tip": p_end + forward * HEAD_LENGTH,
		"base_a": p_end + normal * HEAD_HALF, "base_b": p_end - normal * HEAD_HALF,
	}


func _draw() -> void:
	var k := minf(size.x, size.y) / 200.0
	var c := size / 2.0
	draw_circle(c, 96.0 * k, Color.WHITE, true, -1.0, true)
	draw_circle(c, 91.0 * k, Palette.SIGN_BLUE, true, -1.0, true)
	for i in ARROWS:
		var g := arrow_geometry(i, angle)
		draw_arc(c, 50.0 * k, g["start"], g["end"], 24, Color.WHITE, ARC_WIDTH * k, true)
		var pts := PackedVector2Array()
		for key: String in ["tip", "base_a", "base_b"]:
			pts.append(c + ((g[key] as Vector2) - Vector2(100, 100)) * k)
		draw_colored_polygon(pts, Color.WHITE)
