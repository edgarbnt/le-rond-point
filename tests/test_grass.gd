extends RefCounted
## L'herbe au vent (ticket #251) : elle pousse sur les pelouses, jamais sur une route, la place ou dans un bâtiment.

const GrassScript := preload("res://scripts/world/grass.gd")
const VillageScript := preload("res://scripts/world/village.gd")

var tree: SceneTree


func test_pas_d_herbe_dans_une_emprise() -> String:
	var rects: Array[Rect2] = [Rect2(-1, -1, 2, 2), Rect2(3, -10, 1, 20)]
	var pts: PackedVector3Array = GrassScript.scatter(rects, 8.0, 1.0, 3)
	if pts.size() < 500:
		return "trop peu de touffes : %d" % pts.size()
	for p in pts:
		var q := Vector2(p.x, p.z)
		if q.length() > 8.0:
			return "touffe hors du disque : %s" % q
		for r in rects:
			if r.has_point(q):
				return "touffe dans une emprise : %s" % q
	var sparse: PackedVector3Array = GrassScript.scatter(rects, 8.0, 0.5, 3)
	if sparse.size() >= pts.size():
		return "la densité « bas » doit poser moins de touffes"
	return ""


func test_l_herbe_du_village_evite_routes_et_place() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var grass: Grass = null
	for c in v.get_children():
		if c is MultiMeshInstance3D and c.is_in_group(GrassScript.GROUP_GRASS):
			grass = c
	var err := ""
	if grass == null or grass.points.size() < 2000:
		err = "le village doit avoir de l'herbe (au moins 2000 touffes)"
	else:
		var half := VillageScript.ROAD_W / 2.0
		for p: Vector3 in grass.points:  # (sans écran, la MultiMesh ne rend pas ses positions)
			if absf(p.z - VillageScript.ROAD_Z) < half or absf(p.x - VillageScript.ROAD_X) < half:
				err = "de l'herbe sur la route en %s" % p
				break
			if Rect2(-5, -4.3, 10, 5.4).has_point(Vector2(p.x, p.z)):
				err = "de l'herbe sur la place de la mairie en %s" % p
				break
			if p.x > VillageScript.MAIRIE_MIN.x and p.x < VillageScript.MAIRIE_MAX.x and p.z > VillageScript.MAIRIE_MIN.z and p.z < VillageScript.MAIRIE_MAX.z:
				err = "de l'herbe dans la mairie en %s" % p
				break
	v.free()
	return err
