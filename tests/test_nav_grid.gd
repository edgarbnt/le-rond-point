extends RefCounted
## La grille des chemins (NavGrid) : le joueur virtuel et l'épingle s'en servent pour contourner les murs.

const NavScript := preload("res://scripts/core/nav_grid.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const TrafficScript := preload("res://scripts/world/crossroads_traffic.gd")

var tree: SceneTree


func _wall(root: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.position = at
	root.add_child(body)


## Un mur entre deux points : la ligne droite est refusée, le chemin le contourne et n'emprunte que des cases libres
## (le joueur virtuel suit les cases en visant la plus lointaine qu'il voit ; il frôlait les coins, CI du 04/12).
func test_la_ligne_droite_a_travers_un_mur_est_refusee() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	_wall(root, Vector3(0.2, 2.0, 4.0), Vector3(0, 1.0, 0))
	await tree.process_frame
	var nav: NavGrid = NavScript.build(root)
	var a := Vector3(-2, 0, 0)
	var b := Vector3(2, 0, 0)
	var msg := ""
	if nav.segment_free(a, b):
		msg = "la ligne droite traverse le mur"
	elif not nav.segment_free(a, Vector3(-2, 0, 3)):
		msg = "une ligne dégagée devrait être libre"
	else:
		var full: Array[Vector3] = nav.path(a, b, false)
		var simple: Array[Vector3] = nav.path(a, b)
		if full.size() <= simple.size():
			msg = "toutes les cases : plus de points que le chemin simplifié (%d, %d)" % [full.size(), simple.size()]
		for p in full:
			if msg == "" and not nav.is_free(p):
				msg = "le chemin passe par une case bouchée en (%.2f ; %.2f)" % [p.x, p.z]
	root.free()
	return msg


## Un habitant immobile (un corps en cylindre) bouche le chemin ; le plan du carnet, lui, ne le dessine pas (le joueur
## virtuel passait à travers les conseillers assis, CI du 04/12).
func test_un_habitant_immobile_bouche_le_chemin_pas_le_plan() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	var body := AnimatableBody3D.new()
	body.add_to_group("obstacle_pnj")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.24
	cyl.height = 1.4
	cs.shape = cyl
	cs.position.y = 0.7
	body.add_child(cs)
	body.position = Vector3(1, 0, 1)
	root.add_child(body)
	await tree.process_frame
	var msg := ""
	if NavScript.build(root).is_free(Vector3(1, 0, 1)):
		msg = "l'habitant devrait boucher sa case"
	elif not NavScript.build(root, false).is_free(Vector3(1, 0, 1)):
		msg = "le plan sans habitants ne devrait pas le dessiner"
	root.free()
	return msg


## Coincé dans un recoin bouché (essai du 04/12) : la case de départ est la plus proche **atteignable d'ici**, pas la
## plus proche tout court, qui peut être de l'autre côté d'une chaise (chaque chemin l'y ramenait).
func test_le_depart_est_atteignable() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	_wall(root, Vector3(0.2, 2.0, 4.0), Vector3(0, 1.0, 0))
	await tree.process_frame
	var nav: NavGrid = NavScript.build(root)
	var here := Vector3(0.0, 0, 0)  # dans le mur élargi : aucune case libre sous les pieds
	var to := Vector3(3, 0, 0)
	var msg := ""
	for side in [-1.0, 1.0]:
		var accept := func(p: Vector3) -> bool: return p.x * side > 0.0
		var route: Array[Vector3] = nav.path(here, to, false, Callable(), accept)
		if msg == "" and (route.is_empty() or route[0].x * side < 0.0):
			msg = "le départ doit respecter « starts » (côté %+.0f) : %s" % [side, route[0] if not route.is_empty() else "chemin vide"]
	root.free()
	return msg


## Pas de recoin piège dans la mairie (ticket #372) : chaque case libre de l'intérieur (sans les habitants) se rejoint
## depuis l'entrée. Derrière le bureau du maire, 54 cm le séparaient du mur : on s'y faufilait, mais la grille n'y
## voyait aucune sortie, et le joueur virtuel restait enfermé derrière (316 s à « financer », CI du 09/12).
func test_aucun_recoin_de_la_mairie_n_est_coupe_de_l_entree() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	for i in 3:
		await tree.physics_frame
	var nav: NavGrid = NavScript.build(v, false)
	var entry := Vector3(0.0, 0, -5.0)
	var cut: Array[String] = []
	var x := -1.0
	while x <= 3.4:
		var z := -8.9
		while z <= -5.0:
			var at := Vector3(x, 0, z)
			if nav.is_free(at):
				var p: Array[Vector3] = nav.path(entry, at, true)
				if p.is_empty() or Vector2(p[p.size() - 1].x - at.x, p[p.size() - 1].z - at.z).length() > NavScript.CELL:
					cut.append("(%.2f ; %.2f)" % [x, z])
			z += NavScript.CELL
		x += NavScript.CELL
	v.free()
	return "" if cut.is_empty() else "%d case(s) libres sans chemin depuis l'entrée : %s" % [cut.size(), ", ".join(cut.slice(0, 6))]


## Les voitures arrêtées du carrefour ne sont pas des corps (elles poussent le joueur hors de leur emprise) : la grille
## les compte quand même, avec la marge de la poussée ; pas le plan de la carte. La file de 8 h était un mur que le
## joueur virtuel ne voyait pas (160 s à pousser contre une voiture, CI du 09/12).
func test_les_voitures_arretees_bouchent_le_chemin() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	var traffic: CrossroadsTraffic = TrafficScript.new()
	tree.root.add_child(traffic)
	var car: Node3D = traffic.cars[0]
	car.position = Vector3(6.1, 0, -6.0)
	car.rotation.y = 0.0
	car.visible = true
	var with_cars: NavGrid = NavScript.build(root)
	var plan: NavGrid = NavScript.build(root, false)
	var msg := ""
	var edge := Vector3(6.1 + TrafficScript.CAR_HALF.x + 0.2, 0, -6.0 + TrafficScript.CAR_HALF.y)  # dans la zone poussée
	for at: Vector3 in [car.position, edge]:
		if msg == "" and with_cars.is_free(at):
			msg = "la voiture ne bouche pas (%.2f ; %.2f)" % [at.x, at.z]
		if msg == "" and not plan.is_free(at):
			msg = "le plan de la carte dessine la voiture"
	if msg == "" and not with_cars.is_free(Vector3(6.1, 0, -9.0)):
		msg = "la grille bouche plus loin que la voiture"
	car.visible = false
	if msg == "" and not NavScript.build(root).is_free(car.position):
		msg = "une voiture cachée bouche encore"
	traffic.free()
	root.free()
	return msg
