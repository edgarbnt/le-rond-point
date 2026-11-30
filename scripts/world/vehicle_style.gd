class_name VehicleStyle
extends RefCounted
## Les véhicules dans le visuel B « formes et courbes » (ticket #154) : carrosseries arrondies, roues avec pneu,
## jante et moyeu, capot, pare-chocs, phares, rétroviseurs. Repère : l'avant vers +x, roues le long de z.
## Les dimensions reprennent celles des anciens véhicules cubiques (les mêmes échelles et collisions).


## Une roue : pneu, jante, moyeu (axe le long de z).
static func wheel(root: Node3D, pos: Vector3, r: float, w: float) -> void:
	var rot := Vector3(PI / 2.0, 0, 0)
	Shapes.cylinder(root, r, r, w, pos, Palette.INK, 18, rot)
	Shapes.cylinder(root, r * 0.55, r * 0.55, w + 0.02, pos, Palette.METAL.lightened(0.45), 14, rot)
	Shapes.cylinder(root, r * 0.18, r * 0.18, w + 0.04, pos, Palette.METAL, 8, rot)


static func _lights(root: Node3D, x: float, y: float, half_w: float, r := 0.07) -> void:
	for z: float in [-half_w, half_w]:
		Shapes.cylinder(root, r, r, 0.04, Vector3(x, y, z), Color("fff3c4"), 12, Vector3(0, 0, PI / 2.0))


## La camionnette blanche de M. Calculo (caisse, cabine, capot), sans ses inscriptions (le village les pose).
static func van(root: Node3D) -> void:
	Shapes.cbox(root, Vector3(1.5, 0.9, 0.98), Vector3(-0.2, 0.62, 0), Palette.WHITE, 0.2)
	Shapes.cbox(root, Vector3(0.62, 0.62, 0.96), Vector3(0.82, 0.5, 0), Palette.WHITE, 0.18)
	Shapes.cbox(root, Vector3(0.36, 0.34, 0.94), Vector3(1.15, 0.36, 0), Palette.WHITE, 0.12)
	Shapes.cbox(root, Vector3(0.1, 0.12, 1.0), Vector3(1.32, 0.2, 0), Palette.METAL, 0.04)  # pare-chocs
	Shapes.cbox(root, Vector3(0.1, 0.1, 1.0), Vector3(-0.97, 0.22, 0), Palette.METAL, 0.04)
	_lights(root, 1.33, 0.4, 0.32)
	Shapes.cbox(root, Vector3(0.05, 0.3, 0.82), Vector3(1.12, 0.66, 0), Palette.WINDOW, 0.03)  # pare-brise
	Shapes.cbox(root, Vector3(0.36, 0.26, 0.03), Vector3(0.8, 0.64, 0.48), Palette.WINDOW, 0.02)
	for z: float in [-0.53, 0.53]:
		Shapes.cbox(root, Vector3(0.05, 0.12, 0.08), Vector3(1.0, 0.72, z), Palette.METAL, 0.02)  # rétroviseurs
	for w: Vector3 in [Vector3(-0.6, 0.17, 0.43), Vector3(0.78, 0.17, 0.43), Vector3(-0.6, 0.17, -0.43), Vector3(0.78, 0.17, -0.43)]:
		wheel(root, w, 0.17, 0.13)


## La voiture de la cinématique (décapotée : on voit les quatre amis), dans une couleur.
static func car(root: Node3D, color: Color) -> void:
	Shapes.cbox(root, Vector3(1.3, 0.5, 2.3), Vector3(0, 0.36, 0), color, 0.18)  # la caisse
	Shapes.cbox(root, Vector3(1.2, 0.2, 0.7), Vector3(0, 0.66, -0.75), color, 0.1)  # le capot (l'avant : -z)
	Shapes.cbox(root, Vector3(1.2, 0.2, 0.5), Vector3(0, 0.66, 0.95), color, 0.1)  # le coffre
	Shapes.cbox(root, Vector3(1.2, 0.08, 1.15), Vector3(0, 1.12, 0.1), color, 0.04)  # le toit
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.55, 0.62]:
			Shapes.cylinder(root, 0.03, 0.03, 0.52, Vector3(x, 0.84, z), color.darkened(0.15), 8)  # montants
	Shapes.cbox(root, Vector3(1.15, 0.34, 0.04), Vector3(0, 0.9, -0.55), Color("cfe3f2"), 0.02)  # pare-brise
	for x: float in [-0.45, 0.45]:
		Shapes.cylinder(root, 0.07, 0.07, 0.04, Vector3(x, 0.5, -1.16), Color("fff3c4"), 12, Vector3(PI / 2.0, 0, 0))
	Shapes.cbox(root, Vector3(1.34, 0.1, 0.08), Vector3(0, 0.22, -1.17), Palette.METAL, 0.03)
	Shapes.cbox(root, Vector3(1.34, 0.1, 0.08), Vector3(0, 0.22, 1.17), Palette.METAL, 0.03)
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.75, 0.75]:
			var w := Node3D.new()
			w.position = Vector3(x * 1.05, 0.18, z)
			w.rotation.y = PI / 2.0
			root.add_child(w)
			wheel(w, Vector3.ZERO, 0.18, 0.14)


## Un tracteur (capot, cabine vitrée, grandes roues arrière, pot d'échappement). Avant vers +x.
static func tractor(root: Node3D, color: Color) -> void:
	Shapes.cbox(root, Vector3(1.1, 0.6, 0.8), Vector3(0, 0.75, 0), color, 0.14)  # le capot
	Shapes.cbox(root, Vector3(0.12, 0.4, 0.6), Vector3(0.56, 0.72, 0), Palette.METAL, 0.04)  # la calandre
	_lights(root, 0.6, 0.95, 0.28, 0.06)
	for x: float in [-0.58, -0.02]:  # la cabine : montants, toit, vitres
		for z: float in [-0.32, 0.32]:
			Shapes.cylinder(root, 0.03, 0.03, 0.62, Vector3(x, 1.36, z), Palette.INK, 8)
	Shapes.cbox(root, Vector3(0.66, 0.07, 0.76), Vector3(-0.3, 1.7, 0), color, 0.03)
	Shapes.cbox(root, Vector3(0.03, 0.5, 0.6), Vector3(-0.01, 1.35, 0), Color("cfe3f2"), 0.01)
	Shapes.cylinder(root, 0.05, 0.05, 0.6, Vector3(0.4, 1.3, 0.28), Palette.METAL, 10)  # l'échappement
	Shapes.cylinder(root, 0.07, 0.05, 0.08, Vector3(0.4, 1.62, 0.28), Palette.METAL, 10)
	for z: float in [-0.45, 0.45]:
		wheel(root, Vector3(-0.35, 0.4, z), 0.4, 0.2)
		wheel(root, Vector3(0.45, 0.23, z), 0.23, 0.16)
		Shapes.cbox(root, Vector3(0.7, 0.05, 0.24), Vector3(-0.35, 0.84, z), color.darkened(0.1), 0.02)  # garde-boue


## Un camion (cabine rouge, caisse), pour la cinématique. Avant vers +x.
static func truck(root: Node3D, color: Color) -> void:
	Shapes.cbox(root, Vector3(2.6, 1.3, 0.95), Vector3(-0.4, 0.95, 0), color, 0.12)
	Shapes.cbox(root, Vector3(0.8, 0.95, 0.9), Vector3(1.3, 0.75, 0), Palette.RED, 0.16)
	Shapes.cbox(root, Vector3(0.04, 0.4, 0.75), Vector3(1.7, 0.95, 0), Color("cfe3f2"), 0.02)
	_lights(root, 1.71, 0.45, 0.32, 0.06)
	for x: float in [-1.3, 0.0, 1.3]:
		for z: float in [-0.45, 0.45]:
			wheel(root, Vector3(x, 0.2, z), 0.2, 0.14)


## Le vélo : roues fines (pneus en anneau), cadre en tubes, selle, guidon, panier. Avant vers +z.
static func bike(root: Node3D) -> void:
	for z: float in [-0.5, 0.5]:
		var tyre := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.24
		t.outer_radius = 0.3
		t.rings = 20
		t.ring_segments = 6
		tyre.mesh = t
		tyre.material_override = Painted.material(Palette.INK)
		tyre.position = Vector3(0, 0.3, z)
		tyre.rotation.z = PI / 2.0
		root.add_child(tyre)
		Shapes.cylinder(root, 0.04, 0.04, 0.08, Vector3(0, 0.3, z), Palette.METAL, 8, Vector3(0, 0, PI / 2.0))
	Shapes.cylinder(root, 0.025, 0.025, 0.95, Vector3(0, 0.5, 0), Palette.RED, 8, Vector3(PI / 2.0, 0, 0))  # le cadre
	Shapes.cylinder(root, 0.025, 0.025, 0.5, Vector3(0, 0.5, -0.12), Palette.RED, 8, Vector3(-0.3, 0, 0))
	Shapes.cylinder(root, 0.025, 0.025, 0.5, Vector3(0, 0.58, 0.42), Palette.RED, 8, Vector3(0.25, 0, 0))
	Shapes.cbox(root, Vector3(0.16, 0.05, 0.26), Vector3(0, 0.76, -0.12), Palette.INK, 0.02)  # la selle
	Shapes.cylinder(root, 0.02, 0.02, 0.52, Vector3(0, 0.88, 0.46), Palette.METAL, 8, Vector3(0, 0, PI / 2.0))  # le guidon
	Shapes.cbox(root, Vector3(0.3, 0.14, 0.22), Vector3(0, 0.76, 0.62), Palette.WOOD, 0.03)  # le panier


## La voiture sans permis : une petite coque arrondie, un toit, un pare-brise. Avant vers +z.
static func microcar(root: Node3D) -> void:
	Shapes.cbox(root, Vector3(1.4, 0.55, 2.0), Vector3(0, 0.45, 0), Palette.YELLOW, 0.22)
	Shapes.cbox(root, Vector3(1.3, 0.08, 0.9), Vector3(0, 1.55, -0.15), Palette.YELLOW, 0.04)
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.55, 0.3]:
			Shapes.cylinder(root, 0.035, 0.035, 0.85, Vector3(x, 1.12, z), Palette.YELLOW.darkened(0.2), 8)
	Shapes.cbox(root, Vector3(1.2, 0.5, 0.04), Vector3(0, 1.0, 0.34), Color("cfe3f2"), 0.02)
	for x: float in [-0.45, 0.45]:
		Shapes.cylinder(root, 0.07, 0.07, 0.04, Vector3(x, 0.5, 1.0), Color("fff3c4"), 12, Vector3(PI / 2.0, 0, 0))
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.7, 0.7]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.22, z)
			w.rotation.y = PI / 2.0
			root.add_child(w)
			wheel(w, Vector3.ZERO, 0.22, 0.14)
