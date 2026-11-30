class_name DecorShowcase
extends Node3D
## MAQUETTE à valider : des graphismes moins cubiques (`--vitrine-decor=actuel|a|b`). Une maison, la camionnette de
## M. Calculo, un arbre, un lampadaire et un banc, avec des personnages pour l'échelle, dans trois styles :
##   actuel  les cubes d'aujourd'hui ;
##   a       « adouci » : arêtes biseautées, volumes arrondis, toit qui déborde, cadres de fenêtres ;
##   b       « formes et courbes » : arches, tuiles rondes, volets, soubassement, corniche, camionnette galbée.
## Même direction artistique : matière peinte, palette, sans contour.

var style := "actuel"
var shot := ""
var _frame := 0


func _init(args: Dictionary) -> void:
	name = "VitrineDecor"
	style = str(args.get("vitrine-decor", "actuel"))
	shot = str(args.get("screenshot", ""))


func _ready() -> void:
	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(40, 0.2, 40)
	ground.mesh = gm
	ground.position.y = -0.1
	ground.material_override = Painted.material(Palette.GROUND)
	add_child(ground)
	var road := Node3D.new()
	add_child(road)
	_box(road, Vector3(40, 0.04, 2.8), Vector3(0, 0.02, 3.2), Palette.ROAD)
	_house(Vector3(-4.6, 0, -1.0))
	_van(Vector3(0.9, 0, 1.0))
	_tree(Vector3(5.4, 0, -1.2))
	_lamp(Vector3(3.2, 0, 1.6))
	_bench(Vector3(4.4, 0, 0.9))
	for p: Array in [["maire", Vector3(-2.6, 0, 1.4), 0.3], ["agent", Vector3(2.6, 0, 1.9), -0.4]]:
		var m := PersonModel.new()
		m.apply_role(p[0])
		m.position = p[1]
		m.rotation.y = p[2]
		add_child(m)
	var cam := Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.position = Vector3(0.4, 4.6, 10.5)
	cam.look_at(Vector3(0.4, 1.2, 0))
	var label := Label3D.new()
	label.text = {"actuel": "Actuel", "a": "A · adouci", "b": "B · formes et courbes"}.get(style, style)
	label.font = Fonts.title()
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = Palette.INK
	label.outline_size = 0
	label.position = Vector3(0.4, 4.4, -3.5)
	add_child(label)


func _process(_delta: float) -> void:
	_frame += 1
	if shot != "" and _frame == 20:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


# ---------------------------------------------------------------- outils

func _box(parent: Node3D, s: Vector3, pos: Vector3, c: Color, bevel := 0.0, rot := Vector3.ZERO) -> MeshInstance3D:
	if style == "actuel" or bevel <= 0.0:
		var m := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = s
		m.mesh = mesh
		m.material_override = Painted.material(c)
		m.position = pos
		m.rotation = rot
		parent.add_child(m)
		return m
	return Shapes.cbox(parent, s, pos, c, bevel, rot)


func _soft(bevel: float) -> float:
	return 0.0 if style == "actuel" else (bevel if style == "a" else bevel * 1.6)


# ---------------------------------------------------------------- la maison

func _house(at: Vector3) -> void:
	var h := Node3D.new()
	h.position = at
	add_child(h)
	var w := 3.5
	var d := 2.7
	var wall := Color("f3e2c4")
	_box(h, Vector3(w, 2.3, d), Vector3(0, 1.15, 0), wall, _soft(0.08))
	if style == "actuel":
		var roof := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(w + 0.4, 1.3, d + 0.3)
		roof.mesh = pm
		roof.material_override = Painted.material(Palette.ROOF_DARK)
		roof.position = Vector3(0, 2.3 + 0.65, 0)
		h.add_child(roof)
		_box(h, Vector3(0.6, 1.65, 0.04), Vector3(0, 0.825, d / 2.0 + 0.01), Palette.WOOD_DARK)
		for s: float in [-1.0, 1.0]:
			_box(h, Vector3(0.5, 0.55, 0.04), Vector3(s * w * 0.3, 1.35, d / 2.0 + 0.01), Palette.WINDOW)
		return
	# soubassement en pierre et corniche
	_box(h, Vector3(w + 0.08, 0.35, d + 0.08), Vector3(0, 0.175, 0), Palette.STONE, 0.05)
	_box(h, Vector3(w + 0.14, 0.12, d + 0.14), Vector3(0, 2.32, 0), Palette.WALL_INNER, 0.04)
	var gable := MeshInstance3D.new()  # les pignons : le triangle de mur sous le toit
	var gm := PrismMesh.new()
	gm.size = Vector3(w, 1.15, d)
	gable.mesh = gm
	gable.material_override = Painted.material(wall)
	gable.position = Vector3(0, 2.38 + 0.575, 0)
	h.add_child(gable)
	# le toit : deux pans épais qui débordent, un faîtage
	var slope := atan2(1.3, w / 2.0 + 0.3)
	var pan_len := sqrt(pow(w / 2.0 + 0.45, 2) + 1.3 * 1.3)
	for s: float in [-1.0, 1.0]:
		var pan := Node3D.new()
		pan.position = Vector3(s * (w / 4.0 + 0.1), 2.38 + 0.65, 0)
		pan.rotation.z = -s * slope
		h.add_child(pan)
		_box(pan, Vector3(pan_len, 0.14, d + 0.6), Vector3.ZERO, Palette.ROOF_DARK, 0.05)
		if style == "b":  # les tuiles rondes, rang par rang
			for i in 7:
				var z := -d / 2.0 - 0.2 + i * (d + 0.4) / 6.0
				Shapes.cylinder(pan, 0.08, 0.08, pan_len - 0.05, Vector3(0, 0.08, z), Palette.ROOF, 8, Vector3(0, 0, PI / 2.0))
	_box(h, Vector3(0.24, 0.22, d + 0.65), Vector3(0, 2.38 + 1.3 + 0.05, 0), Palette.ROOF, 0.07)
	# cheminée
	_box(h, Vector3(0.42, 1.0, 0.42), Vector3(w * 0.25, 3.4, -0.5), Palette.STONE, 0.04)
	_box(h, Vector3(0.52, 0.1, 0.52), Vector3(w * 0.25, 3.92, -0.5), Palette.STONE.darkened(0.1), 0.03)
	# la porte : encadrement, marche, (b) haut en arche et petite marquise
	var front := d / 2.0
	_box(h, Vector3(0.78, 1.82, 0.08), Vector3(0, 0.91 + 0.0, front + 0.02), Palette.WALL_INNER, 0.03)
	_box(h, Vector3(0.6, 1.65, 0.06), Vector3(0, 0.825, front + 0.05), Palette.WOOD_DARK, 0.02)
	_box(h, Vector3(0.9, 0.12, 0.4), Vector3(0, 0.06, front + 0.22), Palette.STONE, 0.03)
	Shapes.sphere(h, 0.035, Vector3(0.2, 0.85, front + 0.1), Palette.YELLOW)
	if style == "b":
		Shapes.cylinder(h, 0.39, 0.39, 0.08, Vector3(0, 1.65, front + 0.02), Palette.WALL_INNER, 16, Vector3(PI / 2.0, 0, 0))
		Shapes.cylinder(h, 0.3, 0.3, 0.07, Vector3(0, 1.65, front + 0.05), Palette.WOOD_DARK, 16, Vector3(PI / 2.0, 0, 0))
		_box(h, Vector3(1.2, 0.08, 0.5), Vector3(0, 2.15, front + 0.25), Palette.ROOF, 0.03, Vector3(-0.25, 0, 0))
	# les fenêtres : cadre, appui, (b) volets et jardinière, haut en arche
	for s: float in [-1.0, 1.0]:
		var wx := s * w * 0.3
		_box(h, Vector3(0.66, 0.72, 0.07), Vector3(wx, 1.38, front + 0.02), Palette.WALL_INNER, 0.025)
		_box(h, Vector3(0.52, 0.58, 0.06), Vector3(wx, 1.38, front + 0.04), Palette.WINDOW, 0.015)
		_box(h, Vector3(0.04, 0.58, 0.07), Vector3(wx, 1.38, front + 0.05), Palette.WALL_INNER)
		_box(h, Vector3(0.78, 0.07, 0.18), Vector3(wx, 1.0, front + 0.08), Palette.STONE, 0.02)
		if style == "b":
			Shapes.cylinder(h, 0.33, 0.33, 0.07, Vector3(wx, 1.67, front + 0.02), Palette.WALL_INNER, 16, Vector3(PI / 2.0, 0, 0))
			Shapes.cylinder(h, 0.26, 0.26, 0.06, Vector3(wx, 1.67, front + 0.04), Palette.WINDOW, 16, Vector3(PI / 2.0, 0, 0))
			for side: float in [-1.0, 1.0]:  # volets à lames
				var shutter := Node3D.new()
				shutter.position = Vector3(wx + side * 0.48, 1.42, front + 0.06)
				h.add_child(shutter)
				_box(shutter, Vector3(0.26, 0.8, 0.04), Vector3.ZERO, Color("4f7f9c"), 0.015)
				for k in 5:
					_box(shutter, Vector3(0.22, 0.03, 0.03), Vector3(0, -0.3 + k * 0.15, 0.03), Color("4f7f9c").darkened(0.15))
			_box(h, Vector3(0.62, 0.16, 0.18), Vector3(wx, 0.9, front + 0.12), Palette.WOOD, 0.03)
			for k in 4:
				Shapes.sphere(h, 0.07, Vector3(wx - 0.21 + k * 0.14, 1.03, front + 0.13), [Palette.RED, Palette.YELLOW][k % 2] as Color)


# ---------------------------------------------------------------- la camionnette

func _van(at: Vector3) -> void:
	var v := Node3D.new()
	v.position = at
	v.scale = Vector3.ONE * 1.6
	add_child(v)
	if style == "actuel":
		_box(v, Vector3(1.5, 0.85, 0.95), Vector3(-0.2, 0.6, 0), Palette.WHITE)
		_box(v, Vector3(0.55, 0.6, 0.93), Vector3(0.82, 0.48, 0), Palette.WHITE)
		_box(v, Vector3(0.04, 0.3, 0.8), Vector3(1.1, 0.6, 0), Palette.WINDOW)
		_box(v, Vector3(1.4, 0.1, 0.02), Vector3(-0.2, 0.4, 0.48), Palette.BLUE)
		for w: Vector3 in [Vector3(-0.6, 0.15, 0.45), Vector3(0.75, 0.15, 0.45), Vector3(-0.6, 0.15, -0.45), Vector3(0.75, 0.15, -0.45)]:
			Shapes.cylinder(v, 0.15, 0.15, 0.12, w, Palette.METAL, 10, Vector3(PI / 2.0, 0, 0))
		return
	var r := 0.12 if style == "a" else 0.2
	_box(v, Vector3(1.5, 0.9, 0.98), Vector3(-0.2, 0.62, 0), Palette.WHITE, r)  # la caisse
	_box(v, Vector3(0.62, 0.62, 0.96), Vector3(0.82, 0.5, 0), Palette.WHITE, r * 0.9)  # la cabine
	if style == "b":  # le capot qui descend, le pare-chocs, les phares
		_box(v, Vector3(0.36, 0.34, 0.94), Vector3(1.15, 0.36, 0), Palette.WHITE, 0.12)
		_box(v, Vector3(0.1, 0.12, 1.0), Vector3(1.32, 0.2, 0), Palette.METAL, 0.04)
		for z: float in [-0.32, 0.32]:
			Shapes.cylinder(v, 0.07, 0.07, 0.04, Vector3(1.33, 0.4, z), Color("fff3c4"), 12, Vector3(0, 0, PI / 2.0))
		_box(v, Vector3(0.05, 0.12, 0.08), Vector3(1.0, 0.72, 0.53), Palette.METAL, 0.02)  # rétroviseur
	_box(v, Vector3(0.05, 0.32, 0.82), Vector3(1.12, 0.66, 0), Palette.WINDOW, 0.03)
	_box(v, Vector3(0.36, 0.28, 0.03), Vector3(0.8, 0.64, 0.48), Palette.WINDOW, 0.02)
	_box(v, Vector3(1.4, 0.1, 0.02), Vector3(-0.2, 0.42, 0.495), Palette.BLUE, 0.01)
	for w: Vector3 in [Vector3(-0.6, 0.17, 0.43), Vector3(0.78, 0.17, 0.43), Vector3(-0.6, 0.17, -0.43), Vector3(0.78, 0.17, -0.43)]:
		Shapes.cylinder(v, 0.17, 0.17, 0.13, w, Palette.INK, 16, Vector3(PI / 2.0, 0, 0))
		Shapes.cylinder(v, 0.08, 0.08, 0.14, w, Palette.METAL.lightened(0.4), 12, Vector3(PI / 2.0, 0, 0))  # l'enjoliveur


# ---------------------------------------------------------------- arbre, lampadaire, banc

func _tree(at: Vector3) -> void:
	var t := Node3D.new()
	t.position = at
	add_child(t)
	var s := 1.5
	if style == "actuel":
		_box(t, Vector3(0.24, 1.0, 0.24), Vector3(0, 0.5, 0), Palette.TRUNK)
		_box(t, Vector3(1, 0.9, 1) * s, Vector3(0, 0.95 + 0.45 * s, 0), Palette.LEAVES[0])
		_box(t, Vector3(0.55, 0.5, 0.55) * s, Vector3(0, 0.95 + 1.15 * s, 0), Palette.LEAVES[0], 0.0, Vector3(0, 0.7, 0))
		return
	Shapes.cylinder(t, 0.1, 0.17, 1.4, Vector3(0, 0.7, 0), Palette.TRUNK, 8)
	for b: Array in [[Vector3(0.18, 1.2, 0), Vector3(0.6, 0.12, 0.12), 0.5]]:  # une branche
		_box(t, b[1], b[0], Palette.TRUNK, 0.03, Vector3(0, 0, b[2]))
	var blobs := [[Vector3(0, 1.9, 0), 0.85], [Vector3(0.55, 1.6, 0.2), 0.6], [Vector3(-0.5, 1.7, -0.15), 0.62],
		[Vector3(0.1, 2.45, -0.1), 0.6]]
	if style == "b":
		blobs.append([Vector3(-0.2, 1.55, 0.5), 0.5])
		blobs.append([Vector3(0.35, 2.15, -0.45), 0.5])
	for i in blobs.size():
		Shapes.sphere(t, blobs[i][1], blobs[i][0], Palette.LEAVES[i % 3], Vector3(1, 0.85, 1))


func _lamp(at: Vector3) -> void:
	var l := Node3D.new()
	l.position = at
	add_child(l)
	if style == "actuel":
		Shapes.cylinder(l, 0.04, 0.05, 2.4, Vector3(0, 1.2, 0), Palette.METAL, 4)
		_box(l, Vector3(0.26, 0.1, 0.26), Vector3(0, 2.45, 0), Palette.METAL)
		return
	Shapes.cylinder(l, 0.12, 0.14, 0.3, Vector3(0, 0.15, 0), Palette.METAL, 12)  # le socle
	Shapes.cylinder(l, 0.04, 0.06, 2.4, Vector3(0, 1.4, 0), Palette.METAL, 12)
	Shapes.cylinder(l, 0.16, 0.08, 0.32, Vector3(0, 2.7, 0), Palette.METAL, 6)  # la lanterne
	Shapes.cylinder(l, 0.12, 0.12, 0.2, Vector3(0, 2.52, 0), Color("ffe6a3"), 6)
	Shapes.cylinder(l, 0.0, 0.2, 0.16, Vector3(0, 2.94, 0), Palette.METAL, 6)
	if style == "b":
		Shapes.sphere(l, 0.05, Vector3(0, 3.06, 0), Palette.METAL)
		for k in 3:  # les anneaux décoratifs
			Shapes.cylinder(l, 0.07, 0.07, 0.04, Vector3(0, 0.5 + k * 0.7, 0), Palette.METAL.lightened(0.15), 12)


func _bench(at: Vector3) -> void:
	var b := Node3D.new()
	b.position = at
	b.rotation.y = -0.3
	add_child(b)
	if style == "actuel":
		_box(b, Vector3(1.1, 0.07, 0.32), Vector3(0, 0.36, 0), Palette.WOOD)
		_box(b, Vector3(1.1, 0.28, 0.06), Vector3(0, 0.58, -0.14), Palette.WOOD)
		for a: float in [-0.45, 0.45]:
			_box(b, Vector3(0.07, 0.36, 0.3), Vector3(a, 0.18, 0), Palette.METAL)
		return
	for k in 3:  # l'assise en lattes
		_box(b, Vector3(1.2, 0.05, 0.09), Vector3(0, 0.38, -0.1 + k * 0.1), Palette.WOOD, 0.015)
	for k in 2:  # le dossier en lattes, un peu penché
		_box(b, Vector3(1.2, 0.08, 0.04), Vector3(0, 0.55 + k * 0.13, -0.2 - k * 0.03), Palette.WOOD, 0.015, Vector3(-0.2, 0, 0))
	for a: float in [-0.5, 0.5]:  # les pieds en fonte
		if style == "b":  # pieds en fonte, en « A », et l'accoudoir arrondi
			for z: float in [-1.0, 1.0]:
				_box(b, Vector3(0.05, 0.42, 0.05), Vector3(a, 0.19, z * 0.1), Palette.METAL, 0.015, Vector3(z * 0.35, 0, 0))
			_box(b, Vector3(0.05, 0.4, 0.05), Vector3(a, 0.55, -0.2), Palette.METAL, 0.015, Vector3(-0.2, 0, 0))
			Shapes.cylinder(b, 0.035, 0.035, 0.36, Vector3(a, 0.6, 0.0), Palette.METAL, 10, Vector3(PI / 2.0, 0, 0))
		else:
			_box(b, Vector3(0.05, 0.38, 0.3), Vector3(a, 0.19, 0), Palette.METAL, 0.02)
