class_name GrandPlace
extends Node3D
## La Grand-Place refaite autour de la mairie à beffroi (ticket #317, docs/systemes/13-nouvelle-image.md, étape 6 ;
## charte 3.8 « chaque rue a quelque chose à regarder »).
##
## - les pavés : la matière « pave » de `Matters`, fixe dans le monde ;
## - les fanions : des guirlandes de petits triangles de tissu, de la façade aux lampadaires et à l'arbre, au-dessus
##   des têtes (plus de 1,9 m au plus bas) ; elles se balancent doucement au vent, chacune à son rythme ;
## - les pigeons (`Pigeons`) ;
## - un vélo garé contre le lampadaire, à côté des panneaux d'affichage ;
## - les affiches drôles des panneaux d'affichage et l'ardoise de l'estaminet (data/affiches.json).
## Fanions et affiches sont du décor sans collision ; le vélo et le chevalet ont la leur.

const PENNANT_STEP := 0.3  ## (mètres) un fanion tous les 30 cm
const PENNANT_W := 0.2
const PENNANT_H := 0.2
const MIN_HEIGHT := 1.9  ## (mètres) le bas d'un fanion, au plus bas de la guirlande : on passe dessous
const COLORS := [Color("2d55a5"), Color("f7f5ef"), Color("d8453a"), Color("f2c230"), Color("4f8a5f"), Color("f08a24")]
## [de, à, creux (m)] : les guirlandes (de la façade de la mairie aux lampadaires et à l'arbre de l'ouest)
const GARLANDS := [
	[Vector3(-2.25, 2.3, -3.86), Vector3(-3.0, 2.3, Village.LAMP_NEAR_Z), 0.14],
	[Vector3(2.25, 2.3, -3.86), Vector3(3.0, 2.3, Village.LAMP_NEAR_Z), 0.14],
	[Vector3(-3.55, 2.3, -3.86), Vector3(-6.3, 2.2, -3.0), 0.1],
	[Vector3(3.55, 2.3, -3.86), Vector3(Village.ROAD_X - Village.ROAD_W / 2.0 - 0.53, 2.25, -4.0), 0.12],
]
const NEW_LAMP := Vector3(3.0, 0, Village.LAMP_NEAR_Z)  ## le lampadaire qui fait pendant à celui de l'ouest (une guirlande y tient)
const BIKE_AT := Vector3(Village.ROAD_X - Village.ROAD_W / 2.0 - 0.6, 0, -2.3)  ## contre le lampadaire, sur le trottoir (#400)
const CHEVALET_AT := Vector3(15.0, 0, 5.3)  ## au coin du café (l'estaminet), face à la route, hors de la chaussée (#400)
const SHEETS := [Vector2(-0.3, 1.45), Vector2(0.15, 1.38), Vector2(0.32, 1.12), Vector2(-0.2, 1.1)]  ## (x, y) les feuilles du modèle

var garlands: Array[Node3D] = []
var pigeons: Pigeons
var village: Village
var _t := 0.0


func _init() -> void:
	name = "GrandPlace"


## Construit la place dans le village (appelé par Village._build_place).
func build(v: Village) -> void:
	village = v
	for g: Array in GARLANDS:
		garlands.append(_garland(g[0], g[1], g[2]))
	pigeons = Pigeons.new()
	v.add_child(pigeons)
	_bike()
	_posters()
	_chevalet()


## Le sol pavé (ticket #317) : la matière « pave », fixe dans le monde (les joints ne glissent pas d'un bloc à l'autre).
static func pave(mi: MeshInstance3D) -> void:
	mi.material_override = Matters.material("pave", Color.WHITE, true)


## Les points d'une guirlande : une chaînette (approchée par une parabole) de `a` à `b`, creusée de `sag` au milieu.
static func rope_points(a: Vector3, b: Vector3, sag: float, step: float) -> PackedVector3Array:
	var n := maxi(2, int(ceil(a.distance_to(b) / step)))
	var out := PackedVector3Array()
	for i in n + 1:
		var k := float(i) / n
		out.append(a.lerp(b, k) + Vector3.DOWN * sag * 4.0 * k * (1.0 - k))
	return out


func _garland(a: Vector3, b: Vector3, sag: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Fanions%d" % garlands.size()
	node.position = a  # (le balancement tourne autour de la corde, depuis ce bout-là)
	add_child(node)
	var pts := rope_points(Vector3.ZERO, b - a, sag, PENNANT_STEP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := (b - a).cross(Vector3.UP).normalized() * 0.006
	for i in pts.size() - 1:  # la cordelette : un ruban fin, vu de partout
		var p := pts[i]
		var q := pts[i + 1]
		st.set_color(Color("3a3530"))
		for d: Vector3 in [side, Vector3.UP * 0.006]:
			st.add_vertex(p - d); st.add_vertex(q - d); st.add_vertex(q + d)
			st.add_vertex(p - d); st.add_vertex(q + d); st.add_vertex(p + d)
		# un fanion : un triangle de tissu sous la corde, la pointe en bas
		var c: Color = COLORS[(i + garlands.size() * 2) % COLORS.size()]
		var dir := (q - p).normalized()
		var mid := p.lerp(q, 0.5)
		st.set_color(c)
		st.add_vertex(mid - dir * PENNANT_W / 2.0)
		st.add_vertex(mid + dir * PENNANT_W / 2.0)
		st.add_vertex(mid + Vector3.DOWN * PENNANT_H)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Guirlande"
	mi.mesh = st.commit()
	var mat := (Matters.material("tissu", Color.WHITE)).duplicate() as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.set_meta("decor_ignore", true)  # (du tissu léger : pas une pièce du contrôle du décor)
	node.add_child(mi)
	node.set_meta("corde", b - a)
	node.set_meta("phase", garlands.size() * 1.7)
	return node


## Le plus bas d'une guirlande (le bas de ses fanions), dans le monde : on doit pouvoir passer dessous.
static func lowest(a: Vector3, b: Vector3, sag: float) -> float:
	var low := INF
	for p in rope_points(a, b, sag, PENNANT_STEP):
		low = minf(low, p.y - PENNANT_H)
	return low


func _process(delta: float) -> void:
	_t += delta
	for g in garlands:  # le vent : chaque guirlande se balance autour de sa corde, doucement, à son rythme
		var axis: Vector3 = (g.get_meta("corde") as Vector3).normalized()
		var ph := float(g.get_meta("phase"))
		var angle := sin(_t * 0.9 + ph) * 0.1 + sin(_t * 2.3 + ph * 2.0) * 0.03
		g.basis = Basis(axis, angle)


func _bike() -> void:
	var bike := Models.instance("velo")  # (kit Blender) : garé contre le lampadaire, la roue avant tournée
	bike.name = "Velo"
	bike.position = BIKE_AT
	bike.rotation = Vector3(0, 0.15, -0.1)  # un peu de biais, penché sur sa béquille
	village.add_child(bike)
	village._solid(Vector3(0.4, 1.0, 1.2), BIKE_AT + Vector3(0, 0.5, 0), 0.15)


static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/affiches.json"))
		_data = d if d is Dictionary else {}
	return _data


## Les affiches drôles, sur les feuilles punaisées des panneaux d'affichage (data/affiches.json).
func _posters() -> void:
	var texts: Array = data().get("panneaux", [])
	var k := 0
	for at: Vector3 in village.notice_boards:
		for s: Vector2 in SHEETS:
			if k >= texts.size():
				return
			var t: Array = texts[k]
			var title := village.label(str(t[0]), at + Vector3(s.x, s.y + 0.1, 0.058), 9, Palette.INK, null, Fonts.text_bold())
			title.name = "Affiche%d" % k
			var body := village.label(str(t[1]), at + Vector3(s.x, s.y - 0.03, 0.058), 6, Palette.INK, null, Fonts.text())
			body.name = "AfficheTexte%d" % k
			k += 1


## L'ardoise de l'estaminet (le café-tabac), sur le trottoir de sa terrasse.
func _chevalet() -> void:
	var c := Node3D.new()
	c.name = "Chevalet"
	c.position = CHEVALET_AT
	c.rotation.y = PI  # (le modèle regarde +z ; l'estaminet regarde la route, vers -z)
	village.add_child(c)
	c.add_child(Models.instance("chevalet"))
	var menu: Dictionary = data().get("chevalet", {})
	var board := Node3D.new()
	board.position = Vector3(0, 0.55, 0.142)
	board.rotation.x = -0.2
	c.add_child(board)
	village.label(str(menu.get("titre", "")), Vector3(0, 0.27, 0), 14, Color("f3efe4"), board, Fonts.text_bold())
	village.label(str(menu.get("texte", "")), Vector3(0, -0.06, 0), 11, Color("f3efe4"), board, Fonts.text())
	village._solid(Vector3(0.66, 1.0, 0.45), CHEVALET_AT + Vector3(0, 0.5, 0))
