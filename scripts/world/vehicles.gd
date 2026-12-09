class_name Vehicles
extends Node3D
## Les véhicules conduisibles (ticket #131, fiche 12), nœud « Vehicules » : le vélo, la voiture sans permis et le
## tracteur de l'agent technique (un engin : l'agent seulement, docs/roles-et-mecaniques.md), et la pelleteuse du
## chantier (ticket #175), qui n'apparaît qu'une fois le chantier commencé.
## On monte et on descend au poste (touche d'action). Le conducteur pilote son personnage (il en a l'autorité),
## plus vite, assis ; le véhicule le suit sur tous les ordinateurs. Foncer dans quelqu'un le renverse (bousculade).
## L'hôte fait autorité sur qui conduit quoi et sur l'endroit où chaque véhicule est garé.

const REACH := 1.6
const DEFS := {
	"velo": {"nom": "le vélo", "monter": "Monter sur le vélo", "vitesse": 6.2, "assise": 0.12,
		"position": Vector3(-1.2, 0, 13.6), "angle": 1.57, "taille": 0.6, "selle": Vector3(0, 0.81, -0.19)},
	"voiturette": {"nom": "la voiture sans permis", "monter": "Conduire la voiture sans permis", "vitesse": 7.0,
		"assise": 0.02, "position": Vector3(21.2, 0, 4.9), "angle": -1.57, "taille": 1.0, "selle": Vector3(0, 0.78, -0.4)},
	"tracteur": {"nom": "le tracteur", "monter": "Conduire le tracteur", "vitesse": 5.0, "assise": 0.4,
		"role": "agent", "position": Vector3(9.2, 0, -3.6), "angle": 1.57, "taille": 1.2, "selle": Vector3(0, 1.0, 0)},
	"pelleteuse": {"nom": "la pelleteuse", "monter": "Conduire la pelleteuse", "vitesse": 3.2, "assise": 0.45,
		"role": "agent", "position": Vector3(11.4, 0, 1.0), "angle": PI, "taille": 1.3, "chantier": true,
		"selle": Vector3(0, 1.0, 0)},  ## arrive avec le chantier (#175)
	"rouleau": {"nom": "le rouleau", "monter": "Conduire le rouleau", "vitesse": 2.6, "assise": 0.6,
		"role": "agent", "position": Vector3(12.9, 0, 1.0), "angle": PI, "taille": 1.0, "chantier": true,
		"selle": Vector3(0, 1.0, 0)},  ## l'enrobé (#176)
}

## État synchronisé (écrit par l'hôte) : identifiant -> {conducteur (0 : garé), position, angle}.
var state := {}
var _models := {}


func _init() -> void:
	name = "Vehicules"
	for id: String in DEFS:
		state[id] = {"conducteur": 0, "position": DEFS[id]["position"], "angle": DEFS[id]["angle"]}
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:state")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.2
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("station")
	add_to_group("vehicules")
	add_to_group("bug_state")
	for id: String in DEFS:
		var m := build_model(id)
		m.name = id.capitalize()
		var seat := Marker3D.new()  # le point d'accroche : la pastille « Monter » se pose au-dessus (#369)
		seat.name = "Selle"
		seat.position = DEFS[id]["selle"]
		m.add_child(seat)
		add_child(m)
		_models[id] = m


static func current() -> Vehicles:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("vehicules") as Vehicles if tree != null else null


## Le véhicule que conduit ce joueur, ou "".
func driven_by(peer: int) -> String:
	for id: String in state:
		if int(state[id]["conducteur"]) == peer:
			return id
	return ""


## La vitesse du conducteur (m/s), 0 s'il est à pied.
func speed_of(peer: int) -> float:
	var id := driven_by(peer)
	return float(DEFS[id]["vitesse"]) if id != "" else 0.0


## La hauteur de l'assise (le personnage assis est remonté d'autant).
func seat_lift(peer: int) -> float:
	var id := driven_by(peer)
	return float(DEFS[id]["assise"]) if id != "" else 0.0


## Sur tous les ordinateurs : chaque véhicule suit son conducteur, ou reste garé.
func _process(_delta: float) -> void:
	for id: String in state:
		var m: Node3D = _models.get(id, null)
		if m == null:
			continue
		m.visible = available(id)
		var driver := _player(int(state[id]["conducteur"]))
		if driver != null:
			m.global_position = driver.global_position
			m.rotation.y = driver.model.rotation.y
		else:
			m.global_position = state[id]["position"]
			m.rotation.y = float(state[id]["angle"])


func _player(peer: int) -> Player:
	if peer == 0:
		return null
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Player).peer_id == peer:
			return p
	return null


# ---------------------------------------------------------------- station

func prompt_for(player: Player) -> Dictionary:
	var mine := driven_by(player.peer_id)
	if mine != "":
		return {"texte": "Descendre " + de_nom(str(DEFS[mine]["nom"])), "action": "descendre"}
	var id := nearest_free(player.global_position)
	if id == "":
		return {}
	return {"texte": str(DEFS[id]["monter"]), "action": "monter:" + id, "ancre": (_models[id] as Node3D).get_node("Selle"),
		"taille": float(DEFS[id]["taille"])}  # la pastille sur le véhicule (#364)


## Le véhicule est-il là ? (La pelleteuse arrive avec le chantier.)
func available(id: String) -> bool:
	if not DEFS[id].get("chantier", false):
		return true
	var c := Chantier.current()
	return c != null and c.started()


## Le centre de la selle (le point d'accroche déclaré dans DEFS, #369) d'un véhicule garé là, tourné ainsi.
static func seat_at(id: String, at: Vector3, angle: float) -> Vector3:
	return at + Basis(Vector3.UP, angle) * (DEFS[id]["selle"] as Vector3)


## Le véhicule garé le plus proche, à portée de sa selle (pur sur l'état), ou "".
func nearest_free(at: Vector3) -> String:
	var best := ""
	var best_d := REACH
	for id: String in state:
		if int(state[id]["conducteur"]) != 0 or not available(id):
			continue
		var p := seat_at(id, state[id]["position"], float(state[id]["angle"]))
		var d := Vector2(at.x - p.x, at.z - p.z).length()
		if d <= best_d:
			best = id
			best_d = d
	return best


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : monter (« monter:velo ») ou descendre. Renvoie true si c'est fait.
func act(peer: int, action: String) -> bool:
	var copy := state.duplicate(true)
	if action.begins_with("descendre"):  # « descendre:rouleau » : seulement s'il conduit encore celui-là (réseau)
		var id := driven_by(peer)
		if id == "" or (action.contains(":") and action.get_slice(":", 1) != id):
			return false
		var p := _player(peer)
		copy[id] = {"conducteur": 0, "position": p.global_position if p != null else state[id]["position"],
			"angle": p.model.rotation.y if p != null else state[id]["angle"]}
		state = copy
		Log.info("vehicules", "Joueur %d descend : %s" % [peer, DEFS[id]["nom"]])
		return true
	var want := action.trim_prefix("monter:")
	if not DEFS.has(want) or int(state[want]["conducteur"]) != 0 or driven_by(peer) != "" or not available(want):
		return false
	if DEFS[want].has("role") and not Props.may(peer, str(DEFS[want]["role"])):
		var p := _player(peer)
		if p != null:
			var n := str(DEFS[want]["nom"])
			Dialogue.say(p, "%s, c'est un engin : c'est l'agent technique qui conduit." % (n.left(1).to_upper() + n.substr(1)))
		Log.info("vehicules", "Joueur %d : %s, c'est pour l'agent" % [peer, DEFS[want]["nom"]])
		return false
	copy[want]["conducteur"] = peer
	state = copy
	Log.info("vehicules", "Joueur %d prend %s" % [peer, DEFS[want]["nom"]])
	return true


## Hôte : les engins du chantier que personne ne conduit retournent à leur place (sauf `except`, celui de la phase).
func park_idle(except := "") -> void:
	var copy := state.duplicate(true)
	var moved := false
	for id: String in DEFS:
		if not DEFS[id].get("chantier", false) or id == except or int(copy[id]["conducteur"]) != 0:
			continue
		if (copy[id]["position"] as Vector3).distance_to(DEFS[id]["position"]) < 0.5:
			continue
		copy[id] = {"conducteur": 0, "position": DEFS[id]["position"], "angle": DEFS[id]["angle"]}
		moved = true
		Log.info("vehicules", "%s retourne à sa place" % str(DEFS[id]["nom"]))
	if moved:
		state = copy


## « du tracteur », « de la pelleteuse », « du vélo » (et pas « de le »).
static func de_nom(nom: String) -> String:
	if nom.begins_with("le "):
		return "du " + nom.substr(3)
	if nom.begins_with("les "):
		return "des " + nom.substr(4)
	return "de " + nom


func bug_state() -> Dictionary:
	return {"vehicules": state}


# ---------------------------------------------------------------- modèles (VehicleStyle, visuel B)

static func build_model(id: String) -> Node3D:
	var root := Node3D.new()
	match id:  # visuel B (ticket #154) : l'avant vers +z (le sens du conducteur)
		"velo":
			VehicleStyle.bike(root)
		"voiturette":
			VehicleStyle.microcar(root)
		"tracteur":
			var t := Node3D.new()
			t.rotation.y = -PI / 2.0  # le tracteur est dessiné l'avant vers +x
			t.position.z = 0.7  # le siège sous le conducteur (VehicleStyle.tractor : 0,75 m derrière le centre du capot)
			root.add_child(t)
			VehicleStyle.tractor(t, Color("6aa36f"))
		"pelleteuse":
			var e := Node3D.new()
			e.position.z = 0.1  # le siège sous le conducteur (la cabine est 10 cm derrière le centre)
			root.add_child(e)
			VehicleStyle.excavator(e, Palette.YELLOW)
		"rouleau":
			var r := Node3D.new()
			r.position.z = 0.4  # le siège sous le conducteur
			root.add_child(r)
			VehicleStyle.roller(r, Palette.YELLOW)
	return root
