class_name Ephemeride
extends Control
## Éphéméride en haut à gauche (planche de DA, section 3) : mois en bandeau rouge, numéro du jour,
## jour de la semaine, heure, état du guichet. Légèrement penchée. Dessinée par le code.
## Cotes en pixels pour un écran de 1280 × 720 (l'étirement de la fenêtre fait le reste).

const WIDTH := 166.0
const BAND_H := 26.0
const INK := Color("2a2118")
const MUTED := Color("6d5f4d")
const RED := Color("c8372d")
const GREEN := Color("3f8a4f")
const ORANGE := Color("d9822b")
const COUNTER_TEXT := ["Secrétariat ouvert", "Pause déjeuner", "Secrétariat fermé"]
const COUNTER_COLOR := [GREEN, ORANGE, RED]

## Textes affichés (lisibles par les tests).
var month_text := ""
var day_text := ""
var weekday_text := ""
var hour_text := ""
var counter_text := ""
var _counter_color := GREEN
var _state: GameState


func _init() -> void:
	name = "Ephemeride"
	custom_minimum_size = Vector2(WIDTH, 172)
	size = custom_minimum_size
	position = Vector2(26, 22)
	pivot_offset = size / 2.0
	rotation = deg_to_rad(-2.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(state: GameState) -> void:
	_state = state
	state.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _state == null:
		return
	var parts := _state.date_parts()
	month_text = "%s %d" % [_state.month_name().to_upper(), parts["year"]]
	day_text = str(parts["day"])
	weekday_text = _state.weekday_name().capitalize()
	hour_text = Ambiance.format_hour(_state.hour).replace("h", ":")
	var c := _state.counter_state()
	counter_text = COUNTER_TEXT[c]
	_counter_color = COUNTER_COLOR[c]
	queue_redraw()


func _draw() -> void:
	var w := size.x
	# ombre douce, page blanche, bandeau rouge
	for i in 4:
		draw_rect(Rect2(Vector2(-i, 3 - i * 0.5), size + Vector2(i * 2, i * 2)), Color(0, 0, 0, 0.05))
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	draw_rect(Rect2(0, 0, w, BAND_H), RED)
	_centered(Fonts.title(), month_text, 16, BAND_H - 7, Color.WHITE, 2.0)
	_centered(Fonts.title(), day_text, 66, BAND_H + 62, INK)
	_centered(Fonts.text_bold(), weekday_text, 15, BAND_H + 84, INK)
	var y := BAND_H + 96.0
	var x := 10.0
	while x < w - 10.0:  # pointillés de séparation
		draw_line(Vector2(x, y), Vector2(minf(x + 4.0, w - 10.0), y), Color("cccccc"), 1.0)
		x += 7.0
	_centered(Fonts.mono_bold(), hour_text, 17, y + 21, INK)
	var label := "● " + counter_text
	_centered(Fonts.text_bold(), label, 12, y + 40, _counter_color)


## Texte centré horizontalement ; spacing = espacement des lettres (pixels).
func _centered(font: Font, text: String, font_size: int, baseline: float, color: Color, spacing := 0.0) -> void:
	if spacing <= 0.0:
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2((size.x - tw) / 2.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		return
	var total := 0.0
	for ch in text:
		total += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + spacing
	var px := (size.x - total + spacing) / 2.0
	for ch in text:
		draw_string(font, Vector2(px, baseline), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		px += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + spacing
