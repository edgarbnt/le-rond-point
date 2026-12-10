class_name CrossroadsTraffic
extends Node3D
## Le carrefour vivant (ticket #287, docs/systemes/11-le-chapitre.md), nœud « Carrefour ». Le problème du chapitre se
## voit depuis la place, et il disparaît grâce aux joueurs :
##   - « file » (avant le chantier) : des voitures attendent au STOP de la VC 3 ; la file s'allonge à 8 h et à 17 h ;
##     la première passe, les autres avancent d'une place ; ça klaxonne, un conducteur râle (onomatopée) ;
##   - « deviation » (pendant le chantier) : une barrière « Route barrée (un peu) » ; les voitures arrivent, s'arrêtent,
##     font demi-tour en râlant ;
##   - « fluide » (après l'inauguration) : plus de file ; les voitures tournent autour du rond-point, l'une fait deux
##     tours pour le plaisir.
## Tout se calcule à partir de l'heure de la partie et de l'état du chantier (déjà synchronisés) : chaque ordinateur
## voit les mêmes voitures aux mêmes places, sans rien envoyer de plus (comme le tracteur de `TrafficCount`).

const CAR_SCALE := 1.2  ## la petite décapotable du kit (2,3 × 1,3 m) : 2,8 × 1,6 m, elle tient dans l'anneau
const CAR_HALF := Vector2(0.8, 1.4)  ## demi-emprise au sol (largeur, longueur), à l'échelle
const POOL := 12  ## voitures construites une fois ; la voiture n° s est la voiture s % POOL (sa couleur la suit)
const CYCLE := 6.0  ## (file) secondes entre deux voitures qui passent le STOP
const SLOT := 4.3  ## (file) d'un pare-chocs au suivant
const MAX_QUEUE := 7
const LANE_X := 6.1  ## la voie de la VC 3 qui descend vers le carrefour (ROAD_X − ROAD_W / 4)
const BACK_LANE_X := 7.9  ## l'autre voie (demi-tour)
const STOP_Z := 0.3  ## l'avant de la première voiture, au STOP (ROAD_Z − ROAD_W / 2 − 1,2 + demi-longueur)
const EXIT_LANE_Z := 3.9  ## (file) la voie de la RD 12 qu'elle prend après le STOP, vers l'est
const FAR_Z := -24.0  ## d'où arrivent les voitures (hors de vue)
const FAR_X := 24.0  ## où elles s'en vont, sur la RD 12
const DETOUR_CYCLE := 8.0  ## (déviation) une voiture toutes les 8 s
const BARRIER_Z := -1.7  ## (déviation) la barrière, avant le chantier
const RING_R := 1.75  ## (fluide) le cercle des voitures, entre l'îlot (1 m) et la bordure (2,5 m)
const RING_TURN := 9.0  ## (fluide) secondes pour un tour
const RING_CARS := 2  ## (trois se serraient comme des auto-tamponneuses sur ce petit anneau)
const COLORS := ["c8372d", "2d55a5", "e7b52c", "3f8a4f", "f2efe6", "7a3b54", "d97a2b", "4a6b7a", "a33a2c",
	"2e4a6b", "9bb04a", "5b5f66"]
const SHOUTS := ["POUÊÊT !", "Ça avance ?", "Rhooo…", "Allez !", "Toujours ce STOP…", "On sera en retard !"]
const DETOUR_SHOUTS := ["Hein ?!", "Barrée ?", "Encore !", "Pfff…", "Par où, alors ?"]
const RING_SHOUTS := ["Encore un tour !", "Youpi !", "Ça tourne !"]
const SHOUT_TIME := 1.9
const BRAKE_SHOUTS := ["Tût !", "Attention !", "On traverse ?", "Hé, la route !", "Pouêt ?"]  ## (ticket #386)

var center := Vector3(7.0, 0, 3.0)  ## le carrefour (Village.ROAD_X, Village.ROAD_Z)
var cars: Array[Node3D] = []
var _barrier: Node3D
var _shouts: Array[Label3D] = []
var _last_event := -1  ## le dernier « moment » sonore joué (numéro de cycle)
var _mode := ""
var lane: TrafficClock  ## l'horloge de la voie : elle s'arrête quand quelqu'un est devant une voiture (ticket #386)
var _hour := 0.0


func _init() -> void:
	name = "Carrefour"
	lane = TrafficClock.new()
	add_child(lane)
	lane.blocked.connect(_on_blocked)


func _ready() -> void:
	add_to_group("carrefour")
	add_to_group(NavGrid.GROUP_MOBILE)
	for i in POOL:
		var c := Node3D.new()
		c.name = "Voiture%d" % i
		var body := Node3D.new()
		body.scale = Vector3.ONE * CAR_SCALE
		c.add_child(body)
		VehicleStyle.car(body, Color(COLORS[i % COLORS.size()]))
		c.add_child(VehicleStyle.car_driver(i, CAR_SCALE))  # quelqu'un au volant (#369)
		c.visible = false
		add_child(c)
		cars.append(c)
	_barrier = _build_barrier()
	add_child(_barrier)


static func current() -> CrossroadsTraffic:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("carrefour") as CrossroadsTraffic if tree != null else null


# ---------------------------------------------------------------- règles (pures)

## L'état du carrefour selon le chantier.
static func mode_of(started: bool, inaugurated: bool) -> String:
	if inaugurated:
		return "fluide"
	return "deviation" if started else "file"


## Combien de voitures attendent au STOP (file) : deux ou trois dans la journée, sept aux heures de pointe, aucune la nuit.
static func queue_length(hour: float) -> int:
	var h := fposmod(hour, 24.0)
	if h < 6.5 or h > 21.5:
		return 0
	var peak := maxf(exp(-pow((h - 8.0) / 0.9, 2.0)), exp(-pow((h - 17.25) / 1.0, 2.0)))
	return clampi(2 + roundi(5.0 * peak), 0, MAX_QUEUE)


## Les voitures et leur pose, pour un instant donné : [{voiture (n°), pos, yaw (cap, 0 = vers +z), roule}].
static func poses(t: float, hour: float, mode: String) -> Array:
	match mode:
		"file":
			return queue_poses(t, queue_length(hour))
		"deviation":
			return detour_poses(t, hour)
		_:
			return ring_poses(t)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _slot_z(i: float) -> float:
	return STOP_Z - CAR_HALF.y - i * SLOT


## La file : au cycle n, la voiture n est au STOP, n + 1 derrière… À 35 % du cycle, la première part ; à 60-90 %, les
## autres avancent d'une place et une nouvelle arrive au bout.
static func queue_poses(t: float, length: int) -> Array:
	var out := []
	if length <= 0:
		return out
	var n := floori(t / CYCLE)
	var u := t / CYCLE - n
	var creep := _ease((u - 0.6) / 0.3)
	for i in length:
		var serial := n + i
		if i == 0:
			if u < 0.35:
				out.append({"voiture": serial, "pos": Vector3(LANE_X, 0, _slot_z(0)), "yaw": 0.0, "roule": false})
			continue
		var at := float(i) - creep  # avance d'une place
		var arriving := i == length - 1
		var z := _slot_z(at)
		if arriving:  # la dernière arrive de plus loin pendant que les autres avancent (jamais sur la voiture devant)
			if creep <= 0.0:
				continue
			z = lerpf(_slot_z(i) - 8.0, _slot_z(i - 1), creep)
		out.append({"voiture": serial, "pos": Vector3(LANE_X, 0, z), "yaw": 0.0, "roule": creep > 0.0 and creep < 1.0})
	for back in 2:  # celles qui sont parties (ce cycle et le précédent) : passer le STOP, tourner à gauche, s'en aller
		var serial := n - back
		var since := u + back - 0.35
		if since < 0.0:
			continue
		var leave := _leaving(since * CYCLE)
		if leave.is_empty():
			continue
		leave["voiture"] = serial
		out.append(leave)
	return out


## Après le STOP : 1,2 s pour traverser, un quart de tour, puis la RD 12 vers l'est ; vide quand elle est loin.
static func _leaving(s: float) -> Dictionary:
	var start := Vector3(LANE_X, 0, _slot_z(0))
	var turn_at := Vector3(LANE_X, 0, EXIT_LANE_Z)
	if s < 1.4:
		var k := _ease(s / 1.4)
		return {"pos": start.lerp(turn_at, k), "yaw": lerpf(0.0, PI / 2.0, maxf(k - 0.6, 0.0) / 0.4), "roule": true}
	var d := (s - 1.4) * 7.0  # 7 m/s sur la RD 12
	var x := turn_at.x + d
	if x > FAR_X:
		return {}
	return {"pos": Vector3(x, 0, EXIT_LANE_Z), "yaw": PI / 2.0, "roule": true}


## La déviation : une voiture par cycle arrive, s'arrête devant la barrière, fait demi-tour et repart d'où elle vient.
## Moins de voitures qu'avant (elles savent, maintenant) : aucune la nuit.
static func detour_poses(t: float, hour: float) -> Array:
	var out := []
	if queue_length(hour) == 0:
		return out
	var n := floori(t / DETOUR_CYCLE)
	for back in 2:
		var serial := n - back
		var s := t - serial * DETOUR_CYCLE
		var p := _detour_at(s)
		if not p.is_empty():
			p["voiture"] = serial
			out.append(p)
	return out


static func _detour_at(s: float) -> Dictionary:
	var stop_z := BARRIER_Z - CAR_HALF.y - 1.6  # (le demi-tour avance encore de 0,9 m : l'avant reste avant la barrière)
	if s < 3.0:  # elle arrive
		return {"pos": Vector3(LANE_X, 0, lerpf(FAR_Z, stop_z, _ease(s / 3.0))), "yaw": 0.0, "roule": true}
	if s < 4.2:  # elle s'arrête : « Hein ?! »
		return {"pos": Vector3(LANE_X, 0, stop_z), "yaw": 0.0, "roule": false}
	if s < 6.2:  # le demi-tour : un arc d'une voie à l'autre
		var k := _ease((s - 4.2) / 2.0)
		var mid := (LANE_X + BACK_LANE_X) / 2.0
		var r := (BACK_LANE_X - LANE_X) / 2.0
		var a := PI * k
		return {"pos": Vector3(mid - r * cos(a), 0, stop_z + sin(a) * 0.9), "yaw": a, "roule": true}
	var d := (s - 6.2) * 7.0  # elle repart vers le nord
	var z := stop_z - d
	if z < FAR_Z:
		return {}
	return {"pos": Vector3(BACK_LANE_X, 0, z), "yaw": PI, "roule": true}


## Après l'inauguration : trois voitures tournent autour de l'îlot, dans le sens de la circulation (de dessus : sens
## inverse des aiguilles d'une montre, la droite tenue).
static func ring_poses(t: float) -> Array:
	var out := []
	var w := TAU / RING_TURN
	for i in RING_CARS:
		var a := w * t + float(i) * TAU / RING_CARS
		var pos := Vector3(7.0 + cos(a) * RING_R, 0, 3.0 - sin(a) * RING_R)
		var tangent := Vector3(-sin(a), 0, -cos(a))  # la dérivée de la position (sens trigonométrique vu de dessus)
		out.append({"voiture": i, "pos": pos, "yaw": atan2(tangent.x, tangent.z), "roule": true})
	return out


## Le « moment » sonore d'un cycle (pur, le même partout) : "" ou la réplique d'un conducteur, et quelle voiture.
static func event_of(t: float, hour: float, mode: String) -> Dictionary:
	match mode:
		"file":
			var n := floori(t / CYCLE)
			var length := queue_length(hour)
			if length < 3 or _hash(n) % 3 != 0:  # pas à chaque fois ; seulement quand ça bouchonne
				return {}
			return {"cycle": n, "voiture": n + length - 1, "texte": SHOUTS[_hash(n * 7) % SHOUTS.size()], "son": "klaxon_voiture"}
		"deviation":
			var n := floori(t / DETOUR_CYCLE)
			if queue_length(hour) == 0 or t - n * DETOUR_CYCLE < 3.0:  # quand elle est devant la barrière
				return {}
			return {"cycle": n, "voiture": n, "texte": DETOUR_SHOUTS[_hash(n) % DETOUR_SHOUTS.size()], "son": "klaxon_voiture"}
		_:
			var n := floori(t / RING_TURN)
			if _hash(n) % 4 != 0:
				return {}
			return {"cycle": n, "voiture": n % RING_CARS, "texte": RING_SHOUTS[_hash(n) % RING_SHOUTS.size()], "son": ""}


static func _hash(n: int) -> int:
	return absi((n * 2654435761) % 1000003)


# ---------------------------------------------------------------- déroulement

func _process(_delta: float) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state == null:
		return
	var ch := Chantier.current()
	var mode := mode_of(ch != null and ch.started(), ch != null and ch.inaugurated)
	if mode != _mode:
		_mode = mode
		_barrier.visible = mode == "deviation"
		_last_event = -1
		Log.info("carrefour", "Le carrefour passe en « %s »" % mode)
	_hour = state.hour
	lane.advance(TrafficCount.game_seconds(state.hour, Days.current_hour_seconds()), _poses_now, CAR_HALF)
	var t := lane.clock
	var used := {}
	for p: Dictionary in poses(t, state.hour, mode):
		var car := cars[int(p["voiture"]) % POOL]
		used[car] = true
		car.visible = true
		car.position = p["pos"]
		car.rotation.y = float(p["yaw"]) + PI  # (le modèle a l'avant vers -z ; le cap 0 regarde +z)
	for car in cars:
		if not used.has(car):
			car.visible = false
	_push_local_player()
	var ev := event_of(t, state.hour, mode)
	if not ev.is_empty() and int(ev["cycle"]) != _last_event:
		_last_event = int(ev["cycle"])
		var car := cars[int(ev["voiture"]) % POOL]
		if car.visible:
			_shout(car, str(ev["texte"]), str(ev["son"]))


func _poses_now(t: float) -> Array:
	return poses(t, _hour, _mode)


## Une voiture s'arrête devant quelqu'un : un coup de klaxon (une fois par arrêt), sur chaque ordinateur.
func _on_blocked(vehicle: int) -> void:
	var car := cars[vehicle % POOL]
	if car.visible:
		_shout(car, BRAKE_SHOUTS[_hash(vehicle + int(lane.clock)) % BRAKE_SHOUTS.size()], "klaxon_voiture")


## Les emprises des voitures en vue, pour la grille des chemins (`NavGrid`) : la zone d'où le joueur est poussé
## (`_push_local_player`). Sans elles, la file de 8 h (de z = 0,3 jusqu'au bout du village, sur la voie x = 6,1) était
## un mur que le joueur virtuel ne voyait pas : il poussait contre une voiture, revenait, recommençait (160 s, CI du
## 09/12). [[transformation au sol, taille de la boîte], …]
func nav_footprints() -> Array:
	var out := []
	for car in cars:
		if car.visible:
			out.append([Transform3D(Basis(Vector3.UP, car.rotation.y), Vector3(car.position.x, 0.6, car.position.z)),
				Vector3((CAR_HALF.x + 0.25) * 2.0, 1.2, (CAR_HALF.y + 0.25) * 2.0)])
	return out


## Une voiture arrêtée est un obstacle : le joueur local est poussé hors de son emprise ; une voiture qui roule le
## renverse (comme le tracteur), sans jamais d'écran « perdu ».
func _push_local_player() -> void:
	for n in get_tree().get_nodes_in_group("player"):
		var p := n as Player
		if p == null or not p.is_local() or p.is_down() or p.global_position.y > 1.0:
			continue
		for car in cars:
			if not car.visible:
				continue
			var rel := (p.global_position - car.position).rotated(Vector3.UP, -car.rotation.y)
			if absf(rel.x) < CAR_HALF.x + 0.25 and absf(rel.z) < CAR_HALF.y + 0.25:
				var side := 1.0 if rel.x >= 0.0 else -1.0
				var out := Vector3(side * (CAR_HALF.x + 0.3), 0, rel.z).rotated(Vector3.UP, car.rotation.y)
				p.global_position = Vector3(car.position.x + out.x, p.global_position.y, car.position.z + out.z)
				break


## Le conducteur râle : une onomatopée qui monte au-dessus de la voiture et s'efface, et le klaxon.
func _shout(car: Node3D, text: String, sound: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Fonts.title()
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 14
	l.modulate = Color("fff6e0")
	l.outline_modulate = Color("2a2118")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.position = car.position + Vector3(0, 2.1, 0)
	l.modulate.a = 0.0
	add_child(l)
	_shouts.append(l)
	var tw := l.create_tween()  # entrée et sortie douces (rien n'apparaît d'un coup)
	tw.tween_property(l, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(l, "position:y", l.position.y + 0.35, SHOUT_TIME).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(SHOUT_TIME - 0.35)
	tw.finished.connect(func() -> void:
		_shouts.erase(l)
		l.queue_free())
	if sound != "" and Sounds.has(sound):
		var a := AudioStreamPlayer3D.new()
		a.stream = Sounds.named(sound)
		a.position = car.position + Vector3(0, 1.0, 0)
		a.unit_size = 6.0
		a.bus = "Effets" if AudioServer.get_bus_index("Effets") >= 0 else "Master"
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)
	Log.info("carrefour", "« %s »" % text)


## La barrière de la déviation, en travers de la VC 3 avant le chantier : « ROUTE BARRÉE (UN PEU) », une flèche.
func _build_barrier() -> Node3D:
	var g := Node3D.new()
	g.name = "Deviation"
	g.position = Vector3(7.0, 0, BARRIER_Z)
	g.visible = false
	for i in 6:  # la lisse rouge et blanche
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.55, 0.16, 0.08)
		m.mesh = b
		m.material_override = Painted.material(Palette.RED if i % 2 == 0 else Color.WHITE)
		m.position = Vector3(-1.4 + i * 0.56, 0.85, 0)
		g.add_child(m)
	for x: float in [-1.55, 1.55]:
		var leg := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.08, 0.9, 0.5)
		leg.mesh = lb
		leg.material_override = Painted.material(Palette.METAL)
		leg.position = Vector3(x, 0.45, 0)
		g.add_child(leg)
	var sign := Label3D.new()
	sign.text = "ROUTE BARRÉE\n(UN PEU)"
	sign.font = Fonts.title()
	sign.font_size = 40
	sign.pixel_size = 0.006
	sign.outline_size = 10
	sign.outline_modulate = Color("2a2118")
	sign.modulate = Color("f6c844")
	sign.position = Vector3(0, 1.35, -0.06)
	sign.rotation.y = PI  # lisible par ceux qui arrivent du nord
	g.add_child(sign)
	var arrow := Label3D.new()
	arrow.text = "DÉVIATION →\npar la rue des Dossiers"
	arrow.font = Fonts.text_bold()
	arrow.font_size = 28
	arrow.pixel_size = 0.006
	arrow.outline_size = 8
	arrow.outline_modulate = Color("2a2118")
	arrow.position = Vector3(0, 0.45, -0.1)
	arrow.rotation.y = PI
	g.add_child(arrow)
	return g
