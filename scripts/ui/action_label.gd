class_name ActionLabel
extends Control
## Étiquette Dymo en bas au centre (planche de DA, section 3) : « [E] Action possible ».
## La touche s'adapte : celle du clavier (selon la disposition, ZQSD ou WASD) ou le bouton de la manette,
## selon le dernier appareil utilisé. Glisse depuis le bas en apparaissant.

const BG := Color("1b1b1d")
const FG := Color("f4f4f4")
const FONT_SIZE := 20
const LETTER_SPACING := 2.4
const PAD := Vector2(18, 9)
const SLIDE := 24.0  ## distance de glissement (pixels) : l'étiquette reste dans l'écran (ticket #253)
const BOTTOM := 29.0  ## distance au bas de l'écran (4 %)
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}

var text := ""
var key_text := "E"
var action := "interact"  ## action dont on affiche la touche
var shown := false
var using_gamepad := false
var _tween: Tween
var _height := 40.0
var slide := SLIDE:  ## décalage vers le bas pendant l'apparition (0 : à sa place) ; la hauteur ne change pas
	set(v):
		slide = v
		_apply_slide()


func _init() -> void:
	name = "EtiquetteAction"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	rotation = deg_to_rad(-0.6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false


## Affiche l'action possible (ex. « Remettre le plan de situation »), avec la touche de `input_action`.
func show_action(action_text: String, input_action := "interact") -> void:
	var was_shown := shown and text == action_text.to_upper() and action == input_action
	text = action_text.to_upper()
	action = input_action
	shown = true
	_update_key()
	_relayout()
	if was_shown:
		return
	visible = true
	_animate(true)


func hide_action() -> void:
	if not shown:
		return
	shown = false
	_animate(false)


func _animate(appear: bool) -> void:
	if _tween != null:
		_tween.kill()
	if not is_inside_tree():
		modulate.a = 1.0 if appear else 0.0
		visible = appear
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK)
	if appear:
		slide = SLIDE
		_tween.tween_property(self, "slide", 0.0, 0.28).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	else:
		_tween.tween_property(self, "slide", SLIDE, 0.22).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "modulate:a", 0.0, 0.2)
		_tween.chain().tween_callback(func() -> void: visible = shown)


func _apply_slide() -> void:
	offset_top = -_height - BOTTOM + slide
	offset_bottom = offset_top + _height


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4)
	var keys := event is InputEventKey or event is InputEventMouseButton
	if (pad and not using_gamepad) or (keys and using_gamepad):
		using_gamepad = pad
		_update_key()
		_relayout()


## Nom de la touche de l'action pour l'appareil utilisé (touche physique traduite selon la disposition du clavier).
func _update_key() -> void:
	key_text = "?"
	for ev in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if using_gamepad and ev is InputEventJoypadButton:
			key_text = PAD_NAMES.get((ev as InputEventJoypadButton).button_index, str((ev as InputEventJoypadButton).button_index))
			return
		if not using_gamepad and ev is InputEventKey:
			var phys := (ev as InputEventKey).physical_keycode
			key_text = ""
			if DisplayServer.get_name() != "headless":  # sans écran, pas de disposition de clavier
				key_text = OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(phys)).to_upper()
			if key_text == "":
				key_text = OS.get_keycode_string(phys).to_upper()
			return


func _text_width(t: String, font: Font) -> float:
	var w := 0.0
	for ch in t:
		w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + LETTER_SPACING
	return w


func _relayout() -> void:
	var font := Fonts.mono_bold()
	var key_w := _text_width(key_text, font) + 12.0
	var w := PAD.x * 2.0 + key_w + 12.0 + _text_width(text, font)
	var h := PAD.y * 2.0 + 22.0
	offset_left = -w / 2.0
	offset_right = w / 2.0
	_height = h
	if not (_tween != null and _tween.is_running()):
		slide = 0.0 if shown else SLIDE
	else:
		_apply_slide()  # garde le décalage en cours, avec la nouvelle hauteur
	size = Vector2(w, h)
	pivot_offset = size / 2.0
	queue_redraw()


func _draw() -> void:
	var font := Fonts.mono_bold()
	var r := Rect2(Vector2.ZERO, size)
	for i in 3:
		draw_rect(Rect2(r.position + Vector2(-i, 3 + i * 0.5), r.size + Vector2(i * 2, 0)), Color(0, 0, 0, 0.1))
	draw_rect(r, BG)
	draw_line(Vector2(2, 1), Vector2(size.x - 2, 1), Color(1, 1, 1, 0.12), 1.0)  # ruban en relief
	var baseline := PAD.y + 17.0
	var key_w := _text_width(key_text, font) + 12.0
	draw_rect(Rect2(PAD.x, PAD.y - 1.0, key_w, 24.0), FG)
	_spaced(font, key_text, Vector2(PAD.x + 6.0, baseline), BG)
	_spaced(font, text, Vector2(PAD.x + key_w + 12.0, baseline + 1.0), Color("777777"))  # lettres embossées
	_spaced(font, text, Vector2(PAD.x + key_w + 12.0, baseline), FG)


func _spaced(font: Font, t: String, pos: Vector2, color: Color) -> void:
	var x := pos.x
	for ch in t:
		draw_string(font, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + LETTER_SPACING
