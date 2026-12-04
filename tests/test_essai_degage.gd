extends RefCounted
## Le joueur virtuel se dégage d'un coin et retrouve les objets en trop (ticket #311 : coincé 250 s près de la ramette ; une
## bordure en trop sur une marque faite passait pour posée).

const PlaytestScript := preload("res://scripts/core/playtest.gd")


## Dans un coin (murs au nord et à l'ouest), il part par la direction libre la plus proche de son chemin.
func test_il_sort_d_un_coin_par_le_cote_libre() -> String:
	var free := func(d: Vector3) -> bool: return d.z > 0.1 and d.x > -0.1  # (libre : vers le sud, ou un peu à l'est)
	var d: Vector3 = PlaytestScript.escape_direction(free, Vector3(-1, 0, -1).normalized())  # (il voulait aller au nord-ouest)
	if d == Vector3.ZERO or not free.call(d):
		return "une direction libre, pas %s" % d
	if d.dot(Vector3(-1, 0, -1).normalized()) < -0.75:
		return "la plus proche de son chemin, pas le demi-tour complet : %s" % d
	return ""


func test_mure_il_ne_bouge_pas() -> String:
	return "" if PlaytestScript.escape_direction(func(_d: Vector3) -> bool: return false, Vector3.FORWARD) == Vector3.ZERO \
		else "aucune direction libre : zéro"


## Sur une marque faite, un seul objet est « posé » (le plus proche) : une bordure en trop à côté reste à prendre.
func test_un_seul_objet_pose_par_marque() -> String:
	var at := [Vector2(8.3, 2.4), Vector2(8.0, 2.5), Vector2(3.0, 3.0)]
	if PlaytestScript.placed_on(at, Vector2(8.0, 2.4), 0.6) != 1:
		return "le plus proche de la marque est le posé"
	if PlaytestScript.placed_on(at, Vector2(0.0, 0.0), 0.6) != -1:
		return "rien à portée : aucun"
	return ""


## Bloqué sans fin vers la même cible (d'un montant de porte à l'autre, 455 s, CI du 04/12) : il y renonce bien avant
## le seuil de deux minutes sans progrès.
func test_il_renonce_a_une_cible_ou_il_bute() -> String:
	var worst := PlaytestScript.BUMP_LIMIT * (PlaytestScript.STUCK_TIME + 1.2)
	return "" if worst < PlaytestScript.IDLE_LIMIT * 0.75 else "%d blocages : %.0f s, trop près du seuil" % [
		PlaytestScript.BUMP_LIMIT, worst]


## Bordures et jardinières disparaissent une fois posées : une bordure restée près d'une marque scellée est à prendre
## (167 s sans la trouver, CI du 04/12) ; un cône sur sa marque faite, non.
func test_une_bordure_pres_d_une_marque_scellee_reste_a_poser() -> String:
	var at := [Vector2(7.2, 1.9), Vector2(3.0, 3.0)]
	var marks := [Vector2(7.0, 1.9), Vector2(6.0, 2.5)]
	if PlaytestScript.free_items(at, marks, [0], 0.6, true) != [0, 1]:
		return "phase intégrée : tout ce qui reste est libre"
	if PlaytestScript.free_items(at, marks, [0], 0.6, false) != [1]:
		return "cônes : celui de la marque faite y est posé"
	return ""
