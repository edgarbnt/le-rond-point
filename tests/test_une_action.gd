extends RefCounted
## Une action à la fois (ticket #364, docs/systemes/17-clarte.md, partie 2), ce qui en reste après l'action voulue
## (ticket #382, tests/test_action_voulue.gd) : deux pastilles au plus par cible ; les gestes appris au dos de l'ordre
## de mission ; chaque poste pose sa pastille sur lui-même, pas à l'origine du monde.

const InteractionsScript := preload("res://scripts/interaction/interactions.gd")
const ActionScript := preload("res://scripts/interaction/interaction_action.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const PillsScript := preload("res://scripts/ui/key_pills.gd")
const OrderScript := preload("res://scripts/ui/mission_order.gd")
const ListScript := preload("res://scripts/ui/action_list.gd")

var tree: SceneTree


func _at(x: float, z: float) -> Node3D:
	var n := Node3D.new()
	tree.root.add_child(n)
	n.global_position = Vector3(x, 0, z)
	return n


func _a(id: String, key: String, prio: int, who: Node3D = null) -> InteractionAction:
	var a: InteractionAction = ActionScript.make(id, id, key, prio, "pop", Callable())
	a.target = who
	return a


func _ids(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for a: InteractionAction in actions:
		out.append(a.id)
	return out


## Jamais plus de deux pastilles sur une même cible.
func test_deux_pastilles_au_plus_par_cible() -> String:
	var who := _at(0, 1)
	var pills: KeyPills = PillsScript.new()
	pills.rows.assign([{"id": "donner", "texte": "Donner", "touche": "interact", "prio": 70, "ancre": who},
		{"id": "parler", "texte": "Parler", "touche": "use", "prio": 60, "ancre": who},
		{"id": "examiner", "texte": "Examiner", "touche": "examine", "prio": 10, "ancre": who}])
	var s := pills.stacks()
	var n := 0
	for k: Variant in s:
		n = maxi(n, (s[k]["lignes"] as Array).size())
	pills.free()
	who.free()
	return "" if n == 2 else "%d pastilles sur une cible" % n


## Les gestes sur ce qu'on porte, une fois appris (deux fois), sont écrits au dos de l'ordre de mission, « Ce que je
## sais faire », avec leur touche ; ils restent aussi dans la liste en bas à droite (ticket #382 : la liste est l'aide
## permanente, plus rien ne disparaît).
func test_les_gestes_appris_passent_au_dos_de_l_ordre_de_mission() -> String:
	PillsScript.uses = {}
	var row := {"id": "poser", "texte": "Poser", "touche": "drop", "prio": 20, "voulue": false}
	var out := ""
	PillsScript.note_use("poser")
	PillsScript.note_use("poser")
	if not ListScript.listed(row):
		out = "après deux fois, « Poser » reste dans la liste en bas à droite"
	var known: Array = PillsScript.known()
	if out == "" and (known.size() != 1 or str(known[0]["texte"]) != "Poser" or str(known[0]["touche"]) == "?"):
		out = "le dos de l'ordre de mission : %s" % str(known)
	var c: Dictionary = OrderScript.content([{"texte": "Convaincre 5 habitants", "fait": false}], [], {}, {}, {}, [], known)
	if out == "" and (c.get("sait", []) as Array).size() != 1:
		out = "l'ordre de mission ne porte pas « Ce que je sais faire »"
	PillsScript.uses = {}
	return out


## Les postes posent leur pastille sur eux-mêmes : le vélo sur le vélo, pas à l'origine du monde où vit le gestionnaire
## (build 0.2.0 : « pour monter sur le vélo, l'interaction est dans un coin »).
func test_la_pastille_d_un_poste_est_sur_le_poste() -> String:
	var ui := Interface.new()
	tree.root.add_child(ui)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar p := {}\nfunc prompt_for(_pl) -> Dictionary:\n\treturn p\nfunc request(_a: String) -> void:\n\tpass\n"
	s.reload()
	var station: Node3D = s.new()
	station.set("p", {"texte": "Monter sur le vélo", "action": "monter:velo", "position": Vector3(3, 0, 2)})
	station.add_to_group("station")
	tree.root.add_child(station)
	var players := Node3D.new()
	tree.root.add_child(players)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	me.global_position = Vector3(2.5, 0, 1.5)
	await tree.process_frame
	var hands: Hands = me.get_node("Mains")
	hands._refresh_actions(props, props.carried_by(1))
	var out := "pas d'action « Monter »"
	for a in hands.actions:
		if a.id == "poste:monter:velo":
			var at := a.anchor.global_position if a.anchor != null else Vector3.INF
			out = "" if at.distance_to(Vector3(3, 0, 2)) < 0.01 else "pastille ancrée en %s" % str(at)
	for n: Node in [ui, station, players, props]:
		n.queue_free()
	await tree.process_frame
	return out
