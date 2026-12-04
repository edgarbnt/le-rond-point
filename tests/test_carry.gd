extends RefCounted
## Prendre, porter, poser (ticket #27). Partie solo : cet ordinateur est l'hôte (identifiant 1).

const PropsScript := preload("res://scripts/objects/props.gd")
const PropModelsScript := preload("res://scripts/objects/prop_models.gd")
const ArmsScript := preload("res://scripts/ui/arms_indicator.gd")

var tree: SceneTree


## Un conteneur d'objets avec ces objets ({id: type}), sans joueur (pas de vérification de portée).
func _props(items: Dictionary) -> Node3D:
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	var x := 0.0
	for id: String in items:
		props.add_child(PropsScript.make_prop({"id": id, "type": items[id], "famille": "rose", "position": [x, 0.02, 0]}))
		x += 0.5
	return props


func test_un_seul_outil_dans_la_main() -> String:
	var props := _props({"tampon": "tampon", "stylo": "stylo"})
	props.pick(7, "tampon")
	props.pick(7, "stylo")
	var held: Dictionary = props.carried_by(7)
	var msg := ""
	if held["outil"] == null or held["outil"].prop_id != "stylo":
		msg = "le stylo devrait être dans la main"
	elif props.find("tampon").is_carried():
		msg = "le tampon aurait dû être posé en prenant le stylo"
	props.queue_free()
	return msg


func test_poser_vide_la_pile_du_haut_vers_le_bas() -> String:
	var props := _props({"a": "chemise", "b": "chemise", "c": "chemise", "t": "tampon"})
	for id in ["t", "a", "b", "c"]:
		props.pick(7, id)
	var order := []
	for i in 4:
		var p: Node = props.drop(7)
		order.append(p.prop_id if p != null else "rien")
	var empty: bool = props.drop(7) == null
	props.queue_free()
	if order != ["c", "b", "a", "t"]:
		return "ordre des objets posés : %s (attendu c, b, a, puis l'outil t)" % [order]
	return "" if empty else "les bras vides, poser ne devrait rien faire"


func test_la_pile_se_range_dans_l_ordre_de_prise() -> String:
	var props := _props({"a": "chemise", "b": "chemise", "c": "chemise"})
	for id in ["b", "c", "a"]:
		props.pick(7, id)
	var ids := []
	for p: Node in props.carried_by(7)["pile"]:
		ids.append(p.prop_id)
	props.queue_free()
	return "" if ids == ["b", "c", "a"] else "pile du bas vers le haut : %s" % [ids]


func test_deux_demandes_pour_le_meme_objet() -> String:
	var props := _props({"convoitee": "chemise"})
	var first: bool = props.pick(10, "convoitee")
	var second: bool = props.pick(20, "convoitee")
	var carrier: int = props.find("convoitee").carrier
	props.queue_free()
	if not first or second:
		return "le premier arrivé doit l'avoir, pas le second (%s, %s)" % [first, second]
	return "" if carrier == 10 else "porteur %d au lieu de 10" % carrier


func test_un_joueur_qui_part_lache_tout() -> String:
	var props := _props({"a": "chemise", "t": "tampon"})
	props.pick(7, "a")
	props.pick(7, "t")
	props.release_all(7)
	var held: Dictionary = props.carried_by(7)
	var msg := ""
	if held["outil"] != null or not (held["pile"] as Array).is_empty():
		msg = "le joueur parti porte encore quelque chose"
	elif props.find("a").collision_layer == 0:
		msg = "un objet lâché doit retrouver ses collisions"
	props.queue_free()
	return msg


func test_un_objet_porte_ne_se_cogne_a_rien() -> String:
	var props := _props({"a": "chemise"})
	props.pick(7, "a")
	var p: RigidBody3D = props.find("a")
	await tree.physics_frame
	var msg := ""
	if p.collision_layer != 0 or p.collision_mask != 0 or not p.freeze:
		msg = "porté, l'objet ne doit plus avoir de collision ni de physique"
	props.queue_free()
	return msg


func test_noms_dans_l_etiquette() -> String:
	var cases := {["chemise", "vert"]: "la chemise verte", ["chemise", "bleu"]: "la chemise bleue",
		["chemise", "violet"]: "la chemise violette", ["tampon", ""]: "le tampon", ["stylo", ""]: "le stylo"}
	for c: Array in cases:
		var got: String = PropModelsScript.display_name(c[0], c[1])
		if got != cases[c]:
			return "« %s » au lieu de « %s »" % [got, cases[c]]
	for family: String in Palette.FOLDER_FAMILIES:
		if not PropModelsScript.FAMILY_ADJECTIVES.has(family):
			return "pas d'adjectif pour la famille %s" % family
	return ""


func test_indicateur_dans_les_bras() -> String:
	var ind: Control = ArmsScript.new()
	tree.root.add_child(ind)
	var msg := ""
	if ind.visible:
		msg = "bras vides : l'indicateur doit être caché"
	ind.set_colors([Color.RED, Color.GREEN, Color.BLUE])
	if msg == "" and (not ind.visible or ind.count_text() != "3/6"):
		msg = "3 chemises : « %s », visible %s" % [ind.count_text(), ind.visible]
	ind.queue_free()
	return msg


func test_les_touches_prendre_et_poser_existent() -> String:
	for action in ["interact", "drop"]:
		var key := false
		var pad := false
		for ev in InputMap.action_get_events(action):
			key = key or ev is InputEventKey
			pad = pad or ev is InputEventJoypadButton
		if not (key and pad):
			return "« %s » doit avoir une touche du clavier et un bouton de manette" % action
	return ""


func test_poser_face_a_un_bureau_le_pose_dessus() -> String:
	return await _drop_before_desk(0.75)


func _drop_before_desk(desk_z: float) -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var desk := StaticBody3D.new()  # bureau de 75 cm devant le joueur (qui regarde vers +z)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.2, 0.75, 0.6)
	var col := CollisionShape3D.new()
	col.shape = shape
	desk.add_child(col)
	desk.position = Vector3(0, 0.375, desk_z)
	world.add_child(desk)
	var players := Node3D.new()
	world.add_child(players)
	var player := Player.new()
	player.name = "7"
	player.peer_id = 7
	players.add_child(player)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	props.add_child(PropsScript.make_prop({"id": "dossier", "type": "chemise", "famille": "vert", "position": [3, 0.02, 0]}))
	await tree.physics_frame
	props.pick(7, "dossier", false)
	await tree.physics_frame
	var dropped: Node3D = props.drop(7)
	var y := dropped.global_position.y
	world.queue_free()
	await tree.process_frame  # le personnage doit avoir disparu avant le test suivant
	for i in 30:  # (le micro-arrêt de la pose ralentit le temps : il doit être fini avant le test suivant)
		if is_equal_approx(Engine.time_scale, 1.0):
			break
		await tree.create_timer(0.05, true, false, true).timeout
	var top := 0.75 + PropModelsScript.size("chemise").y / 2.0
	return "" if y >= top - 0.005 and y < top + 0.1 else "la chemise est posée à y = %.2f au lieu de sur le bureau (%.2f)" % [y, top]


func test_la_pile_passe_devant_le_visage_et_l_outil_est_dans_la_main() -> String:
	var players := Node3D.new()
	tree.root.add_child(players)
	var player := Player.new()
	player.name = "7"
	player.peer_id = 7
	players.add_child(player)
	var items := {"t": "tampon"}
	for i in 7:
		items["c%d" % i] = "chemise"
	var props := _props(items)
	props.players_root = players
	for id: String in items:
		props.pick(7, id, false)
	for i in 3:
		await tree.physics_frame
	var msg := ""
	# la tête dans le repère du personnage (à l'échelle du modèle)
	var model: Node3D = player.model
	var half: Vector3 = PersonModel.HEAD_SIZE * PersonModel.HEAD_SCALE * PersonModel.SCALE / 2.0
	var head := AABB(Vector3(-half.x, PersonModel.HEAD_Y * PersonModel.SCALE - half.y - 0.06, -half.z), half * 2.0 + Vector3(0, 0.12, 0))
	var size: Vector3 = PropModelsScript.size("chemise")
	for p: Node3D in props.carried_by(7)["pile"]:
		var local := model.global_transform.affine_inverse() * p.global_transform
		var box := AABB(local.origin - size / 2.0, size)
		for c in 8:  # les coins de la chemise, de travers compris
			var corner := local * (Vector3(size.x if c & 1 else 0.0, size.y if c & 2 else 0.0, size.z if c & 4 else 0.0) - size / 2.0)
			box = box.expand(corner)
		if box.intersects(head):
			msg = "%s rentre dans la tête (%s)" % [p.prop_id, box]
	var tool: Node3D = props.carried_by(7)["outil"]
	var hand: Vector3 = model.right_hand().origin
	if msg == "" and tool.global_position.distance_to(hand) > 0.1:
		msg = "le tampon flotte à %.2f m de la main" % tool.global_position.distance_to(hand)
	props.queue_free()
	players.queue_free()
	await tree.process_frame
	return msg


## Le joueur s'est arrêté un pas trop tôt devant la table du conseil : le projet se pose dessus, pas à son pied (il
## glissait dessous, essai du chapitre, ticket #286).
func test_poser_un_pas_trop_tot_le_pose_quand_meme_sur_la_table() -> String:
	return await _drop_before_desk(1.3)
