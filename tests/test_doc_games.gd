extends RefCounted
## Mini-jeux courts : signer, tamponner la bonne case, remplir un champ (ticket #60).

const DG := preload("res://scripts/objects/doc_games.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func test_les_mini_jeux_durent_2_a_5_secondes() -> String:
	if DG.SIGN_MAX + 1.5 > 5.0 or DG.STAMP_TIMEOUT > 5.0:
		return "un mini-jeu ne doit jamais dépasser 5 s"
	return "" if DG.SIGN_MIN >= 0.5 and DG.STAMP_SWEEP >= 1.0 else "trop court pour être un vrai geste"


func test_signer_au_bon_moment() -> String:
	if DG.signature_result(1.0) != "ok":
		return "relâché dans la zone : signature lisible"
	if DG.signature_result(0.2) != "travers" or DG.signature_result(3.0) != "travers":
		return "trop tôt ou trop tard : signature illisible (mais remplie)"
	return ""


func test_tamponner_la_bonne_case() -> String:
	if DG.stamp_cursor(0.0) != 0.0 or absf(DG.stamp_cursor(DG.STAMP_SWEEP) - 1.0) > 0.001 or absf(DG.stamp_cursor(DG.STAMP_SWEEP * 1.5) - 0.5) > 0.001:
		return "le curseur fait des allers-retours"
	if DG.stamp_result(0.75, 0.5, 1.0) != "ok":
		return "au centre de la case : ok"
	if DG.stamp_result(0.52, 0.5, 1.0) != "travers":
		return "près du bord : de travers"
	return "" if DG.stamp_result(0.3, 0.5, 1.0) == "hors" else "à côté : hors de la case"


func test_les_propositions_des_champs() -> String:
	for id: String in Documents.types():
		for c: Dictionary in Documents.get_type(id).get("cases", []):
			if not c.has("propositions"):
				continue
			var options: Array = c["propositions"]
			var valid: Array = c.get("valables", options)
			if options.size() != 3:
				return "%s/%s : 3 propositions attendues" % [id, c["id"]]
			if valid.is_empty():
				return "%s/%s : au moins une bonne réponse" % [id, c["id"]]
			for v in valid:
				if not options.has(v):
					return "%s/%s : « %s » n'est pas une proposition" % [id, c["id"], v]
			if DG.field_result(c, valid[0]) != "ok":
				return "%s/%s : la bonne réponse doit être acceptée" % [id, c["id"]]
	var commune: Dictionary = {}
	for c: Dictionary in Documents.get_type("plan_financement")["cases"]:
		if c["id"] == "part_commune":
			commune = c
	return "" if DG.field_result(commune, "0 %") == "faux" else "0 % pour la commune : faux (au moins 20 %, règle participation-20)"


func _press(action: String, pressed := true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func test_remplir_un_champ_avec_les_vraies_touches() -> String:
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
	props.add_child(PropsScript.make_prop({"id": "plan", "type": "chemise", "famille": "rose", "document": "plan_financement", "position": [3, 0, 0]}))
	props.add_child(PropsScript.make_prop({"id": "stylo", "type": "stylo", "position": [4, 0, 0]}))
	await tree.process_frame
	props.pick(1, "plan", false)
	props.pick(1, "stylo", false)
	var hands: Hands = me.get_node("Mains")
	hands.toggle_document(props)
	_press("interact")
	await tree.process_frame
	_press("interact", false)
	var msg := ""
	if not hands.in_game() or hands.game.get("kind", "") != "champ":
		msg = "avec le stylo sur le plan de financement, le premier champ à remplir commence"
	else:
		_press("move_right")  # deuxième proposition
		await tree.process_frame
		_press("move_right", false)
		_press("interact")
		await tree.process_frame
		_press("interact", false)
		var box: Dictionary = (props.find("plan") as Prop).boxes["part_etat"]
		if hands.in_game() or box.get("etat", "") != "ok" or box.get("valeur", "") != "50 %":
			msg = "le champ doit être rempli avec la proposition choisie (%s)" % box
	ui.queue_free()
	players.queue_free()
	props.queue_free()
	await tree.process_frame
	return msg
