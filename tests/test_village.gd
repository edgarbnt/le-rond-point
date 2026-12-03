extends RefCounted

const VillageScript := preload("res://scripts/world/village.gd")

var tree: SceneTree


func _build() -> Node3D:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	return v


func _bodies(v: Node) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	for c in v.get_children():
		if c is StaticBody3D:
			out.append(c)
	return out


func _blocked(v: Node, point: Vector3) -> bool:
	for b in _bodies(v):
		var shape := (b.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if shape == null:
			continue
		var local := b.global_transform.affine_inverse() * point
		var half := shape.size / 2.0
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return true
	return false


func test_le_village_a_des_obstacles() -> String:
	var v: Node3D = await _build()
	var n := _bodies(v).size()
	v.queue_free()
	return "" if n > 60 else "seulement %d obstacles" % n


func test_porte_de_la_mairie_ouverte() -> String:
	var v: Node3D = await _build()
	var door := _blocked(v, Vector3(0, 0.5, -4.0))
	var wall := _blocked(v, Vector3(2.0, 0.5, -4.0))
	v.queue_free()
	if door:
		return "la porte est bouchée"
	if not wall:
		return "le mur de façade ne bloque pas"
	return ""


func test_personnages_cles_presents() -> String:
	var v: Node3D = await _build()
	var missing := []
	for role in ["secretaire", "maire", "entrepreneur", "conseil_0", "conseil_3"]:
		if not v.npcs.has(role):
			missing.append(role)
	v.queue_free()
	return "" if missing.is_empty() else "manquants : %s" % [missing]


func test_panneaux_stop_face_a_la_route() -> String:
	# Ticket #1 : la plaque était inclinée et coupait le texte « STOP ». Kit Blender (ticket #214) : le panneau est un
	# modèle ; il reste mince (droit, face à la route) et le texte est devant sa face avant.
	var v: Node3D = await _build()
	var signs := v.find_children("TexteStop", "", true, false).map(func(t: Node) -> Node: return t.get_parent())
	var msg := ""
	if signs.size() != 2:
		msg = "%d panneaux STOP trouvés au lieu de 2" % signs.size()
	for g: Node in signs:
		var text := g.get_node_or_null("TexteStop") as Node3D
		var model: Node3D = null
		for c in g.get_children():
			if c.has_meta("kit"):
				model = c
		if text == null or model == null:
			msg = "le panneau STOP doit avoir son modèle et son texte"
			continue
		var box := AABB()
		var first := true
		for m in model.find_children("*", "MeshInstance3D", true, false):
			var b := (m as MeshInstance3D).transform * (m as MeshInstance3D).get_aabb()
			if b.position.y + b.size.y > 1.5:  # la plaque (pas le poteau)
				box = b if first else box.merge(b)
				first = false
		if box.size.z > 0.2:
			msg = "plaque inclinée (épaisseur %.2f m)" % box.size.z
		if text.position.z <= box.end.z + 0.002:
			msg = "le texte n'est pas devant la plaque"
	v.queue_free()
	return msg


## Ticket #116 : le décor grandit avec les personnages (1,4 m).
func test_decor_a_l_echelle_des_personnages() -> String:
	var h: float = PersonModel.HEIGHT
	if VillageScript.HOUSE_H < h * 1.5:
		return "murs des maisons trop bas (%.1f m pour des personnages de %.1f m)" % [VillageScript.HOUSE_H, h]
	if VillageScript.WALL_H < h * 1.5:
		return "murs de la mairie trop bas"
	if VillageScript.LAMP_H < h * 1.5:
		return "lampadaires trop bas"
	if 1.45 * VillageScript.VAN_SCALE < h:  # la camionnette (1,45 m avant mise à l'échelle)
		return "la camionnette est plus petite qu'un personnage"
	if VillageScript.ROAD_W < 4.0 * 0.6:
		return "route trop étroite"
	return ""


## Ticket #130 : les nouveaux lieux, visitables, dans le monde agrandi.
func test_nouveaux_lieux_visitables() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var msg := ""
	for n: String in ["Eglise", "Boulangerie", "Cafe"]:
		var b: Node3D = v.buildings.get(n, null)
		if b == null:
			msg = "%s absent" % n
			break
		var flat := Vector2(b.global_position.x, b.global_position.z)
		if flat.length() + 4.0 > VillageScript.WORLD_RADIUS:
			msg = "%s dépasse le bord du monde" % n
			break
		if b.get_node_or_null("Dedans") == null or b.get_node_or_null("Toit") == null:
			msg = "%s : pas de vue en coupe" % n
			break
	if msg == "":
		var cafe: Node3D = v.buildings["Cafe"]
		cafe.set_inside(true)
		# le toit se soulève avec les murs (0,3 s) puis disparaît (ticket #279) : une vraie durée, car sans écran
		# les images passent bien plus vite que 60 par seconde
		await tree.create_timer(0.6).timeout
		if cafe.get_node("Toit").visible:
			msg = "dedans, le toit du café doit disparaître"
	v.free()
	return msg


## Ticket #152 : les maisons dans le visuel B, sans changer le plan au sol.
func test_maisons_visuel_b() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var msg := ""
	var house: Node3D = v.get_node_or_null("Maison0")
	if house == null:
		msg = "la première maison doit exister"
	elif _colors_of(house) < 8:  # le kit Blender (ticket #214) : murs, pierre, tuiles, vitres, volets, bois, fleurs…
		msg = "une maison du kit a ses murs, son toit, ses vitres, ses volets, ses fleurs… (%d couleurs)" % _colors_of(house)
	elif v.house_mailboxes.size() != 6:
		msg = "six boîtes aux lettres (une par maison)"
	v.free()
	return msg


func _colors_of(n: Node) -> int:
	var seen := {}
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(k)
			if mat != null:
				seen[mat] = true
	return seen.size()


func test_demi_disque_des_arches() -> String:
	var m: ArrayMesh = Shapes.half_disc(0.3, 0.06)
	var aabb := m.get_aabb()
	if aabb.position.y < -0.001 or not is_equal_approx(aabb.size.y, 0.3) or not is_equal_approx(aabb.size.x, 0.6):
		return "le demi-disque : rond vers le haut, rayon 0,3 (%s)" % aabb
	return ""


## Ticket #243 : le préau, s'il est entre la caméra et le joueur, disparaît.
func test_le_preau_ne_cache_pas_le_joueur() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var hall: Node3D = null
	for n in tree.get_nodes_in_group(CameraRig.GROUP_OCCLUDER):
		if n.has_meta("boite"):  # le préau (sa boîte est donnée ; arbres et maisons : calculée par la caméra)
			hall = n
	var msg := ""
	if hall == null:
		msg = "le préau est dans le groupe « masque_camera »"
	else:
		var box: AABB = hall.get_meta("boite")
		var behind := box.get_center() + Vector3(0, 3.0, 5.0)  # la caméra derrière le préau
		var player := box.get_center() - Vector3(0, box.size.y / 2.0 - 0.8, 4.0)  # le joueur devant
		if not CameraRig.occludes(box, behind, player):
			msg = "le préau entre la caméra et le joueur le cache"
		elif CameraRig.occludes(box, player + Vector3(0, 4, 6) - Vector3(0, 0, 12), player):
			msg = "le préau ailleurs ne cache rien"
	v.free()
	return msg
