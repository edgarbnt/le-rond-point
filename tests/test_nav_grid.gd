extends RefCounted
## La grille des chemins (NavGrid) : le joueur virtuel et l'épingle s'en servent pour contourner les murs.

const NavScript := preload("res://scripts/core/nav_grid.gd")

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
