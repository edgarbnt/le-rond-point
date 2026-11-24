extends Node
## Déclare les actions d'entrée par le code.
## Touches PHYSIQUES : ZQSD sur un clavier AZERTY = WASD sur un clavier QWERTY.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E, KEY_SPACE, KEY_ENTER],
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


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
