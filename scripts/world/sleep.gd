class_name Sleep
extends Node
## Rentrer dormir (demande de l'auteur, 01/12/2026, avec le ticket #206), nœud « Sommeil ». Le soir et la nuit (de 19h à 6h :
## les habitants rentrent de 17h30 à 20h ; à 21h, il restait des minutes sans rien à faire, ticket #337),
## devant la porte d'une maison du village : « Rentrer dormir ». Quand tous les joueurs dorment, on passe au lendemain
## 7h (carton « Le lendemain matin… ») ; un joueur seul couché attend les autres (il peut ressortir).
## Un poste du décor (groupe « station ») : l'hôte décide ; le carton s'affiche chez tout le monde.

const REACH := 2.2  ## distance à la boîte aux lettres de la maison (à côté de la porte)
const NIGHT_FROM := 19.0
const NIGHT_TO := 6.0
const WAKE_HOUR := 7.0
const CARD_TIME := 3.0

var asleep := {}  ## (hôte) joueurs couchés
var _me_asleep := false  ## ce joueur-ci est couché (pour l'étiquette)
var _card_left := 0.0


func _init() -> void:
	name = "Sommeil"


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("station")
	add_to_group("sommeil")


static func current() -> Sleep:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("sommeil") as Sleep if tree != null else null


## Est-ce l'heure d'aller se coucher ? (pur)
static func bedtime(hour: float) -> bool:
	return hour >= NIGHT_FROM or hour < NIGHT_TO


func prompt_for(player: Player) -> Dictionary:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state == null or not bedtime(state.hour) or not _near_door(player):
		return {}
	if _me_asleep:
		return {"texte": "Ressortir (les autres ne dorment pas encore)", "action": "ressortir"}
	return {"texte": "Rentrer dormir", "action": "dormir", "position": _door_near(player)}


## La boîte aux lettres (devant la porte) la plus proche : là où se pose la pastille « Rentrer dormir » (#364).
func _door_near(player: Player) -> Vector3:
	var village := get_tree().get_first_node_in_group("village") as Village
	var best := player.global_position
	var best_d := INF
	if village != null:
		for mb: Vector3 in village.house_mailboxes:
			var d := Vector2(mb.x, mb.z).distance_to(Vector2(player.global_position.x, player.global_position.z))
			if d < best_d:
				best = mb
				best_d = d
	return best


func _near_door(player: Player) -> bool:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return false
	for mb: Vector3 in village.house_mailboxes:
		if Vector2(mb.x, mb.z).distance_to(Vector2(player.global_position.x, player.global_position.z)) <= REACH:
			return true
	return false


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : le joueur se couche (ou ressort). Tout le monde couché : le lendemain matin.
func act(peer: int, action: String) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if action == "dormir" and state != null and not bedtime(state.hour):
		return
	if action == "dormir":
		asleep[peer] = true
		_set_asleep.rpc_id(peer, true) if peer != multiplayer.get_unique_id() else _set_asleep(true)
		Log.info("sommeil", "Le joueur %d va se coucher" % peer)
	elif action == "ressortir":
		asleep.erase(peer)
		_set_asleep.rpc_id(peer, false) if peer != multiplayer.get_unique_id() else _set_asleep(false)
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if not asleep.has((p as Player).peer_id):
			return
	if not players.is_empty():
		wake_up()


## Hôte : tout le monde a dormi : il est 7h, le lendemain (la date avance si on était encore avant minuit).
func wake_up() -> void:
	asleep.clear()
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var days := Days.current()
	if state == null:
		return
	if state.hour >= NIGHT_TO and days != null:
		days.midnight(WAKE_HOUR)
	else:
		state.hour = WAKE_HOUR
	Log.info("sommeil", "Tout le monde a dormi : le lendemain, 7h")
	_morning.rpc()


@rpc("authority", "call_local", "reliable")
func _set_asleep(on: bool) -> void:
	_me_asleep = on
	Interface.show_ellipse("Vous dormez…\nLes autres ne sont pas encore couchés." if on else "")


@rpc("authority", "call_local", "reliable")
func _morning() -> void:
	_me_asleep = false
	Interface.show_ellipse("Le lendemain matin…\nBien dormi ?")
	_card_left = CARD_TIME


func _process(delta: float) -> void:
	if _card_left > 0.0:
		_card_left -= delta
		if _card_left <= 0.0:
			Interface.show_ellipse("")
	if is_multiplayer_authority() and not asleep.is_empty():  # un joueur parti : on ne l'attend plus
		var ids := {}
		for p in get_tree().get_nodes_in_group("player"):
			ids[(p as Player).peer_id] = true
		for peer: int in asleep.keys():
			if not ids.has(peer):
				asleep.erase(peer)
