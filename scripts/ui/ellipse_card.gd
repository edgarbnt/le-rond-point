class_name EllipseCard
extends Control
## Le carton d'ellipse de fin de journée (ticket #76) : « Six mois plus tard… » écrit à la main sur une fiche kraft,
## au centre de l'écran assombri, avec le petit bilan de la journée en dessous. Le jeu ne s'arrête pas.

const SIZE := Vector2(560, 210)
const KRAFT := Color("e9d8b4")
const INK := Color("2a2118")
const FADE := 0.4

var text := ""
var _alpha := 0.0
var _target := ""


func _init() -> void:
	name = "Ellipse"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Affiche ce texte (première ligne : l'ellipse ; la suite : le bilan) ; "" range le carton.
func show_text(t: String) -> void:
	if t != "":
		text = t
	visible = true
	set_process(true)


func is_shown() -> bool:
	return visible and _alpha > 0.0 and text != ""


func _process(delta: float) -> void:
	var want := 1.0 if _wanted() else 0.0
	_alpha = move_toward(_alpha, want, delta / FADE)
	if _alpha <= 0.0 and want == 0.0:
		visible = false
		text = ""
	queue_redraw()


func _wanted() -> bool:
	return _target != ""


## Appelée par l'interface : le texte voulu (ou "").
func set_target(t: String) -> void:
	_target = t
	show_text(t)


func _draw() -> void:
	if text == "":
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.04, 0.45 * _alpha))
	var center := size / 2.0
	draw_set_transform(center, deg_to_rad(-1.5), Vector2.ONE)
	var r := Rect2(-SIZE / 2.0, SIZE)
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.25 * _alpha))
	draw_rect(r, Color(KRAFT, _alpha))
	var lines := text.split("\n")
	draw_string(Fonts.hand(), Vector2(r.position.x, -10), lines[0], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 52, Color(INK, _alpha))
	if lines.size() > 1:
		draw_line(Vector2(r.position.x + 60, 22), Vector2(r.end.x - 60, 22), Color(INK, 0.3 * _alpha), 1.5)
		draw_string(Fonts.mono(), Vector2(r.position.x, 58), lines[1], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 15, Color(INK, 0.8 * _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
