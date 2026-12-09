extends RefCounted
## Les bêtises en chaîne (ticket #299, docs/systemes/12-personnages-vivants.md) : une bêtise a toujours une suite
## drôle, jamais un « Game over ». Un test par ligne de la table (data/betises.json).

const MischiefScript := preload("res://scripts/world/mischief.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const StampsScript := preload("res://scripts/objects/stamps.gd")
const PM := preload("res://scripts/world/person_model.gd")

var tree: SceneTree
const DT := 1.0 / 60.0


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var v: Node3D = VillageScript.new()
	world.add_child(v)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var m: Node = MischiefScript.new()
	m.set_process(false)  # (le test fait avancer le temps à pas fixe)
	world.add_child(m)
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	return {"world": world, "village": v, "props": props, "players": players, "m": m, "me": me}


## Avance de `seconds` à pas fixe ; s'arrête dès que `until` est vrai. Renvoie le temps passé.
func _run(s: Dictionary, seconds: float, until := Callable()) -> float:
	var t := 0.0
	while t < seconds:
		await tree.physics_frame
		s["m"]._process(DT)
		t += DT
		if until.is_valid() and until.call():
			break
	return t


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


## Un habitant qui reste à sa place, avec de la place libre autour de lui (un bon terrain d'essai).
func _still_npc(s: Dictionary) -> int:
	var v: Village = s["village"]
	var nav: NavGrid = s["m"]._grid()
	for i in v.all_npcs.size():
		var npc := v.all_npcs[i]
		if str(npc.get_meta("habitant", "")) == "" or not s["m"].is_available(i):
			continue
		var ok := true
		for d: Vector3 in [Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5), Vector3(2.5, 0, 0)]:
			if not nav.is_free(npc.global_position + d):
				ok = false
		if ok:
			return i
	return -1


## Un endroit dégagé du village (3 m alentour sans rien) où mener l'habitant d'essai.
func _open_spot(s: Dictionary) -> Vector3:
	var nav: NavGrid = s["m"]._grid()
	for x in range(-20, 21):
		for z in range(-20, 21):
			var c := Vector3(x, 0, z)
			var ok := true
			for dx in range(-6, 7):
				for dz in range(-6, 7):
					if ok and not nav.is_free(c + Vector3(dx, 0, dz) * 0.5):
						ok = false
			if ok:
				return c
	return Vector3.INF


## L'habitant d'essai, mené à un endroit dégagé ; -1 s'il n'y en a pas.
func _test_npc(s: Dictionary) -> int:
	var index := _still_npc(s)
	var spot := _open_spot(s)
	if index < 0 or spot == Vector3.INF:
		return -1
	var npc: PersonModel = s["village"].all_npcs[index]
	npc.global_position = spot
	var body: Variant = (npc.get_meta("obstacle") if npc.has_meta("obstacle") else null)
	if body is Node3D:
		(body as Node3D).global_position = spot + Vector3.UP * PM.HEIGHT / 2.0
	return index


func test_la_table_des_reactions_est_saine() -> String:
	for event_name: String in ["dossier_jete", "habitant_bouscule", "chaise_lancee", "tampon_copain", "pardon"]:
		if MischiefScript.reaction(event_name).is_empty():
			return "la table doit décrire la réaction « %s »" % event_name
	for event_name: String in ["dossier_jete", "habitant_bouscule", "chaise_lancee", "pardon"]:
		var r: Dictionary = MischiefScript.reaction(event_name)
		for key: String in ["replique", "replique_abandon"]:
			if r.has(key) and not FileAccess.get_file_as_string("res://data/dialogues.json").contains('"%s"' % r[key]):
				return "réplique « %s » absente de data/dialogues.json" % r[key]
	var geste := str(MischiefScript.value("habitant_bouscule", "geste", ""))
	if not PM.GESTURES.has(geste):
		return "geste « %s » inconnu" % geste
	for face: String in [str(MischiefScript.value("chaise_lancee", "visage", "")), str(MischiefScript.value("dossier_jete", "visage", ""))]:
		if FaceReactions.sequence(face).is_empty():
			return "visage « %s » absent de data/visages.json" % face
	return ""


func test_le_tampon_reste_jusqu_au_soir() -> String:
	if MischiefScript.mark_gone(10, 9.0, 10, 18.5, 19.0):
		return "tamponné le matin, la marque reste l'après-midi"
	if not MischiefScript.mark_gone(10, 9.0, 10, 19.0, 19.0):
		return "le soir venu, elle s'efface"
	if MischiefScript.mark_gone(10, 20.0, 10, 23.0, 19.0) or MischiefScript.mark_gone(10, 20.0, 11, 12.0, 19.0):
		return "tamponné le soir, elle reste jusqu'au soir suivant"
	if not MischiefScript.mark_gone(10, 20.0, 11, 19.5, 19.0) or not MischiefScript.mark_gone(10, 9.0, 12, 8.0, 19.0):
		return "elle finit par s'effacer"
	return ""


func test_s_ecarter_choisit_un_cote_libre_loin_du_joueur() -> String:
	var free_all := func(_p: Vector3) -> bool: return true
	var spot: Vector3 = MischiefScript.step_aside(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0.3, 0, 0.8), 0.7, free_all)
	if spot.x > -0.3 or absf(spot.length() - 0.7) > 0.01:
		return "il s'écarte du côté opposé au joueur (%s)" % spot
	var left_only := func(p: Vector3) -> bool: return p.x > 0.3
	spot = MischiefScript.step_aside(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0.3, 0, 0.8), 0.7, left_only)
	if spot.x < 0.3:
		return "si un côté est pris, il prend l'autre (%s)" % spot
	var none := func(_p: Vector3) -> bool: return false
	return "" if MischiefScript.step_aside(Vector3.ZERO, Vector3.FORWARD, Vector3.BACK, 0.7, none) == Vector3.INF \
		else "sans place libre, il reste là"


## Ligne 1 : un dossier jeté par terre ; un habitant le ramasse et vient le rendre en râlant, puis retourne à sa place.
func test_un_dossier_jete_est_ramasse_et_rendu() -> String:
	var s := _scene()
	await tree.process_frame
	var v: Village = s["village"]
	var m: Mischief = s["m"]
	var props: Props = s["props"]
	var me: Player = s["me"]
	var index := _test_npc(s)
	if index < 0:
		var info := []
		for i in v.all_npcs.size():
			var n := v.all_npcs[i]
			info.append("%s:%s:%s:%s" % [n.get_meta("habitant", "?"), n.has_meta("obstacle"), s["m"].is_available(i), n.global_position])
		await _free(s)
		return "pas d'habitant avec de la place autour de lui pour l'essai " + ", ".join(info)
	var npc := v.all_npcs[index]
	var home := npc.global_position
	props.add_child(PropsScript.make_prop({"id": "dossier", "type": "chemise", "position": [home.x + 1.5, 0.05, home.z]}))
	me.global_position = home + Vector3(2.5, 0.05, 0)
	await _run(s, 0.3)
	var doc := props.find("dossier")
	doc.thrown_by = 0
	m._on_thrown(1, "dossier")
	var msg := ""
	await _run(s, 4.0, func() -> bool: return doc.npc_holder == npc)
	if doc.npc_holder != npc:
		msg = "l'habitant le plus proche doit venir ramasser le dossier jeté (course : %s ; courses %s ; suivis %s ; dossier %s, habitant %s)" % [
			str(m.courses.get(index, {}).get("etape", "aucune")), m.courses.keys(), m._watch, doc.global_position, home]
	elif npc.hold != 1:
		msg = "il doit le tenir à la main"
	if msg == "":
		await _run(s, 8.0, func() -> bool: return (props.carried_by(1)["pile"] as Array).has(doc))
		if not (props.carried_by(1)["pile"] as Array).has(doc):
			msg = "il doit le rendre au joueur qui l'a lancé, dans ses mains"
		elif npc.global_position.distance_to(me.global_position) > 1.6:
			msg = "il le rend de près (%.1f m)" % npc.global_position.distance_to(me.global_position)
		elif not npc.reactions.event in ["dossier_jete", "papiers_jetes"]:
			msg = "il râle en le rendant (visage : %s)" % npc.reactions.event
	if msg == "":
		await _run(s, 12.0, func() -> bool: return not npc.has_meta("course"))
		if npc.has_meta("course"):
			msg = "il doit retourner à sa place"
		elif Vector2(npc.global_position.x - home.x, npc.global_position.z - home.z).length() > 0.2:
			msg = "il doit être revenu à sa place (%.2f m)" % Vector2(npc.global_position.x - home.x, npc.global_position.z - home.z).length()
		elif npc.has_meta("obstacle"):
			var body: Node3D = npc.get_meta("obstacle")
			if Vector2(body.global_position.x - home.x, body.global_position.z - home.z).length() > 0.2:
				msg = "son obstacle doit revenir avec lui (pas de mur invisible)"
	await _free(s)
	return msg


## Ligne 2 : un habitant bousculé tombe, se relève, s'époussette et le dit ; il s'en souvient.
func test_un_habitant_bouscule_s_epoussette() -> String:
	var s := _scene()
	await tree.process_frame
	var v: Village = s["village"]
	var npc := v.all_npcs[0]
	v.npc_bumped(0, Vector3(1, 0, 0))
	var msg := ""
	if not npc.is_tumbling():
		msg = "il doit tomber"
	else:
		await _run(s, Bump.DOWN_TIME + 1.2, func() -> bool: return npc.gesture == "epousseter")
		if npc.gesture != "epousseter":
			msg = "relevé, il doit s'épousseter (chute %.2f, après « %s », geste « %s »)" % [npc.tumble_time, npc.after_tumble, npc.gesture]
		elif npc.is_tumbling():
			msg = "il s'époussette une fois relevé, pas par terre"
	await _free(s)
	return msg


## Ligne 3 : une chaise lancée renverse ce qu'elle touche (un habitant, la pile d'un bureau) ; la secrétaire soupire.
func test_une_chaise_lancee_renverse_et_la_secretaire_soupire() -> String:
	var s := _scene()
	await tree.process_frame
	var v: Village = s["village"]
	var m: Mischief = s["m"]
	var props: Props = s["props"]
	var secretary: PersonModel = v.npcs.get("secretaire")
	if secretary == null:
		await _free(s)
		return "le village doit avoir sa secrétaire"
	var at := Vector3(60, 0, 60)  # (un bureau d'essai, loin du village : rien d'autre autour)
	var desk := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.55, 0.7)
	var col := CollisionShape3D.new()
	col.shape = shape
	desk.add_child(col)
	s["world"].add_child(desk)
	desk.global_position = Vector3(at.x, 0.275, at.z)
	var ground := StaticBody3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(10, 1, 10)
	var gc := CollisionShape3D.new()
	gc.shape = gs
	ground.add_child(gc)
	s["world"].add_child(ground)
	ground.global_position = Vector3(at.x, -0.5, at.z)
	props.add_child(PropsScript.make_prop({"id": "pile", "type": "chemise", "position": [at.x, 0.6, at.z]}))
	props.add_child(PropsScript.make_prop({"id": "chaise", "type": "chaise", "position": [at.x - 0.8, 0.26, at.z]}))
	await _run(s, 0.5)
	var pile := props.find("pile")
	var chair := props.find("chaise")
	chair.global_position = Vector3(at.x - 0.8, chair.global_position.y, at.z)
	chair.linear_velocity = Vector3(4, 0, 0)
	m._on_chair_crash(chair, desk, 4.0)
	var msg := ""
	if pile.linear_velocity.y < 1.0:
		msg = "la pile posée sur le bureau doit se renverser"
	await _run(s, 2.0)
	if msg == "" and pile.global_position.y > 0.45:
		msg = "la pile doit finir par terre (y = %.2f)" % pile.global_position.y
	# la secrétaire n'est pas loin (chaise devant son bureau) : elle soupire
	m._sigh_at = -INF
	var sighed: bool = m.sigh(secretary.global_position + Vector3(0, 0, 2))
	await _run(s, 1.0)
	if msg == "" and (not sighed or secretary.reactions.event != "soupir"):
		msg = "la secrétaire doit soupirer (%s)" % secretary.reactions.event
	if msg == "" and m.sigh(secretary.global_position):
		msg = "elle ne soupire pas à chaque chaise (une fois de temps en temps)"
	# une chaise lancée dans un habitant le renverse
	var index := 1 if v.all_npcs[0] == secretary else 0
	var body: Node = (v.all_npcs[index].get_meta("obstacle") if v.all_npcs[index].has_meta("obstacle") else null)
	if body == null:
		for c in v.all_npcs[index].get_children():
			if c.has_meta("pnj"):
				body = c
	if msg == "" and body == null:
		msg = "le corps d'un habitant doit dire qui il est (méta « pnj »)"
	if msg == "":
		m._on_chair_crash(chair, body, 4.0)
		if not v.all_npcs[index].is_tumbling():
			msg = "une chaise lancée dans un habitant le renverse"
	await _free(s)
	return msg


## Ligne 4 : un tampon sur un copain ; la marque est sur son front, y reste l'après-midi, s'efface le soir.
func test_un_copain_tamponne_le_reste_jusqu_au_soir() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	state.date = "2026-03-14"
	state.hour = 10.0
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var stamps: Stamps = StampsScript.new()
	world.add_child(stamps)
	stamps.players_root = players
	for peer in [1, 2]:
		var p := Player.new()
		p.name = str(peer)
		p.peer_id = peer
		players.add_child(p)
	props.add_child(PropsScript.make_prop({"id": "tampon", "type": "tampon", "tampon": "vu", "position": [5, 0.1, 0]}))
	await tree.process_frame
	props.pick(1, "tampon", false)
	var other: Player = players.get_node("2")
	stamps.stamp(1, {"kind": "joueur", "id": "2", "pos": Vector3(0, 0.6, 0.17), "normal": Vector3.BACK})
	var msg := ""
	var mark: StampMark = stamps.marks.back() if not stamps.marks.is_empty() else null
	if mark == null or mark.get_parent() != other.model.forehead_anchor():
		msg = "la marque doit être sur son front"
	else:
		state.hour = 18.5
		for i in 40:
			await tree.process_frame
			stamps._process(0.6)
		if not is_instance_valid(mark) or stamps.marks_on(other.model) != 1:
			msg = "l'après-midi, il a toujours le tampon sur le front"
		else:
			state.hour = 19.2
			stamps._process(0.6)
			for i in 90:
				await tree.process_frame
			if is_instance_valid(mark):
				msg = "le soir venu, la marque doit s'effacer"
	world.queue_free()
	await tree.process_frame
	return msg


## En coop, un client qui vient d'arriver n'a pas encore la date de la partie quand un copain le tamponne : la marque
## est datée par l'hôte et ne s'efface pas quand la vraie date arrive (vu en CI, ticket #332).
func test_la_marque_d_un_client_tient_quand_la_date_arrive() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	state.date = "2026-03-14"  # (la date par défaut : celle de la partie n'est pas encore arrivée)
	state.hour = 8.5
	var players := Node3D.new()
	world.add_child(players)
	var stamps: Stamps = StampsScript.new()
	world.add_child(stamps)
	stamps.players_root = players
	var p := Player.new()
	p.name = "2"
	p.peer_id = 2
	players.add_child(p)
	await tree.process_frame
	var host_day := Mischief.day_number("2026-09-14")
	stamps._rpc_mark(1, "joueur", "2", PersonModel.FOREHEAD, Vector3.BACK, "VU", Color.RED, 0.0, host_day, 8.5)
	state.date = "2026-09-14"  # la date de la partie arrive
	state.hour = 8.6
	stamps._process(0.6)
	for i in 30:
		await tree.process_frame
	var msg := "" if stamps.marks_on(p.model) == 1 else "la marque s'efface dès que la date de la partie arrive"
	world.queue_free()
	await tree.process_frame
	return msg


## « Pardon ! » : on pousse contre un habitant qui reste à sa place ; il s'écarte en le disant, on passe, il revient.
func test_il_s_ecarte_en_disant_pardon() -> String:
	var s := _scene()
	await tree.process_frame
	var v: Village = s["village"]
	var m: Mischief = s["m"]
	var me: Player = s["me"]
	var index := _test_npc(s)
	if index < 0:
		await _free(s)
		return "pas d'habitant avec de la place autour de lui pour l'essai"
	var npc := v.all_npcs[index]
	var home := npc.global_position
	# coincé entre un mur (à sa gauche) et lui : on ne peut pas glisser autour (la table du conseil, essai du 04/12)
	var wall := StaticBody3D.new()
	var ws := BoxShape3D.new()
	ws.size = Vector3(0.2, 2.0, 2.4)
	var wc := CollisionShape3D.new()
	wc.shape = ws
	wall.add_child(wc)
	v.add_child(wall)
	wall.global_position = home + Vector3(-0.5, 1.0, 1.0)
	m._nav = null  # (la grille des chemins compte le mur)
	me.global_position = home + Vector3(-0.12, 0.05, 0.9)
	await _run(s, 0.2)
	me.forced_input = Vector2(0, 1)  # vers -z : droit sur lui
	var away := func() -> bool: return Vector2(npc.global_position.x - home.x, npc.global_position.z - home.z).length() > 0.5
	await _run(s, 3.0, away)
	var msg := ""
	if not away.call():
		msg = "poussé, il doit s'écarter (course : %s)" % str(m.courses.get(index, {}).get("etape", "aucune"))
	if msg == "":
		await _run(s, 3.0, func() -> bool: return me.global_position.z < home.z - 0.6)
		if me.global_position.z > home.z - 0.6:
			msg = "on doit pouvoir passer là où il était (z = %.2f, lui à %.2f)" % [me.global_position.z, home.z]
	me.forced_input = Vector2.ZERO
	me.global_position = home + Vector3(0, 0.05, -3.0)
	if msg == "":
		await _run(s, 10.0, func() -> bool: return not npc.has_meta("course"))
		if npc.has_meta("course") or Vector2(npc.global_position.x - home.x, npc.global_position.z - home.z).length() > 0.2:
			msg = "la place dégagée, il doit y revenir"
	await _free(s)
	return msg
