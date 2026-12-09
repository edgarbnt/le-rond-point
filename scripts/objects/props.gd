class_name Props
extends Node3D
## Tous les objets manipulables du village (nœud « Objets »), créés par l'hôte à partir de data/objets.json
## et répliqués chez les clients par un MultiplayerSpawner (y compris chez un joueur qui rejoint en cours de partie).
##
## Prendre et poser (ticket #27) : le joueur DEMANDE à l'hôte (`request_pick`, `request_drop`), l'hôte vérifie et décide.
## Deux joueurs qui prennent le même objet en même temps : le premier arrivé chez l'hôte l'a, l'autre rien.

signal thrown(peer: int, id: String)  ## (hôte) un joueur a lancé un objet
signal caught(catcher: int, thrower: int, id: String)  ## (hôte) un objet lancé a été attrapé
signal toppled(peer: int, count: int, knocked: bool)  ## (hôte) des documents sont tombés de la pile d'un joueur
signal chair_fall(peer: int)  ## (hôte) un passager éjecté de sa chaise
signal chair_ride(peer: int, meters: int)  ## (hôte) des mètres parcourus en chaise
signal knocked(peer: int)  ## (hôte) un joueur renversé par une chaise
signal chair_crash(chair: Prop, hit: Node, speed: float)  ## (hôte) une chaise lancée heurte quelque chose (#299)

const DATA_PATH := "res://data/objets.json"
const MAILBOX_SLOT := Vector3(0, 0.575, 0.135)  ## la fente d'une boîte aux lettres de maison (tools/kit/mobilier.py)
const PICK_REACH := 0.75  ## portée pour prendre : autour d'un point juste devant le joueur
const PICK_AHEAD := 0.35
const PICK_HEIGHT := Proportions.CHARACTER_HEIGHT + 0.05  ## on prend sur une table ou un comptoir, pas sur une armoire
const HOST_TOLERANCE := 1.2  ## marge de l'hôte sur la portée (le joueur a pu bouger pendant l'envoi)
const DROP_AHEAD := 0.6
const DROP_HEIGHT := 0.25
const DROP_REACH_MORE := 0.7  ## une table qui commence jusqu'à 70 cm plus loin : on pose dessus, pas à son pied
const SURFACE_MIN := 0.5  ## (au-dessus des pieds du joueur) un meuble (table, comptoir, bureau), pas le sol
const CATCH_RADIUS := 0.6  ## un objet lancé qui passe à moins de 60 cm d'un joueur est attrapé (avant de rebondir sur son corps, à 46 cm)
const CATCH_LOW := 0.15  ## hauteur du torse : des genoux…
const CATCH_HIGH := Proportions.CHARACTER_HEIGHT - 0.05  ## …à un peu au-dessus de la tête
const SELF_CATCH_DELAY := 0.5  ## on ne rattrape pas ce qu'on vient de lancer
const THROW_AHEAD := 0.25  ## l'objet part un peu devant la main ou la pile (pas dans son propre corps)

var served_mailboxes := {}  ## (hôte) indices des boîtes aux lettres déjà servies (Village.house_mailboxes)
var players_root: Node  ## nœud des joueurs (pour vérifier la portée et poser devant le joueur)
var last_throw_id := ""  ## dernier objet lancé (tests réseau)
var last_topple_ids: Array = []  ## documents de la dernière pile tombée (tests réseau)
var last_scatter_ids: Array = []  ## objets lâchés lors de la dernière bousculade (tests réseau)
var feel_events: Array = []  ## retours (Feel) joués sur cet ordinateur : [évènement, joueur, objet] (tests)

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
	var village := get_tree().get_first_node_in_group("village") as Village
	for d: Dictionary in list:
		spawner.spawn(placed(d, village))
	Log.info("objets", "%d objets posés dans le village" % list.size())


## Un objet de départ posé sur sa surface (ticket #312) : sa position [x, z] devient [x, y, z], y le dessus de la
## surface de pose sous lui (Village.surface_top : table, comptoir, plancher, sol), plus son rang dans la pile
## (« pile » : 0 posé dessus, 1 sur le premier…). Les cotes du mobilier ne sont écrites qu'une fois (Proportions).
static func placed(d: Dictionary, village: Village) -> Dictionary:
	var pos: Array = d.get("position", [0, 0])
	if pos.size() != 2:
		return d
	var x := float(pos[0])
	var z := float(pos[1])
	var h := PropModels.size(str(d.get("type", "chemise"))).y
	var top := village.surface_top(x, z) if village != null else 0.0
	var out := d.duplicate()
	out["position"] = [x, top + int(d.get("pile", 0)) * (h + STACK_GAP) + h / 2.0 + STACK_GAP, z]
	return out


const STACK_GAP := 0.003  ## jeu entre deux objets empilés (ils ne s'interpénètrent pas)


## Les objets de départ : [{id, type, famille, position: [x, z], pile, angle}] (angle en degrés autour de la verticale).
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
	p.stamp_kind = str(d.get("tampon", "vu"))
	var doc := str(d.get("document", ""))
	if doc != "":
		if Documents.get_type(doc).is_empty():
			Log.warn("documents", "%s : type de document inconnu « %s »" % [p.prop_id, doc])
		else:
			p.doc_type = doc
			p.boxes = Documents.empty_boxes(doc)
			if d.get("etat_cases") is Dictionary:  # un document qui revient du courrier, tel qu'il était parti
				p.boxes.merge(d["etat_cases"], true)
			if d.get("lettre") is Dictionary:  # une lettre de retour (ticket #62)
				p.letter = d["lettre"]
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


## Hôte : un document neuf apparaît (une quête le donne, ticket #61). Ses cases peuvent être déjà remplies :
## `filled` = {case: valeur}. `extra` : données de plus pour make_prop (« etat_cases », « lettre »).
## Renvoie le document créé.
func spawn_document(doc_type: String, pos: Vector3, filled := {}, family := PropModels.DEFAULT_FAMILY, extra := {}) -> Prop:
	var n := 1
	while find("%s_%d" % [doc_type, n]) != null:
		n += 1
	var id := "%s_%d" % [doc_type, n]
	var data := {"id": id, "type": "chemise", "famille": family, "document": doc_type, "position": [pos.x, pos.y, pos.z]}
	data.merge(extra)
	var p := spawner.spawn(data) as Prop
	for box: String in filled:
		p.fill_box(box, "ok", 0, str(filled[box]))
	Log.info("objets", "Nouveau document : %s (%s)" % [id, doc_type])
	return p


## Hôte : un objet neuf (boule, cochonnet, boulette… ticket #38). Renvoie l'objet créé (id « boule_3 »).
func spawn_object(kind: String, pos: Vector3) -> Prop:
	var n := 1
	while find("%s_%d" % [kind, n]) != null:
		n += 1
	return spawner.spawn({"id": "%s_%d" % [kind, n], "type": kind, "position": [pos.x, pos.y, pos.z]}) as Prop


## Hôte : un objet disparaît (un PNJ garde le document qu'on lui a remis). Les autres ordinateurs suivent (spawner).
func remove_prop(id: String) -> void:
	var p := find(id)
	if p == null:
		return
	remove_child(p)
	p.queue_free()
	Log.info("objets", "%s disparaît" % id)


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


## Le joueur local glisse le document du dessus de sa pile dans la boîte aux lettres `index` (ticket #234).
func request_post(index: int) -> void:
	if is_multiplayer_authority():
		post(multiplayer.get_unique_id(), index)
	else:
		_rpc_post.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_post(index: int) -> void:
	if is_multiplayer_authority():
		post(multiplayer.get_remote_sender_id(), index)


## Hôte : le document est posé sur le dessus de la boîte aux lettres ; le courrier (Mail) le glisse dedans et le compte.
func post(peer: int, index: int) -> Prop:
	var village := get_tree().get_first_node_in_group("village") as Village
	var stack: Array[Prop] = carried_by(peer)["pile"]
	if village == null or index < 0 or index >= village.house_mailboxes.size() or stack.is_empty():
		return null
	var p := drop(peer, false)
	served_mailboxes[index] = true  # (hôte) cette maison l'a reçu : la carte ne la montre plus (ticket #272)
	p.teleport(Transform3D(Basis.IDENTITY, village.house_mailboxes[index] + Vector3.UP * 0.03))
	Log.info("objets", "Joueur %d glisse %s dans la boîte aux lettres %d" % [peer, p.prop_id, index])
	play_feel("glisser", peer, p.prop_id, village.house_mailboxes[index], index)
	return p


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
	if p == null or p.is_carried() or not PropModels.is_carriable(p.kind):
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
	play_feel("prendre", peer, id, p.global_position)
	return true


## Hôte : le joueur `peer` pose l'objet du dessus de sa pile, ou son outil si la pile est vide.
## `feel` : le retour « poser » (il se penche, un peu de poussière là où l'objet touche).
func drop(peer: int, feel := true) -> Prop:
	var held := carried_by(peer)
	var stack: Array[Prop] = held["pile"]
	var p: Prop = stack.back() if not stack.is_empty() else held["outil"]
	if p == null:
		return null
	_release(p, peer)
	Log.info("objets", "Joueur %d pose %s" % [peer, p.prop_id])
	if feel:
		play_feel("poser", peer, p.prop_id, _ground_below(p))
	return p


## Le joueur local lance l'objet du dessus de sa pile (ou son outil) avec cette vitesse.
## `from` : le point de départ vu par le lanceur (sa main, dans la direction où il vise ; l'hôte, lui, reçoit son
## orientation avec un peu de retard). ZERO : l'hôte le calcule.
func request_throw(vel: Vector3, from := Vector3.ZERO) -> void:
	var held := carried_by(multiplayer.get_unique_id())
	var top: Prop = (held["pile"] as Array).back() if not (held["pile"] as Array).is_empty() else held["outil"]
	if top != null:
		last_throw_id = top.prop_id
	if is_multiplayer_authority():
		throw(multiplayer.get_unique_id(), vel, from)
	else:
		_rpc_throw.rpc_id(1, vel, from)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_throw(vel: Vector3, from: Vector3) -> void:
	if is_multiplayer_authority():
		throw(multiplayer.get_remote_sender_id(), vel, from)


## Hôte : le joueur `peer` lance l'objet du dessus de sa pile (ou son outil). La trajectoire est calculée ici seulement.
## La vitesse reçue est plafonnée (un client ne peut pas lancer plus fort que le jeu ne le permet).
func throw(peer: int, vel: Vector3, origin := Vector3.ZERO) -> Prop:
	var held := carried_by(peer)
	var stack: Array[Prop] = held["pile"]
	var p: Prop = stack.back() if not stack.is_empty() else held["outil"]
	if p == null:
		return null
	if PropModels.NO_THROW.has(p.kind):  # Pompon saute des bras et retombe sur ses pattes, à côté (ticket #128)
		vel = vel.normalized() * 1.2 + Vector3.UP
	var v := vel.limit_length(ThrowMath.MAX_SPEED)
	var from := Transform3D(p.global_basis, p.global_position)
	var player := _player(peer)
	if player != null:
		var at := player.carry_transform(p.kind, p.carry_index)
		from = Transform3D(at.basis, at.origin + player.forward() * THROW_AHEAD + Vector3.UP * 0.05)
		# le point de départ du lanceur, s'il est bien près de lui (un client ne lance pas depuis l'autre bout du village)
		if origin != Vector3.ZERO and origin.distance_to(player.global_position + Vector3.UP * 0.5) < 1.5:
			from.origin = origin
	p.launch(from, v, peer)
	last_throw_id = p.prop_id
	Log.info("objets", "Joueur %d lance %s à %.1f m/s" % [peer, p.prop_id, v.length()])
	thrown.emit(peer, p.prop_id)
	play_feel("lancer", peer, p.prop_id, from.origin)
	return p


## Le joueur local : sa pile tombe, vers `lean` (là où elle penchait, x et z du monde).
func request_topple(lean: Vector2) -> void:
	if is_multiplayer_authority():
		topple(multiplayer.get_unique_id(), lean)
	else:
		_rpc_topple.rpc_id(1, lean)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_topple(lean: Vector2) -> void:
	if is_multiplayer_authority():
		topple(multiplayer.get_remote_sender_id(), lean)


## Hôte : la pile du joueur `peer` tombe (ticket #29). Les documents redeviennent des objets physiques et s'éparpillent
## du côté où la pile penchait (l'extérieur du virage) ; ceux du haut partent plus loin. L'outil reste dans la main.
## Renvoie les objets tombés.
func topple(peer: int, lean: Vector2, knocked := false) -> Array[Prop]:
	var stack: Array[Prop] = carried_by(peer)["pile"]
	if stack.is_empty():
		return stack
	var player := _player(peer)
	var away := Vector3(lean.x, 0, lean.y).normalized() if lean.length() > 0.001 else Vector3.FORWARD
	var carry_v := player.move_velocity() if player != null else Vector3.ZERO
	for i in stack.size():
		var p := stack[i]
		var from := Transform3D(p.global_basis, p.global_position)
		if player != null:
			from = player.carry_transform(p.kind, p.carry_index)
		var side := away.cross(Vector3.UP) * sin(i * 2.1) * 0.6  # en éventail, pas toutes au même endroit
		var vel := carry_v * 0.6 + away * (1.0 + 0.25 * i) + side + Vector3.UP * (0.6 + 0.15 * i)
		p.launch(from, vel, 0)  # personne ne l'a lancée : ce n'est pas une passe
	last_topple_ids = []
	for p in stack:
		last_topple_ids.append(p.prop_id)
	Log.info("objets", "La pile du joueur %d tombe : %d document(s)" % [peer, stack.size()])
	play_feel("eparpiller", peer, stack.back().prop_id, stack.back().global_position)
	toppled.emit(peer, stack.size(), knocked)
	return stack


## Le joueur local est renversé (ticket #30) : il lâche tout, vers `direction` (x et z du monde).
func request_scatter(direction: Vector2) -> void:
	if is_multiplayer_authority():
		scatter(multiplayer.get_unique_id(), direction)
	else:
		_rpc_scatter.rpc_id(1, direction)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_scatter(direction: Vector2) -> void:
	if is_multiplayer_authority():
		scatter(multiplayer.get_remote_sender_id(), direction)


## Hôte : le joueur `peer` tombe et lâche tout : sa pile s'éparpille (comme une pile qui tombe), et l'outil lui
## échappe des mains et vole un peu plus loin. Renvoie les objets lâchés.
func scatter(peer: int, direction: Vector2) -> Array[Prop]:
	var tool: Prop = carried_by(peer)["outil"]
	var out: Array[Prop] = topple(peer, direction, true)
	# renversé, on lâche tout bien plus fort qu'une pile qui tombe : les documents volent autour de lui
	var spread := Vector3(direction.x, 0, direction.y).normalized() if direction.length() > 0.001 else Vector3.FORWARD
	for i in out.size():
		var fan := spread.rotated(Vector3.UP, (i - (out.size() - 1) / 2.0) * 0.7)
		out[i].linear_velocity += fan * 2.2 + Vector3.UP * 1.8
	if tool != null:
		var player := _player(peer)
		var from := Transform3D(tool.global_basis, tool.global_position)
		if player != null:
			from = player.carry_transform(tool.kind, -1)
		var away := Vector3(direction.x, 0, direction.y).normalized() if direction.length() > 0.001 else Vector3.FORWARD
		tool.launch(from, away * 2.0 + away.cross(Vector3.UP) * 0.8 + Vector3.UP * 2.2, 0)
		out.append(tool)
	if not out.is_empty():
		last_scatter_ids = []
		for p in out:
			last_scatter_ids.append(p.prop_id)
		Log.info("objets", "Le joueur %d lâche tout : %d objet(s)" % [peer, out.size()])
	return out


## Hôte : un objet lancé qui passe près d'un joueur est attrapé, si ses mains sont libres (bras vides ou une pile) ;
## sinon il lui rebondit dessus (collision normale).
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority() or players_root == null:
		return
	_count_chair_distance(delta)
	for p in all():
		if not p.is_flying():
			continue
		for node in players_root.get_children():
			var player := node as Player
			if player == null or (player.peer_id == p.thrown_by and p.flight_time < SELF_CATCH_DELAY):
				continue
			if catch_reach(p.global_position, player.global_position) and can_catch(player.peer_id):
				_catch(p, player.peer_id)
				break


## Un objet à cette position est-il à portée d'attrape pour un joueur à cette position ?
static func catch_reach(prop_pos: Vector3, player_pos: Vector3) -> bool:
	var dy := prop_pos.y - player_pos.y
	return dy >= CATCH_LOW and dy <= CATCH_HIGH and Vector2(prop_pos.x - player_pos.x, prop_pos.z - player_pos.z).length() <= CATCH_RADIUS


## On attrape si la main droite est libre : bras vides, ou une pile (on la pose dessus). Avec un outil en main : raté.
func can_catch(peer: int) -> bool:
	return carried_by(peer)["outil"] == null


func _catch(p: Prop, peer: int) -> void:
	var thrower := p.thrown_by
	var stack: Array[Prop] = carried_by(peer)["pile"]
	p.thrown_by = 0
	if PropModels.is_hand_tool(p.kind):
		p.hold_by(peer, -1)
	else:
		p.hold_by(peer, stack.back().carry_index + 1 if not stack.is_empty() else 0)
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	Log.info("objets", "Joueur %d attrape %s (lancé par %d)" % [peer, p.prop_id, thrower])
	play_feel("attraper", peer, p.prop_id, p.global_position)
	caught.emit(peer, thrower, p.prop_id)


# ---------------------------------------------------------------- remplir un document (ticket #60)

## Le joueur local remplit une case d'un document qu'il porte (résultat d'un mini-jeu).
func request_fill(id: String, box: String, state: String, value: String) -> void:
	if is_multiplayer_authority():
		fill(multiplayer.get_unique_id(), id, box, state, value)
	else:
		_rpc_fill.rpc_id(1, id, box, state, value)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_fill(id: String, box: String, state: String, value: String) -> void:
	if is_multiplayer_authority():
		fill(multiplayer.get_remote_sender_id(), id, box, state, value)


## Hôte : le joueur remplit la case, s'il porte bien ce document.
func fill(peer: int, id: String, box: String, state: String, value: String) -> bool:
	var doc := find(id)
	if doc == null or not doc.is_document() or doc.carrier != peer:
		return false
	if not may(peer, "maire") and _box_type(doc, box) == "signature" and state == "ok":
		state = "travers"  # seul le maire signe (ticket #92) : les autres imitent sa signature, de travers
		Log.info("documents", "Joueur %d imite la signature du maire" % peer)
	doc.fill_box(box, state, peer, value)
	Log.info("documents", "Joueur %d remplit « %s » de %s : %s (%s)" % [peer, box, id, value.replace("\n", " "), state])
	return true


## Ce joueur a-t-il ce pouvoir exclusif ? (son rôle, ou un rôle qu'il cumule ; sans équipe, par exemple en test : oui)
static func may(peer: int, role_name: String) -> bool:
	var roster := Roster.current()
	if roster == null or roster.member(peer).is_empty():
		return true
	return roster.has_role(peer, role_name)


static func _box_type(doc: Prop, box: String) -> String:
	for c: Dictionary in Documents.get_type(doc.doc_type).get("cases", []):
		if c["id"] == box:
			return str(c["type"])
	return ""


# ---------------------------------------------------------------- chaises à roulettes (ticket #35)

const PADDLE_SPEED := 1.3  ## assis, on se pousse avec les pieds : lentement

var _chair_distance := {}  ## (hôte) chaise -> mètres parcourus avec un passager, pas encore comptés


## La chaise sur laquelle ce joueur est assis (ou null).
func chair_of(peer: int) -> Prop:
	for p in all():
		if p.kind == "chaise" and p.rider == peer:
			return p
	return null


func request_sit(id: String) -> void:
	if is_multiplayer_authority():
		sit(multiplayer.get_unique_id(), id)
	else:
		_rpc_sit.rpc_id(1, id)


func request_stand() -> void:
	if is_multiplayer_authority():
		stand(multiplayer.get_unique_id())
	else:
		_rpc_stand.rpc_id(1)


## Assis : se pousser avec les pieds dans cette direction (x, z du monde).
func request_paddle(direction: Vector2) -> void:
	if is_multiplayer_authority():
		paddle(multiplayer.get_unique_id(), direction)
	else:
		_rpc_paddle.rpc_id(1, direction)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_sit(id: String) -> void:
	if is_multiplayer_authority():
		sit(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_stand() -> void:
	if is_multiplayer_authority():
		stand(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_paddle(direction: Vector2) -> void:
	if is_multiplayer_authority():
		paddle(multiplayer.get_remote_sender_id(), direction)


## Hôte : le joueur s'assoit sur la chaise (libre, à portée). On peut s'asseoir en portant une pile.
func sit(peer: int, id: String) -> bool:
	var chair := find(id)
	if chair == null or chair.kind != "chaise" or chair.rider != 0 or chair_of(peer) != null:
		return false
	var player := _player(peer)
	if player != null:
		if Vector2(chair.global_position.x - player.global_position.x, chair.global_position.z - player.global_position.z).length() \
				> PICK_AHEAD + PICK_REACH + HOST_TOLERANCE:
			return false
		chair.add_collision_exception_with(player)  # la chaise ne bute pas sur son propre passager
	chair.rider = peer
	if not chair.chair_crashed.is_connected(_on_chair_crash):
		chair.chair_crashed.connect(_on_chair_crash)
	Log.info("objets", "Joueur %d s'assoit sur %s" % [peer, id])
	return true


## Hôte : le joueur se lève (il reste où il est, à côté de la chaise).
func stand(peer: int) -> void:
	var chair := chair_of(peer)
	if chair == null:
		return
	chair.rider = 0
	var player := _player(peer)
	if player != null:
		chair.remove_collision_exception_with(player)
	Log.info("objets", "Joueur %d se lève de %s" % [peer, chair.prop_id])


## Hôte : le passager se pousse avec les pieds (on ne va jamais vite tout seul).
func paddle(peer: int, direction: Vector2) -> void:
	var chair := chair_of(peer)
	if chair == null or direction.length() < 0.1:
		return
	var want := Vector3(direction.x, 0, direction.y).normalized() * PADDLE_SPEED
	var v := Vector3(chair.linear_velocity.x, 0, chair.linear_velocity.z)
	if v.dot(want.normalized()) < PADDLE_SPEED:
		chair.apply_central_impulse((want - v) * chair.mass * 0.15)


## Hôte : choc rapide d'une chaise. Un piéton percuté tombe ; contre un mur ou un bureau, le passager est éjecté.
func _on_chair_crash(chair: Prop, hit: Node, speed: float) -> void:
	chair_crash.emit(chair, hit, speed)  # les bêtises en chaîne : ce qu'elle renverse, la secrétaire (ticket #299)
	var dir := Vector3(chair.linear_velocity.x, 0, chair.linear_velocity.z).normalized()
	if hit is Player:
		var victim := hit as Player
		if victim.peer_id != chair.rider:
			_knock(victim, dir)
			Log.info("objets", "%s (%.1f m/s) renverse le joueur %d" % [chair.prop_id, speed, victim.peer_id])
		return
	if not (hit is StaticBody3D or (hit is Prop and (hit as Prop).kind == "chaise")):
		return  # une chemise sur le chemin ne fait pas tomber
	if chair.rider == 0:
		return
	var rider := _player(chair.rider)
	var peer := chair.rider
	stand(peer)
	if rider != null:
		_knock(rider, dir if dir.length() > 0.01 else Vector3.FORWARD)
	chair_fall.emit(peer)
	Log.info("objets", "Le passager de %s est éjecté (%.1f m/s)" % [chair.prop_id, speed])


func _knock(player: Player, direction: Vector3) -> void:
	if player.is_local():
		player.knock_down(direction)
	else:
		player.rpc_knock_down.rpc_id(player.peer_id, direction)
	knocked.emit(player.peer_id)


## Hôte : la distance parcourue en chaise, en mètres entiers (pour les statistiques).
func _count_chair_distance(delta: float) -> void:
	for p in all():
		if p.kind != "chaise" or p.rider == 0:
			continue
		var d: float = float(_chair_distance.get(p, 0.0)) + Vector3(p.linear_velocity.x, 0, p.linear_velocity.z).length() * delta
		if d >= 1.0:
			chair_ride.emit(p.rider, int(d))
			d -= int(d)
		_chair_distance[p] = d


## Hôte : un joueur part, il lâche tout là où il est.
func release_all(peer: int) -> void:
	stand(peer)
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
	# face à un bureau ou une pile : l'objet se pose dessus plutôt que dans le bois ; une table qui commence un peu plus
	# loin (le joueur s'est arrêté un pas trop tôt) : dessus aussi, pas par terre au pied de la table (essai du chapitre,
	# le projet glissait sous la table du conseil, ticket #286)
	var base := player.global_position
	var hit := _surface_below(base + fwd * DROP_AHEAD, p)
	if hit.is_empty() or float(hit["position"].y) - base.y < SURFACE_MIN:
		for more: float in [DROP_REACH_MORE / 3.0, DROP_REACH_MORE * 2.0 / 3.0, DROP_REACH_MORE]:
			var further := _surface_below(base + fwd * (DROP_AHEAD + more), p)
			if not further.is_empty() and float(further["position"].y) - base.y >= SURFACE_MIN \
					and _clear_between(base + Vector3.UP * PICK_HEIGHT, base + fwd * (DROP_AHEAD + more) + Vector3.UP * PICK_HEIGHT, p):
				pos = base + fwd * (DROP_AHEAD + more) + Vector3.UP * DROP_HEIGHT
				hit = further
				break
	if not hit.is_empty():
		pos.y = maxf(pos.y, float(hit["position"].y) + PropModels.size(p.kind).y / 2.0 + 0.01)
	p.release_at(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), pos))


## Rien du décor entre ces deux points (pas de pose à travers un mur).
func _clear_between(a: Vector3, b: Vector3, p: Prop) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b, Prop.LAYER_WORLD)
	query.exclude = [p.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Ce qu'il y a sous ce point, de la hauteur où l'on prend jusqu'au sol (un meuble, une pile, le sol), sauf un joueur.
## `at` : à hauteur des pieds du joueur.
func _surface_below(at: Vector3, p: Prop) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * PICK_HEIGHT, at - Vector3.UP * 0.05,
		Prop.LAYER_WORLD | Prop.LAYER_PROPS)
	query.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return {} if hit.is_empty() or hit["collider"] is Player else hit


# ---------------------------------------------------------------- les retours des gestes (ticket #252)

## Hôte : un geste sur un objet a eu lieu ; son retour (Feel, geste du personnage) se joue chez tout le monde.
## Évènements : « prendre », « poser », « glisser » (`extra` : la boîte aux lettres), « lancer », « attraper »,
## « eparpiller » (une pile qui tombe), « donner », « refuser », « montrer » (un document tendu à un habitant :
## `extra` : l'habitant, Village.all_npcs). `at` : où ça se passe.
## `look` : l'allure de l'objet (« sorte|famille ») quand il n'existe plus chez l'hôte (un document remis et gardé :
## la petite scène le montre passer de main en main, ticket #332).
func play_feel(event: String, peer: int, id: String, at: Vector3, extra := -1, look := "") -> void:
	if not is_inside_tree():
		return
	_rpc_feel.rpc(event, peer, id, at, extra, look)


@rpc("authority", "call_local", "reliable")
func _rpc_feel(event: String, peer: int, id: String, at: Vector3, extra: int, look: String) -> void:
	feel_events.append([event, peer, id])
	if feel_events.size() > 50:
		feel_events.pop_front()
	var who := _player(peer)
	var p := find(id)
	var model: PersonModel = who.model if who != null else null
	if _little_scene(event, model, p, extra, look):  # une petite scène joue le geste, ses sons et sa suite (#332)
		return
	Audio.play({"attraper": "prendre", "eparpiller": "chute", "refuser": "poser", "montrer": "prendre"}.get(event, event), at)  # (#281)
	match event:
		"prendre", "attraper":  # l'objet saute dans les mains
			if p != null:
				Feel.pop(p.model)
			if model != null and event == "prendre":
				model.play_gesture("pencher")
		"poser":  # il se penche ; un peu de poussière quand l'objet touche
			if model != null:
				model.play_gesture("pencher")
			Feel.burst("poussiere", at, Color(0, 0, 0, 0), 0.15)
		"glisser":  # il enfonce la feuille dans la fente ; la boîte fait un petit bond
			if model != null:
				model.play_gesture("enfoncer")
			Feel.burst("papier", at + Vector3.UP * 0.05, Color(0, 0, 0, 0), 0.2)
			var village := get_tree().get_first_node_in_group("village") as Village
			if village != null and extra >= 0 and extra < village.mailbox_models.size():
				var box: Node3D = village.mailbox_models[extra]
				get_tree().create_timer(0.2).timeout.connect(func() -> void: Feel.pop(box, 1.2))
		"lancer":
			if model != null:
				model.play_gesture("lancer")
		"eparpiller":  # la pile tombe : des feuillets volent
			Feel.burst("papier", at)
		"donner", "refuser", "montrer":  # on tend la feuille ; l'habitant est content (cœurs) ou perplexe (« ? »)
			if model != null:
				model.play_gesture("tendre")
			var beside := at + _screen_left() * 0.5 - Vector3.UP * 0.35  # à côté de la tête : la bulle est au-dessus
			if event == "donner":
				Feel.burst("coeurs", beside, Color(0, 0, 0, 0), 0.25)
			elif event == "refuser":
				Feel.burst("questions", beside, Color(0, 0, 0, 0), 0.25)


## Une petite scène (ticket #332) pour ce retour, si elle existe : remettre un document gardé à un habitant (`extra` :
## son index, `look` : l'allure du document), glisser un document dans une boîte aux lettres (`extra` : la boîte).
## Vrai si elle est partie (elle fait alors tout : geste, son, suite).
func _little_scene(event: String, model: PersonModel, p: Prop, extra: int, look: String) -> bool:
	var scenes := LittleScenes.current()
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if scenes == null or model == null or village == null:
		return false
	var kind := p.kind if p != null else look.get_slice("|", 0)
	var family := p.family if p != null else (look.get_slice("|", 1) if look.contains("|") else PropModels.DEFAULT_FAMILY)
	var hide: Node3D = p if p != null else null
	match event:
		"donner":
			if look == "" or extra < 0 or extra >= village.all_npcs.size():
				return false  # (le document reste au joueur : il n'y a rien à faire passer)
			var npc := village.all_npcs[extra]
			return not scenes.play("donner", {"donneur": model, "receveur": npc}, {"kind": kind, "family": family}, {},
				{"cacher": hide}).is_empty()
		"glisser":
			if extra < 0 or extra >= village.mailbox_models.size() or p == null or not p.doc_type in Mail.DISTRIBUTED:
				return false  # (un document qui n'est pas du courrier reste posé sur la boîte : pas de scène)
			var box: Node3D = village.mailbox_models[extra]
			var slot := box.global_transform * MAILBOX_SLOT
			return not scenes.play("glisser", {"posteur": model}, {"kind": kind, "family": family},
				{"fente": Transform3D(Basis.IDENTITY, slot + Vector3(0, 0, 0.04)),
				"dedans": Transform3D(Basis.IDENTITY, slot + Vector3(0, -0.03, -0.14))},
				{"cacher": hide, "boite": box}).is_empty()
	return false


## La gauche de l'écran de cet ordinateur, à plat (la bulle d'un habitant part vers la droite de sa tête).
func _screen_left() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return Vector3.LEFT
	var left := -cam.global_basis.x
	left.y = 0.0
	return left.normalized() if left.length() > 0.01 else Vector3.LEFT


## Le sol (ou le bureau) sous un objet qu'on vient de poser : là où il va toucher.
func _ground_below(p: Prop) -> Vector3:
	var from := p.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, Prop.LAYER_WORLD | Prop.LAYER_PROPS)
	q.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q) if is_inside_tree() else {}
	return hit["position"] if not hit.is_empty() else from - Vector3.UP * DROP_HEIGHT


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
