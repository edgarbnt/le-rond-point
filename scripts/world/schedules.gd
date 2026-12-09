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
## La conversation face à face (ticket #349) : l'habitant à qui l'on parle s'arrête et se tourne vers son
## interlocuteur ; ensuite il rejoint son emploi du temps en marchant (pas de saut) et, s'il ne bouge pas de la journée,
## reprend son orientation. Local au joueur qui parle (la conversation l'est).
static var held := {}  ## PNJ -> qui il regarde (Node3D)
static var _rest := {}  ## PNJ -> son orientation avant (les habitants qui ne bougent pas)
static var _late := {}  ## PNJ -> vrai : il s'est arrêté pour parler, il rattrape sa journée en marchant
const TURN := 6.0  ## vitesse à laquelle il se tourne
const CATCH_UP := 2.2  ## (m/s) il rejoint son emploi du temps, en marchant vite
## Les habitants qu'on accompagne (ticket #205) : habitant -> {pos: Vector2, angle, marche, dest: Vector2, rayon,
## arrive}. L'hôte les fait suivre le joueur le plus proche, puis les garde à destination jusqu'à « liberer_habitant » ;
## les autres ordinateurs reçoivent leur position.
var escorts := {}
var _send := 0.0
const ESCORT_GAP := 1.3  ## il marche à 1,3 m derrière le joueur
const ESCORT_SPEED := 2.6  ## un peu moins vite qu'un joueur qui court
const ESCORT_REACH := 6.0  ## au-delà, il ne vous suit plus (il attend qu'on revienne le chercher)


func _init() -> void:
	name = "EmploisDuTemps"


func _ready() -> void:
	add_to_group("emplois_du_temps")


static func current() -> Schedules:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("emplois_du_temps") as Schedules if tree != null else null


## Hôte : cet habitant nous suit jusqu'à `dest` (sans effet s'il est déjà accompagné).
func escort(resident: String, dest: Vector2, radius: float) -> void:
	if not is_multiplayer_authority():
		return
	if escorts.has(resident):
		if not (escorts[resident]["dest"] as Vector2).is_equal_approx(dest):  # une nouvelle destination : on repart
			escorts[resident]["dest"] = dest
			escorts[resident]["rayon"] = radius
			escorts[resident]["arrive"] = false
		return
	var village := get_tree().get_first_node_in_group("village") as Village
	var npc := _npc_of(village, resident)
	if npc == null:
		return
	escorts[resident] = {"pos": Vector2(npc.position.x, npc.position.z), "angle": npc.rotation.y, "marche": false,
		"dest": dest, "rayon": radius, "arrive": false}
	Log.info("habitants", "%s vous suit" % Residents.by_id(resident).get("nom", resident))


func escort_arrived(resident: String) -> bool:
	return escorts.has(resident) and bool(escorts[resident]["arrive"])


## Hôte : l'habitant reprend sa journée.
func stop_escort(resident: String) -> void:
	if escorts.erase(resident):
		_sync_escorts.rpc(escorts)


## Où va un habitant qui suit (pur) : vers un point à `gap` derrière le joueur, à `speed` au plus.
static func follow_step(pos: Vector2, player: Vector2, gap: float, speed: float, delta: float) -> Vector2:
	var to := player - pos
	if to.length() <= gap:
		return pos
	return pos + to.normalized() * minf(speed * delta, to.length() - gap)


func _update_escorts(delta: float) -> void:
	if escorts.is_empty() or not is_multiplayer_authority():
		return
	for id: String in escorts:
		var e: Dictionary = escorts[id]
		if e["arrive"]:
			e["marche"] = false
			continue
		var best: Node3D = null
		var best_d := ESCORT_REACH
		for p in get_tree().get_nodes_in_group("player"):
			var d := Vector2((p as Node3D).global_position.x, (p as Node3D).global_position.z).distance_to(e["pos"])
			if d < best_d:
				best = p
				best_d = d
		var before: Vector2 = e["pos"]
		if best != null:
			e["pos"] = follow_step(before, Vector2(best.global_position.x, best.global_position.z), ESCORT_GAP, ESCORT_SPEED, delta)
		var moved: Vector2 = e["pos"] - before
		e["marche"] = moved.length() > 0.001
		if e["marche"]:
			e["angle"] = atan2(moved.x, moved.y)
		if (e["pos"] as Vector2).distance_to(e["dest"]) <= float(e["rayon"]):
			e["arrive"] = true
			Log.info("habitants", "%s est arrivé(e)" % Residents.by_id(id).get("nom", id))
	_send += delta
	if _send >= 0.1:
		_send = 0.0
		_sync_escorts.rpc(escorts)


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_escorts(e: Dictionary) -> void:
	escorts = e


static func _npc_of(village: Village, resident: String) -> PersonModel:
	if village == null:
		return null
	for npc: PersonModel in village.all_npcs:
		if str(npc.get_meta("habitant", "")) == resident:
			return npc
	return null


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


## Il s'arrête et regarde `who` (une conversation commence).
static func hold(npc: Node3D, who: Node3D) -> void:
	if npc == null or who == null:
		return
	if not held.has(npc):
		_rest[npc] = npc.rotation.y
	held[npc] = who


## La conversation finit : il reprend sa journée.
## Il a quitté sa journée un moment (une course, ticket #299) : il la rejoint en marchant, sans saut.
static func catch_up(npc: Node3D) -> void:
	_late[npc] = true


static func release(npc: Node3D) -> void:
	if held.erase(npc):
		_late[npc] = true


## L'angle (rotation.y) pour que `from` regarde `to`.
static func facing(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


## Tenu en conversation : il se tourne vers son interlocuteur, sur place. Vrai s'il l'est.
func _face_talker(npc: PersonModel, delta: float) -> bool:
	var who: Node3D = held.get(npc, null)
	if who == null or not is_instance_valid(who) or not who.is_inside_tree():
		held.erase(npc)
		return false
	npc.rotation.y = lerp_angle(npc.rotation.y, facing(npc.global_position, who.global_position), minf(1.0, delta * TURN))
	npc.animate_walk(float(_phase.get(npc, 0.0)), 0.0)
	return true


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
	_update_escorts(delta)
	for npc: PersonModel in village.all_npcs:
		if npc.has_meta("en_scene"):  # joué par un acteur d'une cinématique (ticket #288) : il reste caché
			continue
		var h := Residents.by_id(str(npc.get_meta("habitant", "")))
		if not h.is_empty():  # ce qu'il fait de ses mains (ticket #298) ; accompagné, il range son objet
			npc.occupation.wanted = "" if escorts.has(h["id"]) or npc.has_meta("course") else Occupations.for_hour(h, weekday, state.hour)
			npc.occupation.paused = held.has(npc)
			npc.occupation.offset = float(hash(h["id"]) % 997) / 31.0
		if not h.is_empty() and escorts.has(h["id"]) and not npc.is_tumbling():  # accompagné : il suit (ticket #205)
			var e: Dictionary = escorts[h["id"]]
			var ep: Vector2 = e["pos"]
			var em := Vector2(npc.position.x, npc.position.z).distance_to(ep)
			npc.visible = true
			npc.position = Vector3(ep.x, 0, ep.y)
			npc.rotation.y = lerp_angle(npc.rotation.y, float(e["angle"]), minf(1.0, delta * 8.0))
			_phase[npc] = float(_phase.get(npc, 0.0)) + em * 4.0
			npc.animate_walk(_phase[npc], 1.0 if e["marche"] else 0.0)
			continue
		if npc.is_tumbling() or npc.has_meta("course"):  # (une course des bêtises en chaîne le mène, ticket #299)
			continue
		if held.has(npc) and _face_talker(npc, delta):
			continue
		if h.is_empty() or not moves(h):
			if _rest.has(npc) and not held.has(npc):  # la conversation finie : il reprend son orientation
				npc.rotation.y = lerp_angle(npc.rotation.y, float(_rest[npc]), minf(1.0, delta * TURN))
				if absf(angle_difference(npc.rotation.y, float(_rest[npc]))) < 0.01:
					_rest.erase(npc)
			continue
		_rest.erase(npc)
		var w := where_full(h, weekday, state.hour, per_meter)
		var p: Vector2 = w["position"]
		npc.visible = not w["cache"]  # rentré chez lui (ticket #199) : caché, et sous le sol (ni parole ni remise)
		if w["cache"]:
			npc.position = Vector3(p.x, HIDDEN_Y, p.y)
			continue
		var here := Vector2(npc.position.x, npc.position.z)
		var angle := float(w["angle"])
		if not _late.has(npc) or here.distance_to(p) <= CATCH_UP * delta + 0.05:
			_late.erase(npc)
		elif npc.position.y > HIDDEN_Y / 2.0:
			# en retard sur sa journée (il s'était arrêté pour parler) : il la rejoint en marchant, sans saut
			var to := p - here
			angle = atan2(to.x, to.y)
			p = here + to.limit_length(CATCH_UP * delta)
			w["marche"] = true
		var moved := here.distance_to(p)
		npc.position = Vector3(p.x, 0, p.y)
		npc.rotation.y = lerp_angle(npc.rotation.y, angle, minf(1.0, delta * 8.0))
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
