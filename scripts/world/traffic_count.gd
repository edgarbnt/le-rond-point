class_name TrafficCount
extends Node3D
## Le trafic au carrefour et son comptage (ticket #106, fiche 02 étape 1). Nœud « Comptage ».
##   - Un tracteur traverse la RD 12 régulièrement. Sa position se calcule à partir de l'heure de la partie
##     (synchronisée) : il est au même endroit sur tous les ordinateurs, sans rien envoyer de plus.
##   - Le tuyau compteur (objet), posé en travers de la RD 12 par l'agent : il se décroche au premier tracteur
##     (événement « tuyau_decroche »).
##   - Le clicker, sur la chaise pliante au bord du carrefour (agent, exclusif) : on compte jusqu'au tracteur suivant,
##     et la feuille « Comptage du trafic » (« 1 tracteur toutes les 4 minutes ») arrive dans les mains.
##   - La secrétaire générale imprime le plan de situation depuis le cadastre, à l'ordinateur (exclusif).

const PERIOD := 20.0  ## secondes de jeu entre deux tracteurs
const CROSSING := 9.0  ## secondes pour traverser
const ROAD_Z := 2.4  ## voie de la RD 12 où roule le tracteur (côté place)
const X_FROM := -16.0
const X_TO := 18.0
const FOLDING_CHAIR := Vector3(9.4, 0, 1.6)  ## la chaise pliante, au bord du carrefour
const RESULT := "1 tracteur toutes les 4 minutes"
const REACH := 1.3

var tractor: Node3D
var _hose_done := {}  ## (hôte) tuyaux déjà décrochés
var _clicking := {}  ## (hôte) joueur -> le tracteur suivant qu'il attend (numéro)
var _last_pass := -1


func _init() -> void:
	name = "Comptage"


func _ready() -> void:
	add_to_group("station")
	add_to_group("comptage")
	tractor = Node3D.new()
	tractor.name = "Tracteur"
	tractor.scale = Vector3.ONE * Cinematic.VEHICLE_SCALE
	add_child(tractor)
	_box(Vector3(1.1, 0.6, 0.8), Vector3(0, 0.75, 0), Color("6aa36f"), tractor)
	_box(Vector3(0.6, 0.6, 0.7), Vector3(-0.3, 1.35, 0), Color("cfe3f2"), tractor)
	for z: float in [-0.45, 0.45]:
		_box(Vector3(0.8, 0.8, 0.2), Vector3(-0.35, 0.4, z), Color("2a2118"), tractor)
		_box(Vector3(0.45, 0.45, 0.16), Vector3(0.45, 0.23, z), Color("2a2118"), tractor)
	var chair := Node3D.new()  # la chaise pliante
	chair.position = FOLDING_CHAIR
	add_child(chair)
	_box(Vector3(0.4, 0.04, 0.38), Vector3(0, 0.42, 0), Palette.BLUE, chair)
	_box(Vector3(0.4, 0.4, 0.04), Vector3(0, 0.64, -0.18), Palette.BLUE, chair)
	for x: float in [-0.18, 0.18]:
		_box(Vector3(0.03, 0.45, 0.03), Vector3(x, 0.21, 0), Palette.METAL, chair)


static func current() -> TrafficCount:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("comptage") as TrafficCount if tree != null else null


## Le temps de la partie, en secondes de jeu (pur, à partir de l'heure synchronisée).
static func game_seconds(hour: float, seconds_per_hour: float) -> float:
	return hour * seconds_per_hour


## Où est le tracteur (pur) : {x, passage (numéro du tracteur), visible}.
static func tractor_at(t: float) -> Dictionary:
	var n := floori(t / PERIOD)
	var k := (t - n * PERIOD) / CROSSING
	return {"x": lerpf(X_FROM, X_TO, clampf(k, 0.0, 1.0)), "passage": n, "visible": k <= 1.0}


func _process(_delta: float) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var days := Days.current()
	if state == null:
		return
	var t := game_seconds(state.hour, days.seconds_per_hour if days != null else 35.0)
	var at := tractor_at(t)
	tractor.visible = at["visible"]
	tractor.position = Vector3(at["x"], 0, ROAD_Z)
	if not is_multiplayer_authority() or not at["visible"]:
		return
	_watch_hoses(float(at["x"]))
	if int(at["passage"]) != _last_pass and float(at["x"]) > FOLDING_CHAIR.x:  # le tracteur passe devant la chaise
		_last_pass = int(at["passage"])
		_finish_counts(_last_pass)


## Hôte : un tuyau posé en travers de la RD 12 se décroche quand le tracteur roule dessus.
func _watch_hoses(x: float) -> void:
	var props := Props.current()
	if props == null:
		return
	for p in props.all():
		if p.kind != "tuyau" or p.is_carried() or _hose_done.has(p.prop_id) or not across_road(p):
			continue
		if absf(p.global_position.x - x) < 0.6:
			_hose_done[p.prop_id] = true
			p.apply_central_impulse(Vector3(2.0, 1.5, 0.6) * p.mass)  # arraché par la roue
			Log.info("comptage", "Le tuyau compteur se décroche au premier tracteur")
			var quests := QuestEngine.current()
			if quests != null and Props.may(p.last_carrier, "agent"):
				quests.notify("tuyau_decroche", p.last_carrier)


## Le tuyau est-il posé en travers de la RD 12 ? (sur la chaussée, et perpendiculaire à elle)
static func across_road(p: Node3D) -> bool:
	var z := p.global_position.z
	return z > Village.ROAD_Z - Village.ROAD_W / 2.0 - 0.2 and z < Village.ROAD_Z + Village.ROAD_W / 2.0 + 0.2 and absf(p.global_basis.z.normalized().z) > 0.7 and p.global_position.y < 0.5


## Station : le clicker sur la chaise pliante (l'agent), l'impression du plan à l'ordinateur (la secrétaire).
func prompt_for(player: Player) -> Dictionary:
	var pos := player.global_position
	if pos.distance_to(FOLDING_CHAIR) < REACH:
		if _clicking.has(player.peer_id):
			return {}
		return {"texte": "Compter au clicker", "action": "clicker"}
	if Vector2(pos.x - Mail.PLATFORM.x, pos.z - Mail.PLATFORM.z).length() < REACH:
		return {"texte": "Imprimer le plan de situation", "action": "imprimer"}
	return {}


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : commencer à compter (jusqu'au prochain tracteur), ou imprimer le plan.
func act(peer: int, action: String) -> void:
	var props := Props.current()
	match action:
		"clicker":
			if not Props.may(peer, "agent"):
				Log.info("comptage", "Joueur %d : le clicker, c'est le travail de l'agent" % peer)
				return
			_clicking[peer] = true
			Log.info("comptage", "Joueur %d compte au clicker" % peer)
		"imprimer":
			if props == null:
				return
			if not Props.may(peer, "secretaire"):
				var mail := Mail.current()
				if mail != null:
					mail._platform_says("Identifiant ou mot de passe incorrect. Veuillez contacter votre secrétaire générale.")
				return
			var doc := props.spawn_document("plan_situation", Mail.PLATFORM + Vector3(0.2, 0.15, 0.3), {}, "orange")
			if doc != null:
				props.pick(peer, doc.prop_id, false)
			Log.info("comptage", "Plan de situation imprimé (cadastre) par le joueur %d" % peer)


## Hôte : le tracteur est passé devant la chaise : ceux qui comptaient ont leur résultat.
func _finish_counts(_passage: int) -> void:
	var props := Props.current()
	for peer: int in _clicking.keys():
		_clicking.erase(peer)
		if props == null:
			continue
		var player := props._player(peer)
		var at := player.global_position + Vector3.UP * 0.4 if player != null else FOLDING_CHAIR + Vector3.UP * 0.5
		var doc := props.spawn_document("comptage_trafic", at, {"resultat": RESULT}, "orange")
		if doc != null:
			props.pick(peer, doc.prop_id, false)
		if player != null:
			Dialogue.say_line(player, "agent_comptage")
		Log.info("comptage", "Comptage fini (joueur %d) : %s" % [peer, RESULT])


func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	parent.add_child(m)
