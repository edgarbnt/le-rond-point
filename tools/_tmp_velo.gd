extends SceneTree
func _init() -> void:
	var m: Node3D = load("res://scripts/world/vehicles.gd").build_model("velo")
	var pts := []
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != m:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for v: Vector3 in (mi as MeshInstance3D).mesh.get_faces():
			var p: Vector3 = xf * v
			if p.y > 0.7:
				pts.append(p)
	var box := AABB(pts[0], Vector3.ZERO)
	for p: Vector3 in pts:
		box = box.expand(p)
	print("au-dessus de 0,7 : ", box)
	for z in [-0.5, -0.4, -0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6]:
		var top := -1.0
		for p: Vector3 in pts:
			if absf(p.z - z) < 0.05 and absf(p.x) < 0.05:
				top = maxf(top, p.y)
		print(z, " -> ", top)
	quit()
