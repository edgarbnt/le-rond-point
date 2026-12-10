extends RefCounted
## Qui reçoit la souris (ticket #275) : capturée en jeu, libre dès qu'un écran est ouvert ou après Échap.

const InputModeScript := preload("res://scripts/core/input_mode.gd")

var tree: SceneTree


func test_le_mode_de_souris() -> String:
	if InputModeScript.wanted_mode(true, false) != Input.MOUSE_MODE_CAPTURED:
		return "en jeu : souris capturée (la caméra suit la souris, sans cliquer)"
	if InputModeScript.wanted_mode(false, false) != Input.MOUSE_MODE_VISIBLE:
		return "écran ouvert (carnet, conversation, menu) : curseur visible"
	if InputModeScript.wanted_mode(true, true) != Input.MOUSE_MODE_VISIBLE:
		return "après Échap : curseur libre"
	return ""


func test_un_ecran_ouvert_prend_la_souris() -> String:
	var screen := Control.new()
	screen.add_to_group(InputModeScript.GROUP_MODAL)
	tree.root.add_child(screen)
	var open_now: bool = InputModeScript.modal_open()
	screen.visible = false
	var closed_now: bool = InputModeScript.modal_open()
	screen.free()
	if not open_now:
		return "un écran du groupe, visible, prend la souris"
	return "" if not closed_now else "caché, il la rend"


## Ticket #398 : en solo, la carte met le jeu en pause ; ce qui rend le curseur (Controls) doit tourner quand même,
## sinon la souris reste capturée et invisible sur la carte.
func test_le_curseur_revient_meme_en_pause() -> String:
	var controls: Node = tree.root.get_node_or_null("Controls")
	if controls == null:
		return "le nœud Controls (chargé au démarrage) est introuvable"
	return "" if controls.process_mode == Node.PROCESS_MODE_ALWAYS else "Controls doit tourner même jeu en pause"
