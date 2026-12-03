class_name Lobby
extends CanvasLayer
## Le lobby (ticket #90) : avant la partie, chacun choisit son rôle, son prénom et son apparence. Papeterie comme le
## menu : une fiche kraft avec la liste de l'équipe (« J1 · Dominique · Futur maire · prêt »), et en dessous les
## réglages du joueur de cet ordinateur. Les personnages, sur la place, changent en direct.
## L'hôte lance la partie quand chacun a un rôle différent (Roster.can_start).

signal start_requested

const INK := Color("2a2118")
const KRAFT := Color("e9d8b4")

var roster: Roster
var list: Label
var name_edit: LineEdit
var start_button: Button
var mode_button: Button
var role_label: Label
var status: Label
var _panel: PanelContainer


func _init() -> void:
	name = "Lobby"
	layer = 11


func _ready() -> void:
	add_to_group(InputMode.GROUP_MODAL)  # le curseur et les clics pour lui (ticket #275)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = KRAFT
	bg.shadow_color = Color(0, 0, 0, 0.25)
	bg.shadow_size = 8
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 16
	bg.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", bg)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	box.add_child(_text("L'ÉQUIPE", Fonts.title(), 34))
	list = _text("", Fonts.mono(), 15)
	list.custom_minimum_size = Vector2(420, 90)
	box.add_child(list)
	box.add_child(_text("Moi", Fonts.hand(), 24))
	var name_row := HBoxContainer.new()
	name_row.add_child(_text("Prénom :", Fonts.text(), 16))
	name_edit = LineEdit.new()
	name_edit.max_length = Roster.NAME_MAX
	name_edit.custom_minimum_size = Vector2(180, 0)
	name_edit.text_submitted.connect(func(t: String) -> void: roster.request("prenom", t))
	name_edit.focus_exited.connect(func() -> void: roster.request("prenom", name_edit.text))
	name_row.add_child(name_edit)
	box.add_child(name_row)
	var role_row := HBoxContainer.new()
	role_row.add_child(_button("◀", func() -> void: roster.request("role", roster.next_free_role(_me(), -1))))
	role_label = _text("", Fonts.text_bold(), 17)
	role_label.custom_minimum_size = Vector2(210, 0)
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_row.add_child(role_label)
	role_row.add_child(_button("▶", func() -> void: roster.request("role", roster.next_free_role(_me(), 1))))
	box.add_child(role_row)
	var look_row := HBoxContainer.new()
	look_row.add_child(_button("Couleur", func() -> void: roster.request("couleur", int(_mine().get("couleur", 0)) + 1)))
	look_row.add_child(_button("Coiffure", func() -> void: roster.request("coiffure", int(_mine().get("coiffure", -1)) + 1)))
	look_row.add_child(_button("Prêt !", func() -> void: roster.request("pret", not bool(_mine().get("pret", false)))))
	box.add_child(look_row)
	mode_button = _button("", func() -> void:  # l'hôte choisit le mode de partie (ticket #135)
		roster.mode = "une_heure" if roster.mode == "libre" else "libre")
	mode_button.visible = multiplayer.is_server()
	box.add_child(mode_button)
	start_button = _button("Lancer la partie", func() -> void: start_requested.emit())
	start_button.visible = multiplayer.is_server()
	box.add_child(start_button)
	status = _text("", Fonts.text(), 14)
	box.add_child(status)
	roster.changed.connect(refresh)
	refresh()


func _me() -> int:
	return multiplayer.get_unique_id()


func _mine() -> Dictionary:
	return roster.member(_me())


## Redessine la liste et les réglages (appelée à chaque changement de l'équipe).
func refresh() -> void:
	if roster == null or list == null:
		return
	var rows := []
	var keys := roster.members.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(roster.members[a].get("place", 0)) < int(roster.members[b].get("place", 0)))
	for k: String in keys:
		var m: Dictionary = roster.members[k]
		rows.append("J%d · %-10s · %s%s" % [int(m.get("place", 0)) + 1, m["prenom"], Roster.ROLE_NAMES.get(m["role"], "?"),
			"  ✔ prêt" if m.get("pret", false) else ""])
	if roster.members.size() < Roster.ROLES.size():  # à 1, 2 ou 3 : qui cumulera quoi au lancement (ticket #91)
		var main := {}
		for k: String in keys:
			main[k] = roster.members[k]["role"]
		if not main.values().has(""):
			var plan := Roster.distribute(main, keys)
			for k: String in keys:
				if (plan[k] as Array).size() > 1:
					rows.append("   %s cumulera : %s" % [roster.members[k]["prenom"],
						", ".join((plan[k] as Array).slice(1).map(func(r: String) -> String: return Roster.ROLE_NAMES[r].to_lower()))])
	rows.append("")
	rows.append("Mode : %s" % Roster.MODES.get(roster.mode, roster.mode) + ("  (les journées du rond-point s'enchaînent)"
		if roster.mode == "une_heure" else "  (on avance à son rythme : rien n'est obligatoire)"))
	list.text = "\n".join(rows)
	if mode_button != null:
		mode_button.text = "Mode : %s ↔" % Roster.MODES.get(roster.mode, roster.mode)
	var mine := _mine()
	role_label.text = Roster.ROLE_NAMES.get(str(mine.get("role", "")), "—")
	if not name_edit.has_focus():
		name_edit.text = str(mine.get("prenom", ""))
	start_button.disabled = not roster.can_start()
	status.text = "En attente des autres joueurs… (« Prêt ! » quand c'est bon)" if not multiplayer.is_server() \
		else ("Tout le monde a un rôle : on peut lancer." if roster.can_start() else "Deux joueurs ont le même rôle.")


func _text(t: String, font: Font, font_size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	return l


func _button(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", Fonts.text_bold())
	b.pressed.connect(action)
	return b
