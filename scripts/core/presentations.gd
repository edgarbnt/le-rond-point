class_name Presentations
extends Node
## Le crescendo (docs/systemes/19-trois-touches.md, « Le crescendo : montrer sans interdire », ticket #404) : chaque
## verbe arrive avec un petit moment du monde (data/presentations.json), une fois par partie. Rien n'est verrouillé :
## avant son moment, un verbe marche, il n'a juste pas sa pastille (Hands : Poser et Lancer à côté du maire seulement
## une fois présentés, et tant qu'on apprend).
##
## Chaque ordinateur guette son joueur local (`moment_for`, pur) et le dit à l'hôte ; l'hôte joue le moment (la
## réplique, en scène ; le ballon de Kévin) et l'inscrit dans `introduced`, synchronisé.

const FILE := "res://data/presentations.json"
const GROUP := "presentations"
const CHECK_EVERY := 0.25
const OUTSIDE_Z := -3.4  ## (m) au sud de la façade de la mairie : dehors, sur la Grand-Place
const BALL_REACH := 9.0  ## (m) Kévin envoie son ballon au maire qui passe à moins de cette distance
const STATION_REACH := 3.0  ## (m) un engin qu'on peut conduire, tout près
const BALL_FLIGHT := 1.0  ## (s) le temps de vol du ballon, de Kévin aux pieds du maire

## État synchronisé (écrit par l'hôte) : les verbes présentés.
var introduced: Array = []

var moments: Array = []  ## data/presentations.json
var _check := 0.0
var _asked := {}  ## verbes déjà demandés à l'hôte depuis cet ordinateur


func _init() -> void:
	name = "Presentations"
	var f := FileAccess.open(FILE, FileAccess.READ)
	var data: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if data is Dictionary:
		moments = (data as Dictionary).get("moments", [])
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:introduced")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group(GROUP)


static func current() -> Presentations:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as Presentations if tree != null else null


## Ce verbe a-t-il eu son moment ? (Sans crescendo, dans les tests et les captures : oui.)
static func shown(verb: String) -> bool:
	var p := current()
	return p == null or p.introduced.has(verb)


## Le moment qui arrive pour ce que vit le joueur (pur). `seen` : {dehors, kevin (m, INF sinon), engin (bool)} ;
## `held` : Hands.held_kind ; `doc` : le genre de la feuille tenue ; `done` : les verbes déjà présentés. Rend le verbe.
static func moment_for(held: String, doc: String, seen: Dictionary, done: Array, list: Array) -> String:
	for m: Dictionary in list:
		var verb := str(m.get("verbe", ""))
		if done.has(verb):
			continue
		var ok := false
		match str(m.get("quand", "")):
			"premier_objet":
				ok = held != ""
			"premiere_feuille":
				ok = held == "feuille"
			"convocation":
				ok = held == "feuille" and doc == "convocation"
			"premier_tampon":
				ok = held == "tampon"
			"dehors":
				ok = bool(seen.get("dehors", false)) and float(seen.get("kevin", INF)) < BALL_REACH
			"engin":
				ok = bool(seen.get("engin", false))
		if ok:
			return verb
	return ""


func _physics_process(delta: float) -> void:
	_check += delta
	if _check < CHECK_EVERY:
		return
	_check = 0.0
	var me := _local_player()
	var props := Props.current()
	var cs := Cutscenes.current()
	if me == null or props == null or (cs != null and cs.playing != "") or InputMode.modal_open():
		return
	var held := props.carried_by(me.peer_id)
	var stack: Array[Prop] = held["pile"]
	var kind := Hands.held_kind(stack, held["outil"])
	var doc := str(stack.back().doc_type) if not stack.is_empty() and stack.back().kind == "chemise" else ""
	var seen := {"dehors": me.global_position.z > OUTSIDE_Z, "kevin": INF, "engin": false}
	var kevin := _resident("kevin")
	if kevin != null:
		seen["kevin"] = kevin.global_position.distance_to(me.global_position)
	for s: Node in get_tree().get_nodes_in_group("station"):
		if s is Node3D and (s as Node3D).global_position.distance_to(me.global_position) < STATION_REACH \
				and s.has_method("prompt_for") and str(s.prompt_for(me).get("action", "")).begins_with("monter"):
			seen["engin"] = true
	var done: Array = introduced.duplicate()
	done.append_array(_asked.keys())
	var verb := moment_for(kind, doc, seen, done, moments)
	if verb == "":
		return
	_asked[verb] = true
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_request.rpc_id(1, verb, me.peer_id)
	else:
		play(verb, me.peer_id)


@rpc("any_peer", "call_remote", "reliable")
func _request(verb: String, peer: int) -> void:
	if multiplayer.is_server():
		play(verb, peer)


## (Hôte) Joue le moment de ce verbe pour ce joueur, une fois par partie.
func play(verb: String, peer: int) -> void:
	if introduced.has(verb):
		return
	var m := _moment(verb)
	if m.is_empty():
		return
	var list := introduced.duplicate()
	list.append(verb)
	introduced = list  # (une nouvelle liste : la synchronisation voit le changement)
	Log.info("crescendo", "Moment « %s » pour le joueur %d" % [verb, peer])
	var who := _resident(str(m.get("qui", "")))
	var line := str(m.get("replique", ""))
	if who != null and line != "":
		var h := Residents.by_id(str(m["qui"]))
		Dialogue.say(who, line, Dialogue.header_of(str(h.get("pnj", m["qui"]))), Dialogue.SCENE)
	if str(m.get("action", "")) == "ballon" and who != null:
		_throw_ball(who, _player(peer))


## Kévin envoie son ballon : il retombe aux pieds du maire, un objet ordinaire (on le renvoie, on le garde, on le perd).
func _throw_ball(from: Node3D, to: Node3D) -> void:
	var props := Props.current()
	if props == null or to == null:
		return
	var start := from.global_position + Vector3(0, 1.1, 0) + (to.global_position - from.global_position).normalized() * 0.4
	var target := to.global_position + to.global_basis.z * -0.6 + Vector3(0, 0.15, 0)  # devant ses pieds
	var ball := props.spawn_object("ballon", start)
	if ball == null:
		return
	ball.linear_velocity = ball_velocity(start, target, BALL_FLIGHT)
	Log.info("crescendo", "Kévin envoie le ballon (%s)" % ball.prop_id)


## La vitesse de départ d'un lancer qui arrive en `to` après `t` secondes (pur : la gravité du projet).
static func ball_velocity(from: Vector3, to: Vector3, t: float) -> Vector3:
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var v := (to - from) / t
	v.y += 0.5 * g * t
	return v


func _moment(verb: String) -> Dictionary:
	for m: Dictionary in moments:
		if str(m.get("verbe", "")) == verb:
			return m
	return {}


func _resident(id: String) -> Node3D:
	if id == "":
		return null
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return null
	for npc: PersonModel in village.all_npcs:
		if is_instance_valid(npc) and str(npc.get_meta("habitant", "")) == id:
			return npc
	return null


func _local_player() -> Player:
	for p: Node in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null


func _player(peer: int) -> Player:
	for p: Node in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).peer_id == peer:
			return p
	return null
