extends RefCounted
## Vue rapprochée d'un document (ticket #59).

const ViewScript := preload("res://scripts/ui/document_view.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func test_chaque_etat_de_case_a_son_dessin() -> String:
	var want := {"vide": "hachure", "ok": "ok", "travers": "travers", "faux": "faux", "inconnu": "hachure"}
	for state: String in want:
		if ViewScript.box_style(state) != want[state]:
			return "case « %s » : dessin « %s » au lieu de « %s »" % [state, ViewScript.box_style(state), want[state]]
	return "" if ViewScript.number_for("conseil_vert") == ViewScript.number_for("conseil_vert") else "numéro instable"


func test_chaque_type_de_document_s_affiche() -> String:
	var view: Control = ViewScript.new()
	tree.root.add_child(view)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	for id: String in Documents.types():
		var t: Dictionary = Documents.get_type(id)
		var doc: Prop = PropsScript.make_prop({"id": "d_" + id, "type": "chemise", "famille": t["famille"], "document": id, "position": [0, 0, 0]})
		props.add_child(doc)
		for c: Dictionary in t.get("cases", []):  # une case sur deux remplie, une de travers
			if c == t["cases"][0]:
				doc.fill_box(c["id"], "travers", 1, "Essai")
		view.show_document(doc)
		await tree.process_frame
		if not view.is_shown() or view.document != doc:
			view.queue_free()
			props.queue_free()
			return "%s : la feuille ne s'affiche pas" % id
	view.hide_document()
	var put_away: bool = not view.is_shown()
	var fading: bool = view.visible  # elle s'efface (ticket #252), elle ne disparaît pas d'un coup
	await tree.create_timer(UiMotion.LEAVE_TIME + 0.1).timeout
	var hidden := not view.visible
	view.queue_free()
	props.queue_free()
	await tree.process_frame
	if not put_away:
		return "la feuille doit se ranger"
	if not fading:
		return "la feuille s'efface au lieu de disparaître d'un coup"
	return "" if hidden else "une fois effacée, la feuille est cachée"


func test_la_feuille_se_range_quand_on_bouge() -> String:
	var ui := Interface.new()
	tree.root.add_child(ui)
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	props.add_child(PropsScript.make_prop({"id": "delib", "type": "chemise", "famille": "vert", "document": "deliberation", "position": [3, 0, 0]}))
	await tree.process_frame
	props.pick(1, "delib", false)
	var hands: Hands = me.get_node("Mains")
	hands.toggle_document(props)
	var msg := ""
	if Interface.shown_document() == null:
		msg = "« Faire » sans rien devant doit ouvrir le document du dessus de la pile"
	else:
		me.forced_input = Vector2(0, 1)  # on se met à marcher
		for i in 20:
			await tree.physics_frame
		if Interface.shown_document() != null:
			msg = "en marchant, la feuille doit se ranger (le jeu ne s'arrête jamais)"
	ui.queue_free()
	players.queue_free()
	props.queue_free()
	await tree.process_frame
	return msg


## Lire est « Faire » sans rien devant (ticket #402) : V n'existe plus, Faire a une touche et un bouton de manette.
func test_lire_c_est_faire() -> String:
	var key := false
	var pad := false
	for ev in InputMap.action_get_events("interact"):
		key = key or ev is InputEventKey
		pad = pad or ev is InputEventJoypadButton
	if InputMap.has_action("examine"):
		return "la touche « examiner » (V) ne doit plus exister"
	return "" if key and pad else "« Faire » doit avoir une touche du clavier et un bouton de manette"
