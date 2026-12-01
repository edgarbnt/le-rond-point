class_name HouseStyle
extends RefCounted
## Les maisons du village dans le visuel B « formes et courbes » (ticket #152), construites **par accroche** (ticket
## #163) : chaque pièce est posée contre la face du mur ou sur le dessus de son support, à partir de leurs dimensions.
## Une fenêtre, une porte, un volet, le toit (pans et faîtage) sont des objets soudés ; les fleurs sont à moitié dans la
## terre de leur jardinière, la cheminée traverse le toit, le haut des pignons est sous le toit (encastrements déclarés).
## Le contrôle géométrique (DecorCheck) garantit qu'aucune pièce ne traverse, ne flotte ni ne scintille.
## La collision reste le bloc des murs (plan au sol inchangé).

const HEIGHT := 2.3  ## Village.HOUSE_H
const ROOF_H := 1.3
const GAP := 0.004  ## jeu entre deux pièces qui se touchent (sous le seuil de contact du contrôle)
const WALL_BEVEL := 0.12
const SHUTTERS := [Color("4a6f8f"), Color("4f8a5f"), Color("b84a35"), Color("6d5f4d")]  ## tirés de la palette (bleu, vert, rouge, bois)


static func _named(m: Node, n: String) -> Node:
	m.name = n
	return m


static func _group(parent: Node3D, n: String, pos: Vector3, welded := true) -> Node3D:
	var g := Node3D.new()
	g.name = n
	g.position = pos
	parent.add_child(g)
	if welded:
		DecorCheck.weld(g)
	return g


## Construit une maison de largeur `w` (x) et de profondeur `d` (z), porte vers +z, sous `parent`.
static func build(parent: Node3D, w: float, d: float, wall: Color, variant: int) -> void:
	var front := d / 2.0
	_named(Shapes.cbox(parent, Vector3(w, HEIGHT, d), Vector3(0, HEIGHT / 2.0, 0), wall, WALL_BEVEL), "Murs")
	_plinth(parent, w, d, 0.45 + GAP)  # (la marche de la porte fait 0,9 m)
	var top := cornice(parent, w, d, HEIGHT)
	gables(parent, w, d, top, ROOF_H, wall)
	roof(parent, w, d, top, ROOF_H)
	var chimney_x := w * (0.25 if variant % 2 == 0 else -0.25)  # la cheminée traverse le toit (déclaré)
	var ch := _group(parent, "Cheminee", Vector3(chimney_x, HEIGHT + 1.1, -0.5))
	DecorCheck.embed(Shapes.cbox(ch, Vector3(0.42, 1.0, 0.42), Vector3.ZERO, Palette.STONE, 0.04), "", 1.2)
	Shapes.cbox(ch, Vector3(0.52, 0.1, 0.52), Vector3(0, 0.55 + GAP, 0), Palette.STONE.darkened(0.1), 0.03)
	DecorCheck.embed(ch, "", 1.2)
	for c: Node in ch.get_children():
		DecorCheck.embed(c, "", 1.2)
	_door(parent, front, variant)
	var shutter: Color = SHUTTERS[variant % SHUTTERS.size()]
	for s: float in [-1.0, 1.0]:
		_window_at(parent, s * w * 0.3, 1.3, front, shutter, true)


## Le soubassement : des plaques de pierre posées contre le pied des murs (pas devant la porte : `door_half`).
static func _plinth(parent: Node3D, w: float, d: float, door_half: float) -> void:
	var t := 0.04
	var h := 0.35
	var plates := [  # [taille, position]
		[Vector3(w, h, t), Vector3(0, h / 2.0, -d / 2.0 - t / 2.0 - GAP)],
		[Vector3(t, h, d), Vector3(-w / 2.0 - t / 2.0 - GAP, h / 2.0, 0)],
		[Vector3(t, h, d), Vector3(w / 2.0 + t / 2.0 + GAP, h / 2.0, 0)],
	]
	var side := (w / 2.0 - door_half)  # devant : de part et d'autre de la porte
	for s: float in [-1.0, 1.0]:
		plates.append([Vector3(side, h, t), Vector3(s * (door_half + side / 2.0), h / 2.0, d / 2.0 + t / 2.0 + GAP)])
	for i in plates.size():
		_named(Shapes.cbox(parent, plates[i][0], plates[i][1], Palette.STONE, 0.012), "Soubassement%d" % i)


## La corniche, posée sur le haut des murs. Renvoie la hauteur de son dessus (là où commence le toit).
static func cornice(parent: Node3D, w: float, d: float, wall_top: float) -> float:
	var h := 0.12
	_named(Shapes.cbox(parent, Vector3(w + 0.14, h, d + 0.14), Vector3(0, wall_top + h / 2.0 + GAP, 0), Palette.WALL_INNER, 0.04), "Corniche")
	return wall_top + h + 2.0 * GAP


## Deux pans épais qui débordent et le faîtage (un objet soudé : le toit), couverts de rangs de tuiles rondes posées
## sur les pans, qui s'arrêtent avant le faîtage. Le faîtage court le long de z ; `base` : le bas du toit.
static func roof(parent: Node3D, w: float, d: float, base: float, roof_h: float, tile := Palette.ROOF,
		under := Palette.ROOF_DARK) -> void:
	var slope := atan2(roof_h, w / 2.0 + 0.3)
	var pan_len := sqrt(pow(w / 2.0 + 0.45, 2) + roof_h * roof_h)
	var rows := maxi(5, roundi((d + 0.4) / 0.42))
	var shell := _group(parent, "Toit", Vector3.ZERO)
	var thick := 0.14
	var tile_r := 0.08
	var tile_len := pan_len - 0.36  # du bord du toit jusqu'avant le faîtage
	for s: float in [-1.0, 1.0]:
		var side := "Gauche" if s < 0 else "Droite"
		var pan := Node3D.new()
		pan.name = "Pan" + side
		pan.position = Vector3(s * (w / 4.0 + 0.1), base + roof_h / 2.0, 0)
		pan.rotation.z = -s * slope
		shell.add_child(pan)
		Shapes.cbox(pan, Vector3(pan_len, thick, d + 0.6), Vector3.ZERO, under, 0.05).name = "Pan"
		var tiles := Node3D.new()  # les tuiles, sur le dessus du pan (repère du pan : x le long de la pente)
		tiles.name = "Tuiles" + side
		tiles.position = pan.position
		tiles.rotation = pan.rotation
		parent.add_child(tiles)
		var toward_eave := s * (pan_len - tile_len) / 2.0  # décalées vers le bas de la pente
		for i in rows:
			var z := -d / 2.0 - 0.2 + i * (d + 0.4) / (rows - 1)
			_named(Shapes.cylinder(tiles, tile_r, tile_r, tile_len, Vector3(toward_eave, thick / 2.0 + tile_r + GAP, z), tile, 8,
				Vector3(0, 0, PI / 2.0)), "Tuile%d" % i)
	Shapes.cbox(shell, Vector3(0.24, 0.22, d + 0.65), Vector3(0, base + roof_h + 0.05, 0), tile, 0.07).name = "Faitage"


## Les pignons : le triangle de mur sous le toit, posé sur la corniche (son sommet passe sous le toit : déclaré).
static func gables(parent: Node3D, w: float, d: float, base: float, roof_h: float, wall: Color) -> void:
	var gable := MeshInstance3D.new()
	gable.name = "Pignons"
	var gm := PrismMesh.new()
	gm.size = Vector3(w, roof_h, d)
	gable.mesh = gm
	gable.material_override = Painted.material(wall)
	gable.position = Vector3(0, base + roof_h / 2.0, 0)
	parent.add_child(gable)
	DecorCheck.embed(gable, "Toit", 0.25)


## Une fenêtre en arche (publique : mairie, lieux visitables), posée contre la face du mur (`face_z`, vers +z),
## volets et jardinière facultatifs.
static func arched_window(parent: Node3D, x: float, y: float, face_z: float, shutter := Color.TRANSPARENT, planter := false) -> void:
	if shutter.a > 0.0:
		_window_at(parent, x, y, face_z, shutter, planter)
	else:
		_frame_and_glass(parent, x, y, face_z)


## La porte en arche (un objet : encadrement, vantail, poignée, marche) et une petite marquise.
static func _door(parent: Node3D, front: float, variant: int) -> void:
	var dr := _group(parent, "Porte", Vector3(0, 0, front + GAP))
	Shapes.cbox(dr, Vector3(0.78, 1.66, 0.08), Vector3(0, 0.83, 0.04), Palette.WALL_INNER, 0.03)
	Shapes.node(Shapes.half_disc(0.39, 0.08, 14), Vector3(0, 1.66, 0.04), Palette.WALL_INNER, dr)
	Shapes.cbox(dr, Vector3(0.6, 1.62, 0.06), Vector3(0, 0.81, 0.07), Palette.WOOD_DARK, 0.02)
	Shapes.node(Shapes.half_disc(0.3, 0.06, 12), Vector3(0, 1.62, 0.07), Palette.WOOD_DARK, dr)
	Shapes.cbox(dr, Vector3(0.9, 0.12, 0.4), Vector3(0, 0.06, 0.2), Palette.STONE, 0.03)
	Shapes.sphere(dr, 0.035, Vector3(0.2, 0.85, 0.12), Palette.YELLOW)
	if variant % 3 != 2:  # une marquise, accrochée au mur au-dessus de la porte (son bord entre dans le mur : déclaré)
		var m := Shapes.cbox(parent, Vector3(1.2, 0.08, 0.5), Vector3(0, 2.15, front + 0.25), Palette.ROOF, 0.03, Vector3(-0.25, 0, 0))
		m.name = "Marquise"
		DecorCheck.embed(m, "Murs", 0.08)


## La fenêtre (un objet : encadrement, arche, vitre, meneau, appui), posée contre la face du mur.
static func _frame_and_glass(parent: Node3D, x: float, y: float, face_z: float) -> void:
	var f := _group(parent, "Fenetre%d" % parent.get_child_count(), Vector3(x, y, face_z + GAP))
	Shapes.cbox(f, Vector3(0.66, 0.6, 0.07), Vector3(0, 0, 0.035), Palette.WALL_INNER, 0.025)
	Shapes.node(Shapes.half_disc(0.33, 0.07, 12), Vector3(0, 0.3, 0.035), Palette.WALL_INNER, f)
	Shapes.cbox(f, Vector3(0.52, 0.5, 0.06), Vector3(0, 0, 0.055), Palette.WINDOW, 0.015)
	Shapes.node(Shapes.half_disc(0.26, 0.06, 12), Vector3(0, 0.25, 0.055), Palette.WINDOW, f)
	Shapes.cbox(f, Vector3(0.04, 0.72, 0.07), Vector3(0, 0.08, 0.06), Palette.WALL_INNER)  # meneau
	Shapes.cbox(f, Vector3(0.66, 0.07, 0.18), Vector3(0, -0.33, 0.09), Palette.STONE, 0.02)  # appui (entre les volets)


static func _window_at(parent: Node3D, x: float, y: float, face_z: float, shutter: Color, planter: bool) -> void:
	_frame_and_glass(parent, x, y, face_z)
	for side: float in [-1.0, 1.0]:  # les volets à lames, contre le mur
		var sh := _group(parent, "Volet%d" % parent.get_child_count(), Vector3(x + side * 0.48, y + 0.06, face_z + 0.02 + GAP))
		Shapes.cbox(sh, Vector3(0.26, 0.84, 0.04), Vector3.ZERO, shutter, 0.015)
		for k in 5:
			Shapes.cbox(sh, Vector3(0.22, 0.03, 0.03), Vector3(0, -0.32 + k * 0.16, 0.03), shutter.darkened(0.15), 0.005)
	if not planter:
		return
	# la jardinière, contre le mur, 10 cm sous l'appui ; les fleurs à moitié dans la terre, sous l'appui
	var top := y - 0.33 - 0.035 - 0.1
	var pz := face_z + 0.09 + GAP
	var box := Shapes.cbox(parent, Vector3(0.62, 0.16, 0.18), Vector3(x, top - 0.08, pz), Palette.WOOD, 0.03)
	box.name = "Jardiniere"
	for k in 4:
		var fl := Shapes.sphere(parent, 0.07, Vector3(x - 0.21 + k * 0.14, top, pz), [Palette.RED, Palette.YELLOW][k % 2] as Color)
		fl.name = "Fleur%d" % k
		DecorCheck.embed(fl, "Jardiniere", 0.08)
