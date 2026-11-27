class_name Props
extends Node3D
## Tous les objets manipulables du village (nœud « Objets »), créés par l'hôte à partir de data/objets.json
## et répliqués chez les clients par un MultiplayerSpawner (y compris chez un joueur qui rejoint en cours de partie).
##
## Prendre et poser (ticket #27) : le joueur DEMANDE à l'hôte (`request_pick`, `request_drop`), l'hôte vérifie et décide.
## Deux joueurs qui prennent le même objet en même temps : le premier arrivé chez l'hôte l'a, l'autre rien.

const DATA_PATH := "res://data/objets.json"
const PICK_REACH := 0.75  ## portée pour prendre : autour d'un point juste devant le joueur
const PICK_AHEAD := 0.35
const PICK_HEIGHT := 1.35  ## on prend sur une table ou un comptoir, pas sur une armoire
const HOST_TOLERANCE := 1.2  ## marge de l'hôte sur la portée (le joueur a pu bouger pendant l'envoi)
const DROP_AHEAD := 0.6
const DROP_HEIGHT := 0.25

var players_root: Node  ## nœud des joueurs (pour vérifier la portée et poser devant le joueur)

var spawner: MultiplayerSpawner


func _init() -> void:
	name = "Objets"


func _ready() -> void:
	add_to_group("bug_state")
	add_to_group("objets")
	spawner = MultiplayerSpawner.new()
	spawner.name = "ObjetSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(self)
	spawner.spawn_function = make_prop


## Le nœud des objets de la partie en cours (ou null).
static func current() -> Props:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("objets") as Props if tree != null else null


## Hôte : crée les objets de départ (une seule fois par partie).
func spawn_all() -> void:
	if not is_multiplayer_authority():
		return
	if count() > 0:
		return
	var list := load_data()
	for d: Dictionary in list:
		spawner.spawn(d)
	Log.info("objets", "%d objets posés dans le village" % list.size())


## Les objets de départ : [{id, type, famille, position: [x, y, z], angle}] (angle en degrés autour de la verticale).
static func load_data(path := DATA_PATH) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not (d as Dictionary).get("objets") is Array:
		Log.error("objets", "Fichier illisible : " + path)
		return []
	return d["objets"]


## Appelée sur TOUS les ordinateurs avec les mêmes données : l'objet existe partout.
static func make_prop(data: Variant) -> Node:
	var d: Dictionary = data
	var p := Prop.new()
	var pos: Array = d.get("position", [0, 0, 0])
	var start := Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("angle", 0.0)))),
		Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
	p.setup(str(d.get("id", "objet")), str(d.get("type", "chemise")), str(d.get("famille", PropModels.DEFAULT_FAMILY)), start)
	return p


func count() -> int:
	return all().size()


func all() -> Array[Prop]:
	var out: Array[Prop] = []
	for c in get_children():
		if c is Prop:
			out.append(c)
	return out


func find(id: String) -> Prop:
	return get_node_or_null(id) as Prop


## Débogage et tests réseau : l'hôte donne un coup à un objet.
func kick(id: String, impulse: Vector3) -> void:
	var p := find(id)
	if p == null or not p.is_authority():
		return
	p.apply_central_impulse(impulse)
	Log.info("objets", "Coup donné à %s : %s" % [id, impulse])


# ---------------------------------------------------------------- prendre, porter, poser

## L'objet libre le plus proche que ce joueur peut prendre (ou null).
func best_target(player: Player) -> Prop:
	var best: Prop = null
	var best_d := INF
	var point := player.global_position + player.forward() * PICK_AHEAD
	for p in all():
		if p.is_carried():
			continue
		var dy := p.global_position.y - player.global_position.y
		if dy < -0.3 or dy > PICK_HEIGHT:
			continue
		var d := Vector2(p.global_position.x - point.x, p.global_position.z - point.z).length()
		if d < PICK_REACH and d < best_d:
			best = p
			best_d = d
	return best


## Ce que porte ce joueur : l'outil (ou null) et la pile, du bas vers le haut.
func carried_by(peer: int) -> Dictionary:
	var tool: Prop = null
	var stack: Array[Prop] = []
	for p in all():
		if p.carrier != peer:
			continue
		if p.carry_index < 0:
			tool = p
		else:
			stack.append(p)
	stack.sort_custom(func(a: Prop, b: Prop) -> bool: return a.carry_index < b.carry_index)
	return {"outil": tool, "pile": stack}


## Le joueur local demande à prendre cet objet.
func request_pick(id: String) -> void:
	if is_multiplayer_authority():
		pick(multiplayer.get_unique_id(), id)
	else:
		_rpc_pick.rpc_id(1, id)


## Le joueur local demande à poser l'objet du dessus de sa pile (ou son outil).
func request_drop() -> void:
	if is_multiplayer_authority():
		drop(multiplayer.get_unique_id())
	else:
		_rpc_drop.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pick(id: String) -> void:
	if is_multiplayer_authority():
		pick(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_drop() -> void:
	if is_multiplayer_authority():
		drop(multiplayer.get_remote_sender_id())


## Hôte : le joueur `peer` prend l'objet `id`. Renvoie false si c'est impossible (déjà pris, trop loin…).
## Un outil va dans la main (l'outil qu'on tenait est posé) ; un document va en haut de la pile.
func pick(peer: int, id: String, check_reach := true) -> bool:
	var p := find(id)
	if p == null or p.is_carried():
		return false
	var player := _player(peer)
	if player != null and check_reach:
		var d := Vector2(p.global_position.x - player.global_position.x, p.global_position.z - player.global_position.z).length()
		if d > PICK_AHEAD + PICK_REACH + HOST_TOLERANCE:
			Log.info("objets", "Joueur %d trop loin de %s (%.1f m)" % [peer, id, d])
			return false
	var held := carried_by(peer)
	if PropModels.is_hand_tool(p.kind):
		if held["outil"] != null:
			_release(held["outil"], peer)
		p.hold_by(peer, -1)
	else:
		var stack: Array[Prop] = held["pile"]
		p.hold_by(peer, stack.back().carry_index + 1 if not stack.is_empty() else 0)
	Log.info("objets", "Joueur %d prend %s" % [peer, id])
	return true


## Hôte : le joueur `peer` pose l'objet du dessus de sa pile, ou son outil si la pile est vide.
func drop(peer: int) -> Prop:
	var held := carried_by(peer)
	var stack: Array[Prop] = held["pile"]
	var p: Prop = stack.back() if not stack.is_empty() else held["outil"]
	if p == null:
		return null
	_release(p, peer)
	Log.info("objets", "Joueur %d pose %s" % [peer, p.prop_id])
	return p


## Hôte : un joueur part, il lâche tout là où il est.
func release_all(peer: int) -> void:
	for p in all():
		if p.carrier == peer:
			_release(p, peer)


## Pose l'objet proprement devant le joueur (ou là où il est, si le joueur n'existe plus).
func _release(p: Prop, peer: int) -> void:
	var player := _player(peer)
	if player == null:
		p.release_at(Transform3D(Basis.IDENTITY, p.global_position))
		return
	var fwd := player.forward()
	var pos := player.global_position + fwd * DROP_AHEAD + Vector3.UP * DROP_HEIGHT
	# face à un bureau ou une pile : l'objet se pose dessus plutôt que dans le bois
	var top := player.global_position + fwd * DROP_AHEAD + Vector3.UP * PICK_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(top, pos - Vector3.UP * DROP_HEIGHT, Prop.LAYER_WORLD | Prop.LAYER_PROPS)
	query.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and not hit["collider"] is Player:
		pos.y = maxf(pos.y, float(hit["position"].y) + PropModels.size(p.kind).y / 2.0 + 0.01)
	p.release_at(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), pos))


func _player(peer: int) -> Player:
	if players_root == null:
		return null
	return players_root.get_node_or_null(str(peer)) as Player


## Pour l'affichage F3.
func describe() -> String:
	if count() == 0:
		return "aucun"
	return "%d · autorité : %s" % [count(), "ici (hôte)" if is_multiplayer_authority() else "l'hôte"]


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	var list := []
	for p in all():
		list.append(p.describe())
	return {"objets": list}
