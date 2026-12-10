class_name Chapter1Scenario
extends Node
## Partie scriptée du chapitre 1 à deux (ticket #178) : `--scenario=chapitre1`, lancée par
## `tools/godot.sh partie-chapitre1` (un hôte et un client sur le même ordinateur, en CI). Critère du palier C1 :
## « une partie à 2 se joue de la cinématique jusqu'au rond-point fini et inauguré, avec des quêtes secondaires faites
## en route et tout le village explorable ». Le script fait ce que feraient les joueurs, étape par étape :
##   1. glisser le projet dans trois boîtes aux lettres (le courrier les compte) ; le client va le remettre à Nadia et à Monique (vraie remise, par le réseau) ;
##   2. cinq quêtes secondaires (découvertes, puis leurs postes) : les habitants aidés soutiennent le projet ;
##   3. convoquer le conseil, poser le projet sur la table : le vote passe ;
##   4. les habitants qui soutiennent le projet donnent ; avec les récompenses des quêtes, le budget est réuni ;
##   5. le chantier : cônes, pelleteuse (conduite par l'agent, qui se déplace lui-même sur chaque rond), bordures,
##      rouleau, jardinières ;
##   6. le client traverse le ruban : inauguration, fin du chapitre.
## Avant de commencer, l'hôte vérifie que tout le village est accessible à pied (`unreachable_cells`).
## Chacun écrit QUETE_TEST et CHANTIER_TEST et vérifie ce qu'il voit : « CHAPITRE1 OK ».
## `--serie=DOSSIER` (hôte, avec écran) : une capture à chaque étape, pour l'auteur.

const TIMEOUT := 120.0
const SIDE_QUESTS := ["nids_de_poule", "tracteur_sylvie", "registre_perdu", "mariage_kevin", "cafe_jean_pierre", "chat_monique"]
## (six : Jean-Pierre, l'opposant, reste contre même aidé ; cinq habitants aidés font les cinq soutiens, ticket #286)
const PROJECT_TO := ["conseil_2", "conseil_1"]  ## Nadia et Monique : le client leur remet le projet
const CELL := 0.25  ## pas de la grille d'exploration (m)

var players: Node
var objects: Props
var quests: QuestEngine
var serie := ""
var _t := -1.0
var _done := {}
var _report_at := -1.0
var _shot_steps := {}
var _trip := 0  ## le trajet en cours (un nouveau annule le précédent)
var unreachable := -1  ## (hôte) cellules libres mais inaccessibles à pied


func _init() -> void:
	name = "ScenarioChapitre1"


func _physics_process(delta: float) -> void:
	var me := _me()
	var other := _other()
	if me == null or other == null:
		if _t > 0.0 and multiplayer.is_server():
			_t += delta
			if _report_at < 0.0 or _t > _report_at + 3.0:
				get_tree().quit()
		return
	if _t < 0.0:
		_t = 0.0
		Log.info("scenario", "Chapitre 1 : les deux joueurs sont là")
	_t += delta
	if not multiplayer.is_server() or _t < 1.0:
		return
	if Cutscenes.current() != null and Cutscenes.current().playing != "":
		return  # la cinématique d'ouverture se joue (en accéléré) : on commence après

	if _once("explorer"):
		unreachable = unreachable_cells(me)
		Log.info("scenario", "EXPLORATION_TEST %d cellule(s) libre(s) inaccessible(s)" % unreachable)
	if serie != "" and not _shot_steps.has(quests.step_index) and not quests.is_finished():
		_shot_steps[quests.step_index] = true
		_shot("%02d-%s" % [quests.step_index, quests.current_step().get("id", "")], 0.5)
	match str(quests.current_step().get("id", "")):
		"idee":
			if _once("tracts"):
				var village := get_tree().get_first_node_in_group("village") as Village
				var given := 0
				var posted := 0
				for p in objects.all():  # deux feuilles pour le client, trois dans les boîtes aux lettres (le courrier les compte)
					if p.doc_type != "projet_rond_point":
						continue
					if given < PROJECT_TO.size():
						objects.pick(other.peer_id, p.prop_id, false)
						given += 1
					elif posted < 3:
						p.teleport(Transform3D(Basis.IDENTITY, village.house_mailboxes[posted] + Vector3.UP * 0.03))
						posted += 1
				_rpc_give_project.rpc_id(other.peer_id)
		"soutien":
			if _once("quetes_secondaires"):
				_side_quests(me, other)
		"conseil":
			if _once("convoquer"):
				quests.notify("convocation_distribuee", other.peer_id)
				objects.spawn_document("projet_rond_point", Vector3(Council.TABLE.x, 0.8, Council.TABLE.y), {})
		"financer":
			if _once("dons"):
				for id: String in Relations.current().supporters():
					Relations.current().donate(id)
		"baliser":
			if _once("cones"):
				_place_all("cone")
		"creuser":
			if _once("pelleteuse"):
				_drive("pelleteuse", me, other)
		"bordures":
			if _once("bordures"):
				_place_all("bordure")
		"enrobe":
			if _once("rouleau"):
				_drive("rouleau", me, other)
		"centre":
			if _once("jardinieres"):
				_place_all("fleurs")
		"inauguration":
			if _once("ruban"):
				var c := Chantier.current()
				_rpc_visit.rpc_id(other.peer_id, [Vector2(c.center.x, c.center.y + Chantier.RIBBON_Z + 0.6),
					Vector2(c.center.x, c.center.y + Chantier.RIBBON_Z)], 0.6, "")
	if (quests.is_finished() or _t > TIMEOUT) and _once("rapport"):
		if serie != "":
			_shot("10-fin-du-chapitre", 1.0)
		_report_at = _t
		await get_tree().create_timer(1.5 if serie != "" else 0.3).timeout
		_rpc_report.rpc_id(other.peer_id)
		_report()
	if _report_at >= 0.0 and _t > _report_at + (4.0 if serie != "" else 2.0):
		get_tree().quit()


## Hôte : découvre les quêtes secondaires et fait leurs postes, chacun par le joueur qui en a le droit.
func _side_quests(me: Player, other: Player) -> void:
	var side := SideQuests.current()
	var spots := QuestSpots.current()
	for id: String in SIDE_QUESTS:
		side.discover(id)
	var turn := 0
	for round in 6:  # étape après étape : les postes ouverts
		await get_tree().create_timer(0.3).timeout
		for o: Dictionary in QuestSpots.open_spots(side.defs, side.discovered, side.states, side.used_spots):
			if not SIDE_QUESTS.has(o["quete"]):
				continue
			var role := str(o["poste"].get("role", ""))
			var peer := (me.peer_id if turn % 2 == 0 else other.peer_id) if role == "" \
				else (me.peer_id if Props.may(me.peer_id, role) else other.peer_id)
			turn += 1
			spots.act(peer, "%s:%s" % [o["quete"], o["poste"]["id"]])
		await _escorts(me, side)
		_side_lays(side)
	var finished := 0
	for id: String in SIDE_QUESTS:
		finished += 1 if bool((side.states.get(id, {}) as Dictionary).get("finie", false)) else 0
	Log.info("scenario", "Quêtes secondaires finies : %d/%d" % [finished, SIDE_QUESTS.size()])
	var rel := Relations.current()
	var minds := []
	for h: Dictionary in Residents.all():
		minds.append("%s %d %s" % [h["id"], rel.best_sympathy(str(h["id"])), rel.stance(str(h["id"]))])
	Log.info("scenario", "Avis sur le projet : " + ", ".join(minds))


## Hôte : une étape « poser » (l'échelle contre la maison, le chat rendu à Monique) : l'objet est posé là, comme un
## joueur l'y porte.
func _side_lays(side: SideQuests) -> void:
	for id: String in SIDE_QUESTS:
		var st: Dictionary = side.states.get(id, {})
		var steps: Array = (side.defs.get(id, {}) as Dictionary).get("etapes", [])
		var si := int(st.get("etape", -1))
		if st.get("finie", false) or si < 0 or si >= steps.size():
			continue
		for o: Dictionary in (steps[si] as Dictionary).get("objectifs", []):
			var c: Dictionary = o.get("condition", {})
			if str(c.get("type", "")) != "poser":
				continue
			for p in objects.all():
				if p.kind == str(c["objet"]) and not p.is_carried():
					p.last_carrier = _me().peer_id  # (comme s'il l'avait porté là)
					p.freeze = true
					p.global_position = Vector3(float(c["pres_de"][0]), 0.3, float(c["pres_de"][1]))
					Log.info("scenario", "%s posé pour « %s »" % [p.kind, id])
					break


## Hôte : une étape « accompagner » (ramener Sylvie à son tracteur) : le joueur de l'hôte marche jusqu'à la
## destination, quelques pas devant l'habitant, qui le suit (Schedules) ; 40 s au plus.
func _escorts(me: Player, side: SideQuests) -> void:
	var sch := Schedules.current()
	var village := get_tree().get_first_node_in_group("village") as Village
	if sch == null or village == null:
		return
	for id: String in SIDE_QUESTS:
		var st: Dictionary = side.states.get(id, {})
		var steps: Array = (side.defs.get(id, {}) as Dictionary).get("etapes", [])
		var si := int(st.get("etape", -1))
		if st.get("finie", false) or si < 0 or si >= steps.size():
			continue
		for o: Dictionary in (steps[si] as Dictionary).get("objectifs", []):
			var c: Dictionary = o.get("condition", {})
			if str(c.get("type", "")) != "accompagner":
				continue
			var who := str(c["habitant"])
			var dest := Vector3(float(c["destination"][0]), 0, float(c["destination"][1]))
			var npc := Schedules._npc_of(village, who)
			var until := _t + 40.0
			while npc != null and not sch.escort_arrived(who) and _t < until:
				var from := Vector3(npc.global_position.x, 0, npc.global_position.z)
				var ahead := (dest - from).limit_length(2.0)  # deux pas devant elle, vers la destination
				me.global_position = from + ahead + Vector3(0, 0.1, 0)
				await get_tree().create_timer(0.5).timeout
			Log.info("scenario", "%s accompagnée : %s" % [who, "arrivée" if sch.escort_arrived(who) else "pas arrivée"])


## Hôte : les objets livrés pour la phase en cours sont posés sur les emplacements (comme les joueurs les y portent).
func _place_all(kind: String) -> void:
	await get_tree().create_timer(0.4).timeout  # la livraison
	var c := Chantier.current()
	var slots: Array = c.spots(c.phase)
	var k := 0
	for p in objects.all():
		if p.kind == kind and k < slots.size():
			p.freeze = true
			p.global_position = Vector3(slots[k].x, 0.3, slots[k].y)
			k += 1
	Log.info("scenario", "%d × %s posés" % [k, kind])


## Hôte : l'agent technique monte dans l'engin et passe sur chaque emplacement de la phase (c'est lui qui se déplace :
## sa position arrive à l'hôte par le réseau si c'est le client).
func _drive(vehicle: String, me: Player, other: Player) -> void:
	var driver := me if Props.may(me.peer_id, "agent") else other
	var v := Vehicles.current()
	var spot: Vector3 = v.state[vehicle]["position"]
	if driver == me:
		me.global_position = spot
	if v.driven_by(driver.peer_id) != "":  # il descend de l'engin précédent (s'il y était encore)
		v.act(driver.peer_id, "descendre")
	v.act(driver.peer_id, "monter:" + vehicle)
	var c := Chantier.current()
	var stay := float(c.current_phase().get("duree", 1.0)) + 0.6
	Log.info("scenario", "Le joueur %d conduit %s" % [driver.peer_id, vehicle])
	if driver == me:
		_visit(c.spots(c.phase), stay, vehicle)
	else:
		_rpc_visit.rpc_id(driver.peer_id, c.spots(c.phase), stay, vehicle)


## Le joueur local passe par ces points (x, z), en restant `stay` s sur chacun, puis descend de l'engin. Un nouveau
## trajet annule le précédent (la phase suivante commence pendant qu'on finit la précédente).
func _visit(points: Array, stay: float, vehicle: String) -> void:
	_trip += 1
	var trip := _trip
	for pt: Vector2 in points:
		var me := _me()
		if me == null or trip != _trip:
			return
		me.global_position = Vector3(pt.x, 0.1, pt.y)
		await get_tree().create_timer(stay).timeout
	# avec un engin : un point pas compté (un habitant passait là et a poussé le joueur) est refait, deux fois au plus
	var c := Chantier.current()
	var phase := c.phase if c != null else -1
	for again in 2:
		if trip != _trip or vehicle == "" or c == null or c.phase != phase:
			break
		await get_tree().create_timer(stay).timeout  # (l'hôte reçoit la position un peu après)
		if c.phase != phase:
			break
		for i in points.size():
			var me := _me()
			if me == null or trip != _trip or c.phase != phase:
				break
			if not c.done.has(i):
				me.global_position = Vector3(points[i].x, 0.1, points[i].y)
				await get_tree().create_timer(stay).timeout
	if trip == _trip and vehicle != "" and Vehicles.current() != null \
			and Vehicles.current().driven_by(multiplayer.get_unique_id()) == vehicle:
		Log.info("scenario", "Trajet fini : le joueur descend de l'engin (%s)" % vehicle)
		Vehicles.current().request("descendre:" + vehicle)


@rpc("authority", "call_remote", "reliable")
func _rpc_visit(points: Array, stay: float, vehicle: String) -> void:
	_visit(points, stay, vehicle)


## Client : remettre le projet à Nadia et à Monique (par le réseau, comme en jeu).
@rpc("authority", "call_remote", "reliable")
func _rpc_give_project() -> void:
	var me := _me()
	for i in 50:  # les documents arrivent dans ses bras (par le réseau)
		await get_tree().create_timer(0.1).timeout
		if (objects.carried_by(me.peer_id)["pile"] as Array).size() >= PROJECT_TO.size():
			break
	var village := get_tree().get_first_node_in_group("village") as Village
	for role: String in PROJECT_TO:
		var npc: PersonModel = village.npcs.get(role, null)
		var stack: Array[Prop] = objects.carried_by(me.peer_id)["pile"]
		if npc == null or stack.is_empty():
			Log.warn("scenario", "Le client n'a plus de projet à remettre (%s)" % role)
			return
		var before := stack.size()
		for attempt in 4:  # (l'hôte refuse si, chez lui, le joueur n'est pas encore près de l'habitant, ou s'il a bougé :
			# on revient près de lui et on recommence, comme un joueur ; CI du 10/12, la remise à Monique perdue)
			me.global_position = npc.global_position + npc.global_basis.z * 1.0
			await get_tree().create_timer(0.5).timeout  # l'hôte voit le joueur arriver
			var pile: Array[Prop] = objects.carried_by(me.peer_id)["pile"]
			if pile.size() < before:
				break
			quests.request_give(pile.back().prop_id, village.all_npcs.find(npc))
			for w in 20:  # la remise revient par le réseau : la pile diminue
				await get_tree().create_timer(0.1).timeout
				if (objects.carried_by(me.peer_id)["pile"] as Array).size() < before:
					break
			if (objects.carried_by(me.peer_id)["pile"] as Array).size() < before:
				break
			Log.info("scenario", "Remise à %s pas encore vue par l'hôte : le client recommence" % role)
	Log.info("scenario", "Le client a remis le projet à Nadia et à Monique")


## Client : écrire son rapport et partir.
@rpc("authority", "call_remote", "reliable")
func _rpc_report() -> void:
	await get_tree().create_timer(0.5).timeout
	_report()
	get_tree().quit()


func _report() -> void:
	var c := Chantier.current()
	Log.info("test", "QUETE_TEST %s %d %s" % [quests.quest_id, quests.step_index, ",".join(quests.done)])
	Log.info("test", "CHANTIER_TEST %d %s %s" % [c.phase, c.inaugurated, c.fountain])
	var ok := quests.quest_id == "rond_point" and quests.is_finished() and c.finished() and c.inaugurated
	if multiplayer.is_server():
		var side := SideQuests.current()
		var finished := 0
		for id: String in SIDE_QUESTS:
			finished += 1 if bool((side.states.get(id, {}) as Dictionary).get("finie", false)) else 0
		ok = ok and finished >= 3 and unreachable == 0
		if unreachable != 0:
			Log.warn("scenario", "Des zones du village sont inaccessibles : %d cellule(s)" % unreachable)
	if not quests.is_finished():
		Log.warn("scenario", "La quête n'est pas finie (étape %d : %s)" % [quests.step_index, quests.current_step().get("id", "")])
	Log.info("scenario", "CHAPITRE1 OK" if ok else "CHAPITRE1 ÉCHEC")


# ---------------------------------------------------------------- tout le village est-il accessible ?

## Hôte : une grille de cellules de 25 cm sur tout le village ; une cellule est libre si un joueur y tient debout
## (aucun décor fixe entre 35 cm et 1,35 m : les marches et les trottoirs se franchissent ; les habitants immobiles
## ne comptent pas, ce ne sont pas des murs). On part de la place et on
## avance de cellule libre en cellule libre : celles qu'on n'atteint jamais sont des zones inaccessibles (enclos sans
## ouverture). Renvoie leur nombre (et en écrit quelques-unes dans le journal).
func unreachable_cells(from: Node3D) -> int:
	var space := from.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	# une sonde de 30 cm tous les 25 cm : tout passage d'au moins 55 cm (un joueur : 54 cm) est trouvé
	shape.size = Vector3(0.3, 1.0, 0.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collide_with_areas = false
	var r := int((Village.GROUND_RADIUS - 1.0) / CELL)
	var free := {}
	for i in range(-r, r + 1):
		for j in range(-r, r + 1):
			if Vector2(i, j).length() * CELL > Village.GROUND_RADIUS - 1.0:
				continue
			q.transform = Transform3D(Basis(), Vector3(i * CELL, 0.85, j * CELL))
			var blocked := false
			for hit: Dictionary in space.intersect_shape(q, 8):
				if hit["collider"] is StaticBody3D and not (hit["collider"] as Node).is_in_group("obstacle_pnj"):
					blocked = true
					break
			if not blocked:
				free[Vector2i(i, j)] = true
	var start := Vector2i(roundi(from.global_position.x / CELL), roundi(from.global_position.z / CELL))
	if not free.has(start):
		for k: Vector2i in free:  # la cellule libre la plus proche du joueur
			if start == Vector2i(roundi(from.global_position.x / CELL), roundi(from.global_position.z / CELL)) \
					or Vector2(k).distance_to(Vector2(from.global_position.x, from.global_position.z) / CELL) \
					< Vector2(start).distance_to(Vector2(from.global_position.x, from.global_position.z) / CELL):
				start = k
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if free.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	var lost := []
	for k: Vector2i in free:
		if not seen.has(k):
			lost.append(k)
	for k: Vector2i in lost.slice(0, 12):
		Log.info("scenario", "Inaccessible : (%.1f ; %.1f)" % [k.x * CELL, k.y * CELL])
	if not lost.is_empty():  # la carte autour de la première zone : # obstacle, . atteint, X inaccessible
		var c0: Vector2i = lost[0]
		for j in range(c0.y - 10, c0.y + 11):
			var row := ""
			for i in range(c0.x - 16, c0.x + 17):
				var k := Vector2i(i, j)
				row += "X" if free.has(k) and not seen.has(k) else ("." if seen.has(k) else "#")
			Log.info("scenario", "Carte z=%5.2f %s" % [j * CELL, row])
	Log.info("scenario", "Exploration : %d cellules libres, %d atteintes" % [free.size(), seen.size()])
	return lost.size()


# ---------------------------------------------------------------- outils

func _shot(shot: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	var path := serie.path_join(shot + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	Log.info("scenario", "Capture : " + path)


func _once(step: String) -> bool:
	if _done.has(step):
		return false
	_done[step] = true
	return true


func _me() -> Player:
	for p in players.get_children():
		if p is Player and (p as Player).is_local():
			return p
	return null


func _other() -> Player:
	for p in players.get_children():
		if p is Player and not (p as Player).is_local():
			return p
	return null
