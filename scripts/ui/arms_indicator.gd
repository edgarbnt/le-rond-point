class_name ArmsIndicator
extends Control
## Indicateur « Dans les bras » (planche de DA, section 3) : une petite carte avec une pastille de la couleur
## de chaque chemise portée et le compte « 3/6 ». Au-delà de 6, la pile tient mal (ticket #29) : le compte passe en rouge.
## Au-dessus de l'étiquette d'action, en bas au centre. Caché quand les bras sont vides.

const COMFORT := 6  ## au-delà, la pile vacille et finit par tomber (cadrage : environ 6 documents)
const CARD := Color("f6f1e6")
const INK := Color("2a2118")
const SWATCH := Vector2(26, 16)
const GAP := 6.0
const PAD := Vector2(12, 8)
const FONT_SIZE := 15
const SLOTS := 10  ## au-delà, les pastilles se serrent (une pile qui s'entasse) : la jauge garde sa largeur (#286)
const BOTTOM := 96.0  ## distance au bas de l'écran (au-dessus de l'étiquette Dymo)

var colors: Array = []
var readable := false  ## le document du dessus se lit : « [V] lire » (ticket #204)
## Caché tant qu'autre chose tient sa place, chacun pour sa raison : un document qu'on lit (la feuille prend la place,
## ticket #253), une cinématique, un geste (sa carte monte du bas de l'écran, CI du 04/12). Une raison levée ne
## rend pas la jauge si une autre la cache encore.
var _hidden_by := {}
var suppressed: bool:
	get:
		return not _hidden_by.is_empty()


func suppress(reason: String, on: bool) -> void:
	if on == _hidden_by.has(reason):
		return
	if on:
		_hidden_by[reason] = true
	else:
		_hidden_by.erase(reason)
	refresh_visibility()


func _init() -> void:
	name = "DansLesBras"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func set_colors(new_colors: Array, force := false) -> void:
	if new_colors == colors and not force:
		return
	var before := colors.size()
	colors = new_colors.duplicate()
	_relayout()
	refresh_visibility()
	if visible and not UiMotion.is_leaving(self) and before > 0 and colors.size() != before:
		UiMotion.pulse(self, 1.06)  # une chemise de plus ou de moins : il se gonfle un instant (ticket #252)


## Visible quand on porte quelque chose, sauf pendant la lecture d'un document. Il arrive et s'en va en fondu
## (UiMotion, ticket #252).
func refresh_visibility() -> void:
	var want := not colors.is_empty() and not suppressed
	if want and (not visible or UiMotion.is_leaving(self)):
		UiMotion.fade_in(self)
		UiMotion.pulse(self, 1.06)
	elif not want and visible:
		UiMotion.fade_out(self)


func label_text() -> String:
	return "Dans les bras"


func count_text() -> String:
	return "%d/%d" % [colors.size(), COMFORT]  # (« [V] Lire » est dans la liste des actions, ticket #258)


func _relayout() -> void:
	var w := PAD.x * 2.0 + _text_w(label_text(), Fonts.text_bold()) + GAP * 2.0 \
		+ colors.size() * _step() + (SWATCH.x + 4.0 - _step()) + _text_w(count_text(), Fonts.mono_bold())
	var h := PAD.y * 2.0 + 18.0
	offset_left = -w / 2.0
	offset_right = w / 2.0
	offset_top = -BOTTOM - h
	offset_bottom = -BOTTOM
	size = Vector2(w, h)
	pivot_offset = size / 2.0
	queue_redraw()


## Le pas entre deux pastilles : régulier jusqu'à SLOTS, puis serré pour tenir dans la même largeur.
func _step() -> float:
	var n := colors.size()
	return SWATCH.x + 4.0 if n <= SLOTS else (SWATCH.x + 4.0) * SLOTS / float(n)


func _text_w(t: String, font: Font) -> float:
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0.16)
	shadow.set_corner_radius_all(6)
	draw_style_box(shadow, Rect2(r.position + Vector2(2, 3), r.size))
	var card := StyleBoxFlat.new()
	card.bg_color = CARD
	card.set_corner_radius_all(6)
	draw_style_box(card, r)
	var baseline := PAD.y + 14.0
	var x := PAD.x
	draw_string(Fonts.text_bold(), Vector2(x, baseline), label_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
	x += _text_w(label_text(), Fonts.text_bold()) + GAP * 2.0
	for c: Color in colors:
		var sw := StyleBoxFlat.new()
		sw.bg_color = c
		sw.set_corner_radius_all(3)
		sw.border_color = CARD  # un liseré : serrées, les feuilles restent distinctes
		sw.set_border_width_all(1 if colors.size() > SLOTS else 0)
		draw_style_box(sw, Rect2(Vector2(x, PAD.y + 1.0), SWATCH))
		x += _step()
	if colors.size() > SLOTS:
		x += SWATCH.x + 4.0 - _step()  # la dernière pastille garde toute sa largeur
	var over := colors.size() > COMFORT
	draw_string(Fonts.mono_bold(), Vector2(x + 2.0, baseline), count_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
		Palette.RED if over else INK)
