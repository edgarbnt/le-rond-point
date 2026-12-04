extends RefCounted
## Objets physiques (ticket #26) : données, apparence, pictogrammes, physique, poussée.

const PropScript := preload("res://scripts/objects/prop.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const PropModelsScript := preload("res://scripts/objects/prop_models.gd")
const FolderArtScript := preload("res://scripts/objects/folder_art.gd")

var tree: SceneTree


func _body_color(p: Node) -> Color:
	var body := p.get_node("Modele/Corps") as MeshInstance3D
	return (body.material_override as StandardMaterial3D).albedo_color


func test_chaque_objet_des_donnees_se_cree() -> String:
	var list: Array = PropsScript.load_data()
	if list.size() < 10:
		return "seulement %d objets dans data/objets.json" % list.size()
	var ids := {}
	for raw: Dictionary in list:
		var d: Dictionary = PropsScript.placed(raw, null)  # (posé sur le sol : sans village)
		var p: Node = PropsScript.make_prop(d)
		tree.root.add_child(p)
		var msg := ""
		if ids.has(p.prop_id):
			msg = "identifiant en double : %s" % p.prop_id
		ids[p.prop_id] = true
		if p.kind != d["type"]:
			msg = "%s : type %s au lieu de %s" % [p.prop_id, p.kind, d["type"]]
		elif p.kind == "chemise":
			if not Palette.FOLDER_FAMILIES.has(d.get("famille", "")):
				msg = "%s : famille inconnue « %s »" % [p.prop_id, d.get("famille", "")]
			elif _body_color(p) != Palette.FOLDER_FAMILIES[d["famille"]]:
				msg = "%s : la chemise n'a pas la couleur de sa famille" % p.prop_id
		if p.global_position.distance_to(Vector3(d["position"][0], d["position"][1], d["position"][2])) > 0.001:
			msg = "%s : pas à sa position de départ" % p.prop_id
		p.free()
		if msg != "":
			return msg
	return ""


func test_toutes_les_familles_ont_un_pictogramme_different() -> String:
	var seen := {}
	for family: String in Palette.FOLDER_FAMILIES:
		if not FolderArtScript.ICONS.has(family):
			return "pas de pictogramme pour la famille %s" % family
		var img: Image = FolderArtScript.make_image(family)
		img.clear_mipmaps()
		var opaque := 0
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				if img.get_pixel(x, y).a > 0.5:
					opaque += 1
		if opaque < 200:
			return "pictogramme presque vide pour %s (%d points)" % [family, opaque]
		var h := hash(img.get_data())
		if seen.has(h):
			return "%s et %s ont le même pictogramme" % [family, seen[h]]
		seen[h] = family
	return ""


func test_type_et_famille_inconnus_ne_plantent_pas() -> String:
	var p: Node = PropsScript.make_prop({"id": "bizarre", "type": "fusee", "famille": "fluo", "position": [0, 0, 0]})
	var msg := ""
	if p.kind != "chemise" or p.family != PropModelsScript.DEFAULT_FAMILY:
		msg = "repli attendu sur une chemise kraft, obtenu %s %s" % [p.kind, p.family]
	p.free()
	return msg


func test_un_objet_lache_se_pose_sur_le_sol() -> String:
	# Une chemise est fine (3,5 cm) : elle ne doit ni traverser le sol ni rebondir sans fin.
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(10, 1, 10)
	var col := CollisionShape3D.new()
	col.shape = shape
	floor_body.add_child(col)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var p: RigidBody3D = PropsScript.make_prop({"id": "chute", "type": "chemise", "famille": "rose", "position": [0, 1.2, 0], "angle": 30})
	world.add_child(p)
	for i in 150:
		await tree.physics_frame
	var y := p.global_position.y
	var speed := p.linear_velocity.length()
	world.queue_free()
	var half: float = PropModelsScript.size("chemise").y / 2.0
	if absf(y - half) > 0.03:
		return "la chemise finit à y = %.3f au lieu de %.3f" % [y, half]
	return "" if speed < 0.05 else "la chemise bouge encore (%.2f m/s)" % speed


func test_on_pousse_ce_qui_est_devant_soi() -> String:
	var reach := 0.5
	var h := 1.2
	var walking := Vector3(0, 0, -2.0)  # marche vers -z
	var ahead: Vector3 = PropScript.push_velocity(Vector3(0, 0.02, -0.35), Vector3.ZERO, walking, reach, h)
	if ahead == Vector3.ZERO or ahead.z > -2.0:
		return "un objet juste devant doit partir au moins aussi vite que le joueur (%s)" % ahead
	if PropScript.push_velocity(Vector3(0, 0.02, 0.35), Vector3.ZERO, walking, reach, h) != Vector3.ZERO:
		return "un objet derrière le joueur ne doit pas être poussé"
	if PropScript.push_velocity(Vector3(0, 0.02, -0.35), Vector3.ZERO, Vector3(0, 0, -0.1), reach, h) != Vector3.ZERO:
		return "un joueur presque immobile ne doit pas pousser"
	if PropScript.push_velocity(Vector3(0, 0.02, -1.5), Vector3.ZERO, walking, reach, h) != Vector3.ZERO:
		return "un objet loin du joueur ne doit pas être poussé"
	if PropScript.push_velocity(Vector3(0, 2.0, -0.35), Vector3.ZERO, walking, reach, h) != Vector3.ZERO:
		return "un objet au-dessus de la tête ne doit pas être poussé"
	return ""


func test_le_joueur_traverse_les_objets_qui_ne_le_bloquent_pas() -> String:
	# Les joueurs (calque 1) ne butent pas sur les objets (calque 2) ; les objets, eux, sentent le décor et les joueurs.
	var p: RigidBody3D = PropsScript.make_prop({"id": "calques", "type": "tampon", "position": [0, 0, 0]})
	tree.root.add_child(p)
	var msg := ""
	if p.collision_layer & 1:
		msg = "les objets ne doivent pas être sur le calque des joueurs"
	elif not (p.collision_mask & 1) or not (p.collision_mask & PropScript.LAYER_PROPS):
		msg = "les objets doivent sentir le décor et les autres objets"
	p.queue_free()
	return msg


func test_les_objets_se_posent_sur_les_surfaces_du_village() -> String:
	# Les surfaces visibles (place, routes) dépassent un peu du sol, le plancher de la mairie affleure (ticket #167) : les objets se posent dessus.
	var v: Node3D = (load("res://scripts/world/village.gd") as GDScript).new()
	tree.root.add_child(v)
	await tree.process_frame
	var spots := {"place": [Vector3(2.45, 0.6, -0.55), 0.04], "plancher": [Vector3(1.3, 0.6, -4.7), 0.002],
		"route": [Vector3(-3.0, 0.6, 3.0), 0.05]}
	var props := {}
	for where: String in spots:
		var pos: Vector3 = spots[where][0]
		var p: RigidBody3D = PropsScript.make_prop({"id": "pose_" + where, "type": "chemise", "position": [pos.x, pos.y, pos.z]})
		tree.root.add_child(p)
		props[where] = p
	for i in 150:
		await tree.physics_frame
	var msg := ""
	var half: float = PropModelsScript.size("chemise").y / 2.0
	for where: String in spots:
		var y: float = (props[where] as Node3D).global_position.y
		var expected: float = spots[where][1] + half
		if absf(y - expected) > 0.012:
			msg = "sur %s, la chemise finit à y = %.3f au lieu de %.3f" % [where, y, expected]
		(props[where] as Node).queue_free()
	v.queue_free()
	return msg
