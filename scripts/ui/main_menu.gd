class_name MainMenu
extends CanvasLayer
## Menu de départ, style papeterie (planche de DA) : chemise cartonnée à onglet, logo « sens giratoire »
## qui tourne doucement, boutons façon étiquettes. Jouer seul, héberger une partie, ou rejoindre un ami
## en réseau local. Navigation au clavier et à la manette (actions ui_* du moteur).

signal solo_requested
signal resume_requested  ## « Reprendre la partie » (la dernière sauvegarde, ticket #94)
signal host_requested
signal join_requested(address: String)

const INK := Color("2a2118")
const MUTED := Color("6d5f4d")
const RED := Color("c8372d")
const HIGHLIGHT := Color("fbe67a")  ## jaune du post-it pour l'étiquette sélectionnée
const SPIN := 0.35  ## rotation du logo (radians par seconde)

var logo: RoundaboutSign
var folder: FolderPanel
var _status: Label
var _address: LineEdit
var _solo: Button
var _host: Button
var _join: Button
var _buttons: Array[Button] = []


func _ready() -> void:
	add_to_group(InputMode.GROUP_MODAL)  # le curseur et les clics pour lui (ticket #275)
	var dim := ColorRect.new()
	dim.color = Color(0.16, 0.13, 0.09, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiAudit.mark(dim, UiAudit.VEIL)  # fond voulu (vérification de l'interface, ticket #253)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	folder = FolderPanel.new("MAIRIE DE BOURG-LES-DOSSIERS")
	folder.custom_minimum_size = Vector2(500, 0)
	folder.rotation = deg_to_rad(-0.8)
	center.add_child(folder)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	folder.add_child(col)
	col.add_child(_logo_row())
	col.add_child(_spacer(6))
	var solo := _button("Jouer seul", func() -> void: solo_requested.emit())
	_solo = solo
	col.add_child(solo)
	var host := _button("Héberger une partie", func() -> void: host_requested.emit())
	_host = host
	col.add_child(host)
	var resume: Button = null
	if SaveGame.exists():  # une partie enregistrée : on la reprend (en hébergeant, les amis peuvent revenir)
		resume = _button("Reprendre la partie", func() -> void: resume_requested.emit())
		col.add_child(resume)
	col.add_child(_spacer(2))
	col.add_child(_small("ADRESSE DE L'HÔTE", MUTED, Fonts.mono_bold(), 11))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_address = LineEdit.new()
	_address.name = "Adresse"
	_address.placeholder_text = "ex. 192.168.1.20"
	_address.text = "127.0.0.1"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.add_theme_font_override("font", Fonts.mono())
	_address.add_theme_font_size_override("font_size", 17)
	_address.add_theme_color_override("font_color", INK)
	_address.add_theme_stylebox_override("normal", _field(false))
	_address.add_theme_stylebox_override("focus", _field(true))
	row.add_child(_address)
	var join := _button("Rejoindre", func() -> void: join_requested.emit(_address.text.strip_edges()))
	_join = join
	row.add_child(join)
	col.add_child(row)
	_status = _small(Net.last_message, RED, Fonts.typewriter(), 15)
	col.add_child(_status)
	col.add_child(_small("Réseau local : tout le monde sur le même Wi-Fi. L'hôte donne son adresse : elle s'affiche au lancement de la partie, puis avec F3.", MUTED, Fonts.text(), 12))
	var shakes := _button(_shake_label(), func() -> void: pass)
	shakes.name = "Secousses"
	shakes.custom_minimum_size = Vector2(0, 34)
	shakes.add_theme_font_size_override("font_size", 15)
	shakes.pressed.connect(func() -> void:  # réglage retenu dans user://reglages.cfg (ticket #252)
		Feel.set_shakes_enabled(not Feel.shakes_enabled())
		shakes.text = _shake_label())
	col.add_child(shakes)
	var talk := _button(_talk_label(), func() -> void: pass)
	talk.name = "Conversations"
	talk.custom_minimum_size = Vector2(0, 34)
	talk.add_theme_font_size_override("font_size", 15)
	talk.pressed.connect(func() -> void:  # à comparer par l'auteur (ticket #349), retenu dans user://reglages.cfg
		DialogueFocus.save_style(DialogueFocus.BIG if DialogueFocus.saved_style() == DialogueFocus.WORLD else DialogueFocus.WORLD)
		talk.text = _talk_label())
	col.add_child(talk)
	col.add_child(_small("F11 : plein écran ou fenêtre.", MUTED, Fonts.text(), 12))
	# navigation au clavier et à la manette : de haut en bas, puis de gauche à droite sur la ligne d'adresse
	_chain([solo, host, resume, _address] if resume != null else [solo, host, _address])
	_address.focus_neighbor_right = _address.get_path_to(join)
	join.focus_neighbor_left = join.get_path_to(_address)
	join.focus_neighbor_top = join.get_path_to(resume if resume != null else host)
	join.focus_neighbor_bottom = join.get_path_to(solo)
	_address.focus_neighbor_bottom = _address.get_path_to(shakes)
	shakes.focus_neighbor_top = shakes.get_path_to(_address)
	shakes.focus_neighbor_bottom = shakes.get_path_to(talk)
	talk.focus_neighbor_top = talk.get_path_to(shakes)
	talk.focus_neighbor_bottom = talk.get_path_to(solo)
	solo.focus_neighbor_top = solo.get_path_to(talk)
	solo.grab_focus()


static func _talk_label() -> String:
	return "Conversations : " + ("dans le monde" if DialogueFocus.saved_style() == DialogueFocus.WORLD else "en grand")


static func _shake_label() -> String:
	return "Secousses de caméra : " + ("oui" if Feel.shakes_enabled() else "non")


func set_status(text: String) -> void:
	_status.text = text


func set_busy(busy: bool) -> void:
	for b in _buttons:
		b.disabled = busy


## Liste des contrôles atteignables, dans l'ordre de navigation (pour les tests).
func focus_order() -> Array[Control]:
	var out: Array[Control] = []
	out.append(_solo)  # (par nom : « Reprendre » s'ajoute s'il y a une partie enregistrée, l'ordre des boutons change)
	out.append(_host)
	out.append(_address)
	out.append(_join)
	return out


## Logo horizontal de la planche : panneau + « LE / ROND- / POINT » en lettrage condensé, nom de la commune.
func _logo_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	logo = RoundaboutSign.new(118.0)
	logo.spin_speed = SPIN
	row.add_child(logo)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Label.new()
	title.text = "LE\nROND-\nPOINT"
	title.add_theme_font_override("font", Fonts.title())
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_constant_override("line_spacing", -12)
	title.add_theme_color_override("font_color", INK)
	words.add_child(title)
	var place := _small("BOURG-LES-DOSSIERS", Palette.SIGN_BLUE, Fonts.title(), 19)
	place.autowrap_mode = TextServer.AUTOWRAP_OFF
	words.add_child(place)
	row.add_child(words)
	return row


func _chain(controls: Array) -> void:
	for i in controls.size():
		var c: Control = controls[i]
		var next: Control = controls[(i + 1) % controls.size()]
		c.focus_neighbor_bottom = c.get_path_to(next)
		next.focus_neighbor_top = next.get_path_to(c)


func _spacer(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s


func _small(text: String, color: Color, font: Font, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Bouton façon étiquette collée : papier blanc, bord noir, ombre décalée ; jaune quand il est sélectionné.
func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", Fonts.title())
	b.add_theme_font_size_override("font_size", 23)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, INK)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.4))
	b.add_theme_stylebox_override("normal", _label_box(Color.WHITE, 2, Vector2(4, 4)))
	b.add_theme_stylebox_override("hover", _label_box(HIGHLIGHT, 2, Vector2(4, 4)))
	b.add_theme_stylebox_override("pressed", _label_box(HIGHLIGHT.darkened(0.08), 2, Vector2(1, 1)))
	b.add_theme_stylebox_override("disabled", _label_box(Color("eee7da"), 2, Vector2(4, 4)))
	var focus := StyleBoxFlat.new()  # sélection au clavier / à la manette : cadre bleu panneau
	focus.draw_center = false
	focus.border_color = Palette.SIGN_BLUE
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(4)
	focus.set_expand_margin_all(4)
	b.add_theme_stylebox_override("focus", focus)
	b.focus_entered.connect(func() -> void: b.add_theme_stylebox_override("normal", _label_box(HIGHLIGHT, 2, Vector2(4, 4))))
	b.focus_exited.connect(func() -> void: b.add_theme_stylebox_override("normal", _label_box(Color.WHITE, 2, Vector2(4, 4))))
	b.pressed.connect(action)
	_buttons.append(b)
	return b


func _label_box(bg: Color, border: int, shadow: Vector2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = INK
	s.set_border_width_all(border)
	s.set_corner_radius_all(3)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = INK
	s.shadow_size = 1
	s.shadow_offset = shadow
	return s


## Champ de formulaire : papier blanc, trait du bas plus marqué.
func _field(focused: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color.WHITE
	s.border_color = Palette.SIGN_BLUE if focused else Color("cbbd9f")
	s.border_width_bottom = 3 if focused else 2
	s.border_width_top = 1
	s.border_width_left = 1
	s.border_width_right = 1
	s.set_content_margin_all(9)
	return s
