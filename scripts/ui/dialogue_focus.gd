class_name DialogueFocus
extends CanvasLayer
## L'écran de dialogue « fait exprès » (ticket #193), nœud « DialogueEnGrand » : on clique sur une bulle, le fond
## s'assombrit, le personnage qui parle apparaît en grand (son vrai modèle, filmé par une petite caméra) et sa bulle
## passe au-dessus de tout. Le texte continue de s'écrire ; un clic l'affiche d'un coup, puis un clic (ou Échap, ou
## la touche d'action) ferme. Le jeu continue derrière. Local : l'autre joueur ne voit rien de tout ça.

signal closed

const DIM := Color(0.04, 0.05, 0.1, 0.62)
const PORTRAIT := Rect2(110, 150, 360, 430)  ## l'encart du personnage (base 1280 × 720)
const BUBBLE_AT := Vector2(500, 150)
const BUBBLE_SCALE := 1.45
const FRAME := Color("fbf7ee")
const INK := Color("2a2118")

const CARD_W := 640.0
const CARD_GAP := 10.0
const CARD_TEXT := 17
const CARD := Color("fffdf6")
const CARD_HOVER := Color("fff1b8")
const BLUE := Color("2d55a5")

var speaker: Node3D
var bubble: SpeechBubble
## Les réponses proposées (ticket #206) : textes, coûts affichés (« −2 000 € » ou ""), et à qui dire le choix.
var choices: Array = []
var costs: Array = []
var selected := 0
var _on_choose: Callable
var _cards: Control
var _card_rects: Array[Rect2] = []
var _dim: ColorRect
var _frame: Control
var _view: SubViewport
var _cam: Camera3D


func _init() -> void:
	name = "DialogueEnGrand"
	layer = 30


static func current() -> DialogueFocus:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("dialogue_en_grand") as DialogueFocus if tree != null else null


func _ready() -> void:
	add_to_group("dialogue_en_grand")
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	_frame = Control.new()  # le cadre papier de l'encart, légèrement penché, avec son ombre
	_frame.position = PORTRAIT.position
	_frame.size = PORTRAIT.size
	_frame.pivot_offset = PORTRAIT.size / 2.0
	_frame.rotation = deg_to_rad(-1.5)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.position = Vector2(12, 12)
	box.size = PORTRAIT.size - Vector2(24, 24)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(box)
	_view = SubViewport.new()
	_view.size = Vector2i(box.size)
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	_view.add_child(_cam)
	bubble = SpeechBubble.new()
	bubble.fixed = true
	bubble.scale = Vector2.ONE * BUBBLE_SCALE
	bubble.position = BUBBLE_AT
	add_child(bubble)
	_cards = Control.new()  # les cartes de réponse, sous la bulle
	_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.draw.connect(_draw_cards)
	add_child(_cards)
	visible = false


func is_open() -> bool:
	return visible and is_instance_valid(speaker)


## Ouvre l'écran sur ce personnage et sa bulle (la bulle du jeu continue de vivre derrière).
func open(who: Node3D, source: SpeechBubble) -> void:
	speaker = who
	_view.world_3d = get_viewport().world_3d  # le vrai village : le vrai modèle, éclairé comme dehors
	bubble.setup(who, source.header, source.text, source.chars_per_second)
	bubble.header = source.header
	bubble.visible_chars = source.visible_chars
	bubble.point_at(BUBBLE_AT + Vector2(-20, bubble.size.y * BUBBLE_SCALE + 60))
	visible = true
	_follow()
	Log.info("dialogues", "Dialogue en grand : %s" % source.header)


## Ouvre l'écran avec des réponses à choisir (ticket #206) ; `on_choose(k)` reçoit l'indice (-1 : on part).
func open_choices(who: Node3D, labels: Array, cost_labels: Array, on_choose: Callable) -> void:
	var src := Dialogue.current().bubble_of(who) if Dialogue.current() != null else null
	if not visible or speaker != who:
		if src != null:
			open(who, src)
		else:
			speaker = who
			_view.world_3d = get_viewport().world_3d
			bubble.setup(who, Conversations.header_of(who), "…", 40.0)
			bubble.header = Conversations.header_of(who).to_upper()
			bubble.point_at(BUBBLE_AT + Vector2(-20, bubble.size.y * BUBBLE_SCALE + 60))
			visible = true
			_follow()
	choices = labels
	costs = cost_labels
	selected = 0
	_on_choose = on_choose
	_cards.queue_redraw()


func has_choices() -> bool:
	return visible and not choices.is_empty()


## Les réponses s'affichent quand l'habitant a fini de parler (sa dernière réplique).
func choices_ready() -> bool:
	var d := Dialogue.current()
	return not choices.is_empty() and (d == null or not is_instance_valid(speaker) or d.queued(speaker) == 0)


## Répondre (k = -1 : partir sans répondre).
func pick(k: int) -> void:
	if choices.is_empty():
		return
	choices = []
	_cards.queue_redraw()
	if _on_choose.is_valid():
		_on_choose.call(k)
	if k < 0:
		close()


func close() -> void:
	if not visible:
		return
	if not choices.is_empty():  # fermé avant de répondre : on est parti
		pick(-1)
		return
	visible = false
	speaker = null
	closed.emit()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(speaker):
		close()
		return
	var src := Dialogue.current().bubble_of(speaker) if Dialogue.current() != null else null
	if src != null:
		if src.text != bubble.text:  # la réplique suivante : on la suit
			bubble.setup(speaker, src.header, src.text, src.chars_per_second)
			bubble.header = src.header
			bubble.point_at(BUBBLE_AT + Vector2(-20, bubble.size.y * BUBBLE_SCALE + 60))
		bubble.visible_chars = maxf(bubble.visible_chars, src.visible_chars)
	if not choices.is_empty():
		_cards.queue_redraw()  # la bulle grandit pendant la frappe : les cartes suivent
	_follow()


## La petite caméra filme le visage du personnage, de face (il peut bouger : elle suit).
func _follow() -> void:
	var head := speaker.global_position + Vector3(0, PersonModel.HEIGHT * 0.78, 0)
	var facing := speaker.global_basis.z
	facing.y = 0.0
	facing = facing.normalized() if facing.length() > 0.01 else Vector3.BACK
	_cam.global_position = head + facing * 2.8 + Vector3(0, 0.2, 0)
	_cam.look_at(head - Vector3(0, 0.12, 0), Vector3.UP)


## Clic : le texte d'un coup, puis on ferme. Échap et la touche d'action aussi.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if choices_ready() and _choice_input(event, click):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close()  # (avec des réponses en attente : on part sans répondre)
	elif click or event.is_action_pressed("interact"):
		press()
	else:
		return
	get_viewport().set_input_as_handled()


## Les réponses : 1 à 4, flèches (ou Z/S) et action, clic sur une carte, survol. Échap : partir.
func _choice_input(event: InputEvent, click: bool) -> bool:
	if event is InputEventMouseMotion:
		var hover := _card_at((event as InputEventMouseMotion).position)
		if hover >= 0 and hover != selected:
			selected = hover
			_cards.queue_redraw()
		return false
	if click:
		var k := _card_at((event as InputEventMouseButton).position)
		if k >= 0:
			pick(k)
		elif bubble.is_typing():
			press()
		return true
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 \
			and key.physical_keycode < KEY_1 + choices.size():
		pick(key.physical_keycode - KEY_1)
		return true
	if event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		selected = posmod(selected - 1, choices.size())
		_cards.queue_redraw()
		return true
	if event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		selected = posmod(selected + 1, choices.size())
		_cards.queue_redraw()
		return true
	if event.is_action_pressed("interact"):
		if bubble.is_typing():
			press()
		else:
			pick(selected)
		return true
	if event.is_action_pressed("ui_cancel"):
		pick(-1)
		return true
	return false


func _card_at(pos: Vector2) -> int:
	var local: Vector2 = _cards.get_global_transform_with_canvas().affine_inverse() * pos
	for i in _card_rects.size():
		if _card_rects[i].has_point(local):
			return i
	return -1


## Les cartes de réponse, sous la bulle : un numéro, le texte, et ce que ça coûte au budget s'il y a lieu.
func _draw_cards() -> void:
	_card_rects.clear()
	if not choices_ready():
		return
	var font := Fonts.typewriter()
	var y := BUBBLE_AT.y + bubble.size.y * BUBBLE_SCALE + 26.0
	var x := BUBBLE_AT.x + 10.0
	for i in choices.size():
		var text := str(choices[i])
		var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 110.0, CARD_TEXT).y + 22.0
		var r := Rect2(x, y, CARD_W, h)
		_card_rects.append(r)
		_cards.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.4))
		_cards.draw_rect(r, CARD_HOVER if i == selected else CARD)
		_cards.draw_rect(r, INK, false, 2.0)
		_cards.draw_string(Fonts.mono_bold(), r.position + Vector2(14, 29), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, BLUE)
		_cards.draw_multiline_string(font, r.position + Vector2(46, 26), text, HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 110.0,
			CARD_TEXT, -1, INK)
		var cost := str(costs[i]) if i < costs.size() else ""
		if cost != "":
			_cards.draw_string(Fonts.mono_bold(), r.position + Vector2(CARD_W - 12, 26), cost, HORIZONTAL_ALIGNMENT_RIGHT,
				-1, 14, Palette.RED if cost.begins_with("-") else Color("3f8a4f"))
		y += h + CARD_GAP
	_cards.draw_string(Fonts.mono(), Vector2(x, y + 18), "[1-%d] ou clic : répondre   ·   [Échap] partir sans répondre" % choices.size(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func press() -> void:
	var d := Dialogue.current()
	if bubble.is_typing():
		bubble.finish()
		var src := d.bubble_of(speaker) if d != null and is_instance_valid(speaker) else null
		if src != null:
			src.finish()
	elif d != null and is_instance_valid(speaker) and d.queued(speaker) > 0:
		d.skip(speaker)  # la réplique suivante
	elif choices.is_empty():
		close()


func _draw_frame() -> void:
	var r := Rect2(Vector2.ZERO, PORTRAIT.size)
	_frame.draw_rect(Rect2(r.position + Vector2(6, 7), r.size), Color(0, 0, 0, 0.35))
	_frame.draw_rect(r, FRAME)
	_frame.draw_rect(r.grow(-11), INK, false, 2.0)
