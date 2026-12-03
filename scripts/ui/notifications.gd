class_name Notifications
extends CanvasLayer
## Les notifications (ticket #253, docs/systemes/03-interface.md) : une étiquette en haut au centre, une à la fois,
## quelques secondes, les suivantes attendent leur tour. Jamais en bas (la zone des actions). Elle arrive en glissant
## un peu vers le bas et en apparaissant, repart de même ; elle reste toujours dans l'écran.
##
##   Notifications.push("Nouvelle quête dans le carnet (J) : Le chat de Mme Clocher")

const TOP := 22.0  ## distance au haut de l'écran
const MAX_WIDTH := 560.0
const PAD := Vector2(16, 9)
const BAND := 6.0  ## le liseré de couleur, à gauche
const FONT_SIZE := 16
const SLIDE := 10.0  ## glissement à l'apparition (pixels), vers le bas
const DEFAULT_TIME := 3.0
const PAPER := Color("fbf8f0")
const INK := Color("2a2118")

var queue: Array[Dictionary] = []  ## [{text, seconds}] en attente
var current := ""  ## le texte affiché ("" : rien)
var _left := 0.0
var _tag: Control
var _line: TextLine
var _tween: Tween


func _init() -> void:
	name = "Notifications"
	layer = 12  # au-dessus de l'interface et du tuto ; sous le carnet et l'écran de dialogue
	_tag = Control.new()
	_tag.name = "Notification"
	_tag.anchor_left = 0.5
	_tag.anchor_right = 0.5
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.modulate.a = 0.0
	_tag.visible = false
	_tag.draw.connect(_draw_tag)
	add_child(_tag)


func _ready() -> void:
	add_to_group("notifications")


## Ajoute une notification (sur cet ordinateur) ; la même qui attend déjà n'est pas répétée.
static func push(text: String, seconds := DEFAULT_TIME) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var n := tree.get_first_node_in_group("notifications") as Notifications if tree != null else null
	if n != null:
		n.add(text, seconds)
		Audio.play("notification")
	else:
		Log.info("interface", "Notification (sans affichage) : " + text)


func add(text: String, seconds := DEFAULT_TIME) -> void:
	if text == current or queue.any(func(q: Dictionary) -> bool: return q["text"] == text):
		return
	Log.info("interface", "Notification : " + text)
	queue.append({"text": text, "seconds": seconds})
	if current == "":
		_next()


func _process(delta: float) -> void:
	if current == "":
		return
	_left -= delta
	if _left <= 0.0:
		_leave()


func _next() -> void:
	if queue.is_empty():
		current = ""
		_tag.visible = false
		return
	var q: Dictionary = queue.pop_front()
	current = q["text"]
	_left = float(q["seconds"])
	_line = TextLine.new()
	_line.add_string(current, Fonts.text_bold(), FONT_SIZE)
	_line.width = MAX_WIDTH - PAD.x * 2.0 - BAND
	_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var w := minf(_line.get_size().x, _line.width) + PAD.x * 2.0 + BAND
	var h := _line.get_size().y + PAD.y * 2.0
	_tag.offset_left = -w / 2.0
	_tag.offset_right = w / 2.0
	_tag.size = Vector2(w, h)
	_tag.visible = true
	_tag.queue_redraw()
	_move(true)


func _leave() -> void:
	_left = INF
	_move(false)


## Entrée (glisse vers le bas et apparaît) ou sortie (remonte et s'efface), puis la suivante : mêmes durées et mêmes
## courbes que toute l'interface (UiMotion, ticket #252).
func _move(appear: bool) -> void:
	if _tween != null:
		_tween.kill()
	var h := _tag.size.y
	var duration := UiMotion.ENTER_TIME if appear else UiMotion.LEAVE_TIME
	var step := func(t: float) -> void:
		var m: Dictionary = UiMotion.enter_at(t, Vector2(0, -SLIDE)) if appear else UiMotion.leave_at(t, Vector2(0, -SLIDE))
		_tag.modulate.a = float(m["alpha"])
		_set_top(TOP + (m["offset"] as Vector2).y, h)
	step.call(0.0)
	_tween = create_tween()
	_tween.tween_method(step, 0.0, duration, duration)
	if not appear:
		_tween.tween_callback(_next)


func _set_top(top: float, h: float) -> void:
	_tag.offset_top = top
	_tag.offset_bottom = top + h


func _draw_tag() -> void:
	if _line == null:
		return
	var r := Rect2(Vector2.ZERO, _tag.size)
	_tag.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.18))  # ombre
	_tag.draw_rect(r, PAPER)
	_tag.draw_rect(Rect2(r.position, Vector2(BAND, r.size.y)), Palette.RED)
	_tag.draw_rect(r, Color(INK, 0.25), false, 1.0)
	_line.draw(_tag.get_canvas_item(), Vector2(BAND + PAD.x, PAD.y), INK)
