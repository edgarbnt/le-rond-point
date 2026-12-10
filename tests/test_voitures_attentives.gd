extends RefCounted
## Les voitures font attention (ticket #386, docs/systemes/18-le-jeu-qui-comprend.md §6) : ce que vit le joueur. Une
## voiture (ou le tracteur) ne passe jamais à travers quelqu'un : elle freine à au moins un mètre de lui, s'arrête, et
## repart quand la voie est libre.

const ClockScript := preload("res://scripts/world/traffic_clock.gd")
const CarScript := preload("res://scripts/world/crossroads_traffic.gd")
const CountScript := preload("res://scripts/world/traffic_count.gd")

const DT := 1.0 / 30.0


## Fait rouler la voie `seconds` secondes avec ces personnes ; renvoie {clock, gap (le plus petit écart entre la
## carrosserie d'un véhicule qui roule et une personne), arrets}.
static func _drive(start: float, seconds: float, poses_at: Callable, half: Vector2, people: Array) -> Dictionary:
	var clock := start
	var gap := 1e9
	var stops := 0
	var was := -1
	var prev := {}
	for p: Dictionary in poses_at.call(clock):
		prev[int(p["voiture"])] = p["pos"]
	for k in int(seconds / DT):
		var r := ClockScript.step(clock, DT, poses_at, half, people)
		clock = float(r["clock"])
		if int(r["arret"]) >= 0 and was < 0:
			stops += 1
		was = int(r["arret"])
		for p: Dictionary in poses_at.call(clock):
			var id := int(p["voiture"])
			var pos: Vector3 = p["pos"]
			if prev.has(id):
				var from: Vector3 = prev[id]
				var move := Vector3(pos.x - from.x, 0, pos.z - from.z)
				if move.length() > 0.0005:  # (une voiture qui attend ne traverse personne)
					for w: Vector3 in people:
						gap = minf(gap, _body_gap(pos, move, half, w))
			prev[id] = pos
	return {"clock": clock, "gap": gap, "arrets": stops}


## L'écart entre une personne et la carrosserie (le rectangle de demi-emprise `half`, orienté selon `heading`).
static func _body_gap(pos: Vector3, heading: Vector3, half: Vector2, who: Vector3) -> float:
	var fwd := Vector3(heading.x, 0, heading.z).normalized()
	var rel := Vector3(who.x - pos.x, 0, who.z - pos.z)
	var dx := maxf(absf(rel.dot(Vector3(fwd.z, 0, -fwd.x))) - half.x, 0.0)
	var dz := maxf(absf(rel.dot(fwd)) - half.y, 0.0)
	return Vector2(dx, dz).length()


## Un moment où aucun véhicule n'est à moins de `clear` mètres de `who` (on ne pose pas quelqu'un sous une voiture).
static func _clear_start(from: float, poses_at: Callable, who: Vector3, clear: float) -> float:
	var t := from
	for k in 2000:
		var ok := true
		for p: Dictionary in poses_at.call(t):
			var pos: Vector3 = p["pos"]
			if Vector2(who.x - pos.x, who.z - pos.z).length() < clear:
				ok = false
				break
		if ok:
			return t
		t += 0.1
	return from


func test_devant_le_pare_chocs() -> String:
	var half := CarScript.CAR_HALF
	var east := Vector3(1, 0, 0)
	if not ClockScript.ahead(Vector3.ZERO, east, half, Vector3(4.0, 0, 0.3)):
		return "quelqu'un à 2,6 m devant le pare-chocs, dans la voie : la voiture doit freiner"
	if ClockScript.ahead(Vector3.ZERO, east, half, Vector3(4.0, 0, 2.0)):
		return "quelqu'un sur le trottoir (2 m de côté) n'arrête pas la voiture"
	if ClockScript.ahead(Vector3.ZERO, east, half, Vector3(-3.0, 0, 0)):
		return "quelqu'un derrière la voiture ne l'arrête pas"
	if ClockScript.ahead(Vector3.ZERO, east, half, Vector3(7.0, 0, 0)):
		return "à 5,6 m devant le pare-chocs, elle roule encore"
	return ""


func test_la_file_s_arrete_devant_un_joueur() -> String:
	var file := func(t: float) -> Array: return CarScript.poses(t, 8.0, "file")
	var someone := [Vector3(10.0, 0, CarScript.EXIT_LANE_Z)]  # sur la RD 12, là où les voitures repartent du STOP
	var r := _drive(_clear_start(1000.0, file, someone[0], 3.5), 40.0, file, CarScript.CAR_HALF, someone)
	if int(r["arrets"]) == 0:
		return "aucune voiture ne s'est arrêtée devant lui"
	if float(r["gap"]) < 1.0:
		return "une voiture est passée à %.2f m de lui (au moins 1 m)" % r["gap"]
	var free := _drive(float(r["clock"]), 5.0, file, CarScript.CAR_HALF, [])
	if float(free["clock"]) - float(r["clock"]) < 4.9:
		return "la voie libre, les voitures repartent"
	return ""


func test_l_anneau_freine_dans_le_virage() -> String:
	var ring := func(t: float) -> Array: return CarScript.poses(t, 12.0, "fluide")
	var a := 2.0  # sur l'anneau, un peu plus loin que les voitures
	var someone := [Vector3(7.0 + cos(a) * CarScript.RING_R, 0, 3.0 - sin(a) * CarScript.RING_R)]
	var r := _drive(_clear_start(0.0, ring, someone[0], 3.5), 30.0, ring, CarScript.CAR_HALF, someone)
	if int(r["arrets"]) == 0 or float(r["gap"]) < 1.0:
		return "dans le virage : %d arrêt(s), écart %.2f m (au moins 1 m)" % [r["arrets"], r["gap"]]
	return ""


func test_le_tracteur_freine_aussi() -> String:
	var half := CountScript.TRACTOR_LANE
	var someone := [Vector3(0.0, 0, CountScript.ROAD_Z)]
	var r := _drive(_clear_start(0.0, CountScript.tractor_poses, someone[0], 3.5), CountScript.PERIOD * 2.0,
		CountScript.tractor_poses, half, someone)
	if int(r["arrets"]) == 0 or float(r["gap"]) < 1.0:
		return "le tracteur : %d arrêt(s), écart %.2f m (au moins 1 m)" % [r["arrets"], r["gap"]]
	var free := _drive(0.0, CountScript.PERIOD * 2.0, CountScript.tractor_poses, half, [])
	if int(free["arrets"]) != 0:
		return "personne sur la route : le tracteur ne s'arrête pas"
	return ""
