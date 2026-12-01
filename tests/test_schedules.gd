extends RefCounted
## Les emplois du temps des habitants (ticket #129).

const SchedulesScript := preload("res://scripts/world/schedules.gd")
const ResidentsScript := preload("res://scripts/world/residents.gd")

var tree: SceneTree

const HOME := {"position": [0, 0], "angle": 0.5}
const PLAN := [{"de": 12.0, "lieu": [10, 0], "angle": 1.0}, {"de": 14.0, "lieu": [10, 10], "angle": 2.0, "par": [[0, 10]]}]


func test_avant_le_premier_creneau_il_est_chez_lui() -> String:
	var w: Dictionary = SchedulesScript.where(HOME, PLAN, 9.0, 0.01)
	return "" if w["position"] == Vector2.ZERO and w["creneau"] == -1 and not w["marche"] else str(w)


func test_il_marche_puis_arrive() -> String:
	var half: Dictionary = SchedulesScript.where(HOME, PLAN, 12.05, 0.01)  # 5 m sur 10
	if not half["marche"] or not half["position"].is_equal_approx(Vector2(5, 0)):
		return "à mi-chemin : %s" % half
	var there: Dictionary = SchedulesScript.where(HOME, PLAN, 13.0, 0.01)
	return "" if not there["marche"] and there["position"] == Vector2(10, 0) and is_equal_approx(there["angle"], 1.0) else str(there)


func test_points_de_passage() -> String:
	# de (10, 0) au point de passage (0, 10) : 14,1 m ; puis vers (10, 10). À 20 m, on a passé le coin.
	var after: Dictionary = SchedulesScript.where(HOME, PLAN, 14.2, 0.01)
	var want := Vector2(0, 10) + Vector2(20.0 - Vector2(10, 0).distance_to(Vector2(0, 10)), 0)
	return "" if after["position"].is_equal_approx(want) and after["marche"] else "après le coin : %s (attendu %s)" % [after, want]


func test_le_week_end() -> String:
	var h := {"emploi_du_temps": PLAN, "week_end": [{"de": 9.0, "lieu": [3, 3]}]}
	var weekday: Array = SchedulesScript.schedule_for(h, "lundi")
	var weekend: Array = SchedulesScript.schedule_for(h, "dimanche")
	return "" if weekday == PLAN and weekend.size() == 1 else "planning du week-end"


func test_les_plannings_sont_bien_ecrits() -> String:
	for h: Dictionary in ResidentsScript.all():
		for key: String in ["emploi_du_temps", "week_end"]:
			var last := -1.0
			for s: Dictionary in h.get(key, []):
				if not s.has("de") or not s.has("lieu") or float(s["de"]) <= last:
					return "%s : %s mal écrit (heures croissantes, lieu)" % [h["id"], key]
				last = float(s["de"])
	return ""


## Ticket #199 : le soir, l'habitant rentre chez lui (caché), revient le matin ; un noctambule passe au café.
func test_la_nuit_on_rentre_chez_soi() -> String:
	var h := {"lieu": {"position": [0.0, 0.0], "angle": 0.0}, "emploi_du_temps": [],
		"nuit": {"part": 20.0, "revient": 7.0, "maison": [10.0, 0.0]}}
	if SchedulesScript.where_full(h, "lundi", 12.0, 0.01)["cache"]:
		return "à midi, il est dehors"
	var w: Dictionary = SchedulesScript.where_full(h, "lundi", 23.0, 0.01)
	if not w["cache"] or not (w["position"] as Vector2).is_equal_approx(Vector2(10, 0)):
		return "à 23h, il est chez lui"
	if not SchedulesScript.where_full(h, "lundi", 3.0, 0.01)["cache"]:
		return "à 3h, il dort"
	var m: Dictionary = SchedulesScript.where_full(h, "lundi", 7.05, 0.01)  # 5 m sur 10 : il sort de chez lui
	if m["cache"] or not m["marche"]:
		return "à 7h03, il est en chemin"
	h["nuit"]["cafe"] = [5.0, 5.0]
	h["nuit"]["cafe_jusqu_a"] = 1.0
	var c: Dictionary = SchedulesScript.where_full(h, "lundi", 23.0, 0.01)
	if c["cache"] or not (c["position"] as Vector2).is_equal_approx(Vector2(5, 5)):
		return "à 23h, le noctambule est au café"
	return "" if SchedulesScript.where_full(h, "lundi", 4.0, 0.01)["cache"] else "à 4h, le noctambule est rentré"


## Les vrais habitants : la nuit, ils sont presque tous chez eux, quelques-uns au café ; la secrétaire est partie.
func test_les_habitants_la_nuit() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/habitants.json"))
	var out := 0
	var home := 0
	for h: Dictionary in d["habitants"]:
		var w: Dictionary = SchedulesScript.where_full(h, "lundi", 23.0, 1.0 / 1.1 / 60.0)
		if w["cache"]:
			home += 1
		else:
			out += 1
		if h["id"] == "brigitte" and not w["cache"]:
			return "la secrétaire est encore là à 23h"
		if SchedulesScript.where_full(h, "lundi", 10.0, 1.0 / 1.1 / 60.0)["cache"]:
			return "%s est caché à 10h" % h["id"]
	return "" if out >= 1 and out <= 3 and home >= 8 else "à 23h : %d dehors, %d chez eux" % [out, home]
