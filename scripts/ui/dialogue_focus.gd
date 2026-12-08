class_name DialogueFocus
extends CanvasLayer
## L'écran de dialogue « fait exprès » (ticket #193), nœud « DialogueEnGrand » : on clique sur une bulle, le fond
## s'assombrit, le personnage qui parle apparaît en grand, seul et de face (un double de son modèle, hors de la scène,
## ticket #237), son nom au-dessus, et sa bulle passe au-dessus de tout. Le texte continue de s'écrire ; un clic l'affiche d'un coup, puis un clic (ou Échap, ou
## la touche d'action) ferme. Le jeu continue derrière. Local : l'autre joueur ne voit rien de tout ça.

signal closed

var closed_at := -100000  ## (ms) fermeture : un appui juste après ne relance pas une conversation (ticket #277)
var opened_at := -100000  ## (ms) ouverture : un dialogue fermé presque aussitôt a été passé (le rattrapage, #336)
const REOPEN_DELAY := 600

const DIM := Color(0.03, 0.03, 0.07, 0.86)
const PORTRAIT := Rect2(70, 120, 400, 560)  ## le personnage (base 1280 × 720) : en pied, de face, sans cadre
const BUBBLE_AT := Vector2(500, 150)
const BUBBLE_SCALE := 1.45
const FRAME := Color("fbf7ee")
const INK := Color("2a2118")

const CARD_W := 640.0
const CARD_GAP := 10.0
const CARD_TEXT := 17
const CARD := Color("fffdf6")
const CARD_HOVER := Color("fff1b8")
const CARD_STAGGER := 0.06  ## les cartes de réponse arrivent l'une après l'autre (secondes entre deux)
const BLUE := Color("2d55a5")

var speaker: Node3D
var bubble: SpeechBubble
## Les réponses proposées (ticket #206) : textes, coûts affichés (« −2 000 € » ou ""), et à qui dire le choix.
var choices: Array = []
var costs: Array = []
var selected := 0
var _on_choose: Callable
var _cards: Control
var _continue: Label
var _blink := 0.0
var _card_rects: Array[Rect2] = []
var _dim: ColorRect
var _frame: Control
var _view: SubViewport
var _cam: Camera3D
var _double: Node3D  ## le double du personnage (ticket #237)
var _name := ""
var _open := false  ## ouvert (l'écran peut encore s'effacer après la fermeture, ticket #252)
var _cards_time := 0.0  ## depuis quand les réponses sont affichées (elles arrivent en cascade)
var _gone: Array = []  ## les réponses qu'on vient de quitter : elles s'effacent (la choisie en dernier)
var _gone_costs: Array = []
var _gone_pick := -1
var _gone_time := 0.0


func _init() -> void:
	name = "DialogueEnGrand"
	layer = 30


static func current() -> DialogueFocus:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("dialogue_en_grand") as DialogueFocus if tree != null else null


func _ready() -> void:
	add_to_group("dialogue_en_grand")
	add_to_group(InputMode.GROUP_MODAL)  # (ouvert : is_open) le curseur et les clics pour lui (ticket #275)
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	UiAudit.mark(_dim, UiAudit.VEIL)  # le fond assombri, voulu (vérification de l'interface, ticket #253)
	add_child(_dim)
	_frame = Control.new()  # le cadre papier de l'encart, légèrement penché, avec son ombre
	_frame.position = PORTRAIT.position
	_frame.size = PORTRAIT.size
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.position = Vector2(0, 50)  # au-dessus : le nom
	box.size = PORTRAIT.size - Vector2(0, 50)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(box)
	_view = SubViewport.new()
	_view.size = Vector2i(box.size)
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.transparent_bg = true  # le fond assombri du jeu, derrière
	_view.own_world_3d = true  # un petit monde à part : le personnage seul
	box.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff3e0")
	env.environment.ambient_light_energy = 0.55
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.45, 0)
	sun.light_energy = 1.1
	_view.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_view.add_child(_cam)
	bubble = SpeechBubble.new()
	bubble.fixed = true
	bubble.scale = Vector2.ONE * BUBBLE_SCALE
	bubble.position = BUBBLE_AT
	add_child(bubble)
	_continue = Label.new()  # « [E] Continuer ▸ » : tant qu'il a quelque chose à dire, on sait quoi faire (ticket #277)
	_continue.add_theme_font_override("font", Fonts.mono_bold())
	_continue.add_theme_font_size_override("font_size", 18)
	_continue.add_theme_color_override("font_color", Color("fff4b8"))
	_continue.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_continue.add_theme_constant_override("outline_size", 6)
	_continue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_continue)
	_cards = Control.new()  # les cartes de réponse, sous la bulle
	_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.draw.connect(_draw_cards)
	UiAudit.set_shapes(_cards, func() -> Array: return _card_rects.duplicate())  # les cartes de réponse
	add_child(_cards)
	visible = false


## (secondes) combien de temps la dernière conversation est restée ouverte (le rattrapage : passée trop vite ?).
func open_time() -> float:
	return (closed_at - opened_at) / 1000.0


func is_open() -> bool:
	return _open and is_instance_valid(speaker)


## Ouvre l'écran sur ce personnage et sa bulle (la bulle du jeu continue de vivre derrière).
func open(who: Node3D, source: SpeechBubble) -> void:
	if not _open:
		opened_at = Time.get_ticks_msec()
	speaker = who
	_show_double(who, source.header)
	bubble.setup(who, source.header, source.text, source.chars_per_second)
	bubble.header = source.header
	bubble.visible_chars = source.visible_chars
	bubble.point_at(BUBBLE_AT + Vector2(-20, bubble.size.y * BUBBLE_SCALE + 60))
	_show()
	_follow()
	Log.info("dialogues", "Dialogue en grand : %s" % source.header)


## L'écran arrive (ticket #252) : le fond s'assombrit en fondu, le personnage glisse depuis la gauche, la bulle et les
## réponses arrivent comme toute l'interface (UiMotion).
func _show() -> void:
	if _open:
		return
	_open = true
	Audio.play("ui_entree")
	visible = true
	_gone = []
	UiMotion.fade_in(_dim)
	UiMotion.enter(_frame, Vector2(-40, 0))
	UiMotion.enter(bubble, Vector2(0, 12))
	UiMotion.enter(_cards)


## Il s'en va : tout s'efface, puis l'écran se cache (s'il n'a pas été rouvert entre-temps).
func _hide() -> void:
	_open = false
	for c: CanvasItem in [_dim, _frame, bubble, _cards]:
		UiMotion.leave(c)
	if not is_inside_tree():
		visible = false
		return
	get_tree().create_timer(UiMotion.LEAVE_TIME + 0.02).timeout.connect(func() -> void:
		if not _open:
			visible = false)


## Ouvre l'écran avec des réponses à choisir (ticket #206) ; `on_choose(k)` reçoit l'indice (-1 : on part).
func open_choices(who: Node3D, labels: Array, cost_labels: Array, on_choose: Callable) -> void:
	var src := Dialogue.current().bubble_of(who) if Dialogue.current() != null else null
	if not _open or speaker != who:
		if src != null:
			open(who, src)
		else:
			speaker = who
			_show_double(who, Conversations.header_of(who))
			bubble.setup(who, Conversations.header_of(who), "…", 40.0)
			bubble.header = Conversations.header_of(who).to_upper()
			bubble.point_at(BUBBLE_AT + Vector2(-20, bubble.size.y * BUBBLE_SCALE + 60))
			_show()
			_follow()
	choices = labels
	costs = cost_labels
	selected = 0
	_on_choose = on_choose
	_cards.queue_redraw()


func has_choices() -> bool:
	return _open and not choices.is_empty()


## Les réponses s'affichent quand l'habitant a fini de parler (sa dernière réplique).
func choices_ready() -> bool:
	var d := Dialogue.current()
	return not choices.is_empty() and (d == null or not is_instance_valid(speaker) or d.queued(speaker) == 0)


## Répondre (k = -1 : partir sans répondre).
func pick(k: int) -> void:
	if choices.is_empty():
		return
	if choices_ready():  # les cartes s'effacent au lieu de disparaître d'un coup
		_gone = choices.duplicate()
		_gone_costs = costs.duplicate()
		_gone_pick = k
		_gone_time = 0.0
	choices = []
	_cards.queue_redraw()
	if _on_choose.is_valid():
		_on_choose.call(k)
	if k < 0:
		close()


func close() -> void:
	if not _open:
		return
	if not choices.is_empty():  # fermé avant de répondre : on est parti
		pick(-1)
		return
	_hide()
	Audio.play("ui_sortie")
	if Dialogue.current() != null and is_instance_valid(speaker):
		Dialogue.current().hush_local(speaker)  # il ne continue pas de parler dans notre dos (ticket #276)
	closed_at = Time.get_ticks_msec()
	speaker = null
	closed.emit()


func _process(delta: float) -> void:
	if not _open:
		return
	_cards_time = _cards_time + delta if choices_ready() else 0.0
	if not _gone.is_empty():
		_gone_time += delta
		if _gone_time > UiMotion.LEAVE_TIME + 0.15:
			_gone = []
		_cards.queue_redraw()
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
	_flat_skin()
	_update_continue(delta)


## Le rappel de ce qu'on peut faire : continuer tant qu'il parle, puis répondre (les cartes disent la suite).
func _update_continue(delta: float) -> void:
	_blink += delta
	var talking := not choices_ready()
	_continue.visible = talking
	if not talking:
		return
	var d := Dialogue.current()
	var more := bubble.is_typing() or (d != null and is_instance_valid(speaker) and d.queued(speaker) > 0)
	_continue.text = "[E] ou clic : continuer ▸" if more or not choices.is_empty() else "[E] ou clic : fermer ▸"
	var b := Rect2(bubble.position, bubble.size * BUBBLE_SCALE)
	_continue.position = Vector2(b.end.x - _continue.get_minimum_size().x, b.end.y + 14)
	_continue.modulate.a = 0.65 + 0.35 * sin(_blink * 4.0)


## Le double du personnage, de face, dans le petit monde de l'écran ; son nom (avant le « · ») au-dessus.
func _show_double(who: Node3D, header: String) -> void:
	if is_instance_valid(_double):
		_double.free()
	var model: Node3D = who if who is PersonModel else who.find_children("*", "PersonModel", true, false).front() \
		if not who.find_children("*", "PersonModel", true, false).is_empty() else null
	_name = header.get_slice(" · ", 0).strip_edges()
	_frame.queue_redraw()
	if model == null:
		return
	_double = portrait_of(model as PersonModel)
	_double.transform = Transform3D.IDENTITY  # face à la caméra (l'avant du modèle : +z)
	_view.add_child(_double)
	# une pose, pas un deuxième habitant : son animation s'arrête, mais pas ses nœuds (le squelette de la fabrique se
	# met à jour en tournant : figé, son maillage ne s'affichait pas)
	_double.set_process(false)
	_double.set_physics_process(false)


## Le personnage du portrait : un modèle neuf, construit d'après celui de l'habitant (ses réglages et ses métas), pas
## une copie de ses nœuds. Une copie se reconstruisait en entrant dans l'écran : deux modèles de la fabrique l'un dans
## l'autre, dont un avec tous ses visages à la fois (bug du 08/12, depuis #314).
static func portrait_of(model: PersonModel) -> PersonModel:
	var p := PersonModel.new()
	for prop: Dictionary in model.get_property_list():  # son apparence (les réglages exportés), pas son état du moment
		var usage := int(prop["usage"])
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			p.set(prop["name"], model.get(prop["name"]))
	p.extra_roles = model.extra_roles.duplicate()
	for m: StringName in model.get_meta_list():
		p.set_meta(m, model.get_meta(m))
	for c: Node in model.get_children():  # ce qu'on lit au-dessus de lui (son intention de vote au conseil)
		if c is Label3D and (c as Label3D).visible:
			p.add_child(c.duplicate())
	p.name = "Portrait"
	return p


## La peau du portrait sans translucidité (diffusion sous la surface) : dans un écran à fond transparent, elle
## effaçait tout le personnage (Forward+ recompose l'image sans sa transparence). Une fois, quand son modèle de la
## fabrique est posé.
func _flat_skin() -> void:
	var p := _double as PersonModel
	if p == null or p.rig == null or p.has_meta("peau_mate"):
		return
	p.set_meta("peau_mate", true)
	for n: Node in p.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for k in mi.mesh.get_surface_count():
			var m := mi.get_active_material(k) as StandardMaterial3D
			if m != null and m.subsurf_scatter_enabled:
				var flat := m.duplicate() as StandardMaterial3D
				flat.subsurf_scatter_enabled = false
				mi.set_surface_override_material(k, flat)


## La caméra du petit monde : le personnage en pied, de face.
func _follow() -> void:
	var h := PersonModel.HEIGHT
	_cam.position = Vector3(0, h * 0.55, 3.5)
	_cam.look_at(Vector3(0, h * 0.5, 0), Vector3.UP)


## Clic : le texte d'un coup, puis on ferme. Échap et la touche d'action aussi.
func _input(event: InputEvent) -> void:
	if not _open:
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
## Elles arrivent en cascade et repartent en fondu, la réponse choisie en dernier (UiMotion, ticket #252).
func _draw_cards() -> void:
	_card_rects.clear()
	if choices_ready():
		_draw_card_list(choices, costs, selected, true)
	elif not _gone.is_empty():
		_draw_card_list(_gone, _gone_costs, _gone_pick, false)


func _draw_card_list(list: Array, cost_list: Array, highlight: int, arriving: bool) -> void:
	var font := Fonts.typewriter()
	var y := BUBBLE_AT.y + bubble.size.y * BUBBLE_SCALE + 26.0
	var x := BUBBLE_AT.x + 10.0
	var a := 1.0
	for i in list.size():
		var text := str(list[i])
		var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 110.0, CARD_TEXT).y + 22.0
		var r := Rect2(x, y, CARD_W, h)
		if arriving:
			_card_rects.append(r)  # (la place pour le clic : celle d'arrivée, pas celle du glissement)
		var m: Dictionary = UiMotion.enter_at(_cards_time - i * CARD_STAGGER, Vector2(0, 14)) if arriving \
			else UiMotion.leave_at(_gone_time - (0.12 if i == highlight else 0.0), Vector2(0, 8))
		a = float(m["alpha"])
		var k := float(m["scale"])
		_cards.draw_set_transform(r.get_center() * (1.0 - k) + (m["offset"] as Vector2), 0.0, Vector2(k, k))
		_cards.draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(0, 0, 0, 0.4 * a))
		_cards.draw_rect(r, Color(CARD_HOVER if i == highlight else CARD, a))
		_cards.draw_rect(r, Color(INK, a), false, 2.0)
		_cards.draw_string(Fonts.mono_bold(), r.position + Vector2(14, 29), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
			Color(BLUE, a))
		_cards.draw_multiline_string(font, r.position + Vector2(46, 26), text, HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 110.0,
			CARD_TEXT, -1, Color(INK, a))
		var cost := str(cost_list[i]) if i < cost_list.size() else ""
		if cost != "":
			_cards.draw_string(Fonts.mono_bold(), r.position + Vector2(CARD_W - 12, 26), cost, HORIZONTAL_ALIGNMENT_RIGHT,
				-1, 14, Color(Palette.RED if cost.begins_with("-") else Color("3f8a4f"), a))
		y += h + CARD_GAP
	_cards.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if arriving:
		_cards.draw_string(Fonts.mono(), Vector2(x, y + 18), "[1-%d] ou clic : répondre   ·   [Échap] partir sans répondre" \
			% list.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Color.WHITE, a))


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


func _draw_frame() -> void:  # le nom, au-dessus du personnage
	_frame.draw_string(Fonts.hand(), Vector2(0, 40), _name, HORIZONTAL_ALIGNMENT_CENTER, PORTRAIT.size.x, 40, FRAME)
