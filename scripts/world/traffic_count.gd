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
const TRACTOR_LANE := Vector2(0.95, 1.5)  ## la même, pour TrafficClock (x : largeur, y : longueur)
const TRACTOR_HALF := Vector2(1.5, 0.95)  ## demi-emprise du tracteur au sol (x : longueur, y : largeur), à l'échelle

var tractor: Node3D
var _hose_done := {}  ## (hôte) tuyaux déjà décrochés
var _clicking := {}  ## (hôte) joueur -> le tracteur suivant qu'il attend (numéro)
var _last_pass := -1


var lane: TrafficClock  ## l'horloge du tracteur : il freine devant quelqu'un (ticket #386)


func _init() -> void:
	name = "Comptage"
	lane = TrafficClock.new()
	add_child(lane)
	lane.blocked.connect(func(_v: int) -> void: _honk())


func _ready() -> void:
	add_to_group("station")
	add_to_group("comptage")
	add_to_group(NavGrid.GROUP_MOBILE)  # le tracteur, quand il est là : la grille des chemins le contourne
	tractor = Node3D.new()
	tractor.name = "Tracteur"
	tractor.scale = Vector3.ONE * CutsceneCast.VEHICLE_SCALE
	add_child(tractor)
	VehicleStyle.tractor(tractor, Color("6aa36f"))  # visuel B (ticket #154)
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


## Le tracteur sous la forme des poses de voie (pur) : [{voiture (numéro du passage), pos}] quand il est en vue.
static func tractor_poses(t: float) -> Array:
	var at := tractor_at(t)
	return [{"voiture": int(at["passage"]), "pos": Vector3(float(at["x"]), 0, ROAD_Z)}] if at["visible"] else []


## Où est le tracteur (pur) : {x, passage (numéro du tracteur), visible}.
static func tractor_at(t: float) -> Dictionary:
	var n := floori(t / PERIOD)
	var k := (t - n * PERIOD) / CROSSING
	return {"x": lerpf(X_FROM, X_TO, clampf(k, 0.0, 1.0)), "passage": n, "visible": k <= 1.0}


func _process(_delta: float) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state == null:
		return
	lane.advance(game_seconds(state.hour, Days.current_hour_seconds()), tractor_poses, TRACTOR_LANE)
	var at := tractor_at(lane.clock)
	tractor.visible = at["visible"]
	tractor.position = Vector3(at["x"], 0, ROAD_Z)
	if at["visible"]:
		_push_local_player(float(at["x"]))
	if not is_multiplayer_authority() or not at["visible"]:
		return
	_watch_hoses(float(at["x"]))
	if int(at["passage"]) != _last_pass and float(at["x"]) > FOLDING_CHAIR.x:  # le tracteur passe devant la chaise
		_last_pass = int(at["passage"])
		_finish_counts(_last_pass)


## L'emprise du tracteur pour la grille des chemins (NavGrid.GROUP_MOBILE), comme les voitures du carrefour.
func nav_footprints() -> Array:
	if tractor == null or not tractor.visible:
		return []
	return [[Transform3D(Basis.IDENTITY, Vector3(tractor.position.x, 0.6, ROAD_Z)),
		Vector3((TRACTOR_HALF.x + 0.25) * 2.0, 1.2, (TRACTOR_HALF.y + 0.25) * 2.0)]]


## Le tracteur freine devant quelqu'un (TrafficClock, ticket #386). Arrêté, c'est un obstacle : le joueur qui marche
## dedans est écarté, sans tomber (comme contre une voiture arrêtée) ; en marche, un joueur qui se jette contre lui est
## renversé sur le bas-côté, avec un coup de klaxon, au lieu d'être traversé (ticket #235). Chacun fait autorité sur son
## personnage.
func _push_local_player(x: float) -> void:
	for n in get_tree().get_nodes_in_group("player"):
		var p := n as Player
		if p == null or not p.is_local() or p.is_down():
			continue
		var rel := p.global_position - Vector3(x, 0, ROAD_Z)
		if absf(rel.x) < TRACTOR_HALF.x and absf(rel.z) < TRACTOR_HALF.y and p.global_position.y < 1.0:
			var side := 1.0 if rel.z >= 0.0 else -1.0
			p.global_position.z = ROAD_Z + side * (TRACTOR_HALF.y + 0.1)  # hors de son chemin
			if lane.stopped >= 0:
				continue  # (il attend : on bute contre lui, on ne tombe pas)
			p.knock_down(Vector3(0.3, 0, side))
			_honk()
			Log.info("comptage", "Le tracteur renverse le joueur %d (il passait par là)" % p.peer_id)


func _honk() -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.honk()
	a.position = tractor.position + Vector3(0, 1.2, 0)
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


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
		return {"texte": "Compter au clicker", "action": "clicker", "position": FOLDING_CHAIR}
	if Vector2(pos.x - Mail.PLATFORM.x, pos.z - Mail.PLATFORM.z).length() < REACH:
		return {"texte": "Imprimer le plan de situation", "action": "imprimer", "position": Mail.PLATFORM}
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
