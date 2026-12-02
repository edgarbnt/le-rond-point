class_name SkipPrompt
extends Control
## L'invite pour passer une cinématique (ticket #262) : en bas à droite, dans la bande noire, un anneau qui se remplit
## tant qu'on maintient Échap (ou B), et en coop une pastille par joueur (pleine : il veut passer). Elle n'apparaît que
## quand on touche une touche (écran propre), puis repart ; elle reste tant que quelqu'un a demandé à passer.

const RING_RADIUS := 13.0
const RING_WIDTH := 3.0
const MARGIN := 34.0  ## du bord droit
const TEXT_SIZE := 14
const DOT_RADIUS := 5.5
const DOT_GAP := 16.0
const SHOW_TIME := 2.5  ## secondes affichée après la dernière touche
const INK := Color("fbf8f0")
const ACCENT := Color("f2c230")

var progress := 0.0  ## l'anneau, de 0 à 1
var key_label := "Échap"  ## ou « B » à la manette
var message := ""  ## « En attente des autres », « Première fois : on regarde l'histoire »
var dots: Array = []  ## [{color, voted}] un par joueur (vide en solo)
var _left := 0.0  ## temps d'affichage restant
var _t := 0.0  ## depuis l'apparition
var _leaving := 0.0  ## depuis le début de la sortie (-1 : pas en train de sortir)
var _line: TextLine
var _line_for := ""


func _init() -> void:
	name = "Passer"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_leaving = -1.0
	UiAudit.set_shapes(self, func() -> Array: return [_block()] if is_shown() else [])


## Une touche a été touchée : l'invite se montre (ou reste).
func poke() -> void:
	if _left <= 0.0 and (_leaving < 0.0 or _leaving >= UiMotion.LEAVE_TIME):
		_t = 0.0
	_left = SHOW_TIME
	_leaving = -1.0


func is_shown() -> bool:
	return _left > 0.0 or (_leaving >= 0.0 and _leaving < UiMotion.LEAVE_TIME)


func _process(delta: float) -> void:
	var keep := progress > 0.0 or dots.any(func(d: Dictionary) -> bool: return bool(d["voted"]))
	if keep and _left > 0.0:
		_left = maxf(_left, 0.5)
	if _left > 0.0:
		_t += delta
		_left -= delta
		if _left <= 0.0:
			_leaving = 0.0
	elif _leaving >= 0.0 and _leaving < UiMotion.LEAVE_TIME:
		_leaving += delta
	queue_redraw()


func _text() -> String:
	return message if message != "" else "Maintenir %s : passer" % key_label


func _build() -> void:
	var t := _text()
	if t == _line_for:
		return
	_line_for = t
	_line = TextLine.new()
	_line.add_string(t, Fonts.text_bold(), TEXT_SIZE)


## Ce que l'invite occupe : pastilles, texte, anneau (centré dans la bande du bas).
func _block() -> Rect2:
	_build()
	var w := RING_RADIUS * 2.0 + 10.0 + _line.get_size().x + (dots.size() * DOT_GAP + 8.0 if dots.size() > 1 else 0.0)
	var h := RING_RADIUS * 2.0 + 4.0
	var cy := size.y - CinemaBars.full_height(size.y) / 2.0
	return Rect2(size.x - MARGIN - w, cy - h / 2.0, w, h)


func _draw() -> void:
	if not is_shown():
		return
	var m: Dictionary = UiMotion.leave_at(_leaving) if _leaving >= 0.0 else UiMotion.enter_at(_t, Vector2(10, 0))
	var a := float(m["alpha"])
	var off: Vector2 = m["offset"]
	var r := _block()
	var cy := r.get_center().y + off.y
	var ring := Vector2(r.end.x - RING_RADIUS + off.x, cy)
	draw_arc(ring, RING_RADIUS, 0.0, TAU, 40, Color(INK, 0.3 * a), RING_WIDTH, true)
	if progress > 0.0:
		draw_arc(ring, RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * clampf(progress, 0.0, 1.0), 40, Color(ACCENT, a), RING_WIDTH, true)
	if progress >= 1.0:
		draw_circle(ring, RING_RADIUS - 5.0, Color(ACCENT, a))
	var tx := ring.x - RING_RADIUS - 10.0 - _line.get_size().x
	_line.draw(get_canvas_item(), Vector2(tx, cy - _line.get_size().y / 2.0), Color(INK, 0.9 * a))
	if dots.size() > 1:
		var x := tx - 8.0 - DOT_GAP / 2.0
		for i in range(dots.size() - 1, -1, -1):
			var d: Dictionary = dots[i]
			var c: Color = d["color"]
			if bool(d["voted"]):
				draw_circle(Vector2(x, cy), DOT_RADIUS, Color(c, a))
			draw_arc(Vector2(x, cy), DOT_RADIUS, 0.0, TAU, 20, Color(c.lightened(0.3), a), 1.5, true)
			x -= DOT_GAP
