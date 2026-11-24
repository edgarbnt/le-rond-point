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
