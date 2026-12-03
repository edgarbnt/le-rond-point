class_name InputMode
extends RefCounted
## Qui reçoit la souris (ticket #275, docs/systemes/09-menus.md) : une seule règle pour tout le jeu.
##   En jeu : la souris est capturée, la caméra la suit (sans cliquer).
##   Un écran ouvert (menu, lobby, carnet, conversation : groupe GROUP_MODAL, visible) : le curseur revient et l'écran
##   reçoit tous les clics ; ni la caméra ni le monde ne les voient.
##   Échap (sans écran ouvert) libère la souris ; un clic la reprend.
## Les tests, captures et parties scriptées ne touchent jamais à la souris.

const GROUP_MODAL := "ecran_modal"

static var released := false  ## le joueur a libéré la souris (Échap)


## Un écran ouvert prend-il la souris en ce moment ?
static func modal_open() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	for n in tree.get_nodes_in_group(GROUP_MODAL):
		var c := n as CanvasItem
		var layer := n as CanvasLayer
		if (c != null and c.is_visible_in_tree()) or (layer != null and layer.visible):
			if n.has_method("is_open") and not n.call("is_open"):
				continue
			return true
	return false


## En jeu, sans écran ouvert : la caméra et les actions écoutent la souris.
static func playing() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or modal_open():
		return false
	for p in tree.get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return true
	return false


## Le mode de souris voulu maintenant (pur sur l'état).
static func wanted_mode(is_playing: bool, is_released: bool) -> Input.MouseMode:
	return Input.MOUSE_MODE_CAPTURED if is_playing and not is_released else Input.MOUSE_MODE_VISIBLE
