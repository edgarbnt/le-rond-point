extends Node
## Réseau : héberger ou rejoindre une partie en réseau local (ENet).
## L'hôte fait autorité sur la partie ; chaque joueur pilote son propre personnage.
## Plus tard, le transport Steam (GodotSteam) remplacera ENet sans toucher au reste.

const PORT := 7350
const MAX_PLAYERS := 4
## Délais avant de considérer qu'un joueur est parti (ms) : ENet coupe par défaut au bout de 5 s sans réponse, ce qui
## arrive sur une machine lente qui charge le village ou fait tourner plusieurs jeux (CI) ; on laisse 15 à 45 s.
const TIMEOUT_MIN := 15000
const TIMEOUT_MAX := 45000

var last_message := ""  ## message à afficher au retour au menu (ex. « L'hôte a quitté »)


## Le port de la partie : PORT, ou celui de la variable d'environnement ROND_POINT_PORT (tools/godot.sh en tire un
## au hasard à chaque lancement : deux tests de coop qui tournent en même temps ne se rejoignent pas).
static func port() -> int:
	var env := OS.get_environment("ROND_POINT_PORT")
	return int(env) if env.is_valid_int() and int(env) > 1024 else PORT


func host(at_port := -1) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(at_port if at_port > 0 else port(), MAX_PLAYERS - 1)
	if err == OK:
		multiplayer.multiplayer_peer = peer
		if not multiplayer.peer_connected.is_connected(_patient):
			multiplayer.peer_connected.connect(_patient)
	return err


func join(address: String, at_port := -1) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, at_port if at_port > 0 else port())
	if err == OK:
		multiplayer.multiplayer_peer = peer
		_patient(1)
	return err


## Laisse à ce joueur (ou à l'hôte, vu d'un client) le temps de répondre (TIMEOUT_MIN à TIMEOUT_MAX).
func _patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var p := enet.get_peer(id) if enet != null else null
	if p != null:
		p.set_timeout(0, TIMEOUT_MIN, TIMEOUT_MAX)


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func is_online() -> bool:
	return not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


## Adresses IPv4 du réseau local, à donner aux amis pour qu'ils rejoignent.
func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.split(".").size() == 4 and int(a.split(".")[1]) >= 16 and int(a.split(".")[1]) <= 31):
			out.append(a)
	return out
