extends RefCounted

const MM := preload("res://scripts/player/move_math.gd")


func _check(got: Vector3, want: Vector3) -> String:
	return "" if got.distance_to(want) < 0.001 else "attendu %s, obtenu %s" % [want, got]


func test_avancer_camera_par_defaut() -> String:
	return _check(MM.camera_relative(Vector2(0, 1), 0.0), Vector3(0, 0, -1))


func test_droite_camera_par_defaut() -> String:
	return _check(MM.camera_relative(Vector2(1, 0), 0.0), Vector3(1, 0, 0))


func test_avancer_camera_tournee_quart_de_tour() -> String:
	return _check(MM.camera_relative(Vector2(0, 1), PI / 2.0), Vector3(-1, 0, 0))


func test_diagonale_pas_plus_rapide() -> String:
	var l := MM.camera_relative(Vector2(1, 1), 0.3).length()
	return "" if l <= 1.0001 else "longueur %f > 1" % l
