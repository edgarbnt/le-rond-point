extends Node
## Réseau : héberger ou rejoindre une partie en réseau local (ENet).
## L'hôte fait autorité sur la partie ; chaque joueur pilote son propre personnage.
## Plus tard, le transport Steam (GodotSteam) remplacera ENet sans toucher au reste.

const PORT := 7350
const MAX_PLAYERS := 4

var last_message := ""  ## message à afficher au retour au menu (ex. « L'hôte a quitté »)


func host(port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


func join(address: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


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
