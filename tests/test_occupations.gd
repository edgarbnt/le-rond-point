extends RefCounted
## Les habitants occupés (ticket #298, docs/systemes/12-personnages-vivants.md) : ce que voit le joueur.
## Le personnage est mené image par image à 60 i/s (son _process appelé à la main).

const PM := preload("res://scripts/world/person_model.gd")
const Occ := preload("res://scripts/world/occupations.gd")
const Sched := preload("res://scripts/world/schedules.gd")
const Res := preload("res://scripts/world/residents.gd")
const DT := 1.0 / 60.0
const FROZEN := 30.0  ## (s) aucun habitant immobile plus longtemps sans raison

var tree: SceneTree


func _npc(resident: String, activity: String) -> PersonModel:
	var m: PersonModel = PM.new()
	m.set_meta("habitant", resident)
	tree.root.add_child(m)
	m.set_process(false)
	m.occupation.wanted = activity
	return m


func _live(m: PersonModel, seconds: float, walk := 0.0) -> void:
	for i in int(round(seconds / DT)):
		m.animate_walk(i * 0.2, walk)
		m._process(DT)


## La table est saine : des objets qui existent, des boucles courtes, des clés qui parlent toutes des mêmes membres.
func test_la_table_des_occupations_est_saine() -> String:
	for a: String in Occ.names():
		var act := Occ.activity(a)
		if not Models.exists(str(act.get("objet", ""))):
			return "« %s » : l'objet %s n'existe pas dans le kit" % [a, act.get("objet")]
		var d := float(act.get("duree", 0.0))
		if d <= 0.5 or d > FROZEN:
			return "« %s » : une boucle de %.1f s" % [a, d]
		var keys: Array = act["cles"]
		var fields := (keys[0] as Dictionary).keys().filter(func(f: String) -> bool: return f.begins_with("bras") or f.begins_with("coude"))
		var last := -1.0
		for k: Dictionary in keys:
			if float(k["t"]) <= last or float(k["t"]) >= d:
				return "« %s » : les clés ne sont pas dans l'ordre de la boucle" % a
			last = float(k["t"])
			for f: String in fields:
				if not k.has(f):
					return "« %s » : la clé de %.1f s ne dit rien de « %s »" % [a, last, f]
			if k.has("son") and Audio.stream(str(k["son"]), 0) == null:
				return "« %s » : le son « %s » n'existe pas" % [a, k["son"]]
		if act.has("decor") and not Models.exists(str(act["decor"].get("modele", ""))):
			return "« %s » : le décor n'existe pas" % a
	for h: Dictionary in Res.all():
		for key: String in ["occupations", "occupations_week_end"]:
			for o: Dictionary in h.get(key, []):
				if Occ.activity(str(o["faire"])).is_empty():
					return "%s : l'activité « %s » n'existe pas" % [h["id"], o["faire"]]
	return ""


## Le critère du ticket : sur toute la journée, un habitant qu'on voit et qui ne marche pas s'occupe ; et chaque
## occupation bouge (la pose change dans sa boucle, plus courte que 30 s). Personne n'est figé plus de 30 s.
func test_aucun_habitant_fige_plus_de_30_s() -> String:
	var per_meter := 1.0 / Sched.SPEED / 60.0  # (la vitesse ne change pas la question : on regarde l'arrêt)
	for h: Dictionary in Res.all():
		for day: String in ["lundi", "samedi"]:
			for i in 24 * 60:
				var hour := i / 60.0
				var w := Sched.where_full(h, day, hour, per_meter)
				if w["cache"] or w["marche"]:
					continue
				if Occ.for_hour(h, day, hour) == "":
					return "%s ne fait rien le %s à %dh%02d" % [h["id"], day, int(hour), i % 60]
	for a: String in Occ.names():
		var d := float(Occ.activity(a)["duree"])
		var moved := 0.0
		var first := Occ.pose(a, 0.0)
		for k in 40:
			var p := Occ.pose(a, d * k / 40.0)
			for f: String in p:
				var v: Variant = p[f]
				var delta: float = (v - first[f]).length() if v is Vector2 else absf(float(v) - float(first.get(f, 0.0)))
				moved = maxf(moved, delta)
		if moved < 0.15:
			return "« %s » ne bouge presque pas (%.2f rad au plus)" % [a, moved]
	return ""


## Après minuit, au café, on boit encore son café ; le week-end, Bernard lit le journal.
func test_l_occupation_suit_l_heure() -> String:
	var monique := Res.by_id("monique")
	for hour: float in [23.0, 0.5]:
		var got := Occ.for_hour(monique, "lundi", hour)
		if got != "boire_cafe":
			return "Monique, à %.1f h au café : « %s »" % [hour, got]
	if Occ.for_hour(Res.by_id("gerard"), "lundi", 8.0) != "balayer":
		return "Gérard ne balaie pas le matin"
	if Occ.for_hour(Res.by_id("bernard"), "samedi", 11.0) != "lire_journal":
		return "Bernard ne lit pas son journal le samedi"
	return ""


## L'objet est dans la main, et la main bouge : on voit Gérard balayer.
func test_il_balaie_l_objet_en_main() -> String:
	var m := _npc("gerard", "balayer")
	await tree.process_frame
	_live(m, 1.5)
	if m.occupation.tool == null or m.occupation.weight < 0.99:
		m.queue_free()
		return "Gérard n'a pas pris son balai (poids %.2f)" % m.occupation.weight
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in 150:
		_live(m, DT)
		var hands := (m.right_hand().origin + m.left_hand().origin) / 2.0
		if m.occupation.tool.global_position.distance_to(hands) > 0.05:
			m.queue_free()
			return "le balai n'est pas dans ses mains (%.2f m)" % m.occupation.tool.global_position.distance_to(hands)
		lo = lo.min(m.occupation.tool.global_position)
		hi = hi.max(m.occupation.tool.global_position)
	m.queue_free()
	if (hi - lo).length() < 0.05:
		return "ses mains ne bougent pas (%.3f m)" % (hi - lo).length()
	return ""


## Le balai frotte le sol, sans s'y enfoncer.
func test_le_balai_touche_le_sol() -> String:
	var m := _npc("gerard", "balayer")
	await tree.process_frame
	_live(m, 1.5)
	var low := INF
	var high := -INF
	for i in 150:
		_live(m, DT)
		var y := _bottom(m.occupation.tool)
		low = minf(low, y)
		high = maxf(high, y)
	m.queue_free()
	if low < -0.04 or high > 0.12:
		return "le bas du balai va de %.2f à %.2f m" % [low, high]
	return ""


func _bottom(n: Node3D) -> float:
	var y := INF
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		y = minf(y, (mi.global_transform * mi.get_aabb()).position.y)
	return y


## On lui parle : il quitte sa pose et pose son objet à côté de lui ; on s'en va : il le reprend et s'y remet.
func test_on_lui_parle_il_pose_son_objet() -> String:
	var m := _npc("gerard", "balayer")
	await tree.process_frame
	_live(m, 1.5)
	m.occupation.paused = true
	_live(m, 1.6)
	if m.occupation.weight > 0.0 or m.occupation.drop < 1.0:
		m.queue_free()
		return "en conversation, il balaie encore (poids %.2f, posé %.2f)" % [m.occupation.weight, m.occupation.drop]
	if _bottom(m.occupation.tool) > 0.05:
		m.queue_free()
		return "le balai n'est pas posé par terre (%.2f m)" % _bottom(m.occupation.tool)
	m.occupation.paused = false
	_live(m, 1.6)
	var ok := m.occupation.weight >= 1.0 and m.occupation.drop <= 0.0
	m.queue_free()
	return "" if ok else "la conversation finie, il ne reprend pas (poids %.2f, posé %.2f)" % [m.occupation.weight, m.occupation.drop]


## Rien ne paraît ni ne disparaît d'un coup : l'objet grandit et rétrécit ; la pose entre en douceur.
func test_rien_ne_parait_d_un_coup() -> String:
	var m := _npc("monique", "arroser")
	await tree.process_frame
	var before := 0.0
	var w_before := 0.0
	for i in 90:
		_live(m, DT)
		var s := m.occupation.tool.scale.x if m.occupation.tool != null else 0.0
		if s - before > 0.2 or m.occupation.weight - w_before > 0.1:
			m.queue_free()
			return "l'arrosoir ou la pose arrive d'un coup (%.2f → %.2f)" % [before, s]
		before = s
		w_before = m.occupation.weight
	m.occupation.wanted = "noter"
	var old := m.occupation.tool
	for i in 90:
		_live(m, DT)
		if old != null and is_instance_valid(old) and m.occupation.tool == old and old.scale.x < before - 0.2:
			m.queue_free()
			return "l'arrosoir disparaît d'un coup"
		if m.occupation.tool == old:
			before = old.scale.x
	var ok := m.occupation.current == "noter" and m.occupation.tool != null and m.occupation.weight > 0.9
	m.queue_free()
	return "" if ok else "il ne passe pas au carnet"


## En marchant, il range son objet (un balai entre les jambes, non) et ses bras balancent.
func test_en_marchant_il_range_son_objet() -> String:
	var m := _npc("gerard", "balayer")
	await tree.process_frame
	_live(m, 1.5)
	_live(m, 1.0, 1.0)
	var ok := m.occupation.weight <= 0.0 and m.occupation.tool.scale.x < 0.01
	m.queue_free()
	return "" if ok else "en marchant, il balaie encore (poids %.2f, objet %.2f)" % [m.occupation.weight, m.occupation.tool.scale.x]


## Monique arrose le pot posé sur la table : le pot paraît avec l'activité, l'arrosoir verse au-dessus.
func test_monique_arrose_son_pot() -> String:
	var m := _npc("monique", "arroser")
	await tree.process_frame
	_live(m, 1.0)
	var pot := m.occupation.decor
	if pot == null:
		m.queue_free()
		return "pas de pot de fleurs"
	var best := INF
	for i in 300:
		_live(m, DT)
		if float(m.occupation._pose.get("incline", 0.0)) > 0.8:
			var tip := m.occupation.tool.global_transform * Vector3(0, -0.04, 0.24)  # la pomme du bec
			best = minf(best, Vector2(tip.x - pot.global_position.x, tip.z - pot.global_position.z).length())
	m.queue_free()
	if best > 0.2:
		return "l'arrosoir verse à %.2f m du pot" % best
	return ""
