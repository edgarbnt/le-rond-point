extends RefCounted
## Trois touches (ticket #402, docs/systemes/19-trois-touches.md) : la chose devant décide du verbe de Faire, ce qu'on
## tient le précise ; un seul verbe par cible ; lire tout seul.

const HandsScript := preload("res://scripts/player/hands.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


## Le tableau « Ce que fait Faire », case par case.
func test_le_tableau_de_faire() -> String:
	var cases := [
		["habitant", "", false, "parler"], ["habitant", "feuille", true, "donner"], ["habitant", "feuille", false, "parler"],
		["habitant", "tampon", false, "parler"], ["habitant", "stylo", false, "parler"],
		["feuille", "", false, "prendre"], ["feuille", "feuille", false, "prendre"], ["feuille", "tampon", false, "tamponner"],
		["feuille", "stylo", false, "prendre"], ["objet", "tampon", false, "prendre"],
		["boite", "feuille", false, "glisser"], ["boite", "", false, ""], ["poste", "tampon", false, "poste"],
		["chaise", "feuille", false, "s_asseoir"],
		["", "feuille", false, "lire"], ["", "tampon", false, "tamponner"], ["", "", false, ""], ["", "stylo", false, ""]]
	for c: Array in cases:
		var got: String = HandsScript.verb_for(c[0], c[1], c[2])
		if got != c[3]:
			return "devant « %s », en tenant « %s » (attendu : %s) : %s" % [c[0], c[1], c[3], got]
	return ""


## Ce qu'on tient : la feuille du dessus de la pile, sinon un objet, sinon l'outil.
func test_ce_qu_on_tient() -> String:
	var sheet: Prop = PropsScript.make_prop({"id": "f", "type": "chemise", "famille": "vert", "document": "convocation"})
	var cone: Prop = PropsScript.make_prop({"id": "c", "type": "cone"})
	var stamp: Prop = PropsScript.make_prop({"id": "t", "type": "tampon"})
	var out := ""
	if HandsScript.held_kind([sheet] as Array[Prop], stamp) != "feuille":
		out = "une feuille sur la pile passe avant le tampon"
	elif HandsScript.held_kind([sheet, cone] as Array[Prop], null) != "objet":
		out = "le dessus de la pile compte"
	elif HandsScript.held_kind([] as Array[Prop], stamp) != "tampon":
		out = "le tampon seul"
	elif HandsScript.held_kind([] as Array[Prop], null) != "":
		out = "les mains vides"
	for p in [sheet, cone, stamp]:
		p.free()
	return out


## Toutes les actions proposées n'utilisent que Faire, Poser et Lancer (mains pleines, devant une feuille, assis…).
func test_seulement_trois_touches() -> String:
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
	props.add_child(PropsScript.make_prop({"id": "plan", "type": "chemise", "famille": "rose", "document": "plan_financement", "position": [0, 0, 0.4]}))
	props.add_child(PropsScript.make_prop({"id": "convoc", "type": "chemise", "famille": "vert", "document": "convocation", "position": [6, 0, 0]}))
	props.add_child(PropsScript.make_prop({"id": "tampon", "type": "tampon", "position": [7, 0, 0]}))
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	var seen: Array[String] = []
	var out := ""
	for step in 3:
		hands._refresh_actions(props, props.carried_by(1))
		for a in hands.actions:
			seen.append("%s:%s" % [a.id, a.key])
			if not ["interact", "drop", "throw"].has(a.key):
				out = "« %s » sur la touche « %s »" % [a.label, a.key]
		if step == 0:
			props.pick(1, "convoc", false)
		elif step == 1:
			props.pick(1, "tampon", false)
	for n: Node in [ui, players, props]:
		n.queue_free()
	await tree.process_frame
	if out != "":
		return out
	return "" if seen.has("prendre:interact") and seen.has("poser:drop") and seen.has("viser:throw") else "vues : %s" % str(seen)


## Lire tout seul : la première convocation prise se lève d'elle-même ; marcher la range ; la deuxième fois, non.
func test_lire_tout_seul() -> String:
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
	props.add_child(PropsScript.make_prop({"id": "convoc", "type": "chemise", "famille": "vert", "document": "convocation", "position": [5, 0, 0]}))
	props.add_child(PropsScript.make_prop({"id": "convoc2", "type": "chemise", "famille": "vert", "document": "convocation", "position": [6, 0, 0]}))
	await tree.process_frame
	var out := ""
	props.pick(1, "convoc", false)
	for i in 5:
		await tree.physics_frame
	if Interface.shown_document() == null:
		out = "la première convocation devrait se lever d'elle-même"
	else:
		me.forced_input = Vector2(0, 1)
		for i in 20:
			await tree.physics_frame
		me.forced_input = Vector2.ZERO
		if Interface.shown_document() != null:
			out = "en marchant, elle se range"
		else:
			for i in 30:
				await tree.physics_frame
			props.pick(1, "convoc2", false)
			for i in 10:
				await tree.physics_frame
			if Interface.shown_document() != null:
				out = "une deuxième convocation ne se relit pas toute seule"
	Interface.show_document(null)
	for n: Node in [ui, players, props]:
		n.queue_free()
	await tree.process_frame
	return out


func _node_at(x: float, z: float) -> Node3D:
	var n := Node3D.new()
	tree.root.add_child(n)
	n.global_position = Vector3(x, 0, z)
	return n


func _act(id: String, who: Node3D, prio := 60) -> InteractionAction:
	var a := InteractionAction.make(id, id, "interact", prio, "pop", Callable())
	a.target = who
	a.key = "interact"
	return a


## Une étiquette à l'arrêt (ticket #403, expérience) : en traversant la Grand-Place, aucune ; arrêté devant Gérard,
## la sienne en 0,15 s ; un peu plus loin, rien, sauf pour une cible de mission ; ce qu'on tient : tant qu'on apprend ;
## se lever : toujours.
func test_une_etiquette_a_l_arret() -> String:
	var gerard := _node_at(0, -1.0)
	var far := _node_at(0, -2.6)
	var ctx := {"from": Vector3.ZERO, "forward": Vector3.FORWARD, "mission": [], "appris": []}
	var talk := _act("parler", gerard)
	var out := ""
	for x in range(-10, 11):  # on traverse la place : à chaque pas, une chose tout près, et pourtant rien
		ctx["from"] = Vector3(x * 0.5, 0, -0.5)
		ctx["still"] = 0.0
		if Interactions.label_for(talk, ctx) != null:
			out = "une étiquette en marchant (x = %.1f)" % (x * 0.5)
	ctx["from"] = Vector3.ZERO
	ctx["still"] = 0.2
	if out == "" and Interactions.label_for(talk, ctx) != talk:
		out = "arrêté devant Gérard : pas d'étiquette"
	var far_talk := _act("parler", far)
	if out == "" and Interactions.label_for(far_talk, ctx) != null:
		out = "une étiquette pour qui est à 2,6 m"
	ctx["mission"] = [far.global_position]
	if out == "" and Interactions.label_for(far_talk, ctx) != null:
		out = "une cible de mission à 2,6 m : trop loin"
	var mid := _node_at(0, -1.9)
	var mid_talk := _act("parler", mid)
	ctx["mission"] = [mid.global_position]
	if out == "" and Interactions.label_for(mid_talk, ctx) != mid_talk:
		out = "une cible de mission à 1,9 m : son étiquette s'ouvre d'un peu plus loin"
	ctx["mission"] = []
	if out == "" and Interactions.label_for(mid_talk, ctx) != null:
		out = "un habitant ordinaire à 1,9 m : rien"
	var read := _act("lire", null)
	if out == "" and Interactions.label_for(read, ctx) != read:
		out = "« Lire », pas encore appris : à côté de soi"
	ctx["appris"] = ["lire"]
	if out == "" and Interactions.label_for(read, ctx) != null:
		out = "« Lire » appris : plus rien"
	var up := _act("se_lever", null, 90)
	if out == "" and Interactions.label_for(up, ctx) != up:
		out = "assis : « Se lever » se montre toujours"
	for n: Node in [gerard, far, mid]:
		n.free()
	return out


## Jamais deux étiquettes : les mains ne marquent qu'une action de Faire, et Poser et Lancer seulement en apprenant.
func test_jamais_deux_etiquettes() -> String:
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	var a := _node_at(0.3, -0.8)
	var b := _node_at(-0.3, -0.8)
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	hands._still = 1.0
	var c: Array[InteractionAction] = [_act("parler", a), _act("parler", b, 59)]
	c[0].key = ""
	c[1].key = ""
	KeyPills.uses = {}
	hands._publish(c, null, "")
	var labels := 0
	for r: Dictionary in hands._rows:
		if bool(r.get("voulue", false)) and str(r["touche"]) == "interact":
			labels += 1
	hands._still = 0.0
	hands._publish(c, null, "")
	var walking := 0
	for r: Dictionary in hands._rows:
		if bool(r.get("voulue", false)):
			walking += 1
	for n: Node in [players, props, a, b]:
		n.queue_free()
	await tree.process_frame
	if labels != 1:
		return "%d étiquettes arrêté devant deux habitants" % labels
	return "" if walking == 0 else "%d étiquettes en marchant" % walking
