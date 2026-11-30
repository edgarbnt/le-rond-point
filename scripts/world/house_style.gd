class_name HouseStyle
extends RefCounted
## Les maisons du village dans le visuel B « formes et courbes » (ticket #152, maquette #150 validée par l'auteur) :
## arêtes biseautées, soubassement en pierre, corniche, pignons, toit épais qui déborde avec tuiles rondes et faîtage,
## cheminée, fenêtres et porte en arche, volets à lames, jardinières fleuries, marquise. Même matière peinte.
## La collision reste le bloc des murs (plan au sol inchangé).

const HEIGHT := 2.3  ## Village.HOUSE_H
const ROOF_H := 1.3
const SHUTTERS := [Color("4a6f8f"), Color("4f8a5f"), Color("b84a35"), Color("6d5f4d")]  ## tirés de la palette (bleu, vert, rouge, bois)


## Construit une maison de largeur `w` (x) et de profondeur `d` (z), porte vers +z, sous `parent`.
static func build(parent: Node3D, w: float, d: float, wall: Color, variant: int) -> void:
	var front := d / 2.0
	Shapes.cbox(parent, Vector3(w, HEIGHT, d), Vector3(0, HEIGHT / 2.0, 0), wall, 0.12)  # les murs
	Shapes.cbox(parent, Vector3(w + 0.08, 0.35, d + 0.08), Vector3(0, 0.175, 0), Palette.STONE, 0.05)  # soubassement
	Shapes.cbox(parent, Vector3(w + 0.14, 0.12, d + 0.14), Vector3(0, HEIGHT + 0.02, 0), Palette.WALL_INNER, 0.04)  # corniche
	gables(parent, w, d, HEIGHT + 0.08, ROOF_H, wall)
	roof(parent, w, d, HEIGHT + 0.08, ROOF_H)
	var chimney_x := w * (0.25 if variant % 2 == 0 else -0.25)  # la cheminée
	Shapes.cbox(parent, Vector3(0.42, 1.0, 0.42), Vector3(chimney_x, HEIGHT + 1.1, -0.5), Palette.STONE, 0.04)
	Shapes.cbox(parent, Vector3(0.52, 0.1, 0.52), Vector3(chimney_x, HEIGHT + 1.62, -0.5), Palette.STONE.darkened(0.1), 0.03)
	_door(parent, front, variant)
	var shutter: Color = SHUTTERS[variant % SHUTTERS.size()]
	for s: float in [-1.0, 1.0]:
		_window(parent, s * w * 0.3, front, shutter)


## Deux pans épais qui débordent, couverts de tuiles rondes, et le faîtage (maisons, mairie, lieux visitables).
## Le faîtage court le long de z ; `base` : la hauteur du bas du toit ; `roof_h` : la hauteur du toit.
static func roof(parent: Node3D, w: float, d: float, base: float, roof_h: float, tile := Palette.ROOF,
		under := Palette.ROOF_DARK) -> void:
	var slope := atan2(roof_h, w / 2.0 + 0.3)
	var pan_len := sqrt(pow(w / 2.0 + 0.45, 2) + roof_h * roof_h)
	var rows := maxi(5, roundi((d + 0.4) / 0.42))
	for s: float in [-1.0, 1.0]:
		var pan := Node3D.new()
		pan.position = Vector3(s * (w / 4.0 + 0.1), base + roof_h / 2.0, 0)
		pan.rotation.z = -s * slope
		parent.add_child(pan)
		Shapes.cbox(pan, Vector3(pan_len, 0.14, d + 0.6), Vector3.ZERO, under, 0.05)
		for i in rows:
			var z := -d / 2.0 - 0.2 + i * (d + 0.4) / (rows - 1)
			Shapes.cylinder(pan, 0.08, 0.08, pan_len - 0.05, Vector3(0, 0.08, z), tile, 8, Vector3(0, 0, PI / 2.0))
	Shapes.cbox(parent, Vector3(0.24, 0.22, d + 0.65), Vector3(0, base + roof_h + 0.05, 0), tile, 0.07)


## Les pignons : le triangle de mur sous le toit.
static func gables(parent: Node3D, w: float, d: float, base: float, roof_h: float, wall: Color) -> void:
	var gable := MeshInstance3D.new()
	var gm := PrismMesh.new()
	gm.size = Vector3(w, roof_h - 0.15, d)
	gable.mesh = gm
	gable.material_override = Painted.material(wall)
	gable.position = Vector3(0, base + (roof_h - 0.15) / 2.0, 0)
	parent.add_child(gable)


## Une fenêtre en arche (publique : mairie, lieux visitables), volets facultatifs.
static func arched_window(parent: Node3D, x: float, y: float, front: float, shutter := Color.TRANSPARENT, planter := true) -> void:
	if shutter.a > 0.0:
		_window_at(parent, x, y, front, shutter, planter)
	else:
		_frame_and_glass(parent, x, y, front)
		Shapes.cbox(parent, Vector3(0.78, 0.07, 0.18), Vector3(x, y - 0.33, front + 0.08), Palette.STONE, 0.02)


## La porte en arche, son encadrement, sa marche, sa poignée et une petite marquise.
static func _door(parent: Node3D, front: float, variant: int) -> void:
	Shapes.cbox(parent, Vector3(0.78, 1.66, 0.08), Vector3(0, 0.83, front + 0.02), Palette.WALL_INNER, 0.03)
	Shapes.node(Shapes.half_disc(0.39, 0.08, 14), Vector3(0, 1.66, front + 0.02), Palette.WALL_INNER, parent)
	Shapes.cbox(parent, Vector3(0.6, 1.62, 0.06), Vector3(0, 0.81, front + 0.05), Palette.WOOD_DARK, 0.02)
	Shapes.node(Shapes.half_disc(0.3, 0.06, 12), Vector3(0, 1.62, front + 0.05), Palette.WOOD_DARK, parent)
	Shapes.cbox(parent, Vector3(0.9, 0.12, 0.4), Vector3(0, 0.06, front + 0.22), Palette.STONE, 0.03)
	Shapes.sphere(parent, 0.035, Vector3(0.2, 0.85, front + 0.1), Palette.YELLOW)
	if variant % 3 != 2:  # une marquise, pas sur toutes les maisons
		Shapes.cbox(parent, Vector3(1.2, 0.08, 0.5), Vector3(0, 2.18, front + 0.25), Palette.ROOF, 0.03, Vector3(-0.25, 0, 0))


## Une fenêtre en arche : encadrement, vitre, meneau, appui, volets à lames, jardinière fleurie.
static func _window(parent: Node3D, x: float, front: float, shutter: Color) -> void:
	_window_at(parent, x, 1.3, front, shutter, true)


static func _frame_and_glass(parent: Node3D, x: float, y: float, front: float) -> void:
	Shapes.cbox(parent, Vector3(0.66, 0.6, 0.07), Vector3(x, y, front + 0.02), Palette.WALL_INNER, 0.025)
	Shapes.node(Shapes.half_disc(0.33, 0.07, 12), Vector3(x, y + 0.3, front + 0.02), Palette.WALL_INNER, parent)
	Shapes.cbox(parent, Vector3(0.52, 0.5, 0.06), Vector3(x, y, front + 0.04), Palette.WINDOW, 0.015)
	Shapes.node(Shapes.half_disc(0.26, 0.06, 12), Vector3(x, y + 0.25, front + 0.04), Palette.WINDOW, parent)
	Shapes.cbox(parent, Vector3(0.04, 0.72, 0.07), Vector3(x, y + 0.08, front + 0.05), Palette.WALL_INNER)  # meneau


static func _window_at(parent: Node3D, x: float, y: float, front: float, shutter: Color, planter: bool) -> void:
	_frame_and_glass(parent, x, y, front)
	Shapes.cbox(parent, Vector3(0.78, 0.07, 0.18), Vector3(x, y - 0.33, front + 0.08), Palette.STONE, 0.02)  # appui
	for side: float in [-1.0, 1.0]:  # les volets à lames
		var sh := Node3D.new()
		sh.position = Vector3(x + side * 0.48, y + 0.06, front + 0.06)
		parent.add_child(sh)
		Shapes.cbox(sh, Vector3(0.26, 0.84, 0.04), Vector3.ZERO, shutter, 0.015)
		for k in 5:
			Shapes.cbox(sh, Vector3(0.22, 0.03, 0.03), Vector3(0, -0.32 + k * 0.16, 0.03), shutter.darkened(0.15), 0.005)
	if not planter:
		return
	Shapes.cbox(parent, Vector3(0.62, 0.16, 0.18), Vector3(x, y - 0.43, front + 0.12), Palette.WOOD, 0.03)  # jardinière
	for k in 4:
		Shapes.sphere(parent, 0.07, Vector3(x - 0.21 + k * 0.14, y - 0.3, front + 0.13), [Palette.RED, Palette.YELLOW][k % 2] as Color)
