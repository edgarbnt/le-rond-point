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


static func _v(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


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
	var days := Days.current()
	var sph := days.seconds_per_hour if days != null else 35.0
	var per_meter := 1.0 / SPEED / sph
	var weekday := state.weekday_name()
	for npc: PersonModel in village.all_npcs:
		var h := Residents.by_id(str(npc.get_meta("habitant", "")))
		if h.is_empty() or not (h.has("emploi_du_temps") or h.has("week_end")) or npc.is_tumbling():
			continue
		var w := where(h["lieu"], schedule_for(h, weekday), state.hour, per_meter)
		var p: Vector2 = w["position"]
		var moved := Vector2(npc.position.x, npc.position.z).distance_to(p)
		npc.position = Vector3(p.x, 0, p.y)
		npc.rotation.y = lerp_angle(npc.rotation.y, float(w["angle"]), minf(1.0, delta * 8.0))
		_phase[npc] = float(_phase.get(npc, 0.0)) + moved * 4.0
		npc.animate_walk(_phase[npc], 1.0 if w["marche"] else 0.0)


## Pour le test de coop : le créneau de chaque habitant qui a un emploi du temps (« kevin=1 »…).
func describe() -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var days := Days.current()
	if state == null:
		return ""
	var per_meter := 1.0 / SPEED / (days.seconds_per_hour if days != null else 35.0)
	var out := []
	for h: Dictionary in Residents.all():
		if h.has("emploi_du_temps"):
			out.append("%s=%d" % [h["id"], where(h["lieu"], schedule_for(h, state.weekday_name()), state.hour, per_meter)["creneau"]])
	return " ".join(out)
