class_name NetHud
extends CanvasLayer
## Petit encart en haut à gauche : mode de jeu, nombre de joueurs, adresse à donner aux amis.

var _label: Label
var _timer := 0.0


func _ready() -> void:
	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.984, 0.965, 0.925, 0.94)
	s.border_color = Color("dccfb7")
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", s)
	panel.position = Vector2(12, 12)
	add_child(panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("2a2118"))
	panel.add_child(_label)
	_refresh()


func _process(delta: float) -> void:
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		_refresh()


func _refresh() -> void:
	var n := get_tree().get_nodes_in_group("player").size()
	if not Net.is_online():
		_label.text = "Partie solo"
	elif multiplayer.is_server():
		var ips := Net.lan_addresses()
		var ip := ips[0] if ips.size() > 0 else "pas de réseau local détecté"
		_label.text = "Hôte · %d/%d joueurs · à donner aux amis : %s" % [n, Net.MAX_PLAYERS, ip]
	else:
		_label.text = "Connecté · %d/%d joueurs" % [n, Net.MAX_PLAYERS]
