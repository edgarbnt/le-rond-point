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
## Les automobilistes qui passent (ticket #369) : des figurants de la fabrique des personnages
## (`tools/kit/personnages_jeu.py`, FIGURANTS), pas les anciens personnages.
const DRIVERS := ["automobiliste_1", "automobiliste_2", "automobiliste_3", "automobiliste_4"]


## Un automobiliste assis à la place du conducteur d'une voiture à cette échelle, face à la route (-z) ; son
## apparence : la n-ième des DRIVERS.
static func car_driver(n: int, scale: float) -> PersonModel:
	var p := PersonModel.new()
	p.name = "Conducteur"
	p.look = DRIVERS[posmod(n, DRIVERS.size())]
	p.sitting = true
	var seat: Vector2 = CAR_SEATS[0] * scale
	p.position = Vector3(seat.x, CAR_SEAT_TOP * scale - PersonDetails.HIP * PersonModel.SCALE, seat.y)
	p.rotation.y = PI  # face à la route
	return p

static func car(root: Node3D, color: Color) -> void:
	# le kit Blender (ticket #214) : la petite décapotable, l'avant vers -z, sièges à CAR_SEATS
	var m := Models.instance("voiture", false, color)
	m.rotation.y = PI
	root.add_child(m)


## La camionnette blanche de M. Calculo (caisse, cabine, capot), sans ses inscriptions (le village les pose).
## L'avant vers +x : on la dessine l'avant vers -z, puis on la tourne.
static func van(root: Node3D) -> void:
	# le kit Blender (ticket #214) : l'avant vers +x
	var m := Models.instance("camionnette", false)
	m.rotation.y = PI / 2.0
	root.add_child(m)


## Un tracteur (capot, cabine vitrée sur montants, grandes roues arrière, échappement), l'avant vers +x.
static func tractor(root: Node3D, color: Color) -> void:
	# le kit Blender (ticket #214) : l'avant vers +x, le siège à 0,75 m derrière le centre du capot
	var m := Models.instance("tracteur", false, color)
	m.rotation.y = PI / 2.0
	root.add_child(m)


## Un camion (caisse, cabine rouge), l'avant vers +x.
static func truck(root: Node3D, color: Color) -> void:
	# le kit Blender (ticket #214) : l'avant vers +x
	var m := Models.instance("camion", false, color)
	m.rotation.y = PI / 2.0
	root.add_child(m)


## Le vélo : roues fines (pneus en anneau), cadre en tubes, selle, guidon, panier. L'avant vers +z.
static func bike(root: Node3D) -> void:
	root.add_child(Models.instance("velo", false))  # le kit Blender (ticket #214) : l'avant vers +z


## La voiture sans permis : petite coque arrondie, montants, toit, pare-brise. L'avant vers +z.
static func microcar(root: Node3D) -> void:
	root.add_child(Models.instance("voiture_sans_permis", false))  # le kit Blender (ticket #214) : l'avant vers +z


## La pelleteuse du chantier (ticket #175) : deux chenilles, une plateforme, la cabine, le bras et le godet.
## L'avant vers +z (le sens du conducteur, comme le vélo).
static func excavator(root: Node3D, color: Color) -> void:
	root.add_child(Models.instance("pelleteuse", false, color))  # le kit Blender (ticket #214) : l'avant vers +z


## Le rouleau compresseur du chantier (ticket #176) : le gros cylindre à l'avant, la caisse, deux roues arrière,
## le siège sous un toit. L'avant vers +z.
static func roller(root: Node3D, color: Color) -> void:
	root.add_child(Models.instance("rouleau", false, color))  # le kit Blender (ticket #214) : l'avant vers +z
