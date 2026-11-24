class_name MainMenu
extends CanvasLayer
## Menu de départ : jouer seul, héberger une partie, ou rejoindre un ami en réseau local.

signal solo_requested
signal host_requested
signal join_requested(address: String)

var _status: Label
var _address: LineEdit
var _buttons: Array[Button] = []


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.16, 0.13, 0.09, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color("fbf6ec"), Color("dccfb7"), 6, 28))
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var place := _label("BOURG-LES-DOSSIERS · PROTOTYPE", 12, Color("6d5f4d"))
	place.add_theme_font_override("font", Fonts.mono())
	col.add_child(place)
	var title := _label("LE ROND-POINT", 56, Color("2a2118"))
	title.add_theme_font_override("font", Fonts.title())
	col.add_child(title)
	col.add_child(_button("Jouer seul", func() -> void: solo_requested.emit()))
	col.add_child(_button("Héberger une partie", func() -> void: host_requested.emit()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_address = LineEdit.new()
	_address.placeholder_text = "Adresse de l'hôte (ex. 192.168.1.20)"
	_address.text = "127.0.0.1"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.add_theme_stylebox_override("normal", _box(Color.WHITE, Color("dccfb7"), 4, 10))
	_address.add_theme_color_override("font_color", Color("2a2118"))
	row.add_child(_address)
	row.add_child(_button("Rejoindre", func() -> void: join_requested.emit(_address.text.strip_edges())))
	col.add_child(row)
	_status = _label(Net.last_message, 14, Color("c8553d"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	col.add_child(_label("Réseau local : tout le monde sur le même Wi-Fi. L'hôte donne son adresse : elle s'affiche au lancement de la partie, puis avec F3.", 12, Color("6d5f4d")))
	_buttons[0].grab_focus()


func set_status(text: String) -> void:
	_status.text = text


func set_busy(busy: bool) -> void:
	for b in _buttons:
		b.disabled = busy


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_override("font", Fonts.text_bold())
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _box(Color("c8553d"), Color("c8553d"), 4, 10))
	b.add_theme_stylebox_override("hover", _box(Color("b84a35"), Color("b84a35"), 4, 10))
	b.add_theme_stylebox_override("pressed", _box(Color("9e3e2c"), Color("9e3e2c"), 4, 10))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color("2d55a5"), 4, 10, 3))
	b.add_theme_stylebox_override("disabled", _box(Color("d9b3a8"), Color("d9b3a8"), 4, 10))
	b.pressed.connect(action)
	_buttons.append(b)
	return b


func _box(bg: Color, border: Color, radius: int, pad: int, border_w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s
