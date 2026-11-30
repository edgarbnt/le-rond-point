class_name Challenges
extends Node
## Les défis secrets entre coéquipiers (ticket #37), nœud « Defis ». Cadrage : « un défi bête et secret par joueur et
## par journée » ; les seules « quêtes secondaires », qui ne touchent pas à la grande quête.
##
## L'hôte tire chaque matin un défi par joueur (jamais deux fois le même pour un joueur dans la partie ; en solo, des
## défis sans collègue), et ne l'envoie qu'à ce joueur. Il vérifie les défis avec les statistiques (le compteur doit
## monter dans la journée) ; un défi réussi se coche sur le post-it rose du joueur. Raté : rien, pas de pénalité.
## L'hôte garde l'historique de la partie (le bilan de fin le révélera, P13).

signal assigned(peer: int, challenge_id: String)
signal succeeded(peer: int, challenge_id: String)

const DATA_PATH := "res://data/defis.json"

var catalog: Array = []
var players_root: Node
var stats: Stats
var mine := {}  ## (chaque ordinateur) le défi de son joueur : {id, texte, fait}
var history: Array = []  ## (hôte) [{joueur, journee, id, fait}]
var _current := {}  ## (hôte) joueur -> {id, journee, base}
var _used := {}  ## (hôte) joueur -> [défis déjà tirés]
var _day := -1
var _rng := RandomNumberGenerator.new()
var _timer := 0.0


func _init() -> void:
	name = "Defis"
	catalog = load_catalog()


func _ready() -> void:
	add_to_group("defis")
	add_to_group("bug_state")


static func current() -> Challenges:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("defis") as Challenges if tree != null else null


static func load_catalog() -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not d is Dictionary:
		Log.error("defis", "Fichier illisible : " + DATA_PATH)
		return []
	return (d as Dictionary).get("defis", [])


static func find(id: String, list: Array) -> Dictionary:
	for c: Dictionary in list:
		if c["id"] == id:
			return c
	return {}


## Hôte : une nouvelle journée commence : chacun aura un nouveau défi.
func new_day(day_index: int) -> void:
	if _day < 0:
		_rng.seed = randi()  # le hasard global (fixé pour les captures)
	_day = day_index
	_current.clear()


## Le défi à tirer pour ce joueur (pur) : un défi qu'il n'a pas encore eu ; en solo, un défi qui se joue seul.
static func pick(catalog_list: Array, used: Array, solo: bool, rng: RandomNumberGenerator) -> Dictionary:
	var choices := catalog_list.filter(func(c: Dictionary) -> bool:
		return not used.has(c["id"]) and (not solo or bool(c.get("seul", false))))
	if choices.is_empty():
		return {}
	return choices[rng.randi() % choices.size()]


## Le score d'un joueur pour cette condition (compteur ou PNJ tamponné).
func score(peer: int, condition: Dictionary) -> int:
	if stats == null:
		return 0
	if condition.has("pnj"):
		var row: Dictionary = stats.table.get(str(peer), {})
		return int((row.get("pnj_tamponnes", {}) as Dictionary).get(condition["pnj"], 0))
	return stats.get_count(peer, str(condition.get("stat", "")))


func _process(delta: float) -> void:
	if not is_multiplayer_authority() or _day < 0 or players_root == null:
		return
	_timer += delta
	if _timer < 0.5:
		return
	_timer = 0.0
	var peers := []
	for p in players_root.get_children():
		if p is Player and not p is Intern:  # le stagiaire n'a pas de défi secret
			peers.append((p as Player).peer_id)
	for peer: int in peers:
		if not _current.has(peer):
			assign(peer, peers.size() == 1)
		else:
			check(peer)


## Hôte : tire un défi pour ce joueur et le lui envoie (à lui seul).
func assign(peer: int, solo: bool) -> String:
	var used: Array = _used.get(peer, [])
	var c := pick(catalog, used, solo, _rng)
	if c.is_empty():
		_current[peer] = {"id": "", "journee": _day, "base": 0}
		return ""
	used.append(c["id"])
	_used[peer] = used
	_current[peer] = {"id": c["id"], "journee": _day, "base": score(peer, c["condition"]), "fait": false}
	history.append({"joueur": peer, "journee": _day, "id": c["id"], "fait": false})
	Log.info("defis", "Défi secret pour le joueur %d : %s" % [peer, c["id"]])
	_send(peer, c["id"], false)
	assigned.emit(peer, c["id"])
	return c["id"]


## Hôte : le défi de ce joueur est-il réussi ?
func check(peer: int) -> void:
	var cur: Dictionary = _current.get(peer, {})
	if cur.is_empty() or cur["id"] == "" or cur.get("fait", false):
		return
	var c := find(cur["id"], catalog)
	if score(peer, c["condition"]) - int(cur["base"]) >= int(c["condition"].get("nombre", 1)):
		cur["fait"] = true
		for h: Dictionary in history:
			if h["joueur"] == peer and h["journee"] == _day and h["id"] == cur["id"]:
				h["fait"] = true
		Log.info("defis", "Défi réussi par le joueur %d : %s" % [peer, cur["id"]])
		_send(peer, cur["id"], true)
		succeeded.emit(peer, cur["id"])


func _send(peer: int, id: String, done: bool) -> void:
	if peer == multiplayer.get_unique_id():
		_receive(id, done)
	else:
		_rpc_receive.rpc_id(peer, id, done)


@rpc("authority", "call_remote", "reliable")
func _rpc_receive(id: String, done: bool) -> void:
	_receive(id, done)


## Sur l'ordinateur du joueur concerné : son défi (et lui seul) sur le post-it rose.
func _receive(id: String, done: bool) -> void:
	var c := find(id, catalog)
	mine = {"id": id, "texte": c.get("texte", ""), "fait": done}
	Interface.show_secret(str(mine["texte"]), done)


## Pour les rapports de bug (F8) : seulement le défi de ce joueur (c'est un secret).
func bug_state() -> Dictionary:
	return {"mon_defi": mine}
