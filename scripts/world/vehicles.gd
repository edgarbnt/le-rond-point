class_name Vehicles
extends Node3D
## Les véhicules conduisibles (ticket #131, fiche 12), nœud « Vehicules » : le vélo, la voiture sans permis et le
## tracteur de l'agent technique (un engin : l'agent seulement, docs/roles-et-mecaniques.md).
## On monte et on descend au poste (touche d'action). Le conducteur pilote son personnage (il en a l'autorité),
## plus vite, assis ; le véhicule le suit sur tous les ordinateurs. Foncer dans quelqu'un le renverse (bousculade).
## L'hôte fait autorité sur qui conduit quoi et sur l'endroit où chaque véhicule est garé.

const REACH := 1.6
const DEFS := {
	"velo": {"nom": "le vélo", "monter": "Monter sur le vélo", "vitesse": 6.2, "assise": 0.12,
		"position": Vector3(-1.2, 0, 13.6), "angle": 1.57},
	"voiturette": {"nom": "la voiture sans permis", "monter": "Conduire la voiture sans permis", "vitesse": 7.0,
		"assise": 0.02, "position": Vector3(21.2, 0, 4.9), "angle": -1.57},
	"tracteur": {"nom": "le tracteur", "monter": "Conduire le tracteur", "vitesse": 5.0, "assise": 0.5,
		"role": "agent", "position": Vector3(9.2, 0, -3.6), "angle": 1.57},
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
		return {"texte": "Descendre de %s" % DEFS[mine]["nom"], "action": "descendre"}
	var id := nearest_free(player.global_position)
	if id == "":
		return {}
	return {"texte": str(DEFS[id]["monter"]), "action": "monter:" + id}


## Le véhicule garé le plus proche, à portée (pur sur l'état), ou "".
func nearest_free(at: Vector3) -> String:
	var best := ""
	var best_d := REACH
	for id: String in state:
		if int(state[id]["conducteur"]) != 0:
			continue
		var p: Vector3 = state[id]["position"]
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
	if action == "descendre":
		var id := driven_by(peer)
		if id == "":
			return false
		var p := _player(peer)
		copy[id] = {"conducteur": 0, "position": p.global_position if p != null else state[id]["position"],
			"angle": p.model.rotation.y if p != null else state[id]["angle"]}
		state = copy
		Log.info("vehicules", "Joueur %d descend de %s" % [peer, DEFS[id]["nom"]])
		return true
	var want := action.trim_prefix("monter:")
	if not DEFS.has(want) or int(state[want]["conducteur"]) != 0 or driven_by(peer) != "":
		return false
	if DEFS[want].has("role") and not Props.may(peer, str(DEFS[want]["role"])):
		var p := _player(peer)
		if p != null:
			Dialogue.say(p, "Le tracteur, c'est un engin : c'est l'agent technique qui conduit.")
		Log.info("vehicules", "Joueur %d : %s, c'est pour l'agent" % [peer, DEFS[want]["nom"]])
		return false
	copy[want]["conducteur"] = peer
	state = copy
	Log.info("vehicules", "Joueur %d prend %s" % [peer, DEFS[want]["nom"]])
	return true


func bug_state() -> Dictionary:
	return {"vehicules": state}


# ---------------------------------------------------------------- modèles (cubes peints)

static func build_model(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"velo":
			for z: float in [-0.5, 0.5]:  # les roues
				var w := _cyl(root, 0.3, 0.06, Vector3(0, 0.3, z), Palette.INK)
				w.rotation.z = PI / 2.0
			_box(root, Vector3(0.05, 0.05, 0.9), Vector3(0, 0.5, 0), Palette.RED)  # le cadre
			_box(root, Vector3(0.05, 0.4, 0.05), Vector3(0, 0.55, -0.05), Palette.RED)
			_box(root, Vector3(0.16, 0.05, 0.24), Vector3(0, 0.74, -0.08), Palette.INK)  # la selle
			_box(root, Vector3(0.5, 0.04, 0.04), Vector3(0, 0.9, 0.45), Palette.METAL)  # le guidon
			_box(root, Vector3(0.04, 0.4, 0.04), Vector3(0, 0.7, 0.45), Palette.METAL)
			_box(root, Vector3(0.28, 0.12, 0.2), Vector3(0, 0.75, 0.6), Palette.WOOD)  # le panier
		"voiturette":
			_box(root, Vector3(1.4, 0.55, 2.0), Vector3(0, 0.45, 0), Palette.YELLOW)  # la caisse
			_box(root, Vector3(1.3, 0.06, 0.9), Vector3(0, 1.55, -0.15), Palette.YELLOW)  # le toit
			for x: float in [-0.62, 0.62]:
				for z: float in [-0.55, 0.3]:
					_box(root, Vector3(0.06, 0.85, 0.06), Vector3(x, 1.12, z), Palette.YELLOW.darkened(0.2))
			_box(root, Vector3(1.2, 0.5, 0.04), Vector3(0, 1.0, 0.34), Color("cfe3f2"))  # le pare-brise
			for x: float in [-0.68, 0.68]:
				for z: float in [-0.7, 0.7]:
					var w := _cyl(root, 0.22, 0.14, Vector3(x, 0.22, z), Palette.INK)
					w.rotation.z = PI / 2.0
		"tracteur":
			_box(root, Vector3(1.0, 0.7, 1.8), Vector3(0, 0.75, 0.35), Color("6aa36f"))  # le capot
			_box(root, Vector3(0.5, 0.08, 0.5), Vector3(0, 1.0, -0.45), Palette.INK)  # le siège
			_box(root, Vector3(0.08, 0.6, 0.08), Vector3(0, 1.25, 0.25), Palette.INK)  # le volant
			_box(root, Vector3(0.1, 0.5, 0.1), Vector3(0.3, 1.35, 0.9), Palette.METAL)  # le pot d'échappement
			for x: float in [-0.62, 0.62]:
				var big := _cyl(root, 0.62, 0.3, Vector3(x, 0.62, -0.45), Palette.INK)
				big.rotation.z = PI / 2.0
				var small := _cyl(root, 0.32, 0.2, Vector3(x, 0.32, 0.95), Palette.INK)
				small.rotation.z = PI / 2.0
	return root


static func _box(root: Node3D, s: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	root.add_child(m)


static func _cyl(root: Node3D, r: float, h: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 10
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	root.add_child(m)
	return m
