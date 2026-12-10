extends RefCounted
## Les actions possibles (ticket #258 ; trois touches : ticket #402, docs/systemes/19-trois-touches.md) : une action
## par touche, hystérésis de la cible, et chaque action déclare son retour.

const InteractionsScript := preload("res://scripts/interaction/interactions.gd")
const ActionScript := preload("res://scripts/interaction/interaction_action.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _a(id: String, key: String, prio: int) -> InteractionAction:
	return ActionScript.make(id, id, key, prio, "pop", Callable())


## Trois touches (ticket #402) : une action par touche, rangées Faire, Poser, Lancer ; T et V n'existent plus.
func test_une_action_par_touche() -> String:
	var order: Array[InteractionAction] = [_a("prendre", "interact", 65), _a("viser", "throw", 20), _a("parler", "interact", 60),
		_a("poser", "drop", 20), _a("lire", "interact", 10)]
	var list: Array = InteractionsScript.per_key(order, null, {})["actions"]
	var got := list.map(func(a: InteractionAction) -> String: return "%s:%s" % [a.id, a.key])
	var want := ["prendre:interact", "poser:drop", "viser:throw"]
	if got != want:
		return "attendu %s, obtenu %s" % [want, got]
	if InputMap.has_action("use") or InputMap.has_action("examine"):
		return "les touches T (utiliser) et V (lire) ne doivent plus exister"
	return ""


func test_hysteresis_de_la_cible() -> String:
	if InteractionsScript.keep_target(-1.0, 0.5):
		return "sans cible d'avant, on prend la nouvelle"
	if not InteractionsScript.keep_target(1.0, 0.9):
		return "une cible à peine meilleure ne remplace pas l'ancienne"
	if InteractionsScript.keep_target(1.0, 0.5):
		return "une cible nettement meilleure remplace l'ancienne"
	return ""


func test_chaque_action_declare_son_retour() -> String:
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
	props.add_child(PropsScript.make_prop({"id": "tampon", "type": "tampon", "position": [6, 0, 0]}))
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	var seen := {}
	hands._refresh_actions(props, props.carried_by(1))  # devant la chemise : « Prendre »
	for a in hands.actions:
		seen[a.id] = a.feedback
	props.pick(1, "plan", false)
	props.pick(1, "tampon", false)
	hands._refresh_actions(props, props.carried_by(1))  # en main : poser, lancer, lire, tamponner
	for a in hands.actions:
		seen[a.id] = a.feedback
	ui.queue_free()
	players.queue_free()
	props.queue_free()
	await tree.process_frame
	for want in ["prendre", "poser", "lire"]:
		if not seen.has(want):
			return "action attendue : %s (vues : %s)" % [want, seen.keys()]
	for id: String in seen:
		if str(seen[id]) == "":
			return "%s : pas de retour déclaré" % id
	return ""


## Un poste du décor qui répond toujours la même chose (imprimante, véhicule…).
func _station(text: String, action: String) -> Node:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar p := {}\nfunc prompt_for(_pl) -> Dictionary:\n\treturn p\nfunc request(_a: String) -> void:\n\tpass\n"
	s.reload()
	var n: Node = s.new()
	n.set("p", {"texte": text, "action": action})
	n.add_to_group("station")
	return n


## L'essai du chapitre (04/12) : au volant du rouleau, entré dans la mairie, l'imprimante prenait la touche E et
## « Descendre » disparaissait : on ne pouvait plus descendre. Descendre passe avant tous les postes.
func test_au_volant_descendre_garde_toujours_sa_touche() -> String:
	var ui := Interface.new()
	tree.root.add_child(ui)
	var printer := _station("Imprimer le plan de situation", "imprimer")
	tree.root.add_child(printer)  # (le premier poste du groupe : il passait devant)
	var vehicle := _station("Descendre du rouleau", "descendre")
	tree.root.add_child(vehicle)
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	hands._refresh_actions(props, props.carried_by(1))
	var labels: Array[String] = []
	for a in hands.actions:
		labels.append("%s (%s)" % [a.label, a.key])
	for n: Node in [ui, printer, vehicle, players, props]:
		n.queue_free()
	await tree.process_frame
	return "" if labels.has("Descendre du rouleau (interact)") else "liste : %s" % str(labels)


## L'essai du chapitre (04/12) : une convocation tombée derrière le comptoir, près de la corbeille ; « Froisser une
## feuille » prenait E et « Prendre » n'était plus proposé : la feuille était perdue. Devant elle, Faire la prend.
func test_une_feuille_pres_d_un_poste_se_prend_quand_meme() -> String:
	var ui := Interface.new()
	tree.root.add_child(ui)
	var bin := _station("Froisser une feuille", "froisser")
	tree.root.add_child(bin)
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	props.add_child(PropsScript.make_prop({"id": "convoc", "type": "chemise", "famille": "vert", "document": "convocation", "position": [0, 0, 0.4]}))
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	hands._refresh_actions(props, props.carried_by(1))
	var labels: Array[String] = []
	var ok := false
	for a in hands.actions:
		labels.append("%s (%s)" % [a.label, a.key])
		ok = ok or a.id == "prendre"
	for n: Node in [ui, bin, players, props]:
		n.queue_free()
	await tree.process_frame
	return "" if ok else "liste : %s" % str(labels)
