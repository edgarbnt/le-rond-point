extends RefCounted
## Une action à la fois (ticket #364, docs/systemes/17-clarte.md, partie 2) : une seule cible, deux pastilles au plus ;
## les gestes sur ce qu'on porte, une fois appris, ne s'affichent plus et restent au dos de l'ordre de mission ; chaque
## poste pose sa pastille sur lui-même, pas à l'origine du monde.

const InteractionsScript := preload("res://scripts/interaction/interactions.gd")
const ActionScript := preload("res://scripts/interaction/interaction_action.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const PillsScript := preload("res://scripts/ui/key_pills.gd")
const OrderScript := preload("res://scripts/ui/mission_order.gd")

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


## Le joueur a un document en main, Gérard devant lui, une chaise et une feuille à côté : il ne voit que ce qu'il peut
## faire à Gérard (donner, et parler en second), plus ce qu'il porte. Pas la chaise, pas la feuille.
func test_une_seule_cible_et_deux_actions_au_plus() -> String:
	var gerard := _at(0, 1)
	var chair := _at(1.2, 0.5)
	var sheet := _at(-1, 0.8)
	var c: Array[InteractionAction] = [_a("donner", "interact", 70, gerard), _a("parler", "use", 60, gerard),
		_a("examiner", "examine", 10, gerard), _a("s_asseoir", "interact", 50, chair), _a("prendre", "interact", 65, sheet),
		_a("poser", "drop", 20), _a("lire", "examine", 40)]
	var f: Dictionary = InteractionsScript.focus(c, Vector3(0, 0, 0.6))
	var ids := _ids(f["actions"])
	for n: Node in [gerard, chair, sheet]:
		n.free()
	if ids != ["donner", "parler", "poser", "lire"]:
		return "attendu : donner, parler (Gérard), puis ce qu'on porte ; vu : %s" % str(ids)
	return ""


## La cible ne clignote pas : entre deux choses presque à même distance, on garde celle d'avant ; on ne change que pour
## une nettement plus proche.
func test_la_cible_ne_clignote_pas() -> String:
	var left := _at(-0.5, 1)
	var right := _at(0.45, 1)
	var c: Array[InteractionAction] = [_a("prendre", "interact", 65, left), _a("parler", "interact", 65, right)]
	var first: Dictionary = InteractionsScript.focus(c, Vector3(0, 0, 0.6))
	var kept: Dictionary = InteractionsScript.focus(c, Vector3(-0.1, 0, 0.6), right)
	var moved: Dictionary = InteractionsScript.focus(c, Vector3(-0.9, 0, 0.9), right)
	var out := ""
	if first["cible"] != right:
		out = "d'abord la plus proche (à droite)"
	elif kept["cible"] != right:
		out = "un pas de côté : on garde la cible d'avant"
	elif moved["cible"] != left:
		out = "nettement plus près de l'autre : on change"
	left.free()
	right.free()
	return out


## Pendant la visée, ou tenant une charge à deux, l'action sur soi reste : elle ne fait pas concurrence aux cibles.
func test_ce_qu_on_fait_sur_soi_reste() -> String:
	var sheet := _at(0, 0.6)
	var lacher := _a("poste:lacher:banc", "interact", 80)
	var c: Array[InteractionAction] = [lacher, _a("prendre", "interact", 65, sheet)]
	var f: Dictionary = InteractionsScript.focus(c, Vector3(0, 0, 0.6))
	sheet.free()
	return "" if (f["actions"] as Array).has(lacher) else "« Lâcher » a disparu : %s" % str(_ids(f["actions"]))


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


## Les gestes sur ce qu'on porte : deux fois avec leur pastille, puis plus jamais ; ils restent écrits au dos de
## l'ordre de mission, « Ce que je sais faire », avec leur touche.
func test_les_gestes_appris_passent_au_dos_de_l_ordre_de_mission() -> String:
	PillsScript.uses = {}
	var row := {"id": "poser", "texte": "Poser", "touche": "drop", "prio": 20}
	var out := ""
	if not PillsScript.wanted(row):
		out = "au début, la pastille « Poser » se montre"
	PillsScript.note_use("poser")
	PillsScript.note_use("poser")
	if out == "" and PillsScript.wanted(row):
		out = "après deux fois, « Poser » ne s'affiche plus"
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


## La cible d'avant a disparu (une feuille froissée, un document glissé) : pas d'erreur, une nouvelle cible
## (essai du chapitre en CI, PR #371 : « argument 3 (previously freed) »).
func test_la_cible_d_avant_a_disparu() -> String:
	var gone := _at(0, 1)
	var other := _at(1, 1)
	gone.free()
	var c: Array[InteractionAction] = [_a("prendre", "interact", 65, other)]
	var f: Dictionary = InteractionsScript.focus(c, Vector3(0, 0, 0.6), gone)
	other.free()
	return "" if (f["actions"] as Array).size() == 1 else "la nouvelle cible n'est pas prise : %s" % str(_ids(f["actions"]))


## Debout sur le rouleau (son siège est sous le joueur), un cône juste devant : « Conduire le rouleau » reste proposé
## (il passe avant « Prendre ») ; une chose sous ses pieds compte autant qu'une chose devant (PR #371, essai du
## chapitre bloqué 600 s à l'étape « enrobe »).
func test_ce_qu_on_a_sous_les_pieds_compte_aussi() -> String:
	var roller := _at(0, 0)
	var cone := _at(0, 0.6)
	var drive := _a("poste:monter:rouleau", "interact", 80)
	drive.anchor = roller
	var c: Array[InteractionAction] = [drive, _a("prendre", "interact", 65, cone)]
	var f: Dictionary = InteractionsScript.focus(c, Vector3(0, 0, 0.6), null, Vector3.ZERO)
	roller.free()
	cone.free()
	return "" if _ids(f["actions"]).has("poste:monter:rouleau") else "on ne voit que : %s" % str(_ids(f["actions"]))


## Debout contre la pelleteuse, un cône à ses pieds et déjà visé : l'engin se vise depuis son bord, il l'emporte
## (essai du chapitre, PR #371 : bloqué 600 s à « creuser », la liste ne montrait que « Prendre le cône »).
func test_un_engin_se_vise_depuis_son_bord() -> String:
	var digger := _at(11.4, 1.0)
	var cone := _at(11.6, 1.4)
	var drive := _a("poste:monter:pelleteuse", "interact", 80)
	drive.anchor = digger
	drive.radius = 1.3
	var c: Array[InteractionAction] = [drive, _a("prendre", "interact", 65, cone)]
	var from := Vector3(11.5, 0, 1.0)
	var f: Dictionary = InteractionsScript.focus(c, from + Vector3(0.3, 0, 0.5), cone, from)
	var ok := _ids(f["actions"]).has("poste:monter:pelleteuse")
	# Loin de l'engin (3 m de son bord), le cône devant soi reste la cible.
	var from2 := Vector3(11.6, 0, 5.8)
	cone.position = Vector3(11.6, 0, 5.3)
	var f3: Dictionary = InteractionsScript.focus(c, Vector3(11.6, 0, 5.2), null, from2)
	digger.free()
	cone.free()
	if not ok:
		return "contre l'engin, on ne voit que : %s" % str(_ids(f["actions"]))
	if not _ids(f3["actions"]).has("prendre"):
		return "le cône juste devant soi, loin de l'engin, n'est plus visé : %s" % str(_ids(f3["actions"]))
	return ""
