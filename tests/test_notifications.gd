extends RefCounted
## Les notifications et les vues pleines (docs/systemes/03-interface.md) : une feuille de document ou le bilan
## passent avant ; la notification affichée se range et revient après, celles qui attendent patientent. Jamais l'une
## sur l'autre (l'audit d'interface l'a relevé avec les moments, ticket #295, sur plusieurs lignes donc plus hautes).

const NotificationsScript := preload("res://scripts/ui/notifications.gd")

var tree: SceneTree


func test_une_vue_pleine_passe_avant() -> String:
	var n: Node = NotificationsScript.new()
	tree.root.add_child(n)
	var view := Control.new()
	view.add_to_group(NotificationsScript.FULL_VIEWS)
	view.visible = false
	tree.root.add_child(view)
	var msg := ""
	n.add("Vos moments\n• Ouvrir la séance", 7.0)
	if n.current == "":
		msg = "sans vue pleine, la notification s'affiche"
	view.visible = true
	for i in 30:  # (sa sortie : UiMotion.LEAVE_TIME)
		await tree.process_frame
	if msg == "" and n.current != "":
		msg = "la feuille ouverte : la notification s'est rangée (encore : %s)" % n.current
	n.add("Nouvelle quête dans le carnet (J)")
	await tree.process_frame
	if msg == "" and n.current != "":
		msg = "la feuille ouverte : la suivante attend"
	if msg == "" and (n.queue.size() != 2 or not str(n.queue[0]["text"]).begins_with("Vos moments")):
		msg = "la notification rangée revient la première (file : %s)" % str(n.queue)
	view.visible = false
	await tree.process_frame
	await tree.process_frame
	if msg == "" and not n.current.begins_with("Vos moments"):
		msg = "la feuille rangée : la notification revient (vu : « %s »)" % n.current
	view.free()
	n.free()
	return msg


## Une ligne de l'interface qui glisse encore vers sa place (UiMotion) : l'audit connaît son décalage, la bulle évite
## aussi sa place d'arrivée (le joueur virtuel a vu une ligne de la liste des actions glisser sous une bulle, #295).
func test_un_element_qui_glisse_a_sa_place_d_arrivee() -> String:
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var box := Control.new()
	box.size = Vector2(100, 30)
	layer.add_child(box)
	var row := Control.new()
	row.size = Vector2(100, 30)
	box.add_child(row)
	UiMotion.enter(row, Vector2(12, 0), true)
	var slide := UiAudit._sliding(row)
	layer.free()
	return "" if slide.length() > 1.0 else "le glissement d'entrée est vu (%s)" % slide
