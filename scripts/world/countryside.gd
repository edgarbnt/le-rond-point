class_name Countryside
extends Node3D
## La campagne du Nord autour du village, jusqu'à l'horizon (ticket #318, docs/systemes/13-nouvelle-image.md, étape 5) :
## le village n'est plus un disque posé dans le vide.
##   - les champs : un seul grand plan, un damier de parcelles calculé par le shader (assets/shaders/champs.gdshader) ;
##   - les haies le long de certaines parcelles et les rangées de peupliers (instances multiples, MultiMesh) ;
##   - les routes du village qui continuent jusqu'à l'horizon ;
##   - une ferme en brique, le clocher du village voisin, un terril.
## Hors de portée du joueur (le bord du monde ne bouge pas), sans collision, densité réglée par la qualité.
## Les couleurs suivent la saison (groupe Ambiance.GROUP_COUNTRY : `set_season`).

const SIZE := 640.0  ## le côté du plan des champs (mètres)
const CELL := Vector2(46.0, 32.0)  ## une parcelle (dans la grille tournée), comme le shader
const ANGLE := 0.32
const NEAR := 42.0  ## rien de planté plus près du centre (le village et ses abords)
const FAR := 260.0
const SHADER := preload("res://assets/shaders/champs.gdshader")
const ASPHALT := Color("6f6b66")  ## l'enrobé des routes (celles du village aussi)

var village_radius := 27.0
var road_z := 3.0
var road_x := 7.0
var road_w := 3.6
var hedge_count := 0  ## (les tests regardent)
var poplar_count := 0
var _fields: ShaderMaterial
var _hedges: Array[MultiMeshInstance3D] = []
var _poplars: MultiMeshInstance3D


func _ready() -> void:
	name = "Campagne"
	add_to_group(Ambiance.GROUP_COUNTRY)
	_build_fields()
	_build_roads()
	var density := Quality.detail_density()
	_build_hedges(density)
	_build_poplars(density)
	_build_farm(Vector3(-78.0, 0, 96.0), 0.4)
	_build_far_church(Vector3(150.0, 0, -205.0))
	_build_terril(Vector3(-230.0, 0, -250.0))
	# la campagne est loin : ses ombres ne se voient pas (au-delà de la distance des ombres du soleil), mais chaque
	# pièce était redessinée dans chaque découpe de l'ombre (ticket #319, le banc de mesure) : aucune n'en projette
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## La déformation des parcelles (pur, la même que le shader) : la grille tournée, puis ondulée.
static func warp(w: Vector2) -> Vector2:
	var c := cos(ANGLE)
	var s := sin(ANGLE)
	var p := Vector2(c * w.x - s * w.y, s * w.x + c * w.y)
	return p + Vector2(sin(w.y * 0.013) * 9.0 + sin(w.x * 0.021) * 5.0, sin(w.x * 0.011) * 9.0 + sin(w.y * 0.017) * 5.0)


## Le point du monde dont la grille déformée vaut `p` (pur) : quelques itérations suffisent (la déformation est douce).
static func unwarp(p: Vector2) -> Vector2:
	var c := cos(ANGLE)
	var s := sin(ANGLE)
	var w := Vector2(c * p.x + s * p.y, -s * p.x + c * p.y)
	for i in 6:
		var d := p - warp(w)
		w += Vector2(c * d.x + s * d.y, -s * d.x + c * d.y)
	return w


## Les couleurs de la saison (Ambiance) : le sol, le feuillage ; les haies et les peupliers suivent.
func set_season(season: Dictionary) -> void:
	var ground := Color(season.get("sol", "9db886"))
	var leaves := Color(season.get("feuillage", "81a466"))
	_fields.set_shader_parameter("grass", ground)
	_fields.set_shader_parameter("leaves", leaves)
	for h in _hedges:
		h.material_override = Painted.foliage(leaves.darkened(0.12))
	if _poplars != null:
		_poplars.material_override = Painted.foliage(leaves.darkened(0.05))
		_poplars.visible = not season.get("arbres_nus", false)


func _build_fields() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	_fields = ShaderMaterial.new()
	_fields.shader = SHADER
	_fields.set_shader_parameter("noise_tex", Matters.noise_texture())
	_fields.set_shader_parameter("village_radius", village_radius)
	_fields.set_shader_parameter("cell", CELL)
	_fields.set_shader_parameter("angle", ANGLE)
	var mi := MeshInstance3D.new()
	mi.name = "Champs"
	mi.mesh = plane
	mi.material_override = _fields
	mi.position = Vector3(0, -0.03, 0)  # (sous le sol du village, qui le recouvre)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Les deux routes du village continuent tout droit jusqu'à l'horizon, en enrobé.
func _build_roads() -> void:
	var mat := Matters.material("enrobe", ASPHALT, true)
	var half := SIZE / 2.0
	var from := village_radius - 0.5
	for side: float in [-1.0, 1.0]:
		var len := half - from
		var mid := side * (from + len / 2.0)
		_box("Route", Vector3(len, 0.04, road_w), Vector3(mid, 0.0, road_z), mat)
		_box("Route", Vector3(road_w, 0.04, len), Vector3(road_x, 0.0, mid), mat)


## Les haies : le long du bord de certaines parcelles (dans la grille déformée), de NEAR à FAR du centre.
func _build_hedges(density: float) -> void:
	var mesh := _bumpy_mesh(1.0, 6)  # (vues de loin : 6 anneaux suffisent ; 10 en coûtaient 370 000 triangles, #319)
	var xforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 318
	var span := int(FAR / minf(CELL.x, CELL.y)) + 2
	for i in range(-span, span + 1):
		for j in range(-span, span + 1):
			if rng.randf() > 0.42 * density:
				continue
			var horizontal := rng.randf() < 0.5
			var a := Vector2(i * CELL.x, j * CELL.y)
			var b := a + (Vector2(CELL.x, 0) if horizontal else Vector2(0, CELL.y))
			var steps := int(a.distance_to(b) / 2.6)
			for k in steps:
				var w := unwarp(a.lerp(b, (k + 0.5) / steps))
				var r := w.length()
				if r < NEAR or r > FAR or _on_road(w):
					continue
				var next := unwarp(a.lerp(b, (k + 1.5) / steps))
				var dir := (next - w).normalized()
				var basis := Basis(Vector3.UP, atan2(-dir.y, dir.x)).scaled(Vector3(1.9, rng.randf_range(1.1, 1.6), 1.0))
				xforms.append(Transform3D(basis, Vector3(w.x, 0.6, w.y)))
	hedge_count = xforms.size()
	_hedges.append(_multi("Haies", mesh, xforms))


## Les rangées de peupliers : quelques bords de parcelles, un arbre tous les 6 m, troncs et houppiers en colonne.
func _build_poplars(density: float) -> void:
	var crown := _bumpy_mesh(1.0, 8, 2.0)
	var xforms: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 59
	for row in int(9 * density) + 2:
		var j := rng.randi_range(-6, 6)
		var i0 := rng.randi_range(-6, 3)
		var a := Vector2(i0 * CELL.x, j * CELL.y)
		var b := a + Vector2(CELL.x * rng.randi_range(2, 4), 0)
		var steps := int(a.distance_to(b) / 6.0)
		for k in steps:
			var w := unwarp(a.lerp(b, float(k) / steps))
			var r := w.length()
			if r < NEAR + 8.0 or r > FAR or _on_road(w):
				continue
			var h := rng.randf_range(9.0, 12.0)
			xforms.append(Transform3D(Basis().scaled(Vector3(1.5, h / 4.0, 1.5)), Vector3(w.x, h / 2.0 + 2.5, w.y)))
			trunks.append(Transform3D(Basis().scaled(Vector3(0.35, 3.0, 0.35)), Vector3(w.x, 1.5, w.y)))
	poplar_count = xforms.size()
	_poplars = _multi("Peupliers", crown, xforms)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.6
	trunk.bottom_radius = 1.0
	trunk.height = 1.0
	trunk.radial_segments = 8
	var t := _multi("Troncs", trunk, trunks)
	t.material_override = Painted.material(Color("6f6253"))


## Une ferme au carré en brique : le logis, la grange, l'étable, leurs toits de tuile, la cour.
func _build_farm(at: Vector3, rot: float) -> void:
	var farm := Node3D.new()
	farm.name = "Ferme"
	farm.position = at
	farm.rotation.y = rot
	add_child(farm)
	var brick := Matters.material("brique", Color("a85a40"), true)
	var roof := Matters.material("tuile", Color("b4603f"), true)
	for b: Array in [[Vector3(16, 5, 7), Vector3(0, 0, -8)], [Vector3(7, 6, 18), Vector3(-11.5, 0, 2)],
			[Vector3(7, 4.5, 14), Vector3(11.5, 0, 0)]]:
		var s: Vector3 = b[0]
		var p: Vector3 = b[1]
		_box("Mur", s, p + Vector3(0, s.y / 2.0, 0), brick, farm)
		var prism := PrismMesh.new()
		var long_x := s.x > s.z
		prism.size = Vector3((s.z if long_x else s.x) + 0.6, s.y * 0.6, (s.x if long_x else s.z) + 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = prism
		mi.material_override = roof
		mi.position = p + Vector3(0, s.y + s.y * 0.3, 0)
		mi.rotation.y = PI / 2.0 if long_x else 0.0
		farm.add_child(mi)
	_box("Cour", Vector3(16, 0.04, 14), Vector3(0, 0.01, 2), Matters.material("terre", Color("7a5d44"), true), farm)


## Le clocher du village voisin : une tour de brique, sa flèche d'ardoise, une nef basse.
func _build_far_church(at: Vector3) -> void:
	var g := Node3D.new()
	g.name = "ClocherVoisin"
	g.position = at
	add_child(g)
	var brick := Matters.material("brique", Color("9e5038"), true)
	_box("Tour", Vector3(5, 16, 5), Vector3(0, 8, 0), brick, g)
	_box("Nef", Vector3(9, 8, 22), Vector3(0, 4, 13), brick, g)
	var spire := CylinderMesh.new()
	spire.top_radius = 0.05
	spire.bottom_radius = 3.6
	spire.height = 13.0
	spire.radial_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = spire
	mi.material_override = Matters.material("ardoise", Color("4f5a66"), true)
	mi.position = Vector3(0, 16 + 6.5, 0)
	mi.rotation.y = PI / 4.0
	g.add_child(mi)


## Le terril : un cône de schiste, sombre, que l'herbe a commencé à gagner.
func _build_terril(at: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 6.0
	cone.bottom_radius = 75.0
	cone.height = 48.0
	cone.radial_segments = 28
	cone.rings = 6
	var mi := MeshInstance3D.new()
	mi.name = "Terril"
	mi.mesh = cone
	mi.material_override = Matters.material("terre", Color("4d4a44"), true)
	mi.position = at + Vector3(0, 24.0, 0)
	add_child(mi)


func _on_road(w: Vector2) -> bool:
	return absf(w.y - road_z) < road_w + 2.5 or absf(w.x - road_x) < road_w + 2.5


func _box(n: String, size: Vector3, pos: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Où chaque groupe est planté (nom -> Array[Vector3]) : le serveur de rendu sans écran ne rend pas les instances.
var planted := {}


func _multi(n: String, mesh: Mesh, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	planted[n] = xforms.map(func(t: Transform3D) -> Vector3: return t.origin)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	add_child(mmi)
	return mmi


## Un volume de feuillage bosselé (pas une sphère lisse), de rayon `r`, étiré en hauteur de `tall`.
static func _bumpy_mesh(r: float, segments: int, tall := 1.0) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = 2.0 * r * tall
	sphere.radial_segments = segments * 2
	sphere.rings = segments
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = 318
	noise.frequency = 1.6
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + 0.16 * noise.get_noise_3dv(v))
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	return st.commit()
