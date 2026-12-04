extends RefCounted
## Courir et bousculer : chute en poupée de chiffon (ticket #30).

const BumpScript := preload("res://scripts/player/bump.gd")
const PM := preload("res://scripts/world/person_model.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const VillageScript := preload("res://scripts/world/village.gd")

var tree: SceneTree


func test_on_ne_renverse_qu_en_courant() -> String:
	var other := Vector3(0, 0, -0.5)  # juste devant (vers -z)
	if BumpScript.hits(Vector3.ZERO, Vector3(0, 0, -3.2), other):
		return "un choc en marchant (3,2 m/s) ne doit pas faire tomber"
	if not BumpScript.hits(Vector3.ZERO, Vector3(0, 0, -BumpScript.RUN_SPEED), other):
		return "un choc en courant doit faire tomber"
	if BumpScript.hits(Vector3.ZERO, Vector3(0, 0, BumpScript.RUN_SPEED), other):
		return "on ne renverse pas quelqu'un qui est derrière soi"
	if BumpScript.hits(Vector3.ZERO, Vector3(0, 0, -BumpScript.RUN_SPEED), Vector3(0, 0, -1.5)):
		return "trop loin pour un choc"
	return ""


func test_la_chute_dure_environ_deux_secondes() -> String:
	var d: float = BumpScript.DOWN_TIME
	if absf(d - 2.0) > 0.3:
		return "durée au sol : %.1f s (attendu : environ 2 s)" % d
	if PM.tumble_angle(0.0, d, PI / 2) > 0.01 or PM.tumble_angle(d, d, PI / 2) > 0.01:
		return "on doit commencer et finir debout"
	if PM.tumble_angle(0.8, d, PI / 2) < 1.2:
		return "au milieu de la chute, on doit être presque à plat"
	if PM.tumble_angle(d - 0.05, d, PI / 2) > 0.3:
		return "à la fin, on doit être presque relevé"
	return ""


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30, 1, 30)
	var col := CollisionShape3D.new()
	col.shape = shape
	floor_body.add_child(col)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var p := Player.new()
	p.name = "1"
	p.peer_id = 1  # le joueur de cet ordinateur (partie solo)
	players.add_child(p)
	return {"world": world, "props": props, "player": p}


func test_renverse_on_lache_tout_et_on_se_releve() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var p: Player = s["player"]
	props.add_child(PropsScript.make_prop({"id": "c", "type": "chemise", "position": [3, 0.02, 0]}))
	props.add_child(PropsScript.make_prop({"id": "t", "type": "tampon", "position": [4, 0.02, 0]}))
	props.pick(1, "c", false)
	props.pick(1, "t", false)
	await tree.physics_frame
	p.knock_down(Vector3(1, 0, 0))
	var held: Dictionary = props.carried_by(1)
	var msg := ""
	if not p.is_down() or not p.model.is_tumbling():
		msg = "le joueur doit être au sol, en poupée de chiffon"
	elif held["outil"] != null or not (held["pile"] as Array).is_empty():
		msg = "il doit tout lâcher"
	elif p.model.expression != "panique":
		msg = "il doit paniquer en tombant (%s)" % p.model.expression
	if msg == "":
		for i in int((BumpScript.DOWN_TIME + 0.3) * 60):
			await tree.physics_frame
		if p.is_down() or p.model.is_tumbling():
			msg = "au bout de %.1f s, il doit être relevé" % (BumpScript.DOWN_TIME + 0.3)
		elif p.model.expression != "enerve":
			msg = "en se relevant, il doit être énervé (%s)" % p.model.expression
		elif p.global_position.y < -0.05:
			msg = "il s'est enfoncé dans le sol (y = %.2f)" % p.global_position.y
		elif not p.global_basis.is_equal_approx(Basis.IDENTITY):
			msg = "le corps de collision doit rester droit"
	s["world"].queue_free()
	await tree.process_frame
	return msg


func test_le_coureur_trebuche_mais_garde_tout() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var p: Player = s["player"]
	props.add_child(PropsScript.make_prop({"id": "c", "type": "chemise", "position": [3, 0.02, 0]}))
	props.pick(1, "c", false)
	await tree.physics_frame
	p.stumble(Vector3(0, 0, -1))
	var msg := ""
	if not p.is_down() or p.down_time > BumpScript.STUMBLE_TIME + 0.01:
		msg = "le coureur doit trébucher, brièvement"
	elif (props.carried_by(1)["pile"] as Array).size() != 1:
		msg = "en trébuchant, on garde sa pile"
	s["world"].queue_free()
	await tree.process_frame
	return msg


func test_un_pnj_renverse_tombe_aussi() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	var msg := ""
	if v.all_npcs.size() < 5:
		msg = "les PNJ doivent être listés (%d)" % v.all_npcs.size()
	else:
		v.npc_bumped(0, Vector3(1, 0, 0))
		if not v.all_npcs[0].is_tumbling() or v.all_npcs[0].expression != "panique":
			msg = "le PNJ renversé doit tomber en paniquant"
	v.queue_free()
	await tree.process_frame
	return msg


func test_la_touche_courir_existe() -> String:
	var key := false
	var pad := false
	for ev in InputMap.action_get_events("run"):
		key = key or ev is InputEventKey
		pad = pad or ev is InputEventJoypadButton or ev is InputEventJoypadMotion
	return "" if key and pad else "« courir » doit avoir une touche du clavier et une commande de manette"


## Le corps d'un habitant qui se déplace (Village._walker_body) : un cylindre qui le suit.
func _walker(at: Vector3) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.add_to_group("obstacle_pnj")
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 1.8
	cs.shape = shape
	cs.position.y = 0.9
	b.add_child(cs)
	b.position = at
	tree.root.add_child(b)
	return b


## Une boîte solide (sol ou habitant), au calque du décor.
func _box(size: Vector3, at: Vector3, group := "") -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	b.position = at
	if group != "":
		b.add_to_group(group)
	tree.root.add_child(b)
	return b


## L'essai du chapitre (04/12) : un habitant revenu à sa place enfermait le joueur contre la table du conseil. Qui
## pousse contre un habitant qui se déplace passe à côté de lui au bout d'un moment ; un habitant qui reste à sa place
## et un mur ne se traversent jamais.
func test_on_se_faufile_a_cote_d_un_habitant_mais_pas_d_un_mur() -> String:
	var floor_box := _box(Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var npc := _walker(Vector3(0, 0, -1.0))
	var still := _box(Vector3(0.45, 1.8, 0.45), Vector3(3, 0.9, -1.0), "obstacle_pnj")  # (un habitant qui reste là)
	var wall := _box(Vector3(4, 2, 0.3), Vector3(0, 1, 1.5))
	var players := Node3D.new()
	tree.root.add_child(players)
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	me.global_position = Vector3(0, 0.05, 0)
	await tree.physics_frame
	me.forced_input = Vector2(0, 1)  # vers -z : droit sur l'habitant
	for i in 200:
		await tree.physics_frame
	var npc_z := me.global_position.z
	var passed := npc_z < -1.4
	me.global_position = Vector3(0, 0.05, 0.6)
	me.forced_input = Vector2(0, -1)  # vers +z : droit sur le mur
	for i in 150:
		await tree.physics_frame
	var through_wall := me.global_position.z > 1.5
	var at := me.global_position
	me.global_position = Vector3(3, 0.05, 0)
	me.forced_input = Vector2(0, 1)  # vers -z : droit sur l'habitant qui reste à sa place
	for i in 150:
		await tree.physics_frame
	var through_still := me.global_position.z < -1.4
	for n: Node in [floor_box, npc, still, wall, players]:
		n.queue_free()
	await tree.process_frame
	if not passed:
		return "en poussant contre l'habitant, on reste bloqué (z = %.2f)" % npc_z
	if through_still:
		return "on traverse un habitant qui reste à sa place (on entrait dans Brigitte en venant lui parler)"
	return "on traverse un mur (z = %.2f)" % at.z if through_wall else ""
