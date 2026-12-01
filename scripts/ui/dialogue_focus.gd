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

var speaker: Node3D
var bubble: SpeechBubble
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


func close() -> void:
	if not visible:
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
	if event.is_action_pressed("ui_cancel"):
		close()
	elif click or event.is_action_pressed("interact"):
		press()
	else:
		return
	get_viewport().set_input_as_handled()


func press() -> void:
	if bubble.is_typing():
		bubble.finish()
		var src := Dialogue.current().bubble_of(speaker) if Dialogue.current() != null and is_instance_valid(speaker) else null
		if src != null:
			src.finish()
	else:
		close()


func _draw_frame() -> void:
	var r := Rect2(Vector2.ZERO, PORTRAIT.size)
	_frame.draw_rect(Rect2(r.position + Vector2(6, 7), r.size), Color(0, 0, 0, 0.35))
	_frame.draw_rect(r, FRAME)
	_frame.draw_rect(r.grow(-11), INK, false, 2.0)
