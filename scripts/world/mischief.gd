class_name Mischief
extends Node
## Les bêtises en chaîne (ticket #299, docs/systemes/12-personnages-vivants.md), nœud « Betises » : le monde réagit
## aux bêtises des joueurs, avec une suite drôle, jamais un « Game over » (règle 1 du projet). La table
## événement → réaction est dans data/betises.json :
##   - un dossier lancé qui finit par terre : un habitant le ramasse et vient le rendre en râlant ;
##   - un habitant bousculé (en courant, ou par une chaise) : il se relève, s'époussette et le dit ;
##   - une chaise à roulettes lancée : elle renverse ce qu'elle touche, la secrétaire soupire ;
##   - un tampon sur un copain : la marque reste sur son front jusqu'au soir (Stamps) ;
##   - pousser contre un habitant : il s'écarte en disant « Pardon ! », puis reprend sa place.
## L'hôte décide et mène les « courses » des habitants (aller, ramasser, rendre, revenir) ; les autres ordinateurs
## reçoivent la position de l'habitant (comme un habitant accompagné, Schedules.escorts). Pendant une course,
## l'habitant porte la méta « course » : les horaires (Schedules) ne le déplacent pas.

const DATA_PATH := "res://data/betises.json"
const SEND_EVERY := 1.0 / 15.0
const NAV_REFRESH := 20.0  ## (s) la grille des chemins (sans les habitants) est recalculée au plus à ce rythme
const REPATH := 0.8  ## (s) le chemin vers un joueur qui bouge est recalculé à ce rythme
const TURN := 8.0
const ARRIVE := 0.12  ## (m) un point du chemin est atteint à cette distance
const PICK_AT := 0.45  ## (m) il ramasse le dossier à cette distance (à plat)
const MAKE_WAY_COOLDOWN := 2.0  ## (s) pas deux écarts de suite pour le même habitant

static var _data := {}

## (hôte) index de l'habitant -> sa course : {type ("dossier", "ecart"), etape, t, total, chemin, maison, cap,
## objet, joueur, ...}
var courses := {}
var _watch := {}  ## (hôte) dossier lancé -> {joueur, repos (s immobile au sol)}
var _remote := {}  ## (clients) index -> {pos, cap, marche}
var _phase := {}  ## index -> phase de la marche
var _send := 0.0
var _sigh_at := -INF  ## (hôte) dernier soupir de la secrétaire (temps du moteur, s)
var _way_at := {}  ## (hôte) index -> dernier écart (temps du moteur, s)
var _nav: NavGrid
var _nav_at := -INF
var _connected := false
var enabled := true  ## faux (`--sans-betises`) : aucune réaction ; le test de coop compare un monde immobile


## Peut-on envoyer sur le réseau ? (en solo oui ; en réseau, une fois connecté : rien pendant la connexion ni à la
## fermeture)
func _net_ok() -> bool:
	if not multiplayer.has_multiplayer_peer():
		return true
	var peer := multiplayer.multiplayer_peer
	return peer is OfflineMultiplayerPeer or peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _init() -> void:
	name = "Betises"
	add_to_group("betises")


static func current() -> Mischief:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("betises") as Mischief if tree != null else null


## La table des réactions (data/betises.json).
static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


## La réaction à un événement (« dossier_jete », « habitant_bouscule », « chaise_lancee », « tampon_copain »,
## « pardon »), {} si la table ne la connaît pas.
static func reaction(event_name: String) -> Dictionary:
	return (data().get("reactions", {}) as Dictionary).get(event_name, {})


static func value(event_name: String, key: String, fallback: Variant) -> Variant:
	return reaction(event_name).get(key, fallback)


## Une marque de tampon posée le jour `stamped_day` (jours depuis 1970) à `stamped_hour` est-elle effacée au jour
## `day` à `hour` ? Elle reste jusqu'au soir (`evening`) ; tamponné le soir même, jusqu'au soir suivant. Pur calcul.
static func mark_gone(stamped_day: int, stamped_hour: float, day: int, hour: float, evening: float) -> bool:
	var end_day := stamped_day if stamped_hour < evening else stamped_day + 1
	return day > end_day or (day == end_day and hour >= evening)


## Le jour (nombre de jours depuis 1970) d'une date « AAAA-MM-JJ ».
static func day_number(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(date + "T12:00:00") / 86400)


## Où s'écarter pour laisser passer quelqu'un qui pousse dans la direction `push` : sur le côté (le plus loin du
## joueur d'abord), sinon en reculant de biais. `free(point) -> bool` dit si une place est libre. Vector3.INF si
## rien ne va. Pur calcul (testé).
static func step_aside(home: Vector3, push: Vector3, player: Vector3, side: float, free: Callable) -> Vector3:
	var d := Vector3(push.x, 0, push.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	var perp := Vector3(-d.z, 0, d.x)
	var tries: Array[Vector3] = []
	for s: float in [1.0, -1.0]:
		tries.append(home + perp * s * side)
	for s: float in [1.0, -1.0]:
		tries.append(home + (perp * s + d).normalized() * side)
	tries.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(player) > b.distance_squared_to(player))
	for t in tries:
		if free.call(t):
			return t
	return Vector3.INF


func _village() -> Village:
	return get_tree().get_first_node_in_group("village") as Village


func _is_host() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()


## L'habitant n° `index` est-il libre pour une réaction (ni en conversation, ni accompagné, ni assis, ni par terre,
## ni déjà occupé à une course, ni rentré chez lui) ?
func is_available(index: int) -> bool:
	var v := _village()
	if v == null or index < 0 or index >= v.all_npcs.size():
		return false
	var npc := v.all_npcs[index]
	if not npc.visible or npc.is_tumbling() or npc.sitting or npc.global_position.y < Schedules.HIDDEN_Y / 2.0:
		return false
	if npc.has_meta("en_scene") or npc.has_meta("course") or courses.has(index) or Schedules.held.has(npc):
		return false
	var sch := Schedules.current()
	var id := str(npc.get_meta("habitant", ""))
	return not (sch != null and id != "" and sch.escorts.has(id))


## L'habitant libre le plus proche de `at`, à moins de `reach` mètres (à plat) ; -1 s'il n'y en a pas.
func nearest_available(at: Vector3, reach: float) -> int:
	var v := _village()
	if v == null:
		return -1
	var best := -1
	var best_d := reach
	for i in v.all_npcs.size():
		if not is_available(i):
			continue
		var p := v.all_npcs[i].global_position
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best_d:
			best = i
			best_d = d
	return best


func _process(delta: float) -> void:
	if not _net_ok():
		return
	if _is_host():
		_connect_signals()
		_watch_thrown(delta)
		var ids := courses.keys()
		for index: int in ids:
			_run(index, delta)
		_send -= delta
		if _send <= 0.0 and multiplayer.has_multiplayer_peer() and not courses.is_empty():
			_send = SEND_EVERY
			var v := _village()
			for index: int in courses:
				var npc := v.all_npcs[index]
				_rpc_state.rpc(index, npc.position, npc.rotation.y, bool(courses[index].get("marche", false)))
	else:
		_follow_remote(delta)
	_carry_obstacles()


func _connect_signals() -> void:
	if _connected:
		return
	var props := Props.current()
	if props == null:
		return
	props.thrown.connect(_on_thrown)
	props.chair_crash.connect(_on_chair_crash)
	_connected = true


# ---------------------------------------------------------------- un dossier jeté par terre

## Hôte : un joueur a lancé un objet. Un dossier : on le suit jusqu'à ce qu'il se pose.
func _on_thrown(peer: int, id: String) -> void:
	var props := Props.current()
	var p := props.find(id) if props != null else null
	if enabled and p != null and p.kind == "chemise":  # (une chemise vide aussi : c'est un dossier par terre)
		_watch[id] = {"joueur": peer, "repos": 0.0}


func _watch_thrown(delta: float) -> void:
	if _watch.is_empty():
		return
	var props := Props.current()
	var r := reaction("dossier_jete")
	for id: String in _watch.keys():
		var p := props.find(id) if props != null else null
		if p == null or p.is_carried() or p.npc_holder != null:
			_watch.erase(id)
			continue
		var w: Dictionary = _watch[id]
		if p.is_flying() or p.linear_velocity.length() > 0.1:
			w["repos"] = 0.0
			continue
		if p.global_position.y > float(r.get("sol", 0.25)):
			_watch.erase(id)  # posé sur un bureau, un muret : ce n'est pas « par terre »
			continue
		w["repos"] = float(w["repos"]) + delta
		if float(w["repos"]) < float(r.get("attente", 1.0)):
			continue
		_watch.erase(id)
		var index := nearest_available(p.global_position, float(r.get("portee", 12.0)))
		if index >= 0:
			fetch(index, id, int(w["joueur"]))


## Hôte : l'habitant n° `index` va ramasser le dossier `id` pour le rendre au joueur `peer`.
func fetch(index: int, id: String, peer: int) -> bool:
	var props := Props.current()
	var p := props.find(id) if props != null else null
	if p == null or not is_available(index):
		return false
	var c := _begin(index, "dossier")
	c["objet"] = id
	c["joueur"] = peer
	c["etape"] = "aller"
	c["chemin"] = _path(c["npc"].global_position, p.global_position)
	Log.info("betises", "%s va ramasser %s (lancé par le joueur %d)" % [_who(index), id, peer])
	return true


func _run_fetch(index: int, c: Dictionary, delta: float) -> void:
	var r := reaction("dossier_jete")
	var npc: PersonModel = c["npc"]
	var props := Props.current()
	var p := props.find(str(c["objet"])) if props != null else null
	var speed := float(r.get("vitesse", 1.7))
	match str(c["etape"]):
		"aller":
			if p == null or p.is_carried() or p.npc_holder != null:
				_go_home(c)  # quelqu'un l'a ramassé avant lui
				return
			if _flat(npc.global_position, p.global_position) <= PICK_AT:
				_set_step(c, "ramasser")
				_face(npc, p.global_position, 1.0)
				_rpc_gesture.rpc(index, "pencher")
				return
			if _flat(c["chemin"].back() if not (c["chemin"] as Array).is_empty() else npc.global_position, p.global_position) > 0.5:
				c["chemin"] = _path(npc.global_position, p.global_position)  # il a encore bougé
			if _walk(index, c, speed, delta):
				c["chemin"] = [p.global_position]
		"ramasser":
			if p == null or p.is_carried():
				_go_home(c)
				return
			if float(c["t"]) >= 0.25 and p.npc_holder == null:
				p.hold_by_npc(npc)
				_rpc_hold.rpc(index, 1)
			if float(c["t"]) >= 0.5:
				_set_step(c, "rendre")
				c["chemin"] = []
		"rendre":
			var player := props._player(int(c["joueur"])) if props != null else null
			if player == null or float(c["total"]) > float(r.get("abandon", 25.0)):
				_set_step(c, "abandon")
				_say(index, str(r.get("replique_abandon", "")))
				return
			var at := player.global_position
			if _flat(npc.global_position, at) <= float(r.get("rendre_a", 1.0)):
				_set_step(c, "donner")
				_face(npc, at, 1.0)
				_say(index, str(r.get("replique", "")))
				var v := _village()
				if v != null:
					v.npc_face.rpc(index, str(r.get("visage", "dossier_jete")))
				_rpc_gesture.rpc(index, "tendre")
				return
			c["repath"] = float(c.get("repath", 0.0)) - delta
			if float(c["repath"]) <= 0.0 or (c["chemin"] as Array).is_empty():
				c["repath"] = REPATH
				c["chemin"] = _path(npc.global_position, at)
			if _walk(index, c, speed, delta):
				c["chemin"] = [at]
		"donner":
			var player := props._player(int(c["joueur"])) if props != null else null
			if player != null:
				_face(npc, player.global_position, delta * TURN)
			if float(c["t"]) >= 0.55 and p != null and p.npc_holder == npc:
				_give(index, c, p, player)
			if float(c["t"]) >= 0.9:
				_go_home(c)
		"abandon":
			if p != null and p.npc_holder == npc:
				_drop(index, p, npc.global_position + npc.global_basis.z * 0.35)
			if float(c["t"]) >= 0.6:
				_go_home(c)


## Hôte : le dossier passe dans les mains du joueur (en haut de sa pile), ou à ses pieds s'il est trop loin.
func _give(index: int, c: Dictionary, p: Prop, player: Player) -> void:
	var props := Props.current()
	var npc: PersonModel = c["npc"]
	if player != null and _flat(npc.global_position, player.global_position) < 1.8 and not player.is_down():
		p.release_from_npc(p.global_transform)
		_rpc_hold.rpc(index, 0)
		props.pick(player.peer_id, p.prop_id, false)
		Log.info("betises", "%s rend %s au joueur %d" % [_who(index), p.prop_id, player.peer_id])
	else:
		_drop(index, p, (player.global_position if player != null else npc.global_position) + Vector3(0.3, 0, 0.3))
	var rel := Relations.current()
	var id := str(npc.get_meta("habitant", ""))
	if rel != null and id != "":
		rel.record(int(c["joueur"]), id, str(reaction("dossier_jete").get("relation", "papiers_jetes")))


## Hôte : l'habitant pose le dossier par terre, là.
func _drop(index: int, p: Prop, at: Vector3) -> void:
	var t := Transform3D(Basis(Vector3.UP, randf_range(-PI, PI)), Vector3(at.x, 0.05, at.z))
	p.release_from_npc(t)
	_rpc_hold.rpc(index, 0)
	var props := Props.current()
	if props != null:
		props.play_feel("poser", 0, p.prop_id, t.origin)


# ---------------------------------------------------------------- « Pardon ! » : il s'écarte

## Le joueur local pousse contre l'habitant n° `index`, dans la direction `push` : il demande qu'il s'écarte.
func request_make_way(index: int, push: Vector3) -> void:
	if not _net_ok():
		return
	if _is_host():
		make_way(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1, index, push)
	else:
		_rpc_make_way.rpc_id(1, index, push)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_make_way(index: int, push: Vector3) -> void:
	if _is_host():
		make_way(multiplayer.get_remote_sender_id(), index, push)


## Hôte : l'habitant n° `index` s'écarte pour laisser passer le joueur `peer` qui pousse vers `push`. Faux s'il ne
## peut pas (occupé, ou pas de place libre à côté de lui).
func make_way(peer: int, index: int, push: Vector3) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if not enabled or not is_available(index) or now - float(_way_at.get(index, -INF)) < MAKE_WAY_COOLDOWN:
		return false
	var v := _village()
	var npc := v.all_npcs[index]
	var props := Props.current()
	var player := props._player(peer) if props != null else null
	var from := player.global_position if player != null else npc.global_position - push
	var r := reaction("pardon")
	var home := Vector3(npc.global_position.x, 0, npc.global_position.z)
	var nav := _grid()
	var spot := step_aside(home, push, from, float(r.get("cote", 0.7)), func(at: Vector3) -> bool:
		return nav == null or (nav.is_free(at) and nav.segment_free(home, at, 0.3)))
	if spot == Vector3.INF:
		return false
	_way_at[index] = now
	var c := _begin(index, "ecart")
	c["etape"] = "ecart"
	c["chemin"] = [spot]
	c["joueur"] = peer
	_say(index, str(r.get("replique", "")))
	Log.info("betises", "%s s'écarte pour laisser passer le joueur %d" % [_who(index), peer])
	return true


func _run_make_way(index: int, c: Dictionary, delta: float) -> void:
	var r := reaction("pardon")
	var npc: PersonModel = c["npc"]
	match str(c["etape"]):
		"ecart":
			if _walk(index, c, float(r.get("vitesse", 1.6)), delta, true):
				_set_step(c, "attendre")
		"attendre":
			var props := Props.current()
			var player := props._player(int(c["joueur"])) if props != null else null
			if player != null:
				_face(npc, player.global_position, delta * TURN * 0.5)
			var home: Vector3 = c["maison"]
			var clear := true
			for node in get_tree().get_nodes_in_group("player"):
				if node is Node3D and _flat((node as Node3D).global_position, home) < float(r.get("degage", 0.9)):
					clear = false
			if (clear and float(c["t"]) >= float(r.get("attendre", 1.2))) or float(c["t"]) >= float(r.get("attendre_max", 8.0)):
				_go_home(c)


# ---------------------------------------------------------------- un habitant bousculé

## Hôte : l'habitant n° `index` vient d'être renversé ; relevé (et épousseté), il le dit.
func npc_bumped(index: int) -> void:
	if not _is_host() or not enabled:
		return
	var r := reaction("habitant_bouscule")
	var c: Variant = courses.get(index)
	if c is Dictionary:  # renversé en pleine course : ce qu'il portait tombe, il rentre
		var props := Props.current()
		var p := props.find(str(c.get("objet", ""))) if props != null else null
		if p != null and p.npc_holder != null:
			_drop(index, p, c["npc"].global_position + Vector3(0.2, 0, -0.2))
		_go_home(c)
	var wait: float = Bump.DOWN_TIME + float(PersonModel.GESTURES.get(str(r.get("geste", "")), 0.0)) * 0.5 + float(r.get("apres", 0.4))
	get_tree().create_timer(wait).timeout.connect(func() -> void: _say(index, str(r.get("replique", ""))))


# ---------------------------------------------------------------- une chaise à roulettes lancée

## Hôte : une chaise lancée heurte quelque chose. Un habitant tombe ; un bureau : ce qui est posé dessus se renverse ;
## la secrétaire, si elle voit ça, soupire.
func _on_chair_crash(chair: Prop, hit: Node, speed: float) -> void:
	if not enabled:
		return
	var r := reaction("chaise_lancee")
	var v := _village()
	var dir := Vector3(chair.linear_velocity.x, 0, chair.linear_velocity.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var npc_index := int(hit.get_meta("pnj")) if hit != null and hit.has_meta("pnj") else -1
	if npc_index >= 0 and v != null:
		v.npc_bumped.rpc(npc_index, dir, chair.rider if chair.rider != 0 else chair.last_carrier)
	elif hit is StaticBody3D:
		knock_over(chair.global_position, dir, chair)
	Log.info("betises", "%s lancée (%.1f m/s) heurte %s" % [chair.prop_id, speed, hit.name if hit != null else "?"])
	sigh(chair.global_position)


## Hôte : ce qui est posé (sur un bureau, un comptoir) près de `at` (la chaise) se renverse, poussé vers `dir`.
func knock_over(at: Vector3, dir: Vector3, except: Prop = null) -> int:
	var r := reaction("chaise_lancee")
	var props := Props.current()
	if props == null:
		return 0
	var n := 0
	for p in props.all():
		if p == except or p.is_carried() or p.npc_holder != null or p.kind == "chaise":
			continue
		if _flat(p.global_position, at) > float(r.get("rayon", 1.3)) or p.global_position.y < at.y + 0.15:
			continue  # (trop loin, ou par terre : plus bas que l'assise de la chaise)
		p.sleeping = false
		# (le hasard ne joue que de côté : dans le sens de la chaise, la poussée est entière, pour que l'objet quitte
		# toujours son bureau au lieu de retomber dessus)
		var side := Vector3(-dir.z, 0, dir.x) * randf_range(-0.4, 0.4)
		p.linear_velocity = dir * float(r.get("pousse", 2.8)) + Vector3.UP * float(r.get("elan", 1.8)) + side
		p.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
		n += 1
	if n > 0:
		Audio.play("chute", at)
		Log.info("betises", "La chaise renverse %d objet(s)" % n)
	return n


## Hôte : la secrétaire (le témoin de la table), si elle est assez près de `at`, soupire.
func sigh(at: Vector3) -> bool:
	var r := reaction("chaise_lancee")
	var v := _village()
	var now := Time.get_ticks_msec() / 1000.0
	if v == null or now - _sigh_at < float(r.get("pause", 20.0)):
		return false
	var witness: PersonModel = v.npcs.get(str(r.get("temoin", "secretaire")))
	if witness == null or not witness.visible or _flat(witness.global_position, at) > float(r.get("portee_temoin", 16.0)):
		return false
	_sigh_at = now
	var index := v.all_npcs.find(witness)
	get_tree().create_timer(float(r.get("apres", 0.7))).timeout.connect(func() -> void:
		if is_instance_valid(witness):
			v.npc_face.rpc(index, str(r.get("visage", "soupir")))
			_say(index, str(r.get("replique", ""))))
	return true


# ---------------------------------------------------------------- les courses (mouvement de l'habitant)

## Ce personnage réagit-il à une bêtise d'un joueur (il s'écarte, se relève, râle) ? Sa réplique est alors la
## conséquence d'un geste du joueur, pas une parole adressée sans raison (docs/systemes/17-clarte.md, partie 3).
func reacting(npc: Node3D) -> bool:
	for c: Dictionary in courses.values():
		if c.get("npc") == npc:
			return true
	return false


func _begin(index: int, kind: String) -> Dictionary:
	var npc := _village().all_npcs[index]
	var c := {"type": kind, "npc": npc, "etape": "", "t": 0.0, "total": 0.0, "chemin": [],
		"maison": Vector3(npc.position.x, 0, npc.position.z), "cap": npc.rotation.y, "marche": false}
	courses[index] = c
	_rpc_course.rpc(index, true)
	return c


func _set_step(c: Dictionary, step: String) -> void:
	c["etape"] = step
	c["t"] = 0.0
	c["marche"] = false


func _go_home(c: Dictionary) -> void:
	_set_step(c, "retour")
	c["chemin"] = _path(c["npc"].global_position, c["maison"])


func _run(index: int, delta: float) -> void:
	var c: Dictionary = courses[index]
	var npc: PersonModel = c["npc"]
	if not is_instance_valid(npc):
		courses.erase(index)
		return
	c["t"] = float(c["t"]) + delta
	c["total"] = float(c["total"]) + delta
	if npc.is_tumbling():
		c["marche"] = false
		return
	if str(c["etape"]) == "retour":
		var speed := float(value("pardon", "vitesse", 1.6)) if c["type"] == "ecart" else float(value("dossier_jete", "vitesse", 1.7))
		if _walk(index, c, speed, delta, c["type"] == "ecart"):
			npc.rotation.y = lerp_angle(npc.rotation.y, float(c["cap"]), minf(1.0, delta * TURN))
			if absf(angle_difference(npc.rotation.y, float(c["cap"]))) < 0.05 or float(c["t"]) > 3.0:
				_end(index)
		return
	if c["type"] == "dossier":
		_run_fetch(index, c, delta)
	else:
		_run_make_way(index, c, delta)


## Fin de la course : l'habitant rend la main aux horaires (s'il en a, il rattrape sa journée en marchant).
func _end(index: int) -> void:
	var c: Dictionary = courses[index]
	courses.erase(index)
	_rpc_course.rpc(index, false)
	var npc: PersonModel = c["npc"]
	if is_instance_valid(npc):
		Schedules.catch_up(npc)


## Fait avancer l'habitant sur son chemin ; vrai une fois arrivé au bout. `backwards` : il recule (de côté) sans se
## retourner (un pas de côté pour laisser passer).
func _walk(index: int, c: Dictionary, speed: float, delta: float, backwards := false) -> bool:
	var npc: PersonModel = c["npc"]
	var path: Array = c["chemin"]
	var here := Vector3(npc.position.x, 0, npc.position.z)
	var step := speed * delta
	var moved := 0.0
	while not path.is_empty() and step > 0.0:
		var target: Vector3 = path[0]
		target.y = 0
		var to := target - here
		if to.length() <= ARRIVE or to.length() <= step:
			step -= to.length()
			moved += to.length()
			here = target
			path.pop_front()
			continue
		here += to.normalized() * step
		moved += step
		if not backwards:
			npc.rotation.y = lerp_angle(npc.rotation.y, atan2(to.x, to.z), minf(1.0, delta * TURN))
		step = 0.0
	npc.position = Vector3(here.x, npc.position.y, here.z)
	c["marche"] = moved > 0.0001
	_animate(index, npc, moved, bool(c["marche"]))
	return path.is_empty()


func _animate(index: int, npc: PersonModel, moved: float, walking: bool) -> void:
	_phase[index] = float(_phase.get(index, 0.0)) + moved * 4.0
	npc.animate_walk(_phase[index], 1.0 if walking else 0.0)


func _face(npc: PersonModel, at: Vector3, k: float) -> void:
	npc.rotation.y = lerp_angle(npc.rotation.y, Schedules.facing(npc.global_position, at), clampf(k, 0.0, 1.0))


func _path(from: Vector3, to: Vector3) -> Array:
	var nav := _grid()
	var out: Array = []
	if nav != null:
		out.assign(nav.path(from, to))
		if not out.is_empty():
			out.pop_front()  # (la case de départ : on y est)
	if out.is_empty() or _flat(out.back(), to) > 0.3:
		out.append(Vector3(to.x, 0, to.z))
	return out


## La grille des chemins sans les habitants (ils s'écartent les uns des autres, pas des murs).
func _grid() -> NavGrid:
	var v := _village()
	if v == null:
		return null
	var now := Time.get_ticks_msec() / 1000.0
	if _nav == null or now - _nav_at > NAV_REFRESH:
		_nav = NavGrid.build(v, false)
		_nav_at = now
	return _nav


## L'obstacle fixe d'un habitant qui reste à sa place le suit pendant sa course (sinon : un mur invisible).
func _carry_obstacles() -> void:
	var v := _village()
	if v == null:
		return
	for index: int in (courses.keys() if _is_host() else _remote.keys()):
		if index >= v.all_npcs.size():
			continue
		var npc := v.all_npcs[index]
		var body: Variant = (npc.get_meta("obstacle") if npc.has_meta("obstacle") else null)
		if body is Node3D and is_instance_valid(body):
			(body as Node3D).global_position = Vector3(npc.global_position.x, PersonModel.HEIGHT / 2.0, npc.global_position.z)


func _say(index: int, line_id: String) -> void:
	var v := _village()
	var d := Dialogue.current()
	if v == null or d == null or line_id == "" or index < 0 or index >= v.all_npcs.size():
		return
	var line: Dictionary = (d._data.get("repliques", {}) as Dictionary).get(line_id, {})
	var texts := Dialogue.to_say(line)
	if texts.is_empty():
		return
	var npc := v.all_npcs[index]
	var h := Residents.by_id(str(npc.get_meta("habitant", "")))
	var header := "%s · %s" % [h["nom"], h.get("metier", "")] if not h.is_empty() else Dialogue.header_of(str(line.get("personnage", "")))
	Dialogue.say(npc, str(texts[0]), header)


func _who(index: int) -> String:
	var v := _village()
	return str(v.all_npcs[index].get_meta("habitant", index)) if v != null and index < v.all_npcs.size() else str(index)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ---------------------------------------------------------------- réseau

## Sur tous les ordinateurs : l'habitant entre en course (les horaires le laissent) ou en sort.
@rpc("authority", "call_local", "reliable")
func _rpc_course(index: int, on: bool) -> void:
	var v := _village()
	if v == null or index < 0 or index >= v.all_npcs.size():
		return
	var npc := v.all_npcs[index]
	if on:
		npc.set_meta("course", true)
		if not _is_host():
			_remote[index] = {"pos": npc.position, "cap": npc.rotation.y, "marche": false}
	else:
		npc.remove_meta("course")
		npc.hold = 0
		_remote.erase(index)
		var body: Variant = (npc.get_meta("obstacle") if npc.has_meta("obstacle") else null)
		if body is Node3D and is_instance_valid(body):
			(body as Node3D).global_position = Vector3(npc.global_position.x, PersonModel.HEIGHT / 2.0, npc.global_position.z)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state(index: int, pos: Vector3, yaw: float, walking: bool) -> void:
	if _remote.has(index):
		_remote[index] = {"pos": pos, "cap": yaw, "marche": walking}


@rpc("authority", "call_local", "reliable")
func _rpc_gesture(index: int, gesture_name: String) -> void:
	var v := _village()
	if v != null and index >= 0 and index < v.all_npcs.size():
		v.all_npcs[index].play_gesture(gesture_name)


## Sur tous les ordinateurs : ce que l'habitant tient (1 : un dossier dans la main droite, 0 : rien).
@rpc("authority", "call_local", "reliable")
func _rpc_hold(index: int, what: int) -> void:
	var v := _village()
	if v != null and index >= 0 and index < v.all_npcs.size():
		v.all_npcs[index].hold = what


func _follow_remote(delta: float) -> void:
	var v := _village()
	if v == null:
		return
	for index: int in _remote:
		var s: Dictionary = _remote[index]
		var npc := v.all_npcs[index]
		var before := npc.position
		var k := 1.0 - exp(-12.0 * delta)
		var target: Vector3 = s["pos"]
		npc.position = target if before.distance_to(target) > 2.0 else before.lerp(target, k)
		npc.rotation.y = lerp_angle(npc.rotation.y, float(s["cap"]), k)
		_animate(index, npc, before.distance_to(npc.position), bool(s["marche"]))
