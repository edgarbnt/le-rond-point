extends RefCounted
## La caméra vivante (ticket #347, scripts/player/camera_shots.gd, docs/systemes/15-camera.md) : ce que voit le joueur.

const S := preload("res://scripts/player/camera_shots.gd")


func _shot(ctx: Dictionary) -> Dictionary:
	return S.shot(ctx)


## Par défaut, haute (décision de l'auteur du 08/12) : plus haute et plus loin qu'avant (4,4 m, 6,8 m).
func test_par_defaut_haute() -> String:
	var s := _shot({})
	if float(s["hauteur"]) < 5.5 or float(s["distance"]) < 7.0:
		return "par défaut : %.1f m de haut, %.1f m derrière" % [s["hauteur"], s["distance"]]
	var near := _shot({"zoom": S.ZOOM_MIN})
	var far := _shot({"zoom": 9.0})
	if float(near["distance"]) >= float(s["distance"]) or float(far["distance"]) > S.DIST * S.ZOOM_MAX + 0.01:
		return "la molette ne règle pas la distance entre ses bornes"
	return ""


## En conversation : plus bas, plus près, de biais ; les deux visages tiennent à l'écran, quel que soit l'angle.
func test_la_conversation_cadre_les_deux_visages() -> String:
	var base := _shot({})
	for yaw: float in [0.0, 1.0, 2.5, -2.0]:
		for r: Vector3 in [Vector3(1.2, 0, 0), Vector3(0, 0, -1.4), Vector3(-0.9, 0, 0.9)]:
			var s := _shot({"interlocuteur": r, "yaw": yaw})
			if float(s["hauteur"]) >= float(base["hauteur"]) or float(s["distance"]) >= float(base["distance"]):
				return "la conversation ne rapproche pas la caméra"
			var eye := S.eye(s, yaw)
			for head: Vector3 in [Vector3(0, 1.1, 0), r + Vector3(0, 1.1, 0)]:
				if not S.in_frame(eye, s["regard"], head):
					return "yaw %.1f, habitant en %s : un visage sort du cadre" % [yaw, str(r)]
			# de biais : la caméra n'est ni dans l'axe des deux, ni derrière l'habitant
			var to_cam := Vector3(eye.x, 0, eye.z).normalized()
			if absf(to_cam.dot(r.normalized())) > 0.8:
				return "yaw %.1f : la caméra est dans l'axe des deux personnages" % yaw
	var turned := _shot({"interlocuteur": Vector3(1.2, 0, 0), "yaw": 0.3, "tourne": true})
	if not is_zero_approx(float(turned["biais"])):
		return "le joueur tourne la caméra : le biais devrait s'effacer"
	return ""


## La petite scène : un léger rapprochement, sans changer de côté (pas de nouveau plan).
func test_la_petite_scene_se_rapproche() -> String:
	var base := _shot({"yaw": 1.0})
	var s := _shot({"scene": true, "yaw": 1.0})
	if float(s["distance"]) >= float(base["distance"]) * 0.9 or float(s["distance"]) < float(base["distance"]) * 0.6:
		return "petite scène : %.1f m (au lieu de %.1f)" % [s["distance"], base["distance"]]
	if not is_equal_approx(float(s["biais"]), float(base["biais"])):
		return "la petite scène change le côté de la caméra"
	return ""


## L'arrivée dans un lieu s'élargit, au plus fort au milieu, puis revient exactement au cadrage normal.
func test_l_arrivee_s_elargit_puis_revient() -> String:
	var base := _shot({})
	var mid := _shot({"arrivee": 0.5, "lieu": Vector3(3, 0, -2)})
	var end := _shot({"arrivee": 1.0, "lieu": Vector3(3, 0, -2)})
	if float(mid["hauteur"]) < float(base["hauteur"]) + 1.5 or float(mid["distance"]) < float(base["distance"]) + 2.0:
		return "l'arrivée ne s'élargit pas assez"
	if absf(float(end["distance"]) - float(base["distance"])) > 0.01:
		return "l'arrivée ne revient pas au cadrage normal"
	return ""


## L'allure : la course recule, l'immobilité rapproche, le regard part vers où l'on va.
func test_l_allure() -> String:
	var walk := _shot({"vitesse": S.WALK, "direction": Vector3(1, 0, 0)})
	var run := _shot({"vitesse": S.RUN, "direction": Vector3(1, 0, 0)})
	var still := _shot({"immobile": 6.0})
	var base := _shot({})
	if float(run["distance"]) <= float(walk["distance"]):
		return "la course ne recule pas la caméra"
	if float(still["distance"]) >= float(base["distance"]):
		return "immobile, la caméra ne se rapproche pas"
	if (run["regard"] as Vector3).x < 0.5:
		return "le regard ne part pas vers où l'on court"
	return ""


## Le cadrage le plus fort l'emporte : dans un bâtiment, ni conversation ni arrivée ne changent la vue en coupe.
func test_le_plus_fort_l_emporte() -> String:
	var inside := _shot({"dedans": true})
	var both := _shot({"dedans": true, "interlocuteur": Vector3(1, 0, 0), "arrivee": 0.5})
	if not is_equal_approx(float(inside["hauteur"]), float(both["hauteur"])) or float(both["biais"]) != 0.0:
		return "dans un bâtiment, la vue en coupe doit l'emporter"
	return ""


## Jamais de saut : une conversation qui commence puis finit, chaque pas reste sous les vitesses permises, et la
## caméra arrive au cadrage voulu.
func test_jamais_de_saut() -> String:
	var cur := _shot({"yaw": 0.0})
	var dt := 1.0 / 60.0
	var plan: Array = [[{"yaw": 0.0}, 1.0], [{"yaw": 0.0, "interlocuteur": Vector3(1.2, 0, -0.4)}, 3.0],
		[{"yaw": 0.0, "scene": true}, 1.0], [{"yaw": 0.0}, 3.0], [{"yaw": 0.0, "arrivee": 0.5}, 2.0], [{"yaw": 0.0}, 3.0]]
	for step: Array in plan:
		var want := _shot(step[0])
		var t := 0.0
		while t < float(step[1]):
			var before := cur.duplicate()
			S.approach(cur, want, dt)
			var eye_move := S.eye(cur, 0.0).distance_to(S.eye(before, 0.0)) / dt
			if eye_move > (S.MAX_MOVE * 2.0 + S.MAX_TURN * 10.0) or absf(float(cur["biais"]) - float(before["biais"])) / dt > S.MAX_TURN + 0.001:
				return "un saut de caméra (%.1f m/s)" % eye_move
			if (cur["regard"] as Vector3).distance_to(before["regard"]) / dt > S.MAX_LOOK + 0.001:
				return "le regard saute"
			t += dt
		if absf(float(cur["distance"]) - float(want["distance"])) > 0.1 or absf(float(cur["biais"]) - float(want["biais"])) > 0.05:
			return "la caméra n'arrive pas au cadrage voulu (%s)" % str(step[0])
	return ""
