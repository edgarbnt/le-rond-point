extends RefCounted
## Le trafic et son comptage (ticket #106).

const TrafficScript := preload("res://scripts/world/traffic_count.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const RosterScript := preload("res://scripts/core/roster.gd")

const Essai := preload("res://tests/quetes_essai.gd")

var tree: SceneTree


func test_le_tracteur_passe_regulierement_au_meme_endroit_partout() -> String:
	var a: Dictionary = TrafficScript.tractor_at(3.0)
	var b: Dictionary = TrafficScript.tractor_at(3.0 + TrafficScript.PERIOD)
	if not is_equal_approx(float(a["x"]), float(b["x"])) or int(b["passage"]) != int(a["passage"]) + 1:
		return "un tracteur toutes les %.0f s, au même endroit à la même heure" % TrafficScript.PERIOD
	var gone: Dictionary = TrafficScript.tractor_at(TrafficScript.CROSSING + 1.0)
	return "" if not gone["visible"] else "entre deux tracteurs, la route est vide"


func test_le_tuyau_se_decroche_au_premier_tracteur_et_l_agent_compte() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	var roster: Node = RosterScript.new()
	world.add_child(roster)
	roster.add_member(1, 0)  # maire (+ adjoint)
	roster.add_member(2, 1)  # secrétaire (+ agent)
	roster.start()
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start_data("comptage", Essai.charger("comptage"))
	var traffic: Node3D = TrafficScript.new()
	world.add_child(traffic)
	await tree.process_frame
	var hose: Prop = props.find("tuyau_1")
	var msg := ""
	if hose == null:
		msg = "la quête pose le tuyau compteur"
	else:
		hose.hold_by(2, -1)  # l'agent le porte…
		hose.release_at(Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.06, 3.0)))  # … et le pose en travers de la RD 12
		if not TrafficScript.across_road(hose):
			msg = "posé dans ce sens, le tuyau est en travers de la route"
	if msg == "":
		state.hour = 0.0  # le tracteur part de loin…
		for i in 40:
			state.hour += 0.25 / 35.0  # … et roule jusqu'au tuyau
			await tree.process_frame
		if not quests.done.has("tuyau"):
			msg = "le premier tracteur décroche le tuyau (quête : %s)" % [quests.done]
	if msg == "":
		traffic.act(1, "clicker")  # le maire n'est pas l'agent
		traffic.act(2, "clicker")
		traffic._finish_counts(99)
		var held: Array[Prop] = props.carried_by(2)["pile"]
		if held.is_empty() or held.back().doc_type != "comptage_trafic" or held.back().boxes["resultat"]["valeur"] != TrafficScript.RESULT:
			msg = "au clicker, l'agent obtient le comptage (« %s »)" % TrafficScript.RESULT
		elif not (props.carried_by(1)["pile"] as Array).is_empty():
			msg = "le clicker, c'est le travail de l'agent"
	if msg == "":
		traffic.act(1, "imprimer")
		traffic.act(2, "imprimer")
		var printed: Array = props.all().filter(func(p: Prop) -> bool: return p.doc_type == "plan_situation")
		if printed.size() != 1 or printed[0].carrier != 2:
			msg = "seule la secrétaire générale imprime le plan de situation (%d)" % printed.size()
	world.queue_free()
	await tree.process_frame
	return msg


## Ticket #235 : le tracteur ne traverse pas les joueurs : il les renverse sur le bas-côté.
func test_le_tracteur_renverse_au_lieu_de_traverser() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var p := Player.new()
	p.name = "1"
	p.peer_id = 1
	world.add_child(p)
	var traffic: Node3D = TrafficScript.new()
	world.add_child(traffic)
	await tree.process_frame
	p.global_position = Vector3(2.0, 0, TrafficScript.ROAD_Z + 0.2)
	traffic._push_local_player(2.0)
	var msg := ""
	if not p.is_down():
		msg = "le joueur sur le passage du tracteur est renversé"
	elif absf(p.global_position.z - TrafficScript.ROAD_Z) < TrafficScript.TRACTOR_HALF.y:
		msg = "il est poussé hors du chemin du tracteur"
	world.queue_free()
	await tree.process_frame
	return msg


## Ticket #395 : arrêté devant quelqu'un, le tracteur est un obstacle : on bute contre lui sans tomber ; il donne son
## emprise à la grille des chemins (on le contourne).
func test_le_tracteur_arrete_ecarte_sans_renverser() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var p := Player.new()
	p.name = "1"
	p.peer_id = 1
	world.add_child(p)
	var traffic: Node3D = TrafficScript.new()
	world.add_child(traffic)
	await tree.process_frame
	traffic.lane.stopped = 0  # (il attend devant quelqu'un)
	p.global_position = Vector3(2.0, 0, TrafficScript.ROAD_Z + 0.2)
	traffic._push_local_player(2.0)
	var msg := ""
	if p.is_down():
		msg = "contre un tracteur arrêté, on ne tombe pas"
	elif absf(p.global_position.z - TrafficScript.ROAD_Z) < TrafficScript.TRACTOR_HALF.y:
		msg = "il est écarté du tracteur"
	elif not traffic.is_in_group(NavGrid.GROUP_MOBILE):
		msg = "le tracteur est un obstacle mobile de la grille des chemins"
	else:
		traffic.tractor.visible = true
		traffic.tractor.position.x = 2.0
		var fp: Array = traffic.nav_footprints()
		if fp.size() != 1 or absf((fp[0][0] as Transform3D).origin.x - 2.0) > 0.01:
			msg = "son emprise suit le tracteur : %s" % [fp]
		traffic.tractor.visible = false
		if msg == "" and not traffic.nav_footprints().is_empty():
			msg = "sans tracteur sur la route, pas d'emprise"
	world.queue_free()
	await tree.process_frame
	return msg
