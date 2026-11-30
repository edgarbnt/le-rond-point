class_name VillageDetails
extends RefCounted
## MAQUETTE (à valider par l'auteur) : trois niveaux de détail en plus, dans la même piste H (volumes cubiques, matière
## peinte, couleurs de la palette, sans contour). `--maquette=1|2|3` ; chaque niveau comprend les précédents.
##   1. Les objets qui existent, plus finis : encadrements et volets des fenêtres, portes, faîtages et cheminées,
##      corniche de la mairie, bordures de trottoir, poubelles, pots de fleurs, panneau d'entrée du village.
##   2. Le sol et les matières : pavés de la place, rangs de tuiles, trottoirs, touffes d'herbe, haies et clôtures,
##      jardinières aux fenêtres.
##   3. La vie : voitures garées, vélos, linge qui sèche, oiseaux, affiches, auvent de café ; dans la mairie, étagères
##      de classeurs, plantes, horloge, panneau de liège, tapis.
## Rien n'est encore « en jeu » : c'est une maquette, branchée seulement par l'argument.

## Les maisons du village (comme dans Village._build_houses) : x, z, largeur, couleur.
const HOUSES := [[-10, -7, 2.6], [-12.5, 7.5, 2.4], [-1.5, 8, 2.8], [12.5, 9.8, 2.4], [-6.5, -11, 2.4], [1.5, -12, 2.6]]
const SHUTTERS := [Color("3f8f86"), Color("2d55a5"), Color("9c6b45"), Color("58a07a")]  ## couleurs de la palette

static var _rng := RandomNumberGenerator.new()


static func build(v: Village, level: int) -> void:
	_rng.seed = 2026
	var root := Node3D.new()
	root.name = "Maquette%d" % level
	v.add_child(root)
	if level >= 1:
		_level_1(v, root)
	if level >= 2:
		_level_2(v, root)
	if level >= 3:
		_level_3(v, root)
	Log.info("maquette", "Maquette : niveau de détail %d" % level)


# ---------------------------------------------------------------- niveau 1 : les objets, plus finis

static func _level_1(v: Village, r: Node3D) -> void:
	for i in HOUSES.size():
		var h: Array = HOUSES[i]
		var pos := Vector3(h[0], 0, h[1])
		var w: float = h[2]
		var shutter: Color = SHUTTERS[i % SHUTTERS.size()]
		for s: float in [-1.0, 1.0]:  # fenêtres : encadrement blanc, appui, volets ouverts
			var wp := pos + Vector3(s * w * 0.3, 1.0, 1.02)
			v.box(Vector3(0.46, 0.05, 0.03), wp + Vector3(0, 0.21, 0), Palette.WHITE, false, r)
			v.box(Vector3(0.5, 0.05, 0.08), wp + Vector3(0, -0.21, 0.03), Palette.WHITE, false, r)
			for side: float in [-1.0, 1.0]:
				v.box(Vector3(0.05, 0.42, 0.03), wp + Vector3(side * 0.205, 0, 0), Palette.WHITE, false, r)
				v.box(Vector3(0.17, 0.4, 0.03), wp + Vector3(side * 0.32, 0, 0.01), shutter, false, r)
		var door := pos + Vector3(0, 0.35, 1.02)  # porte : chambranle, poignée, marche
		v.box(Vector3(0.5, 0.06, 0.03), door + Vector3(0, 0.38, 0), Palette.WHITE, false, r)
		for side: float in [-1.0, 1.0]:
			v.box(Vector3(0.05, 0.76, 0.03), door + Vector3(side * 0.225, 0.01, 0), Palette.WHITE, false, r)
		v.box(Vector3(0.05, 0.05, 0.04), door + Vector3(0.12, -0.02, 0.02), Palette.YELLOW, false, r)
		v.box(Vector3(0.6, 0.06, 0.28), pos + Vector3(0, 0.03, 1.12), Palette.STONE, false, r)
		v.box(Vector3(0.12, 0.07, 2.35), pos + Vector3(0, 2.52, 0), Palette.ROOF_DARK, false, r)  # faîtage (le long de z)
		v.box(Vector3(0.28, 0.5, 0.28), pos + Vector3(w * 0.28, 2.35, -0.35), Palette.STONE, false, r)  # cheminée
		v.box(Vector3(0.32, 0.05, 0.32), pos + Vector3(w * 0.28, 2.62, -0.35), Palette.WOOD_DARK, false, r)
	# la mairie : corniche, chaînages d'angle, encadrement de la porte
	v.box(Vector3(7.1, 0.1, 0.06), Vector3(0, 2.32, -3.93), Palette.WALL_INNER, false, v.facade)
	for x: float in [-3.45, 3.45]:
		for k in 5:
			v.box(Vector3(0.16, 0.22, 0.05), Vector3(x - signf(x) * 0.05, 0.25 + k * 0.45, -3.93), Palette.STONE, false, v.facade)
	v.box(Vector3(1.7, 0.12, 0.06), Vector3(0, 1.62, -3.93), Palette.STONE, false, v.facade)
	for wx: float in [-2.7, -1.8, 1.8, 2.7]:  # volets bleus de la mairie
		for side: float in [-1.0, 1.0]:
			v.box(Vector3(0.18, 0.78, 0.03), Vector3(wx + side * 0.34, 1.25, -3.89), Palette.BLUE, false, v.facade)
	# la place : poubelles, pots de fleurs ; bordures le long de la RD 12 ; panneau d'entrée du village
	for p: Vector3 in [Vector3(4.2, 0, -1.2), Vector3(-2.6, 0, 0.6), Vector3(-4.8, 0, -3.8)]:
		v.cylinder(0.16, 0.13, 0.5, 8, p + Vector3(0, 0.25, 0), Palette.FOLDER_GREEN.darkened(0.35), r)
		v.box(Vector3(0.34, 0.04, 0.34), p + Vector3(0, 0.52, 0), Palette.METAL, false, r)
	for p: Vector3 in [Vector3(-4.6, 0, 0.4), Vector3(4.6, 0, 0.4), Vector3(-0.9, 0, -3.6), Vector3(0.9, 0, -3.6)]:
		v.cylinder(0.2, 0.15, 0.3, 8, p + Vector3(0, 0.15, 0), Palette.ROOF, r)
		v.box(Vector3(0.36, 0.22, 0.36), p + Vector3(0, 0.4, 0), Palette.LEAVES[0], false, r, 0.4)
		for k in 3:
			v.box(Vector3(0.07, 0.07, 0.07), p + Vector3(-0.1 + k * 0.1, 0.54, 0.08 - k * 0.06), Palette.YELLOW if k % 2 else Palette.RED, false, r)
	for z: float in [2.05, 3.95]:
		for x in range(-16, 17, 2):
			if absf(x - 7.0) > 1.6:
				v.box(Vector3(1.9, 0.08, 0.1), Vector3(x, 0.04, z), Palette.STONE, false, r)
	var sign := Node3D.new()  # « BOURG-LES-DOSSIERS » à l'entrée du village
	sign.position = Vector3(-14.5, 0, 4.4)
	r.add_child(sign)
	for x: float in [-0.5, 0.5]:
		v.box(Vector3(0.06, 1.0, 0.06), Vector3(x, 0.5, 0), Palette.METAL, false, sign)
	v.box(Vector3(1.3, 0.45, 0.04), Vector3(0, 1.15, 0), Palette.WHITE, false, sign)
	v.box(Vector3(1.22, 0.37, 0.045), Vector3(0, 1.15, 0), Palette.RED, false, sign)
	v.box(Vector3(1.12, 0.29, 0.05), Vector3(0, 1.15, 0), Palette.WHITE, false, sign)
	v.label("BOURG-LES-DOSSIERS", Vector3(0, 1.15, 0.03), 18, Palette.INK, sign)


# ---------------------------------------------------------------- niveau 2 : le sol et les matières

static func _level_2(v: Village, r: Node3D) -> void:
	# pavés de la place : un damier de dalles un peu plus sombres
	for x in range(-9, 10):
		for z in range(-8, 3):
			if (x + z) % 2 == 0:
				var p := Vector3(x * 0.5 + 0.25, 0.041, -1.6 + z * 0.5 + 0.25)
				if absf(p.x) < 4.9 and p.z > -4.25 and p.z < 1.05:
					v.box(Vector3(0.46, 0.004, 0.46), p, Palette.STONE.darkened(0.06), false, r)
	# rangs de tuiles sur les toits des maisons
	for h: Array in HOUSES:
		var pos := Vector3(h[0], 0, h[1])
		var w: float = h[2]
		var half := (w + 0.3) / 2.0  # le toit : un prisme dont le faîtage suit z, les pans descendent vers ±x
		var slope := atan2(0.9, half)
		for side: float in [-1.0, 1.0]:
			for k in 4:
				var t := (k + 0.6) / 4.6
				var row := v.box(Vector3(0.05, 0.03, 2.32), pos + Vector3(side * half * t, 1.6 + 0.9 * (1.0 - t) + 0.02, 0),
					Palette.ROOF_DARK, false, r)
				row.rotation.z = -side * slope
	# trottoirs de part et d'autre de la RD 12
	for z: float in [1.75, 4.25]:
		v.box(Vector3(32, 0.06, 0.5), Vector3(0, 0.03, z), Palette.STONE.lightened(0.05), false, r)
	# touffes d'herbe et petites fleurs sur les pelouses
	for i in 160:
		var p := Vector3(_rng.randf_range(-15, 15), 0, _rng.randf_range(-13, 13))
		if _on_ground(p):
			var g: Color = (Palette.LEAVES[_rng.randi() % Palette.LEAVES.size()] as Color).darkened(0.1)
			v.box(Vector3(0.12, 0.1, 0.12), p + Vector3(0, 0.05, 0), g, false, r, _rng.randf() * PI)
			if _rng.randf() < 0.25:
				v.box(Vector3(0.05, 0.05, 0.05), p + Vector3(0, 0.12, 0), Palette.WHITE if _rng.randf() < 0.5 else Palette.YELLOW, false, r)
	# haies devant les maisons, clôtures de bois sur les côtés, jardinières aux fenêtres
	for i in HOUSES.size():
		var h: Array = HOUSES[i]
		var pos := Vector3(h[0], 0, h[1])
		var w: float = h[2]
		for s: float in [-1.0, 1.0]:
			v.box(Vector3(w * 0.32, 0.4, 0.3), pos + Vector3(s * (w * 0.5 - w * 0.16 + 0.1), 0.2, 1.75), Palette.LEAVES[2], false, r)
			v.box(Vector3(0.44, 0.1, 0.12), pos + Vector3(s * w * 0.3, 0.77, 1.08), Palette.WOOD, false, r)
			for k in 3:
				v.box(Vector3(0.08, 0.08, 0.08), pos + Vector3(s * w * 0.3 - 0.13 + k * 0.13, 0.86, 1.08),
					Palette.RED if (i + k) % 2 else Palette.YELLOW, false, r)
			var fx := pos.x + s * (w * 0.5 + 0.6)
			for k in 4:
				v.box(Vector3(0.05, 0.45, 0.05), Vector3(fx, 0.22, pos.z - 0.9 + k * 0.85), Palette.WOOD, false, r)
			for y: float in [0.18, 0.36]:
				v.box(Vector3(0.03, 0.05, 2.6), Vector3(fx, y, pos.z + 0.375), Palette.WOOD, false, r)


## Sur l'herbe ? (ni route, ni place, ni dans une maison ou la mairie)
static func _on_ground(p: Vector3) -> bool:
	if absf(p.z - 3.0) < 1.6 or absf(p.x - 7.0) < 1.3:
		return false
	if absf(p.x) < 5.2 and p.z > -4.5 and p.z < 1.3:
		return false
	if p.x > -3.8 and p.x < 3.8 and p.z > -9.3 and p.z < -3.7:
		return false
	for h: Array in HOUSES:
		if absf(p.x - float(h[0])) < float(h[2]) * 0.5 + 0.9 and absf(p.z - float(h[1])) < 2.2:
			return false
	return true


# ---------------------------------------------------------------- niveau 3 : la vie

static func _level_3(v: Village, r: Node3D) -> void:
	# voitures garées le long de la RD 12, un vélo contre un lampadaire
	for c: Array in [[Vector3(-9.5, 0, 4.7), Palette.YELLOW], [Vector3(-6.4, 0, 4.7), Palette.WHITE], [Vector3(10.5, 0, 1.3), Palette.BLUE]]:
		var car := Node3D.new()
		car.position = c[0]
		r.add_child(car)
		v.box(Vector3(1.7, 0.4, 0.85), Vector3(0, 0.34, 0), c[1], false, car)
		v.box(Vector3(0.95, 0.32, 0.8), Vector3(-0.1, 0.7, 0), c[1], false, car)
		v.box(Vector3(0.97, 0.22, 0.82), Vector3(-0.1, 0.72, 0), Palette.WINDOW, false, car)
		for x: float in [-0.55, 0.55]:
			for z: float in [-0.42, 0.42]:
				v.box(Vector3(0.32, 0.32, 0.1), Vector3(x, 0.16, z), Palette.INK, false, car)
	var bike := Node3D.new()
	bike.position = Vector3(-3.2, 0, 1.7)
	r.add_child(bike)
	for x: float in [-0.35, 0.35]:
		var wheel := v.cylinder(0.22, 0.22, 0.04, 10, Vector3(x, 0.22, 0), Palette.INK, bike)
		wheel.rotation.x = PI / 2.0
	v.box(Vector3(0.75, 0.04, 0.04), Vector3(0, 0.4, 0), Palette.RED, false, bike)
	v.box(Vector3(0.04, 0.3, 0.04), Vector3(0.3, 0.55, 0), Palette.METAL, false, bike)
	v.box(Vector3(0.2, 0.05, 0.08), Vector3(-0.25, 0.58, 0), Palette.INK, false, bike)
	# du linge qui sèche entre une maison et un poteau
	var from := Vector3(-11.2, 1.3, 6.4)
	var to := Vector3(-13.8, 1.3, 5.4)
	v.box(Vector3(0.05, 1.3, 0.05), Vector3(to.x, 0.65, to.z), Palette.WOOD, false, r)
	var line := v.box(Vector3(from.distance_to(to), 0.015, 0.015), (from + to) / 2.0, Palette.WHITE, false, r)
	line.rotation.y = -atan2(to.z - from.z, to.x - from.x)
	var cloths := [Palette.BLUE, Palette.WHITE, Palette.RED, Palette.YELLOW]
	for k in 4:
		var p := from.lerp(to, 0.15 + k * 0.22) - Vector3(0, 0.2, 0)
		var cl := v.box(Vector3(0.3, 0.36, 0.02), p, cloths[k], false, r)
		cl.rotation.y = line.rotation.y
	# oiseaux posés sur les toits et sur un banc
	for p: Vector3 in [Vector3(-1.2, 2.58, 8.0), Vector3(-1.0, 2.58, 8.0), Vector3(12.8, 2.58, 9.8), Vector3(3.6, 0.48, -1.2)]:
		v.box(Vector3(0.12, 0.08, 0.07), p, Palette.INK, false, r)
		v.box(Vector3(0.05, 0.05, 0.05), p + Vector3(0.07, 0.04, 0), Palette.INK, false, r)
		v.box(Vector3(0.03, 0.015, 0.02), p + Vector3(0.11, 0.04, 0), Palette.ORANGE, false, r)
	# affiches sur le mur de la mairie, auvent rayé d'un café dans la maison du bas
	for k in 3:
		v.box(Vector3(0.3, 0.4, 0.01), Vector3(-0.75 - 0.35 * (k + 1), 1.05, -3.89), [Palette.YELLOW, Palette.WHITE, Palette.FOLDER_GREEN][k], false, v.facade)
	var cafe := Vector3(-1.5, 0, 8)
	for k in 7:
		var stripe := v.box(Vector3(0.4, 0.04, 0.6), cafe + Vector3(-1.2 + k * 0.4, 1.35, 1.3), Palette.RED if k % 2 else Palette.WHITE, false, r)
		stripe.rotation.x = -0.35
	v.label("CAFÉ", cafe + Vector3(0, 1.42, 1.04), 28, Palette.INK, r)
	for x: float in [-0.9, 0.9]:  # deux tables et leurs chaises en terrasse
		v.cylinder(0.25, 0.25, 0.04, 10, cafe + Vector3(x, 0.55, 2.3), Palette.WHITE, r)
		v.box(Vector3(0.05, 0.55, 0.05), cafe + Vector3(x, 0.27, 2.3), Palette.METAL, false, r)
		for s: float in [-1.0, 1.0]:
			v.box(Vector3(0.25, 0.04, 0.25), cafe + Vector3(x + s * 0.38, 0.35, 2.3), Palette.METAL, false, r)
	# l'intérieur de la mairie : étagères de classeurs, plantes, horloge, panneau de liège, tapis
	for z: float in [-8.85]:
		for x: float in [-0.9, 0.9]:
			v.box(Vector3(1.0, 1.2, 0.25), Vector3(x, 0.6, z + 0.1), Palette.WOOD, false, r)  # sur le plancher
			for k in 8:
				v.box(Vector3(0.08, 0.3, 0.2), Vector3(x - 0.42 + k * 0.12, 1.0, z + 0.12), Palette.FOLDERS[k % Palette.FOLDERS.size()], false, r)
				v.box(Vector3(0.08, 0.3, 0.2), Vector3(x - 0.42 + k * 0.12, 0.6, z + 0.12), Palette.FOLDERS[(k + 2) % Palette.FOLDERS.size()], false, r)
	for p: Vector3 in [Vector3(-3.2, 0, -4.3), Vector3(3.2, 0, -4.3), Vector3(1.0, 0, -8.6)]:
		v.cylinder(0.16, 0.12, 0.3, 8, p + Vector3(0, 0.15, 0), Palette.ROOF, r)
		v.box(Vector3(0.3, 0.55, 0.3), p + Vector3(0, 0.55, 0), Palette.LEAVES[2], false, r, 0.5)
	var clock := v.cylinder(0.16, 0.16, 0.04, 16, Vector3(0, 1.85, -8.88), Palette.WHITE, v.cutaway)
	clock.rotation.x = PI / 2.0
	v.box(Vector3(0.02, 0.12, 0.01), Vector3(0, 1.89, -8.85), Palette.INK, false, v.cutaway)
	v.box(Vector3(0.09, 0.02, 0.01), Vector3(0.04, 1.85, -8.85), Palette.INK, false, v.cutaway)
	v.box(Vector3(1.0, 0.6, 0.03), Vector3(-2.2, 1.3, -4.08), Palette.KRAFT, false, v.cutaway)  # panneau de liège
	for k in 5:
		v.box(Vector3(0.18, 0.22, 0.01), Vector3(-2.55 + k * 0.17, 1.3 + (0.1 if k % 2 else -0.1), -4.1), [Palette.WHITE, Palette.YELLOW, Palette.PAPER][k % 3], false, v.cutaway)
	v.box(Vector3(1.6, 0.01, 1.0), Vector3(0, 0.065, -5.2), Palette.RED.darkened(0.2), false, r)  # tapis d'accueil
	v.box(Vector3(1.4, 0.012, 0.8), Vector3(0, 0.066, -5.2), Palette.ROOF, false, r)
