extends RefCounted
## Les véhicules conduisibles (ticket #131).

const VehiclesScript := preload("res://scripts/world/vehicles.gd")

var tree: SceneTree


func _make() -> Node3D:
	var v: Node3D = VehiclesScript.new()
	tree.root.add_child(v)
	return v


func test_monter_et_descendre() -> String:
	var v := _make()
	var msg := ""
	if not v.act(1, "monter:velo"):
		msg = "on doit pouvoir monter sur le vélo"
	elif v.driven_by(1) != "velo" or v.speed_of(1) <= 5.6:
		msg = "à vélo, on va plus vite qu'en courant (%s)" % v.speed_of(1)
	elif v.act(2, "monter:velo"):
		msg = "le vélo est déjà pris"
	elif v.act(1, "monter:voiturette"):
		msg = "on ne conduit pas deux véhicules à la fois"
	elif not v.act(1, "descendre") or v.driven_by(1) != "" or v.speed_of(1) != 0.0:
		msg = "on doit pouvoir descendre"
	v.free()
	return msg


func test_vehicule_le_plus_proche() -> String:
	var v := _make()
	var at: Vector3 = VehiclesScript.DEFS["voiturette"]["position"] + Vector3(0.8, 0, 0)
	var got: String = v.nearest_free(at)
	var far: String = v.nearest_free(Vector3(0, 0, -30))
	v.free()
	return "" if got == "voiturette" and far == "" else "%s / %s" % [got, far]


func test_le_tracteur_est_un_engin() -> String:
	return "" if VehiclesScript.DEFS["tracteur"].get("role", "") == "agent" else "le tracteur doit être réservé à l'agent"


func test_les_modeles_se_construisent() -> String:
	for id: String in VehiclesScript.DEFS:
		var m: Node3D = VehiclesScript.build_model(id)
		var n := 0  # toutes les surfaces (un modèle du kit, ticket #214 : une par couleur)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			n += (mi as MeshInstance3D).mesh.get_surface_count()
		m.free()
		if n < 4:
			return "%s : modèle vide" % id
	return ""


func test_descendre_d_un_engin_precis() -> String:
	var v := _make()  # (ticket #178) une demande « descendre:velo » en retard ne fait pas descendre de la voiturette
	v.act(1, "monter:velo")
	var late: bool = v.act(1, "descendre:voiturette")
	var ok: bool = v.act(1, "descendre:velo")
	var msg := "" if not late and ok and v.driven_by(1) == "" else "descendre:<engin> : %s / %s" % [late, ok]
	v.free()
	return msg


## Le point d'accroche de chaque véhicule est sur lui ; celui du vélo est sur la selle (#369).
func test_l_accroche_du_velo_est_sur_la_selle() -> String:
	for id: String in VehiclesScript.DEFS:
		var m: Node3D = VehiclesScript.build_model(id)
		var seat: Vector3 = VehiclesScript.DEFS[id]["selle"]
		var box := AABB()
		var near_top := -INF  # le dessus du véhicule à l'aplomb de l'accroche (un rayon tombé d'en haut)
		var first := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh
			var xf := _local_xf(mi as Node3D, m)
			var faces := mesh.get_faces()
			for k in range(0, faces.size(), 3):
				var tri: Array[Vector3] = [xf * faces[k], xf * faces[k + 1], xf * faces[k + 2]]
				for p in tri:
					box = AABB(p, Vector3.ZERO) if first else box.expand(p)
					first = false
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(seat.x, 5.0, seat.z), Vector3.DOWN,
					tri[0], tri[1], tri[2])
				if hit != null:
					near_top = maxf(near_top, (hit as Vector3).y)
		m.free()
		if seat.x < box.position.x or seat.x > box.end.x or seat.z < box.position.z or seat.z > box.end.z:
			return "%s : l'accroche %s n'est pas sur le véhicule (%s)" % [id, seat, box]
		if id == "velo" and absf(near_top - seat.y) > 0.06:
			return "vélo : l'accroche %s n'est pas sur la selle (le dessus, là, est à %.2f m)" % [seat, near_top]
	return ""


func _local_xf(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## La portée et la pastille partent de la selle, pas de l'origine du modèle (#369).
func test_la_portee_part_de_la_selle() -> String:
	var v := _make()
	var msg := ""
	for id: String in ["velo", "voiturette"]:
		var at: Vector3 = VehiclesScript.DEFS[id]["position"]
		var seat: Vector3 = VehiclesScript.seat_at(id, at, float(VehiclesScript.DEFS[id]["angle"]))
		var back := (seat - at) * Vector3(1, 0, 1)
		var dir := back.normalized()
		if v.nearest_free(seat + dir * (VehiclesScript.REACH - 0.05)) != id:
			msg = "%s : à %.2f m de la selle, on doit pouvoir monter" % [id, VehiclesScript.REACH - 0.05]
		elif v.nearest_free(seat + dir * (VehiclesScript.REACH + 0.1)) == id:
			msg = "%s : la portée se mesure depuis la selle" % id
		var anchor: Node3D = v.get_node(NodePath(id.capitalize() + "/Selle"))
		if msg == "" and (anchor == null or anchor.position != VehiclesScript.DEFS[id]["selle"]):
			msg = "%s : la pastille se pose sur la selle" % id
		if msg != "":
			break
	v.free()
	return msg
