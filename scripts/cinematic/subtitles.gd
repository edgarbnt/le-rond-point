class_name Subtitles
extends Control
## Les sous-titres des cinématiques (ticket #262, docs/systemes/08-mise-en-scene.md) : en bas, dans la bande noire, le
## nom de qui parle (lettrage condensé, jaune) au-dessus de sa réplique. Plus de bulles pendant les cinématiques.
## Ils entrent et sortent comme toute l'interface (UiMotion). Le lecteur de cinématique pilote leur temps (`elapsed`,
## `left`) : une capture au milieu d'une réplique est toujours la même.

const TEXT_SIZE := 27  ## (lisible de loin, sur une télé : retour du film du joueur virtuel, ticket #269)
const NAME_SIZE := 18
const LINE_GAP := 3.0
const SIDE_RESERVE := 300.0  ## de chaque côté, la place de l'invite pour passer (pas de chevauchement)
const MAX_WIDTH := 980.0
const NAME_COLOR := Color("f2c230")
const TEXT_COLOR := Color("fbf8f0")

var speaker := ""
var text := ""
var elapsed := 0.0  ## depuis l'arrivée de la réplique (secondes)
var left := INF  ## avant son départ (secondes) ; elle sort pendant les dernières UiMotion.LEAVE_TIME
var _paragraph: TextParagraph
var _name_line: TextLine
var _built_for := ""


func _init() -> void:
	name = "SousTitres"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.set_shapes(self, func() -> Array: return [_block()] if text != "" else [])


## Affiche une réplique (ou "" : plus rien).
func show_line(who: String, line: String) -> void:
	speaker = who
	text = line
	elapsed = 0.0
	left = INF
	queue_redraw()


## Le lecteur avance le temps de la réplique.
func set_time(since_start: float, before_end: float) -> void:
	elapsed = since_start
	left = before_end
	if before_end <= 0.0:
		text = ""
	queue_redraw()


func width_available() -> float:
	return minf(MAX_WIDTH, size.x - 2.0 * SIDE_RESERVE)


func _build() -> void:
	var key := "%s|%s|%d" % [speaker, text, int(width_available())]
	if key == _built_for:
		return
	_built_for = key
	_paragraph = TextParagraph.new()
	_paragraph.add_string(text, Fonts.text(), TEXT_SIZE)
	_paragraph.width = width_available()
	_paragraph.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_line = TextLine.new()
	_name_line.add_string(speaker.to_upper(), Fonts.heading(), NAME_SIZE)


## Le bloc de texte, centré dans la bande du bas (il remonte un peu s'il ne tient pas).
func _block() -> Rect2:
	_build()
	var name_h := _name_line.get_size().y + LINE_GAP if speaker != "" else 0.0
	var h := name_h + _paragraph.get_size().y
	var w := _name_line.get_size().x if speaker != "" else 0.0
	for i in _paragraph.get_line_count():
		w = maxf(w, _paragraph.get_line_width(i))
	var bar := CinemaBars.full_height(size.y)
	var top := size.y - bar / 2.0 - h / 2.0
	top = minf(top, size.y - h - 8.0)
	return Rect2((size.x - w) / 2.0, top, w, h)


func _draw() -> void:
	if text == "":
		return
	var m: Dictionary = UiMotion.leave_at(UiMotion.LEAVE_TIME - left) if left < UiMotion.LEAVE_TIME \
		else UiMotion.enter_at(elapsed, Vector2(0, 8))
	var a := float(m["alpha"])
	var off: Vector2 = m["offset"]
	var r := _block()
	var y := r.position.y + off.y
	var shadow := Color(0, 0, 0, 0.55 * a)
	if speaker != "":
		var nx := (size.x - _name_line.get_size().x) / 2.0
		_name_line.draw(get_canvas_item(), Vector2(nx, y + 1.5), shadow)
		_name_line.draw(get_canvas_item(), Vector2(nx, y), Color(NAME_COLOR, a))
		y += _name_line.get_size().y + LINE_GAP
	var px := (size.x - _paragraph.width) / 2.0
	_paragraph.draw(get_canvas_item(), Vector2(px, y + 1.5), shadow)
	_paragraph.draw(get_canvas_item(), Vector2(px, y), Color(TEXT_COLOR, a))
