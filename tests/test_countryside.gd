extends RefCounted
## La campagne autour du village (ticket #318, scripts/world/countryside.gd) : le sol va jusqu'à l'horizon, les haies
## suivent les bords des parcelles du shader, rien n'est planté dans le village ni sur ses routes.

const C := preload("res://scripts/world/countryside.gd")

var tree: SceneTree


## La déformation des parcelles se défait : une haie posée sur un bord de parcelle y reste.
func test_les_haies_suivent_les_parcelles() -> String:
	for p: Vector2 in [Vector2(0, 0), Vector2(92, -64), Vector2(-138, 96), Vector2(230, 160)]:
		var back := C.warp(C.unwarp(p))
		if back.distance_to(p) > 0.05:
			return "unwarp n'inverse pas warp en %s (%s)" % [str(p), str(back)]
	return ""


## Le sol ne s'arrête pas avant l'horizon ; haies et peupliers plantés, hors du village et des routes.
func test_la_campagne_va_jusqu_a_l_horizon() -> String:
	var c: Countryside = C.new()
	tree.root.add_child(c)
	await tree.process_frame
	var msg := ""
	if C.SIZE / 2.0 < 250.0:
		msg = "les champs s'arrêtent trop près (%.0f m)" % (C.SIZE / 2.0)
	elif c.hedge_count < 50 or c.poplar_count < 10:
		msg = "trop peu de haies (%d) ou de peupliers (%d)" % [c.hedge_count, c.poplar_count]
	for n: String in ["Haies", "Peupliers"]:
		for o: Vector3 in c.planted[n]:
			var w := Vector2(o.x, o.z)
			if msg == "" and w.length() < C.NEAR:
				msg = "%s plantés dans le village (%s)" % [n, str(w)]
			if msg == "" and (absf(w.y - c.road_z) < c.road_w or absf(w.x - c.road_x) < c.road_w):
				msg = "%s plantés sur une route (%s)" % [n, str(w)]
	c.set_season({"sol": "9db886", "feuillage": "81a466", "arbres_nus": true})
	if msg == "" and (c.get_node("Peupliers") as Node3D).visible:
		msg = "en novembre, les peupliers sont nus (le houppier caché)"
	c.queue_free()
	await tree.process_frame
	return msg
