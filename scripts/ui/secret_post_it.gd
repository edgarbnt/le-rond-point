class_name SecretPostIt
extends Control
## Le post-it rose du défi secret (ticket #37), sous l'éphéméride : visible seulement par le joueur concerné. Écrit à
## la main ; réussi, la case se coche et le texte se barre (comme le pense-bête), avec une petite fanfare visuelle.

const WIDTH := 200.0
const PAPER := Color("f4b8c8")
const INK := Color("2a2118")

var text := ""
var done := false
var muted := false:  ## pendant une cinématique : caché, même si un défi arrive (ticket #81)
	set(v):
		muted = v
		_show(_active and not muted)
var _active := false  ## un défi à montrer (le texte reste dessiné pendant que le post-it se décolle)
var _done_time := -1.0
var _time := 0.0


func _init() -> void:
	name = "DefiSecret"
	offset_left = 30.0
	offset_right = 30.0 + WIDTH
	offset_top = 215.0
	offset_bottom = 215.0 + 110.0
	size = Vector2(WIDTH, 110)
	pivot_offset = Vector2(WIDTH / 2.0, 0)
	rotation = deg_to_rad(-2.5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_challenge(t: String, is_done: bool) -> void:
	if is_done and not done:
		_done_time = _time
	_active = t != ""
	if _active:
		text = t
		done = is_done
	_show(_active and not muted)
	queue_redraw()


## Il se colle et se décolle comme toute l'interface (UiMotion, ticket #252) : jamais d'un coup.
func _show(on: bool) -> void:
	if on and (not visible or UiMotion.is_leaving(self)):
		UiMotion.enter(self, Vector2(-16, 0))
	elif not on and visible:
		UiMotion.leave(self, false, Vector2(-12, 0))


func _process(delta: float) -> void:
	_time += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(3, 5), size), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_string(Fonts.hand(), Vector2(14, 26), "Défi secret", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(INK, 0.75))
	var box := Rect2(14, 42, 16, 16)
	draw_rect(box, INK, false, 2.0)
	var k := clampf((_time - _done_time) / 0.6, 0.0, 1.0) if done else 0.0
	if k > 0.0:
		draw_line(box.position + Vector2(3, 8), box.position + Vector2(7, 13), INK, 2.5)
		draw_line(box.position + Vector2(7, 13), box.position + Vector2(14, 2), INK, 2.5)
	var para := TextParagraph.new()
	para.add_string(text, Fonts.hand(), 18)
	para.width = WIDTH - 50
	para.draw(get_canvas_item(), Vector2(38, 38), Color(INK, 0.6 if done else 1.0))
	if k > 0.0:  # le trait qui barre
		draw_line(Vector2(36, 52), Vector2(36 + (WIDTH - 50) * k, 52), INK, 2.0)
	if done and _time - _done_time < 1.2:  # petite fanfare : des confettis qui retombent
		var t := _time - _done_time
		for i in 8:
			var x := 20.0 + i * 22.0
			draw_rect(Rect2(x, 20 + t * 60.0 + (i % 3) * 6, 5, 5), [Palette.RED, Palette.BLUE, Palette.YELLOW][i % 3])
