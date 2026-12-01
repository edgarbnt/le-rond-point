class_name Schedules
extends Node
## Les emplois du temps des habitants (ticket #129, fiche 12), nœud « EmploisDuTemps ». Dans data/habitants.json :
##   "emploi_du_temps": [{"de": 12.0, "lieu": [x, z], "angle": 0.0, "par": [[x, z], …]}, …]   (heures croissantes)
##   "week_end": […]  (facultatif : le samedi et le dimanche)
## Avant le premier créneau, l'habitant est à son « lieu » de départ. À l'heure d'un créneau, il part à pied (par les
## points « par » s'il y en a : portes, coins de rue) vers le lieu suivant.
## Sa position se calcule à partir de l'heure de la partie (synchronisée) : il est au même endroit sur tous les
## ordinateurs, sans rien envoyer de plus (comme le tracteur du comptage).

const SPEED := 1.1  ## m/s, la marche d'un habitant pressé de rien
const WEEKEND := ["samedi", "dimanche"]
const HIDDEN_Y := -30.0  ## un habitant rentré chez lui (ticket #199)

var _phase := {}  ## PNJ -> phase de la marche


func _init() -> void:
	name = "EmploisDuTemps"


## Où est un habitant (pur) : {position: Vector2, angle, marche (bool), creneau (index, -1 : lieu de départ)}.
## `hours_per_meter` : le temps de jeu (en heures) pour faire un mètre à pied.
static func where(home: Dictionary, schedule: Array, hour: float, hours_per_meter: float) -> Dictionary:
	var start := _v(home.get("position", [0, 0]))
	var i := -1
	for k in schedule.size():
		if hour >= float(schedule[k].get("de", 0.0)):
			i = k
	if i < 0:
		return {"position": start, "angle": float(home.get("angle", 0.0)), "marche": false, "creneau": -1}
	var slot: Dictionary = schedule[i]
	var from := start if i == 0 else _v(schedule[i - 1]["lieu"])
	var path: Array[Vector2] = [from]
	for p: Array in slot.get("par", []):
		path.append(_v(p))
	path.append(_v(slot["lieu"]))
	var length := 0.0
	for k in range(1, path.size()):
		length += path[k - 1].distance_to(path[k])
	var walked := (hour - float(slot["de"])) / maxf(hours_per_meter, 0.0001)
	if walked >= length:
		return {"position": path.back(), "angle": float(slot.get("angle", 0.0)), "marche": false, "creneau": i}
	for k in range(1, path.size()):
		var seg := path[k - 1].distance_to(path[k])
		if walked <= seg:
			var d := path[k] - path[k - 1]
			return {"position": path[k - 1] + d * (walked / maxf(seg, 0.001)), "angle": atan2(d.x, d.y), "marche": true,
				"creneau": i}
		walked -= seg
	return {"position": path.back(), "angle": float(slot.get("angle", 0.0)), "marche": false, "creneau": i}


## Cet habitant bouge-t-il au fil de la journée (planning ou nuit) ?
static func moves(h: Dictionary) -> bool:
	return h.has("emploi_du_temps") or h.has("week_end") or h.has("nuit")


static func _v(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


## La journée complète d'un habitant (pur, ticket #199) : {depart, planning, heure, cache_apres}. Avec « nuit », il
## revient de chez lui le matin, suit son planning, puis rentre (ou passe au café, puis rentre) ; l'heure va alors de
## « revient » à « revient » + 24 (après minuit : heure + 24). `cache_apres` : le créneau après lequel il est chez lui
## (-1 : jamais caché).
static func full_day(h: Dictionary, weekday: String, hour: float) -> Dictionary:
	var base := schedule_for(h, weekday)
	if not h.has("nuit"):
		return {"depart": h["lieu"], "planning": base, "heure": hour, "cache_apres": -1}
	var n: Dictionary = h["nuit"]
	var back := float(n.get("revient", 7.5))
	var door: Array = n["maison"]
	var par: Array = n.get("par", [])
	var rev := par.duplicate()
	rev.reverse()
	var plan: Array = [{"de": back, "lieu": h["lieu"]["position"], "angle": float(h["lieu"].get("angle", 0.0)), "par": rev}]
	plan.append_array(base)
	if n.has("cafe"):
		plan.append({"de": float(n["part"]), "lieu": n["cafe"], "angle": float(n.get("cafe_angle", 0.0)), "par": par})
		plan.append({"de": float(n.get("cafe_jusqu_a", 1.0)) + 24.0, "lieu": door, "angle": 0.0})
	else:
		plan.append({"de": float(n["part"]), "lieu": door, "angle": 0.0, "par": par})
	return {"depart": {"position": door, "angle": 0.0}, "planning": plan, "heure": hour + 24.0 if hour < back else hour,
		"cache_apres": plan.size() - 1}


## Où est un habitant à cette heure, nuit comprise (pur) : comme `where`, plus « cache » (rentré chez lui).
static func where_full(h: Dictionary, weekday: String, hour: float, hours_per_meter: float) -> Dictionary:
	var f := full_day(h, weekday, hour)
	var w := where(f["depart"], f["planning"], f["heure"], hours_per_meter)
	w["cache"] = int(f["cache_apres"]) >= 0 and int(w["creneau"]) == int(f["cache_apres"]) and not w["marche"]
	return w


## Le planning du jour : celui du week-end le samedi et le dimanche, s'il y en a un.
static func schedule_for(h: Dictionary, weekday: String) -> Array:
	if WEEKEND.has(weekday) and h.has("week_end"):
		return h["week_end"]
	return h.get("emploi_du_temps", [])


func _process(delta: float) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if village == null or state == null:
		return
	var sph := Days.current_hour_seconds()
	var per_meter := 1.0 / SPEED / sph
	var weekday := state.weekday_name()
	for npc: PersonModel in village.all_npcs:
		var h := Residents.by_id(str(npc.get_meta("habitant", "")))
		if h.is_empty() or not moves(h) or npc.is_tumbling():
			continue
		var w := where_full(h, weekday, state.hour, per_meter)
		var p: Vector2 = w["position"]
		npc.visible = not w["cache"]  # rentré chez lui (ticket #199) : caché, et sous le sol (ni parole ni remise)
		if w["cache"]:
			npc.position = Vector3(p.x, HIDDEN_Y, p.y)
			continue
		var moved := Vector2(npc.position.x, npc.position.z).distance_to(p)
		npc.position = Vector3(p.x, 0, p.y)
		npc.rotation.y = lerp_angle(npc.rotation.y, float(w["angle"]), minf(1.0, delta * 8.0))
		_phase[npc] = float(_phase.get(npc, 0.0)) + moved * 4.0
		npc.animate_walk(_phase[npc], 1.0 if w["marche"] else 0.0)


## Pour le test de coop : le créneau de chaque habitant qui a un emploi du temps (« kevin=1 »…).
func describe() -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state == null:
		return ""
	var per_meter := 1.0 / SPEED / (Days.current_hour_seconds())
	var out := []
	for h: Dictionary in Residents.all():
		if moves(h):
			var w := where_full(h, state.weekday_name(), state.hour, per_meter)
			out.append("%s=%d%s" % [h["id"], w["creneau"], "z" if w["cache"] else ""])
	return " ".join(out)
