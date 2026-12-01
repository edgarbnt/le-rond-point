class_name VehicleStyle
extends RefCounted
## Les véhicules dans le visuel B « formes et courbes » (ticket #154), construits **par accroche** (ticket #162) :
## chaque pièce est placée à partir des dimensions de son support (le dessus plat de la caisse, hors biseau ; une face ;
## le sol), jamais avec un nombre écrit à la main. Une roue (pneu, jante, moyeu) est un seul objet (soudé).
## Le contrôle géométrique (DecorCheck) garantit qu'aucune pièce ne traverse, ne flotte ni ne scintille.
## Les dimensions reprennent celles des anciens véhicules (mêmes échelles, mêmes collisions dans le jeu).

const GAP := 0.004  ## jeu entre deux pièces qui se touchent (sous le seuil de contact du contrôle)


## Un bloc biseauté nommé.
static func _block(root: Node3D, n: String, size: Vector3, pos: Vector3, color: Color, bevel: float) -> MeshInstance3D:
	var m := Shapes.cbox(root, size, pos, color, bevel)
	m.name = n
	return m


static func _cyl(root: Node3D, n: String, r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO, seg := 12) -> MeshInstance3D:
	var m := Shapes.cylinder(root, r, r, h, pos, color, seg, rot)
	m.name = n
	return m


## Une roue posée au sol : pneu, jante, moyeu, soudés. `axis_x` : l'essieu le long de x (sinon le long de z).
## La jante et le moyeu dépassent vers l'extérieur seulement (`outward` : +1 ou -1 le long de l'essieu).
static func wheel(root: Node3D, n: String, center_xz: Vector2, r: float, w: float, axis_x: bool, outward := 1.0) -> Node3D:
	var node := Node3D.new()
	node.name = n
	node.position = Vector3(center_xz.x, r, center_xz.y)
	if axis_x:
		node.rotation.y = PI / 2.0
	root.add_child(node)
	DecorCheck.weld(node)
	var rot := Vector3(PI / 2.0, 0, 0)
	_cyl(node, "Pneu", r, w, Vector3.ZERO, Palette.INK, rot, 18)
	_cyl(node, "Jante", r * 0.55, w + 0.02, Vector3(0, 0, outward * 0.01), Palette.METAL.lightened(0.45), rot, 14)
	_cyl(node, "Moyeu", r * 0.18, w + 0.04, Vector3(0, 0, outward * 0.02), Palette.METAL, rot, 8)
	return node


## Une caisse biseautée posée au-dessus du sol (garde au sol `clearance`), et ce qu'on en sait pour accrocher.
class Body:
	var size: Vector3
	var center: Vector3
	var bevel: float

	func top() -> float:
		return center.y + size.y / 2.0

	func front_z() -> float:  ## la face avant (-z)
		return center.z - size.z / 2.0

	func back_z() -> float:
		return center.z + size.z / 2.0

	func side_x() -> float:
		return size.x / 2.0

	## La zone plate du dessus (hors biseau) : demi-largeur et demi-longueur utiles.
	func flat_half() -> Vector2:
		return Vector2(size.x / 2.0 - bevel, size.z / 2.0 - bevel)

	## La hauteur utile d'une face verticale (hors biseau) : de… à…
	func flat_y() -> Vector2:
		return Vector2(center.y - size.y / 2.0 + bevel, center.y + size.y / 2.0 - bevel)


static func _body(root: Node3D, n: String, size: Vector3, clearance: float, z: float, color: Color, bevel: float) -> Body:
	var b := Body.new()
	b.size = size
	b.bevel = bevel
	b.center = Vector3(0, clearance + size.y / 2.0, z)
	_block(root, n, size, b.center, color, bevel)
	return b


## Des phares ronds collés sur une face avant (z = `face_z`, vers -z si `dir` = -1).
static func _lights(root: Node3D, face_z: float, dir: float, y: float, half_x: float, r := 0.07) -> void:
	var i := 0
	for x: float in [-half_x, half_x]:
		_cyl(root, "Phare%d" % i, r, 0.04, Vector3(x, y, face_z + dir * (0.02 + GAP)), Color("fff3c4"), Vector3(PI / 2.0, 0, 0))
		i += 1


# ---------------------------------------------------------------- les véhicules (avant vers -z ou +x)

## La voiture de la cinématique, décapotée, l'avant vers -z (ticket #191) : un vrai habitacle ouvert (plancher, flancs
## bas, tableau de bord, quatre sièges, banquette), le capot et le coffre, un pare-brise ; pas de toit : les quatre
## amis y sont assis sans que rien ne les traverse, et le maire peut lever le bras.
## Les places (repère de la voiture, avant mise à l'échelle) : `CAR_SEATS`, le dessus des sièges : `CAR_SEAT_TOP`.
const CAR_SEATS := [Vector2(-0.29, -0.17), Vector2(0.29, -0.17), Vector2(-0.29, 0.59), Vector2(0.29, 0.59)]
const CAR_SEAT_TOP := 0.34

static func car(root: Node3D, color: Color) -> void:
	var r := 0.2
	var w := 1.3
	var floor_top := 0.2
	var dash_z := -0.42  # le tableau de bord (fin du capot)
	var trunk_z := 0.82  # le début du coffre
	_block(root, "Plancher", Vector3(w, 0.08, 2.3), Vector3(0, floor_top - 0.04, 0), color.darkened(0.25), 0.02)
	var top := floor_top + GAP
	var nose_h := 0.4
	_block(root, "Capot", Vector3(w, nose_h, dash_z + 1.15), Vector3(0, top + nose_h / 2.0, (-1.15 + dash_z) / 2.0), color, 0.08)
	_block(root, "Coffre", Vector3(w, 0.36, 1.15 - trunk_z), Vector3(0, top + 0.18, (trunk_z + 1.15) / 2.0), color, 0.08)
	var side_h := 0.32
	for side: float in [-1.0, 1.0]:  # les flancs, bas : les bras des passagers passent au-dessus
		_block(root, "Flanc" + ("Gauche" if side < 0 else "Droite"), Vector3(0.07, side_h, trunk_z - dash_z - 2.0 * GAP),
			Vector3(side * (w / 2.0 - 0.035), top + side_h / 2.0, (dash_z + trunk_z) / 2.0), color, 0.02)
	var inner := w / 2.0 - 0.07 - GAP
	var cushion_top := CAR_SEAT_TOP
	var i := 0
	for seat: Vector2 in CAR_SEATS:  # l'assise sous les cuisses, le dossier derrière le dos
		var front := seat.y < 0.0
		var sx := seat.x
		_block(root, "Siege%d" % i, Vector3(0.36, cushion_top - top, 0.26), Vector3(sx, top + (cushion_top - top) / 2.0, seat.y - 0.03),
			Palette.INK.lightened(0.15), 0.02)
		if front:
			var back_h := cushion_top + 0.3 - top  # posé sur le plancher, juste derrière l'assise
			_block(root, "Dossier%d" % i, Vector3(0.36, back_h, 0.07), Vector3(sx, top + back_h / 2.0, seat.y + 0.1 + 0.035 + GAP),
				Palette.INK.lightened(0.15), 0.02)
		i += 1
	_block(root, "Banquette", Vector3(2.0 * inner, 0.3, 0.07), Vector3(0, cushion_top + 0.15 + GAP, trunk_z - 0.035 - GAP),
		Palette.INK.lightened(0.15), 0.02)
	var frame := Node3D.new()  # le pare-brise : un cadre fin, on voit les passagers au travers
	frame.name = "PareBrise"
	root.add_child(frame)
	DecorCheck.weld(frame)
	var fh := 0.32
	for side: float in [-1.0, 1.0]:
		_cyl(frame, "Montant" + ("Gauche" if side < 0 else "Droit"), 0.02, fh, Vector3(side * (w / 2.0 - 0.18), top + nose_h + fh / 2.0 + GAP,
			dash_z - 0.13), Palette.METAL, Vector3.ZERO, 8)
	_block(frame, "Traverse", Vector3(w - 0.32, 0.04, 0.04), Vector3(0, top + nose_h + fh + GAP, dash_z - 0.13), Palette.METAL, 0.01)
	for side: float in [-1.0, 1.0]:  # roues à l'extérieur, garde-boue posé dessus, contre la caisse
		for zz: float in [-0.75, 0.75]:
			var wx := side * (w / 2.0 + 0.08 + GAP)
			var tag := "%s%s" % ["Avant" if zz < 0 else "Arriere", "Gauche" if side < 0 else "Droite"]
			wheel(root, "Roue" + tag, Vector2(wx, zz), r, 0.16, true, side)
			_block(root, "GardeBoue" + tag, Vector3(0.18, 0.05, 0.5), Vector3(side * (w / 2.0 + 0.09 + GAP), 2.0 * r + 0.025 + GAP, zz),
				color.darkened(0.1), 0.02)
	_lights(root, -1.15, -1.0, top + nose_h - 0.14, 0.42)
	_block(root, "PareChocsAvant", Vector3(w - 0.1, 0.1, 0.06), Vector3(0, top + 0.08, -1.15 - 0.03 - GAP), Palette.METAL, 0.02)
	_block(root, "PareChocsArriere", Vector3(w - 0.1, 0.1, 0.06), Vector3(0, top + 0.08, 1.15 + 0.03 + GAP), Palette.METAL, 0.02)


## La camionnette blanche de M. Calculo (caisse, cabine, capot), sans ses inscriptions (le village les pose).
## L'avant vers +x : on la dessine l'avant vers -z, puis on la tourne.
static func van(root: Node3D) -> void:
	var t := Node3D.new()
	t.name = "Camionnette"
	t.rotation.y = -PI / 2.0  # dessinée l'avant vers -z : -z devient +x
	root.add_child(t)
	var r := 0.17
	# (garde au sol et biseaux tels que le haut des roues touche le flanc plat : rien ne flotte)
	var box := _body(t, "Caisse", Vector3(0.98, 0.9, 1.5), 0.15, 0.2, Palette.WHITE, 0.1)  # à l'arrière
	var cab := _body(t, "Cabine", Vector3(0.96, 0.62, 0.62), 0.15, box.front_z() - 0.31 - GAP, Palette.WHITE, 0.12)
	var hood := _body(t, "Capot", Vector3(0.94, 0.42, 0.36), 0.15, cab.front_z() - 0.18 - GAP, Palette.WHITE, 0.08)
	for side: float in [-1.0, 1.0]:
		for zz: float in [box.center.z + 0.4, hood.center.z - 0.02]:
			var wx := side * (box.side_x() + 0.065 + GAP)
			wheel(t, "Roue%s%s" % ["Arriere" if zz > 0 else "Avant", "Gauche" if side < 0 else "Droite"], Vector2(wx, zz), r, 0.13, true, side)
	var fy := hood.flat_y()
	_block(t, "PareChocsAvant", Vector3(0.94 - 2.0 * hood.bevel, 0.1, 0.08), Vector3(0, fy.x + 0.05, hood.front_z() - 0.04 - GAP), Palette.METAL, 0.03)
	_block(t, "PareChocsArriere", Vector3(0.98 - 2.0 * box.bevel, 0.1, 0.08), Vector3(0, box.flat_y().x + 0.05, box.back_z() + 0.04 + GAP), Palette.METAL, 0.03)
	_lights(t, hood.front_z(), -1.0, fy.y - 0.06, 0.3, 0.06)
	var cy := cab.flat_y()
	var shield_lo := hood.top() + GAP  # le pare-brise : au-dessus du capot, contre la cabine
	_block(t, "PareBrise", Vector3(0.96 - 2.0 * cab.bevel, cy.y - shield_lo, 0.04), Vector3(0, (shield_lo + cy.y) / 2.0,
		cab.front_z() - 0.02 - GAP), Palette.WINDOW, 0.01)
	for side: float in [-1.0, 1.0]:  # les vitres latérales, en arrière des rétroviseurs
		_block(t, "Vitre%s" % ("Gauche" if side < 0 else "Droite"), Vector3(0.03, cy.y - cy.x - 0.06, 0.62 - 2.0 * cab.bevel - 0.12),
			Vector3(side * (cab.side_x() + 0.015 + GAP), (cy.x + cy.y) / 2.0 + 0.03, cab.center.z + 0.06), Palette.WINDOW, 0.01)
		_block(t, "Retro%s" % ("Gauche" if side < 0 else "Droite"), Vector3(0.08, 0.12, 0.05),
			Vector3(side * (cab.side_x() + 0.04 + GAP), cy.y - 0.04, cab.front_z() + cab.bevel + 0.03), Palette.METAL, 0.02)


## Un tracteur (capot, cabine vitrée sur montants, grandes roues arrière, échappement), l'avant vers +x.
static func tractor(root: Node3D, color: Color) -> void:
	var t := Node3D.new()
	t.name = "Tracteur"
	t.rotation.y = -PI / 2.0  # -z devient +x (vérifié par la règle des phares, ticket #161)
	root.add_child(t)
	var hood := _body(t, "Capot", Vector3(0.62, 0.55, 1.1), 0.5, -0.1, color, 0.12)  # l'avant vers -z
	var seat_z := hood.back_z() + 0.3
	var floor_b := _body(t, "Plancher", Vector3(0.62, 0.12, 0.6), 0.62, seat_z, color.darkened(0.15), 0.03)
	_block(t, "Calandre", Vector3(0.62 - 2.0 * hood.bevel, hood.size.y - 2.0 * hood.bevel, 0.06),
		Vector3(0, hood.center.y, hood.front_z() - 0.03 - GAP), Palette.METAL, 0.02)
	_lights(t, hood.front_z() - 0.06 - GAP, -1.0, hood.flat_y().y - 0.05, 0.2, 0.06)
	for side: float in [-1.0, 1.0]:  # grandes roues arrière, petites roues avant, à l'extérieur
		var s := "Gauche" if side < 0 else "Droite"
		wheel(t, "RoueArriere" + s, Vector2(side * (0.31 + 0.1 + GAP), seat_z), 0.4, 0.2, true, side)
		wheel(t, "RoueAvant" + s, Vector2(side * (0.31 + 0.08 + GAP), hood.front_z() + 0.25), 0.23, 0.16, true, side)
		_block(t, "GardeBoue" + s, Vector3(0.18, 0.05, 0.7), Vector3(side * (0.31 + 0.11 + GAP), 0.8 + 0.025 + GAP, seat_z), color.darkened(0.1), 0.02)
	var top := floor_b.top() + GAP
	var ph := 0.62
	var i := 0
	for x: float in [-0.27, 0.27]:  # la cabine : quatre montants posés sur le plancher, un toit, une vitre avant
		for z: float in [floor_b.front_z() + 0.04, floor_b.back_z() - 0.04]:
			_cyl(t, "Montant%d" % i, 0.03, ph, Vector3(x, top + ph / 2.0, z), Palette.INK, Vector3.ZERO, 8)
			i += 1
	_block(t, "Toit", Vector3(0.66, 0.07, 0.66), Vector3(0, top + ph + 0.035 + GAP, seat_z), color, 0.03)
	_block(t, "Vitre", Vector3(0.54 - 0.06 - 2.0 * GAP, ph - 0.1, 0.03), Vector3(0, top + ph / 2.0, floor_b.front_z() + 0.04), Color("cfe3f2"), 0.01)
	_block(t, "Siege", Vector3(0.36, 0.08, 0.3), Vector3(0, floor_b.top() + 0.04 + GAP, seat_z + 0.08), Palette.INK, 0.02)
	var ex := Vector3(0.2, hood.top() + 0.3 + GAP, hood.back_z() - 0.2)  # l'échappement, posé sur le capot
	_cyl(t, "Echappement", 0.05, 0.6, ex, Palette.METAL, Vector3.ZERO, 10)
	_cyl(t, "Chapeau", 0.07, 0.06, ex + Vector3(0, 0.33 + GAP, 0), Palette.METAL, Vector3.ZERO, 10)


## Un camion (caisse, cabine rouge), l'avant vers +x.
static func truck(root: Node3D, color: Color) -> void:
	var t := Node3D.new()
	t.name = "Camion"
	t.rotation.y = -PI / 2.0  # -z devient +x (vérifié par la règle des phares, ticket #161)
	root.add_child(t)
	var box := _body(t, "Caisse", Vector3(0.95, 1.3, 2.6), 0.25, 0.4, color, 0.1)
	var cab := _body(t, "Cabine", Vector3(0.9, 0.95, 0.8), 0.25, box.front_z() - 0.4 - GAP, Palette.RED, 0.12)
	for side: float in [-1.0, 1.0]:
		for zz: float in [box.back_z() - 0.4, box.front_z() + 0.4, cab.center.z]:
			wheel(t, "Roue%.1f%s" % [zz, "Gauche" if side < 0 else "Droite"], Vector2(side * (0.475 + 0.07 + GAP), zz), 0.2, 0.14, true, side)
	var cy := cab.flat_y()
	_block(t, "PareBrise", Vector3(0.9 - 2.0 * cab.bevel, 0.35, 0.03), Vector3(0, cy.y - 0.2, cab.front_z() - 0.015 - GAP), Color("cfe3f2"), 0.01)
	_lights(t, cab.front_z(), -1.0, cy.x + 0.05, 0.28, 0.06)


## Le vélo : roues fines (pneus en anneau), cadre en tubes, selle, guidon, panier. L'avant vers +z.
static func bike(root: Node3D) -> void:
	var wheels := []
	for z: float in [-0.5, 0.5]:
		var w := Node3D.new()
		w.name = "RoueAvant" if z > 0 else "RoueArriere"
		w.position = Vector3(0, 0.3, z)
		root.add_child(w)
		DecorCheck.weld(w)
		var tyre := MeshInstance3D.new()
		tyre.name = "Pneu"
		var t := TorusMesh.new()
		t.inner_radius = 0.24
		t.outer_radius = 0.3
		t.rings = 20
		t.ring_segments = 6
		tyre.mesh = t
		tyre.material_override = Painted.material(Palette.INK)
		tyre.rotation.z = PI / 2.0
		w.add_child(tyre)
		_cyl(w, "Moyeu", 0.04, 0.08, Vector3.ZERO, Palette.METAL, Vector3(0, 0, PI / 2.0), 8)
		for k in 3:  # les rayons, du moyeu à la jante
			var spoke := _cyl(w, "Rayon%d" % k, 0.008, 0.48, Vector3.ZERO, Palette.METAL.lightened(0.3), Vector3(k * PI / 3.0, 0, 0), 4)
			spoke.name = "Rayon%d" % k
		wheels.append(w)
	var frame := Node3D.new()  # le cadre : un seul objet soudé (tubes, selle, guidon, panier)
	frame.name = "Cadre"
	root.add_child(frame)
	DecorCheck.weld(frame)
	_cyl(frame, "TubeBas", 0.025, 1.0, Vector3(0, 0.3, 0), Palette.RED, Vector3(PI / 2.0, 0, 0), 8)  # d'un moyeu à l'autre
	_cyl(frame, "TubeSelle", 0.025, 0.5, Vector3(0, 0.55, -0.12), Palette.RED, Vector3(-0.3, 0, 0), 8)
	_cyl(frame, "TubeDirection", 0.025, 0.62, Vector3(0, 0.6, 0.42), Palette.RED, Vector3(0.25, 0, 0), 8)
	_block(frame, "Selle", Vector3(0.16, 0.05, 0.26), Vector3(0, 0.81, -0.19), Palette.INK, 0.02)
	_cyl(frame, "Guidon", 0.02, 0.52, Vector3(0, 0.91, 0.49), Palette.METAL, Vector3(0, 0, PI / 2.0), 8)
	_block(frame, "Panier", Vector3(0.3, 0.14, 0.22), Vector3(0, 0.82, 0.58), Palette.WOOD, 0.03)  # accroché sous le guidon
	DecorCheck.embed(frame.get_node("TubeBas"), "Roue", 0.06)  # le tube va d'un moyeu à l'autre, entre les rayons
	DecorCheck.embed(frame.get_node("TubeDirection"), "RoueAvant", 0.06)


## La voiture sans permis : petite coque arrondie, montants, toit, pare-brise. L'avant vers +z.
static func microcar(root: Node3D) -> void:
	var t := Node3D.new()
	t.name = "VoitureSansPermis"
	t.rotation.y = PI  # dessinée l'avant vers -z
	root.add_child(t)
	var r := 0.22
	var body := _body(t, "Caisse", Vector3(1.2, 0.55, 2.0), 0.2, 0.0, Palette.YELLOW, 0.18)
	var flat := body.flat_half()
	for side: float in [-1.0, 1.0]:
		for zz: float in [-0.65, 0.65]:
			wheel(t, "Roue%s%s" % ["Avant" if zz < 0 else "Arriere", "Gauche" if side < 0 else "Droite"],
				Vector2(side * (body.side_x() + 0.07 + GAP), zz), r, 0.14, true, side)
	var top := body.top() + GAP
	var ph := 0.8
	var px := flat.x - 0.05
	var zs := [-flat.y + 0.25, flat.y - 0.1]
	var i := 0
	for x: float in [-px, px]:
		for z: float in zs:
			_cyl(t, "Montant%d" % i, 0.035, ph, Vector3(x, top + ph / 2.0, z), Palette.YELLOW.darkened(0.2), Vector3.ZERO, 8)
			i += 1
	_block(t, "Toit", Vector3(2.0 * px + 0.14, 0.08, zs[1] - zs[0] + 0.14), Vector3(0, top + ph + 0.04 + GAP, (zs[0] + zs[1]) / 2.0), Palette.YELLOW, 0.04)
	_block(t, "PareBrise", Vector3(2.0 * (px - 0.035) - 2.0 * GAP, ph - 0.06, 0.03), Vector3(0, top + ph / 2.0, zs[0]), Color("cfe3f2"), 0.01)
	var fy := body.flat_y()
	_lights(t, body.front_z(), -1.0, fy.y - 0.06, 0.38, 0.05)
	_block(t, "PareChocsAvant", Vector3(2.0 * flat.x, 0.08, 0.06), Vector3(0, fy.x + 0.04, body.front_z() - 0.03 - GAP), Palette.METAL, 0.02)
	_block(t, "PareChocsArriere", Vector3(2.0 * flat.x, 0.08, 0.06), Vector3(0, fy.x + 0.04, body.back_z() + 0.03 + GAP), Palette.METAL, 0.02)


## La pelleteuse du chantier (ticket #175) : deux chenilles, une plateforme, la cabine, le bras et le godet.
## L'avant vers +z (le sens du conducteur, comme le vélo).
static func excavator(root: Node3D, color: Color) -> void:
	var t := Node3D.new()
	t.name = "Pelleteuse"
	root.add_child(t)
	var track := Vector3(0.24, 0.3, 1.3)
	for side: float in [-1.0, 1.0]:
		var c := Node3D.new()  # une chenille : le patin, et les galets dessus, soudés
		c.name = "Chenille" + ("Gauche" if side < 0 else "Droite")
		c.position = Vector3(side * 0.4, 0, 0)
		t.add_child(c)
		DecorCheck.weld(c)
		_block(c, "Patin", track, Vector3(0, track.y / 2.0, 0), Palette.INK, 0.08)
		for z: float in [-0.42, 0.0, 0.42]:
			_cyl(c, "Galet%.1f" % z, 0.09, track.x + 0.02, Vector3(0, 0.15, z), Palette.METAL, Vector3(0, 0, PI / 2.0), 10)
	var deck_w := 0.8 + track.x
	_block(t, "Plateforme", Vector3(deck_w, 0.1, 1.0), Vector3(0, track.y + 0.05 + GAP, 0), Palette.METAL, 0.02)
	var top := track.y + 0.1 + 2.0 * GAP
	var cab_h := 0.7
	_block(t, "Cabine", Vector3(0.6, cab_h, 0.6), Vector3(-0.15, top + cab_h / 2.0, -0.1), color, 0.08)
	_block(t, "Moteur", Vector3(0.34, 0.4, 0.8), Vector3(0.15 + 0.17 + GAP, top + 0.2, -0.05), color.darkened(0.12), 0.06)
	_block(t, "Vitre", Vector3(0.44, 0.34, 0.03), Vector3(-0.15, top + cab_h - 0.26, 0.2 + 0.015 + GAP), Color("cfe3f2"), 0.01)
	_block(t, "Toit", Vector3(0.64, 0.06, 0.64), Vector3(-0.15, top + cab_h + 0.03 + GAP, -0.1), Palette.INK, 0.02)
	var arm := Node3D.new()  # le bras, articulé au pied de la cabine, et le godet posé au sol : un seul objet
	arm.name = "Bras"
	t.add_child(arm)
	DecorCheck.weld(arm)
	var foot := Vector3(0.18, top + 0.12, 0.5)
	_block(arm, "Pied", Vector3(0.16, 0.24, 0.2), foot, color.darkened(0.12), 0.03)
	var boom := _block(arm, "Fleche", Vector3(0.12, 0.12, 0.95), foot + Vector3(0, 0.3, 0.4), color, 0.03)
	boom.rotation.x = -0.55
	var stick := _block(arm, "Balancier", Vector3(0.1, 0.1, 0.7), foot + Vector3(0, 0.25, 0.98), color, 0.03)
	stick.rotation.x = 0.9
	_block(arm, "Godet", Vector3(0.36, 0.22, 0.24), Vector3(0.18, 0.11 + GAP, 1.32), Palette.METAL, 0.04)
	_cyl(t, "Phare0", 0.05, 0.04, Vector3(-0.35, top + 0.15, 0.2 + 0.02 + GAP), Color("fff3c4"), Vector3(PI / 2.0, 0, 0))
	_cyl(t, "Phare1", 0.05, 0.04, Vector3(0.05, top + 0.15, 0.2 + 0.02 + GAP), Color("fff3c4"), Vector3(PI / 2.0, 0, 0))


## Le rouleau compresseur du chantier (ticket #176) : le gros cylindre à l'avant, la caisse, deux roues arrière,
## le siège sous un toit. L'avant vers +z.
static func roller(root: Node3D, color: Color) -> void:
	var t := Node3D.new()
	t.name = "Rouleau"
	root.add_child(t)
	var drum := Node3D.new()  # le cylindre et ses deux flasques : un seul objet
	drum.name = "Cylindre"
	drum.position = Vector3(0, 0.3, 0.55)
	t.add_child(drum)
	DecorCheck.weld(drum)
	_cyl(drum, "Bille", 0.3, 0.9, Vector3.ZERO, Palette.METAL.lightened(0.25), Vector3(0, 0, PI / 2.0), 20)
	for side: float in [-1.0, 1.0]:
		_block(drum, "Flasque" + ("Gauche" if side < 0 else "Droite"), Vector3(0.06, 0.34, 0.5), Vector3(side * 0.48, 0.17, 0), color, 0.02)
	_block(drum, "Traverse", Vector3(1.02, 0.08, 0.2), Vector3(0, 0.38, 0), color, 0.02)
	for side: float in [-1.0, 1.0]:
		wheel(t, "Roue" + ("Gauche" if side < 0 else "Droite"), Vector2(side * (0.32 + 0.08 + GAP), -0.35), 0.25, 0.16, true, side)
	var body := _body(t, "Caisse", Vector3(0.64, 0.42, 0.7), 0.25, -0.3, color, 0.08)
	_lights(t, body.back_z(), 1.0, body.flat_y().y - 0.08, 0.2, 0.05)
	_block(t, "Siege", Vector3(0.34, 0.08, 0.3), Vector3(0, body.top() + 0.04 + GAP, -0.4), Palette.INK, 0.02)
	var top := body.top() + GAP
	var i := 0
	for x: float in [-0.2, 0.2]:  # sur le dessus plat de la caisse (hors biseau)
		for z: float in [-0.54, -0.06]:
			_cyl(t, "Montant%d" % i, 0.025, 0.6, Vector3(x, top + 0.3, z), Palette.INK, Vector3.ZERO, 8)
			i += 1
	_block(t, "Toit", Vector3(0.56, 0.06, 0.62), Vector3(0, top + 0.6 + 0.03 + GAP, -0.3), color, 0.03)
