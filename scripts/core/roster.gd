class_name Roster
extends Node
## L'équipe (ticket #90), nœud « Equipe » : pour chaque joueur, son rôle, son prénom et son apparence (couleur de
## vêtements, coiffure), et s'il est prêt. Choisis dans le lobby (scripts/ui/lobby.gd) avant la partie.
## Fiche 01 : « Les personnages sont personnalisables (apparence, prénom) ; leurs rôles ne changent pas. »
##
## L'hôte fait autorité : un joueur demande un changement (`request`), l'hôte vérifie (deux joueurs ne prennent pas le
## même rôle) et l'écrit dans `members`, synchronisé. `started` : l'hôte a lancé la partie.

signal changed

const ROLES := ["maire", "adjoint", "secretaire", "agent"]
## L'ordre dans lequel les joueurs qui arrivent reçoivent un rôle : à 2, maire et secrétaire (chacun cumulera son
## partenaire), à 3, plus l'agent, à 4, plus l'adjoint (docs/roles-et-mecaniques.md, « Selon le nombre de joueurs »).
const ARRIVAL_ORDER := ["maire", "secretaire", "agent", "adjoint"]
const PARTNERS := {"maire": "adjoint", "adjoint": "maire", "secretaire": "agent", "agent": "secretaire"}  ## qui cumule quoi
const ROLE_NAMES := {"maire": "Futur maire", "adjoint": "Futur adjoint(e)", "secretaire": "Secrétaire générale",
	"agent": "Agent technique"}
const DEFAULT_NAMES := ["Dominique", "Camille", "Claude", "Sacha"]  ## prénoms proposés selon la place
const COLORS := ["", "2f3a5c", "c8372d", "3f8a4f", "d9a441", "9b6fa8", "5b6b7a"]  ## "" : la tenue du rôle
const NAME_MAX := 14
const MODES := {"libre": "Partie libre", "une_heure": "Partie d'une heure"}  ## ticket #135

## État synchronisé (écrit par l'hôte).
var members := {}  ## identifiant réseau (texte) -> {role, prenom, couleur, coiffure, pret}
var started := false
## Le mode de partie (ticket #135, décision de l'auteur) : « libre » (par défaut) ou « une_heure ». Choisi par l'hôte.
var mode := "libre":
	set(v):
		if v != mode and MODES.has(v):
			mode = v
			changed.emit()


func _init() -> void:
	name = "Equipe"
	var cfg := SceneReplicationConfig.new()
	for prop in [":members", ":started", ":mode"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_interval = 0.5  # (« toujours », lentement : un joueur qui arrive tard la reçoit aussi)
	sync.replication_config = cfg
	sync.synchronized.connect(func() -> void: changed.emit())
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("equipe")
	add_to_group("bug_state")


static func current() -> Roster:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("equipe") as Roster if tree != null else null


func member(peer: int) -> Dictionary:
	return members.get(str(peer), {})


## Le premier rôle libre (pur), ou "" si les quatre sont pris.
static func free_role(taken: Array) -> String:
	for r: String in ARRIVAL_ORDER:
		if not taken.has(r):
			return r
	return ""


func taken_roles(except_peer := 0) -> Array:
	var out := []
	for k: String in members:
		if int(k) != except_peer:
			out.append(members[k]["role"])
	return out


## Hôte : un joueur arrive (place 0 à 3) : un rôle libre et un prénom proposé.
func add_member(peer: int, slot: int) -> void:
	if members.has(str(peer)):
		return
	var copy := members.duplicate(true)
	copy[str(peer)] = {"role": free_role(taken_roles()), "prenom": DEFAULT_NAMES[slot % DEFAULT_NAMES.size()],
		"couleur": 0, "coiffure": -1, "pret": false, "place": slot}
	members = copy
	if started:  # arrivé en cours de partie : il prend un rôle libre, les autres cumulent un peu moins
		_redistribute()
	changed.emit()


func remove_member(peer: int) -> void:
	if not members.has(str(peer)):
		return
	var copy := members.duplicate(true)
	copy.erase(str(peer))
	members = copy
	if started and not members.is_empty():  # parti en cours de partie : ses rôles sont repris
		_redistribute()
	changed.emit()


## Le joueur local demande un changement : « role », « prenom », « couleur », « coiffure » ou « pret ».
func request(field: String, value: Variant) -> void:
	if is_multiplayer_authority():
		apply(multiplayer.get_unique_id(), field, value)
	else:
		_rpc_request.rpc_id(1, field, value)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(field: String, value: Variant) -> void:
	if is_multiplayer_authority():
		apply(multiplayer.get_remote_sender_id(), field, value)


## Hôte : applique le changement s'il est permis. Renvoie false sinon (rôle déjà pris, partie lancée…).
func apply(peer: int, field: String, value: Variant) -> bool:
	if not members.has(str(peer)) or (started and field in ["role", "pret"]):
		return false  # une fois la partie lancée, les rôles ne changent plus (fiche 01) ; le reste, si
	var m: Dictionary = (members[str(peer)] as Dictionary).duplicate()
	match field:
		"role":
			if not ROLES.has(str(value)) or taken_roles(peer).has(str(value)):
				return false  # deux joueurs ne prennent pas le même rôle
			m["role"] = str(value)
		"prenom":
			var n := str(value).strip_edges().left(NAME_MAX)
			if n == "":
				return false
			m["prenom"] = n
		"couleur":
			m["couleur"] = posmod(int(value), COLORS.size())
		"coiffure":
			m["coiffure"] = posmod(int(value) + 1, PersonModel.HAIR_STYLES.size() + 1) - 1  # -1 : celle du rôle
		"pret":
			m["pret"] = bool(value)
		_:
			return false
	var copy := members.duplicate(true)
	copy[str(peer)] = m
	members = copy
	changed.emit()
	return true


## Les rôles que personne n'a choisis vont à ceux qui les cumulent (voir `distribute`).
func _redistribute() -> void:
	var main := {}
	var order := members.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return int(members[a].get("place", 0)) < int(members[b].get("place", 0)))
	for k: String in order:
		main[k] = members[k]["role"]
	var roles := distribute(main, order)
	var copy := members.duplicate(true)
	for k: String in copy:
		copy[k]["roles"] = roles[k]
	members = copy


## Le rôle suivant libre pour ce joueur (pour le bouton ▶ du lobby), ou son rôle actuel.
func next_free_role(peer: int, step := 1) -> String:
	var current := str(member(peer).get("role", ""))
	var taken := taken_roles(peer)
	var i := ROLES.find(current)
	for k in range(1, ROLES.size() + 1):
		var r: String = ROLES[posmod(i + k * step, ROLES.size())]
		if not taken.has(r):
			return r
	return current


## La partie peut-elle commencer ? Chacun a un rôle, et ils sont tous différents.
func can_start() -> bool:
	var seen := []
	for k: String in members:
		var r := str(members[k]["role"])
		if r == "" or seen.has(r):
			return false
		seen.append(r)
	return not members.is_empty()


## La répartition des rôles (pure) : chaque joueur garde son rôle choisi ; un rôle que personne n'a va au joueur qui a
## son rôle « partenaire » (maire ↔ adjoint, secrétaire ↔ agent), sinon au premier joueur. Comme dans
## docs/roles-et-mecaniques.md : à 3, maire + adjoint ; à 2, maire + adjoint et secrétaire + agent ; à 1, tout.
## `main` : {joueur: rôle choisi}, `order` : les joueurs par place. Renvoie {joueur: [rôles]}.
static func distribute(main: Dictionary, order: Array) -> Dictionary:
	var out := {}
	for k: Variant in order:
		out[k] = [main[k]]
	for r: String in ROLES:
		if main.values().has(r):
			continue
		var holder: Variant = order[0]
		for k: Variant in order:
			if main[k] == PARTNERS[r]:
				holder = k
		(out[holder] as Array).append(r)
	return out


## Les rôles d'un joueur (son rôle choisi et ceux qu'il cumule).
func roles_of(peer: int) -> Array:
	var m := member(peer)
	return m.get("roles", [m["role"]] if m.has("role") else [])


func has_role(peer: int, role_name: String) -> bool:
	return roles_of(peer).has(role_name)


## Hôte : la partie commence ; les rôles que personne n'a pris sont répartis.
func start() -> bool:
	if not can_start():
		return false
	_redistribute()
	started = true
	changed.emit()
	Log.info("equipe", "La partie commence : %s" % describe())
	return true


## Une ligne lisible et stable (tests, F3) : « J1 maire Dominique, J2 adjoint Camille ».
func describe() -> String:
	var rows := []
	for k: String in members:
		var m: Dictionary = members[k]
		rows.append("J%d %s %s" % [int(m.get("place", 0)) + 1, "+".join(m.get("roles", [m["role"]])), m["prenom"]])
	rows.sort()
	return ", ".join(rows)


## La signature d'un joueur sur un document : son prénom (sinon `fallback`).
func signature_for(peer: int, fallback: String) -> String:
	var m := member(peer)
	return str(m["prenom"]) if not m.is_empty() else fallback


func bug_state() -> Dictionary:
	return {"equipe": describe(), "lancee": started}
