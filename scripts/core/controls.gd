extends Node
## Déclare les actions d'entrée par le code.
## Touches PHYSIQUES : ZQSD sur un clavier AZERTY = WASD sur un clavier QWERTY.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	## les trois touches d'action (docs/systemes/19-trois-touches.md, ticket #402) : Faire, Poser, Lancer
	"interact": [KEY_E, KEY_SPACE, KEY_ENTER],  ## Faire : la chose sensée avec ce qui est devant, selon ce qu'on tient
	"drop": [KEY_F],  ## Poser : l'objet du dessus de la pile (ou l'outil)
	"throw": [KEY_R],  ## Lancer : maintenir pour viser, relâcher pour lancer
	"mission": [KEY_Q],  ## maintenir : relire son ordre de mission (A en AZERTY, ticket #334)
	"carnet": [KEY_TAB, KEY_J],  ## le carnet du maire : mission, mairie, habitants (tickets #127, #273)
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
	"qualite": [KEY_F9],  ## qualité de l'image suivante : bas, moyen, haut (ticket #250), retenue dans user://reglages.cfg
	"skip_cutscene": [KEY_ESCAPE],  ## maintenir pour passer une cinématique (ticket #262) ; B à la manette
	"fullscreen": [KEY_F11],  ## plein écran ou fenêtre (ticket #215), retenu dans user://reglages.cfg
	"camera_left": [],
	"camera_right": [],
}


## Les touches choisies POUR LEUR LETTRE (ticket #381) : déclarées par leur étiquette (`key_label`), elles suivent la
## lettre où qu'elle soit sur le clavier. Sur un AZERTY, la touche physique « M » du QWERTY est la virgule : la carte
## attendait la virgule (retour de l'auteur sur le build 0.3.0). Les déplacements, eux, restent des positions (KEYS).
const LETTERS := {
	"carte": [KEY_M],  ## la carte du village en plein écran (ticket #366) ; Select à la manette
}


const SETTINGS := "user://reglages.cfg"


func _ready() -> void:
	# toujours, même jeu en pause : la carte et la carte d'étape mettent le jeu en pause en solo, et le curseur doit
	# revenir pour cliquer dessus (ticket #398 : on ne voyait pas la souris sur la carte)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Quality.apply_viewport(get_tree().root)  # ticket #250 : échelle de rendu, anticrénelage, ombres
	if _automated():
		return  # tests et captures : la fenêtre garde la taille demandée
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	set_fullscreen(bool(cfg.get_value("affichage", "plein_ecran", true)), false)  # plein écran par défaut


## Plein écran (sans bordure) ou fenêtre ; `remember` : le réglage est retenu pour la prochaine fois.
func set_fullscreen(on: bool, remember := true) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if remember:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS)
		cfg.set_value("affichage", "plein_ecran", on)
		cfg.save(SETTINGS)


func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## La souris suit la règle d'InputMode (ticket #275).
func _process(_delta: float) -> void:
	if _automated():
		return
	var want := InputMode.wanted_mode(InputMode.playing(), InputMode.released)
	if Input.mouse_mode != want:
		Input.mouse_mode = want


func _input(event: InputEvent) -> void:
	if _automated():
		return
	if InputMode.released and InputMode.playing() and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		InputMode.released = false  # un clic dans le jeu reprend la souris (et ne fait rien d'autre)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and InputMode.playing() and not _automated() and not event.is_echo():
		InputMode.released = true  # Échap : la souris est libre (le tuto se passe en maintenant Échap)
	if event.is_action_pressed("fullscreen") and not _automated():
		set_fullscreen(not is_fullscreen())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("qualite"):
		Quality.set_level(Quality.next_level(Quality.level()))
		Notifications.push("Qualité de l'image : %s (F9 pour changer)" % Quality.level(), 3.0)
		get_viewport().set_input_as_handled()


static func _automated() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	var args := " ".join(OS.get_cmdline_user_args()) + " ".join(OS.get_cmdline_args())
	return args.contains("--screenshot") or args.contains("--serie") or args.contains("--quit-at") or args.contains("--resolution") \
		or args.contains("--banc")


func _enter_tree() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: int in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in LETTERS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: int in LETTERS[action]:
			var ev := InputEventKey.new()
			ev.key_label = key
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
	_pad_button("skip_cutscene", JOY_BUTTON_B)
	_pad_button("carte", JOY_BUTTON_BACK)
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
	_pad_button("mission", JOY_BUTTON_LEFT_SHOULDER)  # maintenir : l'ordre de mission (ticket #334)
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
