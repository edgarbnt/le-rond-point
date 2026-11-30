class_name Shapes
extends RefCounted
## Formes moins cubiques (maquette des graphismes, à valider par l'auteur) : un bloc aux arêtes chanfreinées, des
## demi-cylindres (arches, tuiles rondes). Même matière peinte (Painted, projection triplanaire : pas d'UV à faire).

static var _cache := {}


## Un bloc de `size` dont les 12 arêtes sont biseautées de `bevel` (mètres) : 6 faces, 12 biseaux, 8 coins.
static func chamfer_box(size: Vector3, bevel: float) -> ArrayMesh:
	var key := "%s|%.3f" % [size, bevel]
	if _cache.has(key):
		return _cache[key]
	var h := size / 2.0
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # faces plates (le style peint)
	var vx := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
	var vy := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
	var vz := func(sx: float, sy: float, sz: float) -> Vector3: return Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
	for s: float in [-1.0, 1.0]:  # les six faces
		_quad(st, vx.call(s, -1, -1), vx.call(s, 1, -1), vx.call(s, 1, 1), vx.call(s, -1, 1))
		_quad(st, vy.call(-1, s, -1), vy.call(1, s, -1), vy.call(1, s, 1), vy.call(-1, s, 1))
		_quad(st, vz.call(-1, -1, s), vz.call(1, -1, s), vz.call(1, 1, s), vz.call(-1, 1, s))
	for a: float in [-1.0, 1.0]:  # les douze biseaux
		for c: float in [-1.0, 1.0]:
			_quad(st, vx.call(a, c, -1), vx.call(a, c, 1), vy.call(a, c, 1), vy.call(a, c, -1))  # entre X et Y
			_quad(st, vx.call(a, -1, c), vx.call(a, 1, c), vz.call(a, 1, c), vz.call(a, -1, c))  # entre X et Z
			_quad(st, vy.call(-1, a, c), vy.call(1, a, c), vz.call(1, a, c), vz.call(-1, a, c))  # entre Y et Z
	for sx: float in [-1.0, 1.0]:  # les huit coins
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_tri(st, vx.call(sx, sy, sz), vy.call(sx, sy, sz), vz.call(sx, sy, sz))
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


## Un triangle tourné vers l'extérieur (le bloc est convexe et centré : la normale s'éloigne du centre).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).dot(a + b + c) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Un nœud peint avec ce maillage.
static func node(mesh: Mesh, pos: Vector3, color: Color, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


static func cbox(parent: Node3D, size: Vector3, pos: Vector3, color: Color, bevel := 0.06, rot := Vector3.ZERO) -> MeshInstance3D:
	return node(chamfer_box(size, bevel), pos, color, parent, rot)


static func cylinder(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color,
		segments := 12, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return node(mesh, pos, color, parent, rot)


## Un demi-cylindre couché le long de x (le haut d'une arche, une tuile ronde) : rayon r, longueur l.
static func half_cylinder(parent: Node3D, r: float, l: float, pos: Vector3, color: Color, rot := Vector3.ZERO,
		segments := 10) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation = rot
	parent.add_child(pivot)
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = l
	mesh.radial_segments = segments * 2
	mesh.rings = 1
	var m := node(mesh, Vector3.ZERO, color, pivot, Vector3(0, 0, PI / 2.0))
	# on garde le haut : un plan de coupe n'existe pas, alors on cache le bas sous un bloc de la couleur du mur
	m.set_meta("demi", true)
	return pivot


static func sphere(parent: Node3D, r: float, pos: Vector3, color: Color, flat := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var m := node(mesh, pos, color, parent)
	m.scale = flat
	return m
