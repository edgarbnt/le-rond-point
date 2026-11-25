extends RefCounted
## Menu papeterie : logo « sens giratoire », navigation au clavier et à la manette.

const RS := preload("res://scripts/ui/roundabout_sign.gd")
const MM := preload("res://scripts/ui/main_menu.gd")

var tree: SceneTree


## Angle orienté de a vers b, ramené entre -PI et PI.
func _turn(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)


func test_fleches_dans_le_sens_inverse_des_aiguilles() -> String:
	for i in RS.ARROWS:
		var g: Dictionary = RS.arrow_geometry(i)
		var tip_angle := ((g["tip"] as Vector2) - Vector2(100, 100)).angle()
		# en coordonnées d'écran (y vers le bas), le sens inverse des aiguilles d'une montre fait décroître l'angle
		if _turn(g["start"], g["end"]) >= 0.0:
			return "la flèche %d va dans le sens des aiguilles" % i
		if _turn(g["end"], tip_angle) >= 0.0:
			return "la pointe %d n'est pas au bout de la flèche" % i
	return ""


func test_trois_fleches_reparties() -> String:
	var starts := []
	for i in RS.ARROWS:
		starts.append(rad_to_deg(RS.arrow_geometry(i)["start"]))
	return "" if RS.ARROWS == 3 and is_equal_approx(starts[1] - starts[0], 120.0) else "flèches : %s" % [starts]


func test_le_logo_tourne_dans_le_sens_des_fleches() -> String:
	var s: Control = RS.new(100.0)
	s.spin_speed = 0.5
	s._process(1.0)
	var a: float = s.angle
	s.free()
	return "" if a < 0.0 else "le logo doit tourner dans le sens inverse des aiguilles (angle %.2f)" % a


func _menu() -> CanvasLayer:
	var m: CanvasLayer = MM.new()
	tree.root.add_child(m)
	return m


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	tree.root.push_input(ev)
	ev = InputEventAction.new()
	ev.action = action
	ev.pressed = false
	tree.root.push_input(ev)


func test_navigation_clavier_et_manette() -> String:
	var m := _menu()
	var order: Array[Control] = m.focus_order()
	var seen := []
	seen.append(tree.root.gui_get_focus_owner())
	_press("ui_down")
	seen.append(tree.root.gui_get_focus_owner())
	_press("ui_down")
	seen.append(tree.root.gui_get_focus_owner())
	_press("ui_right")
	seen.append(tree.root.gui_get_focus_owner())
	_press("ui_down")
	seen.append(tree.root.gui_get_focus_owner())
	m.free()
	var expected := [order[0], order[1], order[2], order[3], order[0]]
	for i in expected.size():
		if seen[i] != expected[i]:
			return "étape %d : focus sur %s au lieu de %s" % [i, seen[i], expected[i]]
	return ""


func test_actions_et_manette_branchees() -> String:
	# les actions ui_* du moteur répondent aussi à la manette (croix directionnelle, bouton A)
	for action: String in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]:
		var pad := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				pad = true
		if not pad:
			return "%s ne répond pas à la manette" % action
	return ""


func test_boutons_emettent_leurs_signaux() -> String:
	var m := _menu()
	var got := []
	m.solo_requested.connect(func() -> void: got.append("solo"))
	m.host_requested.connect(func() -> void: got.append("hôte"))
	m.join_requested.connect(func(a: String) -> void: got.append(a))
	for c: Control in m.focus_order():
		if c is Button:
			(c as Button).pressed.emit()
	m.free()
	return "" if got == ["solo", "hôte", "127.0.0.1"] else str(got)
