extends RefCounted
## Le joueur virtuel se dégage d'un coin (ticket #311 : coincé 250 s près de la ramette, il « contournait » sans bouger).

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
