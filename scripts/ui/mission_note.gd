class_name MissionNote
extends Control
## La ligne du moment (docs/systemes/03-interface.md, « Version 2 », tickets #334 et #336) : une bande de papier en
## haut de l'écran, quelques secondes, quand l'ordre de mission change (une nouvelle ligne, un moment pour soi, une
## quête au carnet) ; elle rappelle qu'on relit le tout en maintenant A. Une à la fois ; celles qui suivent attendent.
## Elle remplace les notifications de quête au centre (l'auteur les trouvait « application web »).
##
##   Interface.mission_note("Glisser le projet dans les boîtes aux lettres")
##   Interface.mission_note("Ouvrir la séance, au marteau", MissionNote.MOMENT)

const SHOW_TIME := 4.0
const MAX_WIDTH := 560.0
const PAD := Vector2(18, 11)
const TOP := 20.0
const TEXT_SIZE := 17
const PAPER := Color("f3ead6")
const INK := Color("2b2a26")
const STAR := Color("e07a2c")
const MISSION := "mission"  ## une nouvelle ligne de la mission
const MOMENT := "moment"  ## un moment pour son rôle (★)
const CARNET := "carnet"  ## une quête de plus au carnet

var text := ""  ## la ligne affichée ("" : rien)
var kind := MISSION
var queue: Array[Dictionary] = []
var _left := 0.0
var _para: TextParagraph


func _init() -> void:
	name = "LigneDuMoment"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5


## Elle partage le haut de l'écran avec les notifications : tant qu'elle a quelque chose à dire, elles se rangent et
## attendent (Notifications.blocked), et elle attend qu'elles soient parties pour entrer.
func _ready() -> void:
	add_to_group(Notifications.FULL_VIEWS)


## Le haut de l'écran lui revient : une ligne affichée ou en attente.
func holds_top() -> bool:
	return text != "" or not queue.is_empty()


## Une ligne de plus (si elle n'est pas déjà affichée ou en attente).
func add(line: String, line_kind := MISSION) -> void:
	if line == text or queue.any(func(q: Dictionary) -> bool: return q["text"] == line):
		return
	queue.append({"text": line, "kind": line_kind})
	if text == "" and not _top_busy():
		_next()


func _next() -> void:
	if queue.is_empty():
		text = ""
		if visible:
			UiMotion.leave(self)
		return
	var q: Dictionary = queue.pop_front()
	text = q["text"]
	kind = q["kind"]
	_left = SHOW_TIME
	_para = TextParagraph.new()
	_para.add_string(text, Fonts.typewriter(), TEXT_SIZE)
	_para.width = MAX_WIDTH - PAD.x * 2.0 - 120.0
	var w := minf(_para.get_size().x + PAD.x * 2.0 + 150.0, MAX_WIDTH)
	var lines_h := 0.0  # (la hauteur ligne à ligne : celle du paragraphe entier revenait nulle avant son premier dessin)
	for i in _para.get_line_count():
		lines_h += maxf(_para.get_line_size(i).y, TEXT_SIZE * 1.3)
	size = Vector2(w, lines_h + PAD.y * 2.0 + 18.0)
	offset_left = -w / 2.0
	offset_right = w / 2.0
	offset_top = TOP
	offset_bottom = TOP + size.y
	pivot_offset = size / 2.0
	rotation = deg_to_rad(-0.8)
	Audio.play("papier")
	UiMotion.enter(self, Vector2(0, -14))
	queue_redraw()


## Une feuille ouverte (document, bilan, ordre de mission) ou une notification encore là : la ligne attend.
func _top_busy() -> bool:
	if not is_inside_tree():
		return false
	for v in get_tree().get_nodes_in_group(Notifications.FULL_VIEWS):
		if v != self and v is CanvasItem and (v as CanvasItem).is_visible_in_tree():
			return true
	var n := get_tree().get_first_node_in_group("notifications") as Notifications
	return n != null and n.showing()


func _process(delta: float) -> void:
	if text == "":
		if not queue.is_empty() and not _top_busy():
			_next()
		return
	if _top_busy():
		return
	_left -= delta
	if _left <= 0.0:
		_next()


func _draw() -> void:
	if _para == null:
		return
	for i in 4:
		draw_rect(Rect2(Vector2(-i + 2, i * 0.8 + 3), size + Vector2(i * 2 - 4, i)), Color(0, 0, 0, 0.05))
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var label := {MISSION: "ORDRE DE MISSION", MOMENT: "★ VOTRE MOMENT", CARNET: "AU CARNET"}.get(kind, "") as String
	draw_string(Fonts.mono_bold(), Vector2(PAD.x, PAD.y + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
		STAR if kind == MOMENT else Color(INK, 0.65))
	var hint := "[TAB] CARNET" if kind == CARNET else "MAINTENIR [A]"
	var hw := Fonts.mono_bold().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(Fonts.mono_bold(), Vector2(size.x - PAD.x - hw, PAD.y + 10), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.5))
	var y := PAD.y + 18.0
	for i in _para.get_line_count():
		_para.draw_line(get_canvas_item(), Vector2(PAD.x, y), i, INK)
		y += _para.get_line_size(i).y
