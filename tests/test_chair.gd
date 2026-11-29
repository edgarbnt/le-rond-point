extends RefCounted
## Chaises de bureau à roulettes (ticket #35).

const PropsScript := preload("res://scripts/objects/props.gd")
const PropScript := preload("res://scripts/objects/prop.gd")

var tree: SceneTree


func _scene(with_wall := false) -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40, 1, 40)
	var col := CollisionShape3D.new()
	col.shape = shape
	floor_body.add_child(col)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	if with_wall:
		var wall := StaticBody3D.new()
		var ws := BoxShape3D.new()
		ws.size = Vector3(6, 2, 0.3)
		var wc := CollisionShape3D.new()
		wc.shape = ws
		wall.add_child(wc)
		wall.position = Vector3(0, 1, -3)
		world.add_child(wall)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	props.add_child(PropsScript.make_prop({"id": "chaise", "type": "chaise", "position": [0, 0.26, 0]}))
	return {"world": world, "props": props, "players": players, "chair": props.find("chaise")}


func _player(players: Node, peer: int, pos: Vector3) -> Player:
	var p := Player.new()
	p.name = str(peer)
	p.peer_id = peer
	p.position = pos
	players.add_child(p)
	return p


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func test_on_ne_porte_pas_une_chaise() -> String:
	var s := _scene()
	var picked: bool = s["props"].pick(3, "chaise", false)
	await _free(s)
	return "" if not picked else "une chaise ne se prend pas dans les bras"


func test_s_asseoir_et_se_lever() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var msg := ""
	if not props.sit(3, "chaise") or props.chair_of(3) != s["chair"]:
		msg = "on doit pouvoir s'asseoir sur une chaise libre"
	elif props.sit(4, "chaise"):
		msg = "une chaise occupée ne prend pas un deuxième passager"
	else:
		props.stand(3)
		if props.chair_of(3) != null or s["chair"].rider != 0:
			msg = "en se levant, la chaise redevient libre"
	await _free(s)
	return msg


func test_une_chaise_lancee_finit_par_s_arreter() -> String:
	var s := _scene()
	var chair: RigidBody3D = s["chair"]
	await tree.physics_frame
	chair.linear_velocity = Vector3(4, 0, 0)
	var moving := false
	for i in 30:
		await tree.physics_frame
	moving = chair.linear_velocity.length() > 1.0  # en roue libre, elle file encore
	for i in 300:
		await tree.physics_frame
	var speed := chair.linear_velocity.length()
	var up := chair.global_basis.y
	await _free(s)
	if not moving:
		return "une chaise poussée doit rouler en roue libre (elle s'est arrêtée trop vite)"
	if speed > 0.05:
		return "la chaise roule encore au bout de 5 s (%.2f m/s)" % speed
	return "" if up.y > 0.99 else "la chaise ne doit pas se renverser"


func test_choc_rapide_le_passager_tombe_choc_lent_non() -> String:
	var msg := ""
	for speed: float in [4.5, 1.0]:
		var s := _scene(true)
		var me := _player(s["players"], 1, Vector3(0, 0, 0))  # le joueur de cet ordinateur (solo)
		var props: Node3D = s["props"]
		var chair: RigidBody3D = s["chair"]
		await tree.physics_frame
		props.sit(1, "chaise")
		chair.linear_velocity = Vector3(0, 0, -speed)  # droit dans le mur, à 3 m
		for i in 120:
			await tree.physics_frame
		var down := me.is_down()
		var seated: bool = props.chair_of(1) != null
		await _free(s)
		if speed > 2.6 and (not down or seated):
			msg = "à %.1f m/s dans un mur, le passager doit être éjecté et tomber" % speed
		elif speed < 2.6 and (down or not seated):
			msg = "à %.1f m/s, le passager doit rester assis" % speed
		if msg != "":
			break
	return msg


func test_assis_on_se_pousse_lentement() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var chair: RigidBody3D = s["chair"]
	await tree.physics_frame
	props.sit(3, "chaise")
	for i in 60:
		props.paddle(3, Vector2(1, 0))
		await tree.physics_frame
	var speed := chair.linear_velocity.length()
	await _free(s)
	if speed < 0.5:
		return "en se poussant avec les pieds, la chaise doit avancer (%.2f m/s)" % speed
	return "" if speed <= PropsScript.PADDLE_SPEED + 0.2 else "tout seul, on ne va jamais vite (%.2f m/s)" % speed
