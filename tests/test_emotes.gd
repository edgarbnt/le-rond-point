extends RefCounted
## Émotes et klaxon (ticket #36).

const PM := preload("res://scripts/world/person_model.gd")
const StatsScript := preload("res://scripts/core/stats.gd")

var tree: SceneTree


func test_chaque_emote_a_une_touche_et_un_bouton() -> String:
	for e: String in PM.EMOTES:
		var key := false
		var pad := false
		for ev in InputMap.action_get_events("emote_" + e):
			key = key or ev is InputEventKey
			pad = pad or ev is InputEventJoypadButton
		if not (key and pad):
			return "l'émote « %s » doit avoir une touche du clavier et un bouton de manette" % e
	return "" if PM.EMOTES.size() == 4 else "4 émotes attendues"


func test_les_emotes_s_animent_puis_s_arretent() -> String:
	var m: Node3D = PM.new()
	tree.root.add_child(m)
	await tree.process_frame
	var msg := ""
	m.play_emote("raler")
	if m.emote != "raler" or m.get_node_or_null("Nuage") == null:
		msg = "râler : un petit nuage noir au-dessus de la tête"
	m.play_emote("klaxon")
	if msg == "" and (m.get_node_or_null("Pouet") == null or m.get_node_or_null("Nuage") != null):
		msg = "klaxon : « POUET POUET » à la place du nuage"
	m.play_emote("danser")  # inconnue : rien ne plante, on garde l'émote en cours
	if msg == "" and m.emote != "klaxon":
		msg = "une émote inconnue ne doit rien changer"
	if msg == "":
		await tree.create_timer(PM.EMOTE_TIME + 0.3).timeout
		if m.emote != "":
			msg = "l'émote doit s'arrêter au bout de %.1f s" % PM.EMOTE_TIME
	m.queue_free()
	await tree.process_frame
	return msg


func test_montrer_du_doigt_pose_un_repere() -> String:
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
	var stats: Node = StatsScript.new()
	world.add_child(stats)
	var p := Player.new()
	p.name = "1"
	p.peer_id = 1
	world.add_child(p)
	await tree.physics_frame
	await tree.physics_frame
	p.emote("montrer")
	var msg := ""
	if p.net_emote != 1 or p.net_emote_name != "montrer":
		msg = "l'émote doit partir aux autres joueurs (compteur synchronisé)"
	elif p.net_ping == Vector3.ZERO or absf(p.net_ping.y) > 0.05 or p.net_ping.distance_to(p.global_position) < 1.0:
		msg = "le repère doit être au sol, devant le joueur (%s)" % p.net_ping
	elif stats.get_count(1, "emote_montrer") != 1:
		msg = "l'émote doit être comptée dans les statistiques"
	world.queue_free()
	await tree.process_frame
	return msg
