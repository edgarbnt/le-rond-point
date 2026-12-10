class_name TrafficClock
extends Node
## Les voitures font attention (ticket #386, docs/systemes/18-le-jeu-qui-comprend.md §6) : l'horloge d'une voie de
## circulation. Les véhicules (les voitures du carrefour, le tracteur du comptage) ne suivent plus l'heure de la partie
## directement : leur horloge avance avec elle, mais s'arrête quand quelqu'un (un joueur, un habitant) est devant un
## véhicule qui roule, dans sa voie, à moins de LOOK_AHEAD mètres ; le véhicule freine, s'arrête, klaxonne une fois et
## repart quand la voie est libre. L'hôte fait autorité sur l'horloge (synchronisée) ; chaque ordinateur la fait
## avancer entre deux envois, avec la même règle, et en déduit les mêmes poses.

const LOOK_AHEAD := 4.0  ## (m) devant le pare-chocs
const LANE_MARGIN := 0.45  ## (m) de chaque côté de l'emprise
const JUMP := 30.0  ## (s de jeu) au-delà, l'heure a sauté (une nuit, une ellipse) : on suit sans freiner

signal blocked(vehicle: int)  ## un véhicule vient de s'arrêter devant quelqu'un (une fois par arrêt)

var clock := 0.0  ## (synchronisé) le temps de la voie, en secondes de jeu
var stopped := -1  ## le véhicule arrêté devant quelqu'un (-1 : la voie est libre)
var _game_prev := -1.0


func _init() -> void:
	name = "Horloge"
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:clock"))
	cfg.property_set_replication_mode(NodePath(".:clock"), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	cfg.property_set_spawn(NodePath(".:clock"), true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.25
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


## Quelqu'un à `who` est-il devant ce véhicule (au centre `pos`, cap `heading` : la direction où il roule ; demi-emprise
## `half` : x largeur, y longueur) ? Dans sa voie, de son arrière jusqu'à LOOK_AHEAD devant son pare-chocs (pur).
static func ahead(pos: Vector3, heading: Vector3, half: Vector2, who: Vector3) -> bool:
	var fwd := Vector3(heading.x, 0, heading.z).normalized()
	if fwd == Vector3.ZERO:
		return false
	var rel := Vector3(who.x - pos.x, 0, who.z - pos.z)
	var along := rel.dot(fwd)
	var side := absf(rel.dot(Vector3(fwd.z, 0, -fwd.x)))
	return along > -half.y and along < half.y + LOOK_AHEAD and side < half.x + LANE_MARGIN


## Un pas de l'horloge (pur) : `poses_at(t)` donne [{voiture, pos}]. Pour chaque voiture qui bougerait entre
## `clock` et `clock + dt`, on suit sa trajectoire à venir (dans un virage aussi) sur LOOK_AHEAD mètres : si son emprise
## y recouvre quelqu'un, la voie s'arrête. Renvoie {clock, arret (la voiture, -1 : libre), qui (rang dans people)}.
static func step(clock_now: float, dt: float, poses_at: Callable, half: Vector2, people: Array) -> Dictionary:
	if dt <= 0.0 or people.is_empty():
		return {"clock": clock_now + maxf(dt, 0.0), "arret": -1}
	var before := _by_id(poses_at.call(clock_now))
	var after := _by_id(poses_at.call(clock_now + dt))
	var future: Array = []  # (calculées une fois, seulement si une voiture roule)
	for id: int in after:
		if not before.has(id):
			continue
		var from: Vector3 = before[id]
		var to: Vector3 = after[id]
		if Vector2(to.x - from.x, to.z - from.z).length() < 0.0005:
			continue  # elle attend (dans la file) : rien à freiner
		if future.is_empty():
			for k in SAMPLES:
				future.append(_by_id(poses_at.call(clock_now + dt + (k + 1) * SAMPLE_DT)))
		var path: Array = [from, to]
		for f: Dictionary in future:
			if f.has(id):
				path.append(f[id])
		var hit := _on_path(path, half, people)
		if hit >= 0:
			return {"clock": clock_now, "arret": id, "qui": hit}
	return {"clock": clock_now + dt, "arret": -1}


const SAMPLE_DT := 0.25  ## (s de jeu) pas de la trajectoire suivie
const SAMPLES := 24


static func _by_id(poses: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in poses:
		out[int(p["voiture"])] = p["pos"]
	return out


## Le premier de `people` que l'emprise recouvre le long de `path` (positions successives), sur LOOK_AHEAD mètres ; -1.
static func _on_path(path: Array, half: Vector2, people: Array) -> int:
	var travelled := 0.0
	var heading := Vector3.ZERO
	for k in range(1, path.size()):
		var a: Vector3 = path[k - 1]
		var b: Vector3 = path[k]
		var seg := Vector3(b.x - a.x, 0, b.z - a.z)
		if seg.length() > 0.0005:
			heading = seg
		if heading == Vector3.ZERO:
			continue
		for i in people.size():
			if k == 1 and ahead(a, heading, half, people[i]):
				return i  # (déjà devant le pare-chocs)
			if _inside(b, heading, half, people[i]):
				return i
		travelled += seg.length()
		if travelled > LOOK_AHEAD:
			break
	return -1


static func _inside(pos: Vector3, heading: Vector3, half: Vector2, who: Vector3) -> bool:
	var fwd := Vector3(heading.x, 0, heading.z).normalized()
	var rel := Vector3(who.x - pos.x, 0, who.z - pos.z)
	return absf(rel.dot(fwd)) < half.y and absf(rel.dot(Vector3(fwd.z, 0, -fwd.x))) < half.x + LANE_MARGIN


## Ceux qu'un véhicule ne doit pas traverser : les joueurs à pied et les habitants visibles, au sol.
static func people(tree: SceneTree, names: Array = []) -> Array:
	var out := []
	for n in tree.get_nodes_in_group("player"):
		var p := n as Node3D
		if p != null and p.global_position.y < 1.0:
			out.append(p.global_position)
			names.append(p.name)
	var village := tree.get_first_node_in_group("village") as Village
	if village != null:
		for npc: PersonModel in village.all_npcs:
			if npc.visible and npc.is_inside_tree() and npc.global_position.y < 1.0:
				out.append(npc.global_position)
				names.append(str(npc.get_meta("habitant", npc.name)))
	return out


## Chaque image : l'horloge avance avec l'heure de la partie (`game_t`), sauf si un véhicule a quelqu'un devant lui.
func advance(game_t: float, poses_at: Callable, half: Vector2) -> void:
	if _game_prev < 0.0:
		_game_prev = game_t
		if clock == 0.0:
			clock = game_t
		return
	var dt := game_t - _game_prev
	_game_prev = game_t
	if dt < 0.0:  # (minuit : l'heure repart de zéro ; la voie, elle, continue)
		dt = 0.0
	if dt > JUMP:
		clock += dt
		stopped = -1
		return
	var names := []
	var r := step(clock, dt, poses_at, half, people(get_tree(), names))
	clock = float(r["clock"])
	var was := stopped
	stopped = int(r["arret"])
	if stopped >= 0 and stopped != was:
		Log.info("circulation", "%s : le véhicule %d s'arrête devant %s" % [get_parent().name, stopped,
			names[int(r["qui"])]])
		blocked.emit(stopped)
	elif stopped < 0 and was >= 0:
		Log.info("circulation", "%s : la voie est libre, le véhicule %d repart" % [get_parent().name, was])
