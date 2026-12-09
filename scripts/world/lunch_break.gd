class_name LunchBreak
extends Node3D
## La pause déjeuner jouable (ticket #38), nœud « PauseDejeuner ». De 12h à 13h30, le guichet est fermé : rien à
## faire, alors on joue. Rien n'est obligatoire.
##   - Pétanque sur la place : à midi, une caisse de boules et un cochonnet sortent près du banc. On lance les boules
##     avec le lancer habituel ; quand les 6 boules ont été lancées et se sont arrêtées, le point va au joueur dont la
##     boule est la plus proche du cochonnet (ardoise à côté du banc, statistique « points_petanque »).
##   - Boulettes de papier dans la mairie : à la ramette, « Froisser une feuille » ; dans la corbeille, c'est un panier
##     (statistique « paniers »). Les boulettes, ça marche toute la journée.
## À 13h30, la caisse disparaît (les boules restent là où elles sont) et la secrétaire générale rappelle l'heure.
## Hôte : il ouvre et ferme, fait apparaître les objets (des objets de l'hôte, comme tous) et compte les points.

const BOULES := 6
const CRATE := Vector3(4.1, 0, -1.9)  ## la caisse de boules, près du banc
const JACK := Vector3(2.0, 0.05, -2.6)  ## le cochonnet, au milieu de la place
const SLATE := Vector3(4.6, 0, -1.9)  ## l'ardoise des points
const REAM := Vector3(-2.15, Proportions.TABLE_TOP + 0.02, -8.05)  ## la ramette, au bout de la table du conseil
const BIN := Vector3(1.9, 0, -6.2)  ## la corbeille, à l'accueil
const BIN_RADIUS := 0.2
const REACH := 1.2

## État synchronisé (écrit par l'hôte).
var open := false
var score := ""  ## l'ardoise : « Point pour J1 (0,42 m) »

var stats: Stats
var players_root: Node
var crate: Node3D
var slate: Label3D
var _opened_day := -1  ## (hôte) la journée où la caisse est déjà sortie
var _thrown := {}  ## (hôte) boules lancées depuis le dernier point
var _was_open := false


func _init() -> void:
	name = "PauseDejeuner"
	var cfg := SceneReplicationConfig.new()
	for prop in [":open", ":score"]:
		var path := NodePath("." + prop)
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
	add_to_group("station")
	add_to_group("pause_dejeuner")
	crate = Node3D.new()
	crate.position = CRATE
	crate.visible = false
	add_child(crate)
	_box(Vector3(0.6, 0.3, 0.4), Vector3(0, 0.15, 0), Palette.WOOD, crate)
	_box(Vector3(0.62, 0.04, 0.06), Vector3(0, 0.31, 0.17), Palette.WOOD_DARK, crate)
	var board := Node3D.new()  # l'ardoise sur son pied
	board.position = SLATE
	add_child(board)
	_box(Vector3(0.05, 0.9, 0.05), Vector3(0, 0.45, 0), Palette.WOOD_DARK, board)
	_box(Vector3(0.6, 0.4, 0.03), Vector3(0, 0.95, 0), Color("2f3a33"), board)
	slate = Label3D.new()
	slate.position = Vector3(0, 0.95, 0.02)
	slate.font = Fonts.hand()
	slate.font_size = 22
	slate.pixel_size = 0.004
	slate.modulate = Palette.PAPER
	slate.width = 130
	slate.autowrap_mode = TextServer.AUTOWRAP_WORD
	board.add_child(slate)
	var ream := Node3D.new()  # la ramette de papier
	ream.position = REAM
	add_child(ream)
	_box(Vector3(0.3, 0.06, 0.21), Vector3(0, 0.03, 0), Palette.PAPER, ream)
	var bin := Node3D.new()  # la corbeille en fil de fer
	bin.position = BIN
	add_child(bin)
	_box(Vector3(0.36, 0.02, 0.36), Vector3(0, 0.01, 0), Palette.METAL, bin)
	for side: Array in [[Vector3(0.36, 0.34, 0.02), Vector3(0, 0.17, 0.17)], [Vector3(0.36, 0.34, 0.02), Vector3(0, 0.17, -0.17)],
			[Vector3(0.02, 0.34, 0.36), Vector3(0.17, 0.17, 0)], [Vector3(0.02, 0.34, 0.36), Vector3(-0.17, 0.17, 0)]]:
		_box(side[0], side[1], Palette.METAL, bin)


static func current() -> LunchBreak:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("pause_dejeuner") as LunchBreak if tree != null else null


## Pendant la pause déjeuner ? (horaires du guichet)
static func is_lunch(state: GameState) -> bool:
	return state != null and state.counter_state() == GameState.Counter.LUNCH


func _process(delta: float) -> void:
	crate.visible = open
	slate.get_parent().visible = open or score != ""
	slate.text = score if score != "" else "Pétanque !\nLe plus près\ndu cochonnet"
	if not is_multiplayer_authority():
		return
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var days := Days.current()
	var day := days.calendar if days != null else 0  # le jour de calendrier : en partie libre, la journée de l'histoire reste
	if is_lunch(state) and not open and _opened_day != day:
		open_lunch(day)
	elif open and state != null and not is_lunch(state):
		close_lunch()
	_watch_boules()
	_watch_bin()


## Hôte : la caisse sort, avec ses boules et le cochonnet.
func open_lunch(day := 0) -> void:
	open = true
	_opened_day = day
	_thrown.clear()
	var props := Props.current()
	if props != null:
		for i in BOULES:
			props.spawn_object("boule", CRATE + Vector3(-0.2 + (i % 3) * 0.2, 0.42, -0.08 + floorf(i / 3.0) * 0.16))
		props.spawn_object("cochonnet", JACK)
		if not props.thrown.is_connected(_on_thrown):
			props.thrown.connect(_on_thrown)
	Log.info("pause", "Midi : la caisse de boules sort")


## Hôte : 13h30, la cloche ; la caisse rentre, les boules restent.
func close_lunch() -> void:
	open = false
	var village := get_tree().get_first_node_in_group("village") as Village
	if village != null and village.npcs.has("secretaire"):
		Dialogue.say_line(village.npcs["secretaire"], "pause_finie", "", {}, Dialogue.SCENE)  # (la mairie rouvre : une scène)
	Log.info("pause", "13h30 : fin de la pause")


func _on_thrown(_peer: int, id: String) -> void:
	if id.begins_with("boule_"):
		_thrown[id] = true


## Hôte : les 6 boules lancées et arrêtées : le point à la plus proche du cochonnet.
func _watch_boules() -> void:
	if _thrown.size() < BOULES:
		return
	var props := Props.current()
	var jack := props.find("cochonnet_1") if props != null else null
	if jack == null:
		return
	var boules := props.all().filter(func(p: Prop) -> bool: return p.kind == "boule")
	for b: Prop in boules:
		if b.is_carried() or b.is_flying() or b.linear_velocity.length() > 0.05:
			return
	var result := closest(boules, jack.global_position)
	_thrown.clear()
	if result.is_empty():
		return
	var peer: int = result["boule"].last_thrower
	if stats != null and peer != 0:
		stats.add(peer, "points_petanque")
	score = "Point pour %s\n(%s m)" % [_player_name(peer), String.num(result["distance"], 2).replace(".", ",")]
	Log.info("pause", "Pétanque : %s" % score.replace("\n", " "))


## La boule la plus proche du cochonnet (pur) : {boule, distance} ou {}.
static func closest(boules: Array, jack: Vector3) -> Dictionary:
	var best := {}
	for b: Prop in boules:
		var d := Vector2(b.global_position.x - jack.x, b.global_position.z - jack.z).length()
		if best.is_empty() or d < float(best["distance"]):
			best = {"boule": b, "distance": d}
	return best


func _player_name(peer: int) -> String:
	if players_root != null:
		var p := players_root.get_node_or_null(str(peer)) as Player
		if p != null:
			return "J%d" % (p.slot + 1)
	return "personne"


## Hôte : une boulette dans la corbeille, c'est un panier.
func _watch_bin() -> void:
	var props := Props.current()
	if props == null:
		return
	for p in props.all():
		if p.kind == "boulette" and not p.is_carried() and in_bin(p.global_position):
			if stats != null and p.last_thrower != 0:
				stats.add(p.last_thrower, "paniers")
			Log.info("pause", "Panier ! (joueur %d)" % p.last_thrower)
			props.remove_prop(p.prop_id)


static func in_bin(pos: Vector3) -> bool:
	return Vector2(pos.x - BIN.x, pos.z - BIN.z).length() < BIN_RADIUS and pos.y < BIN.y + 0.4


## Station : à la ramette, « Froisser une feuille ».
func prompt_for(player: Player) -> Dictionary:
	if player.global_position.distance_to(REAM) < REACH + 0.6:
		return {"texte": "Froisser une feuille", "action": "froisser", "position": REAM}
	return {}


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : une boulette neuve, dans la main du joueur.
func act(peer: int, action: String) -> void:
	var props := Props.current()
	if action != "froisser" or props == null:
		return
	var ball := props.spawn_object("boulette", REAM + Vector3(0, 0.15, 0))
	if ball != null:
		props.pick(peer, ball.prop_id, false)


func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	parent.add_child(m)
