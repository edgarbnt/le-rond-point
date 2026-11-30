extends Node
## Déclare les actions d'entrée par le code.
## Touches PHYSIQUES : ZQSD sur un clavier AZERTY = WASD sur un clavier QWERTY.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
	"drop": [KEY_F],  ## poser l'objet du dessus de la pile (ou l'outil)
	"throw": [KEY_R],  ## maintenir pour viser, relâcher pour lancer
	"examine": [KEY_V],  ## regarder de près le document du dessus de la pile (ticket #59)
	"use": [KEY_T],  ## utiliser l'outil tenu : tamponner (ticket #31)
	"cest_vrai": [KEY_C],
	"carnet": [KEY_J],  ## le carnet : quêtes et habitants (ticket #127)  ## « C'est vrai ? » : la vraie règle derrière ce qu'on fait (ticket #63)
	"emote_applaudir": [KEY_1],  ## émotes (ticket #36)
	"emote_raler": [KEY_2],
	"emote_montrer": [KEY_3],
	"emote_klaxon": [KEY_4],
	"run": [KEY_SHIFT],  ## maintenir pour courir (on ne bouscule qu'en courant)
	"bug_report": [KEY_F8],
	"debug_overlay": [KEY_F3],
	"debug_expression": [KEY_F4],
	"debug_hour": [KEY_F5],
	"debug_season": [KEY_F6],
	"debug_objective": [KEY_F7],
	"camera_left": [],
	"camera_right": [],
}


func _enter_tree() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: int in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("camera_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("camera_right", JOY_AXIS_RIGHT_X, 1.0)
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	InputMap.action_add_event("interact", a)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	InputMap.action_add_event("drop", b)
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	InputMap.action_add_event("examine", y)
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	InputMap.action_add_event("cest_vrai", back)
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	InputMap.action_add_event("use", x)
	for pair: Array in [["emote_applaudir", JOY_BUTTON_DPAD_UP], ["emote_raler", JOY_BUTTON_DPAD_DOWN],
			["emote_montrer", JOY_BUTTON_DPAD_RIGHT], ["emote_klaxon", JOY_BUTTON_DPAD_LEFT]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)
	var ls := InputEventJoypadButton.new()
	ls.button_index = JOY_BUTTON_LEFT_STICK
	InputMap.action_add_event("run", ls)
	var lt := InputEventJoypadMotion.new()  # ou la gâchette gauche
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	InputMap.action_add_event("run", lt)
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	InputMap.action_add_event("throw", rb)
	# menus à la manette : le moteur ne branche pas de bouton sur ui_accept / ui_cancel
	_pad_button("ui_accept", JOY_BUTTON_A)
	_pad_button("ui_cancel", JOY_BUTTON_B)


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _pad_button(action: String, button: JoyButton) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button:
			return
	var b := InputEventJoypadButton.new()
	b.button_index = button
	InputMap.action_add_event(action, b)
