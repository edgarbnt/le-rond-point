class_name TalkZone
extends Node
## Fait parler un PNJ quand un joueur s'approche (réplique de data/dialogues.json).
## Tourne sur l'hôte seulement (l'hôte fait autorité sur les PNJ) ; la réplique est envoyée à tous.

const CHECK_EVERY := 0.25

var line_id := ""
var radius := 2.0
var cooldown := 12.0  ## pas deux fois la même réplique à la suite
var _npc: Node3D
var _inside := {}  ## joueurs déjà à portée (on ne parle qu'à l'arrivée)
var _timer := 0.0
var _since_last := INF


func _init(npc_line: String = "", trigger_radius := 2.0) -> void:
	name = "Parole"
	line_id = npc_line
	radius = trigger_radius


func _ready() -> void:
	_npc = get_parent() as Node3D


func _process(delta: float) -> void:
	_since_last += delta
	_timer += delta
	if _timer < CHECK_EVERY:
		return
	_timer = 0.0
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		return
	var someone_arrived := false
	for p in get_tree().get_nodes_in_group("player"):
		var near := (p as Node3D).global_position.distance_to(_npc.global_position) <= radius
		if near and not _inside.has(p):
			someone_arrived = true
		if near:
			_inside[p] = true
		else:
			_inside.erase(p)
	if someone_arrived and _since_last >= cooldown:
		_since_last = 0.0
		Dialogue.say_line(_npc, line_id)
