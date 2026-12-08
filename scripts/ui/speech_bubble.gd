class_name SpeechBubble
extends Control
## Bulle de dialogue tapée à la machine (planche de DA, section 3) : fond blanc, bord noir, ombre décalée,
## en-tête « NOM · FONCTION » en IBM Plex Mono bleu, texte en Special Elite qui s'écrit lettre par lettre,
## pointe vers le personnage qui parle. Suit la tête du personnage à l'écran (caméra qui tourne comprise).

signal letter_typed(character: String)
signal clicked(bubble: SpeechBubble)  ## un clic sur la bulle (ticket #193 : l'écran de dialogue)

const WIDTH := 307.0  ## 24 % de 1280
const PAD := Vector2(14, 11)
const TAIL := Vector2(20, 18)  ## largeur et hauteur de la pointe
const SHADOW := 4.0
const RADIUS := 13.0
const HEADER_SIZE := 12
const TEXT_SIZE := 17
const INK := Color("2a2118")
const BLUE := Color("2d55a5")
const HEAD_ABOVE := 0.2  ## la pointe vise un peu au-dessus de la tête (mètres)
const PROMPT_H := 20.0  ## (ticket #349) la ligne du rappel « [E] ou clic : continuer », en bas de la bulle
const PROMPT_SIZE := 12
const PROMPT_FADE := 6.0

var speaker: Node3D
var header := ""
var text := ""
var chars_per_second := 40.0
var visible_chars := 0.0
var _para: TextParagraph
var _box_size := Vector2(WIDTH, 60)
var _anchor := Vector2.ZERO  ## point visé à l'écran (au-dessus de la tête)
var desired := Vector2.ZERO  ## où la bulle voudrait être (au-dessus de la tête) ; Dialogue la décale si elle en gêne une autre
var managed := false  ## (ticket #193) la position est fixée par Dialogue (anti-chevauchement), pas ici
var fixed := false  ## (ticket #193) bulle de l'écran de dialogue : ne suit personne
var on_screen := true  ## le personnage est devant la caméra
var hovered := false
var born := 0  ## ordre d'apparition (la plus récente devant)
## (ticket #349) En conversation, la bulle porte elle-même le rappel de ce qu'on peut faire : il ne sort jamais de
## l'écran et ne chevauche rien. `prompt_room` lui garde sa ligne (la bulle ne change pas de taille quand il s'efface).
var prompt := ""
var prompt_room := false:
	set(v):
		if v != prompt_room:
			prompt_room = v
			_resize()
var _prompt_a := 0.0
var _prompt_shown := ""
static var _born_count := 0


func _init() -> void:
	name = "Bulle"
	UiAudit.mark(self, UiAudit.BUBBLE)  # vérification de l'interface : deux bulles ne se chevauchent pas (ticket #253)
	mouse_filter = Control.MOUSE_FILTER_PASS  # survol et clic (ticket #193) ; le reste passe au jeu
	_born_count += 1
	born = _born_count
	mouse_entered.connect(func() -> void: hovered = true)
	mouse_exited.connect(func() -> void: hovered = false)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not fixed:
		clicked.emit(self)
		accept_event()


## Bulle fixe : la pointe vise ce point de l'écran.
func point_at(screen_point: Vector2) -> void:
	_anchor = (screen_point - position) / scale + position
	queue_redraw()


func setup(who: Node3D, header_text: String, line: String, speed: float) -> void:
	speaker = who
	header = header_text.to_upper()
	text = line
	chars_per_second = speed
	visible_chars = 0.0
	_para = TextParagraph.new()
	_para.add_string(text, Fonts.typewriter(), TEXT_SIZE)
	_para.width = WIDTH - PAD.x * 2.0
	_para.line_spacing = 3.0
	_resize()


func _resize() -> void:
	if _para == null:
		return
	_box_size = Vector2(WIDTH, PAD.y * 2.0 + 18.0 + _para.get_size().y + (PROMPT_H if prompt_room else 0.0))
	size = _box_size + Vector2(SHADOW, SHADOW + TAIL.y)
	queue_redraw()


## Point d'où la bulle grandit en entrant (ticket #252) : le bout de sa pointe.
func tail_pivot() -> Vector2:
	return Vector2(WIDTH * 0.12 + TAIL.x / 2.0, _box_size.y + TAIL.y)


func is_typing() -> bool:
	return int(visible_chars) < text.length()


## Affiche tout le texte d'un coup (touche d'action pendant la frappe).
func finish() -> void:
	visible_chars = text.length()
	queue_redraw()


## Avance la frappe ; renvoie les lettres apparues (pour le charabia, P15).
func type_step(delta: float) -> String:
	if not is_typing():
		return ""
	var before := int(visible_chars)
	visible_chars = minf(visible_chars + chars_per_second * delta, text.length())
	var typed := text.substr(before, int(visible_chars) - before)
	for ch in typed:
		letter_typed.emit(ch)
	queue_redraw()
	return typed


func _process(delta: float) -> void:
	type_step(delta)
	if prompt != "":
		_prompt_shown = prompt
	var want := 1.0 if prompt != "" and prompt_room else 0.0
	if _prompt_a != want:
		_prompt_a = move_toward(_prompt_a, want, delta * PROMPT_FADE)
		queue_redraw()
	elif want > 0.0:
		queue_redraw()  # (il respire)
	if not fixed:
		_follow_speaker()


## Place la bulle au-dessus de la tête du personnage, à l'écran ; cachée s'il est derrière la caméra.
func _follow_speaker() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(speaker):
		return
	var head := speaker.global_position + Vector3(0, PersonModel.HEIGHT + HEAD_ABOVE, 0)
	on_screen = not cam.is_position_behind(head)
	# (self_modulate : modulate est à UiMotion, qui fait entrer et sortir la bulle, ticket #252)
	if not on_screen:
		self_modulate.a = 0.0
		return
	self_modulate.a = 1.0
	# avec l'étirement canvas_items, unproject_position donne déjà des coordonnées d'interface (base 1280 × 720)
	var screen := get_viewport().get_visible_rect().size
	_anchor = cam.unproject_position(head)
	var tail_x := WIDTH * 0.12 + TAIL.x / 2.0
	var pos := _anchor - Vector2(tail_x, _box_size.y + TAIL.y)
	pos.x = clampf(pos.x, 8.0, screen.x - size.x - 8.0)
	pos.y = clampf(pos.y, 8.0, screen.y - size.y - 8.0)
	desired = pos
	if not managed:
		position = pos + UiMotion.offset(self)
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, _box_size)
	# pointe : part du bas de la bulle, vise le personnage (même si la bulle est poussée par le bord de l'écran)
	var base_x := clampf(_anchor.x - position.x, RADIUS + TAIL.x / 2.0, WIDTH - RADIUS - TAIL.x / 2.0)
	var tip := Vector2(clampf(_anchor.x - position.x, base_x - 30.0, base_x + 30.0), box.end.y + TAIL.y)
	var tail := PackedVector2Array([Vector2(base_x - TAIL.x / 2.0, box.end.y - 1.0), Vector2(base_x + TAIL.x / 2.0, box.end.y - 1.0), tip])
	_rounded(box.grow(0.0), INK, Vector2(SHADOW, SHADOW))  # ombre décalée
	draw_colored_polygon(_offset(tail, Vector2(SHADOW, SHADOW)), INK)
	_rounded(box, INK, Vector2.ZERO)  # bord noir
	draw_colored_polygon(tail, INK)
	_rounded(box.grow(-2.0), Color.WHITE, Vector2.ZERO)
	var inner := PackedVector2Array([tail[0] + Vector2(3, -1), tail[1] + Vector2(-3, -1), tip + (box.get_center() - tip).normalized() * 4.0])
	draw_colored_polygon(inner, Color.WHITE)
	var target := _anchor - position
	if not fixed and target.y > tip.y + 8.0:  # bulle décalée (ticket #193) : un fil pointillé jusqu'à la tête
		draw_dashed_line(tip, target, INK, 2.0, 5.0)
	elif not fixed and target.y < -8.0:  # (ticket #253) poussée sous le personnage : le fil part du haut de la bulle
		draw_dashed_line(Vector2(clampf(target.x, RADIUS, WIDTH - RADIUS), 0.0), target, INK, 2.0, 5.0)
	draw_string(Fonts.mono_bold(), PAD + Vector2(0, 11), header, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - PAD.x * 2.0, HEADER_SIZE, BLUE)
	if _para == null:
		return
	if _prompt_a > 0.0 and _prompt_shown != "":  # le rappel, en bas à droite, qui respire
		var breathe := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.004)
		draw_string(Fonts.mono_bold(), Vector2(PAD.x, _box_size.y - PAD.y - 3.0), _prompt_shown, HORIZONTAL_ALIGNMENT_RIGHT,
			WIDTH - PAD.x * 2.0, PROMPT_SIZE, Color(BLUE, _prompt_a * breathe))
	# texte tapé : on dessine ligne par ligne les lettres déjà frappées
	var shown := int(visible_chars)
	var y := PAD.y + 18.0
	for i in _para.get_line_count():
		var r := _para.get_line_range(i)
		if r.x >= shown:
			break
		var line_text := text.substr(r.x, mini(r.y, shown) - r.x)
		draw_string(Fonts.typewriter(), Vector2(PAD.x, y + _para.get_line_ascent(i)), line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, INK)
		y += _para.get_line_size(i).y + _para.line_spacing


func _rounded(r: Rect2, color: Color, offset: Vector2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(RADIUS))
	draw_style_box(sb, Rect2(r.position + offset, r.size))


func _offset(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p + by)
	return out
