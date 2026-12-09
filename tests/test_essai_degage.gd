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


## Une seule règle d'abandon (ticket #326, `Patience`) : il renonce quand il ne se rapproche plus et que rien n'avance,
## même s'il bouge (d'un montant de porte à l'autre, 455 s, CI du 04/12) ou fait autre chose entre deux.
func test_il_renonce_quand_il_ne_se_rapproche_plus() -> String:
	var p := Patience.new()
	p.watch(Vector3(-2.4, 0, -5.4), 12.0, 0.0)
	for k in 20:  # il va et vient : 4,1 m, 3,9 m, 4,1 m… jamais mieux qu'à 0,5 m près
		p.watch(Vector3(-2.4, 0, -5.4), 4.0 + 0.1 * (1 if k % 2 == 0 else -1), 10.0 + k * 3.0)
	if p.exhausted(50.0, 0.0, 40.0):
		return "il s'est rapproché à 4 m à 10 s : patient jusqu'à 50 s"
	if not p.exhausted(75.0, 0.0, 40.0):
		return "plus rapproché depuis 10 s, à 75 s : il renonce"
	if p.exhausted(75.0, 60.0, 40.0):
		return "un progrès dans la partie à 60 s : la patience repart"
	p.watch(Vector3(8, 0, 4), 9.0, 75.0)
	if p.exhausted(76.0, 0.0, 40.0):
		return "une nouvelle cible : le compte repart"
	var worst := PlaytestScript.GOAL_PATIENCE
	return "" if worst < PlaytestScript.IDLE_LIMIT * 0.5 else "patience trop longue : %.0f s" % worst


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


## Une feuille par-dessus la feuille voulue (dans un coin de la mairie, CI du 08/12 : 600 s devant le projet caché sous
## la chemise bleue) : il la prend d'abord ; une feuille plus loin, ou lui encore en route, non.
func test_il_prend_la_feuille_qui_couvre_celle_qu_il_cherche() -> String:
	var wanted := Vector3(1.0, 0.0, -8.7)
	if not PlaytestScript.covers(Vector3(0.9, 0.02, -8.55), wanted, Vector3(0.9, 0.0, -8.4)):
		return "la chemise sur le projet, lui à côté : il la prend"
	if PlaytestScript.covers(Vector3(0.2, 0.0, -8.0), wanted, Vector3(0.9, 0.0, -8.4)):
		return "une feuille à un mètre ne couvre rien"
	if PlaytestScript.covers(Vector3(0.9, 0.02, -8.55), wanted, Vector3(-3.0, 0.0, -7.2)):
		return "encore en route : il ne prend rien"
	return ""
