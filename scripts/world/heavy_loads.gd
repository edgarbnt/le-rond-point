class_name HeavyLoads
extends Node3D
## Les charges lourdes (ticket #207), nœud « Charges » : un piano, une armoire, une table de banquet, un tronc… qu'on
## porte à deux. Décrites dans une étape de quête :
##   "charges": [{"id": "piano", "forme": "piano", "texte": "le piano de Monique", "depart": [x, z], "angle": 0.0,
##                "destination": [x, z], "rayon": 1.6, "evenement": "piano_livre"}]
## Chacun saisit un bout (touche d'action près d'un bout). À deux, la charge est soulevée, entre les deux porteurs, et
## on avance ensemble (un peu ralentis) ; trop loin l'un de l'autre, elle tombe. Seul, on la traîne, très lentement :
## jamais bloquant, mais c'est long (et ça racle). Arrivée à destination : l'événement de la quête, et elle y reste.
## L'hôte calcule tout et envoie la position à tous ; chaque ordinateur construit les charges ouvertes.

const FORMS := {"piano": 1.5, "armoire": 1.2, "table": 2.2, "tronc": 2.6, "panneau": 1.8, "canape": 2.0, "statue": 1.0}
const GRAB_REACH := 1.0  ## distance à un bout pour le saisir
const LIFT := 0.75  ## hauteur portée à deux
const DRAG_Y := 0.12
const SPEED_TWO := 0.6  ## à deux, on avance à 60 %
const SPEED_ALONE := 0.28  ## seul, on traîne
const BREAK_GAP := 1.6  ## au-delà de la longueur + 1,6 m entre les porteurs, ça tombe
const SEND_EVERY := 0.08

## (hôte) clé « quête:id » -> {pos: Vector3, yaw, porteurs: {bout (0/1): joueur}}
var loads := {}
var _nodes := {}  ## clé -> Node3D (sur tous les ordinateurs)
var _state := {}  ## (clients) clé -> [pos, yaw, porteurs]
var _send := 0.0


func _init() -> void:
	name = "Charges"


func _ready() -> void:
	add_to_group("station")
	add_to_group("charges")


static func current() -> HeavyLoads:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("charges") as HeavyLoads if tree != null else null


static func length_of(form: String) -> float:
	return float(FORMS.get(form, 1.6))


## Les charges des étapes en cours des quêtes découvertes (pur) : [{quete, charge, livree}].
static func open_loads(defs: Dictionary, discovered: Array, states: Dictionary, used: Array) -> Array:
	var out := []
	for id: String in discovered:
		var st: Dictionary = states.get(id, {})
		var steps: Array = defs.get(id, {}).get("etapes", [])
		var i := int(st.get("etape", 0))
		for k in range(0, mini(i + 1, steps.size())):  # celles des étapes passées restent (livrées) dans le décor
			for c: Dictionary in steps[k].get("charges", []):
				var key := "%s:charge:%s" % [id, c["id"]]
				if k == i or used.has(key):
					out.append({"quete": id, "charge": c, "livree": used.has(key)})
	return out


## Les deux bouts d'une charge (pur) : à ± la moitié de sa longueur, dans son axe.
static func ends(pos: Vector3, yaw: float, form: String) -> Array[Vector3]:
	var half := length_of(form) / 2.0
	var axis := Vector3(cos(yaw), 0, -sin(yaw))
	return [pos - axis * half, pos + axis * half]


## À deux (pur) : le centre entre les porteurs, et l'angle qui va de l'un à l'autre.
static func carried_between(a: Vector3, b: Vector3) -> Dictionary:
	var d := b - a
	return {"pos": Vector3((a.x + b.x) / 2.0, LIFT, (a.z + b.z) / 2.0), "yaw": atan2(-d.z, d.x)}


func _key(o: Dictionary) -> String:
	return "%s:charge:%s" % [o["quete"], o["charge"]["id"]]


func _open() -> Array:
	var side := SideQuests.current()
	if side == null:
		return []
	return open_loads(side.defs, side.discovered, side.states, side.used_spots)


# ---------------------------------------------------------------- station (Hands)

func prompt_for(player: Player) -> Dictionary:
	for o: Dictionary in _open():
		if o["livree"]:
			continue
		var k := _key(o)
		var holders: Dictionary = _holders(k)
		for e: int in holders:
			if int(holders[e]) == player.peer_id:
				return {"texte": "Lâcher " + str(o["charge"].get("texte", "la charge")), "action": "lacher:" + k}
		var pe := _pose(k, o["charge"])
		var ee := ends(pe[0], pe[1], str(o["charge"]["forme"]))
		for e in 2:
			if not holders.has(e) and Vector2(ee[e].x - player.global_position.x, ee[e].z - player.global_position.z).length() <= GRAB_REACH:
				var n := holders.size()
				return {"texte": ("Saisir l'autre bout de " if n == 1 else "Saisir un bout de ") + str(o["charge"].get("texte", "la charge")),
					"action": "saisir:%d:%s" % [e, k]}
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


## Hôte : « saisir:bout:clé » ou « lacher:clé ».
func act(peer: int, action: String) -> bool:
	var parts := action.split(":", true, 2)
	if parts[0] == "lacher":
		var k := action.substr(7)
		_release(k, peer)
		return true
	if parts[0] != "saisir" or parts.size() < 3:
		return false
	var e := int(parts[1])
	var k := parts[2]
	for o: Dictionary in _open():
		if _key(o) != k or o["livree"]:
			continue
		var l := _host_load(k, o["charge"])
		var holders: Dictionary = l["porteurs"]
		if holders.has(e) or holders.values().has(peer):
			return false
		holders[e] = peer
		Log.info("charges", "Joueur %d saisit %s (%d porteur(s))" % [peer, o["charge"].get("texte", k), holders.size()])
		return true
	return false


func _release(k: String, peer: int) -> void:
	if not loads.has(k):
		return
	var holders: Dictionary = loads[k]["porteurs"]
	for e: int in holders.keys():
		if int(holders[e]) == peer:
			holders.erase(e)
	if holders.is_empty():
		var p: Vector3 = loads[k]["pos"]
		loads[k]["pos"] = Vector3(p.x, 0.0, p.z)  # posée par terre


func _host_load(k: String, c: Dictionary) -> Dictionary:
	if not loads.has(k):
		var at: Array = c["depart"]
		loads[k] = {"pos": Vector3(float(at[0]), 0.0, float(at[1])), "yaw": float(c.get("angle", 0.0)), "porteurs": {}}
	return loads[k]


func _holders(k: String) -> Dictionary:
	if is_multiplayer_authority():
		return loads[k]["porteurs"] if loads.has(k) else {}
	return _state[k][2] if _state.has(k) else {}


## [position, angle] de la charge, telle que connue ici.
func _pose(k: String, c: Dictionary) -> Array:
	if is_multiplayer_authority() and loads.has(k):
		return [loads[k]["pos"], loads[k]["yaw"]]
	if _state.has(k):
		return [_state[k][0], _state[k][1]]
	var at: Array = c["depart"]
	return [Vector3(float(at[0]), 0.0, float(at[1])), float(c.get("angle", 0.0))]


# ---------------------------------------------------------------- simulation (hôte) et affichage (partout)

func _physics_process(delta: float) -> void:
	var open := _open()
	var keys := {}
	for o: Dictionary in open:
		var k := _key(o)
		keys[k] = true
		if not _nodes.has(k):
			_nodes[k] = _build(str(o["charge"]["forme"]))
			add_child(_nodes[k])
		if is_multiplayer_authority() and not o["livree"]:
			_simulate(k, o, delta)
		var n: Node3D = _nodes[k]
		if o["livree"]:
			var d: Array = o["charge"]["destination"]
			n.position = Vector3(float(d[0]), 0.0, float(d[1]))
			n.rotation.y = float(o["charge"].get("angle_arrivee", o["charge"].get("angle", 0.0)))
			continue
		var pe := _pose(k, o["charge"])
		n.position = n.position.lerp(pe[0], minf(1.0, delta * 14.0)) if n.position != Vector3.ZERO else pe[0]
		n.rotation.y = lerp_angle(n.rotation.y, float(pe[1]), minf(1.0, delta * 14.0))
		var holders := _holders(k)
		n.rotation.z = 0.0 if holders.size() != 1 else 0.12  # traînée : un bout levé, l'autre racle
	for k: String in _nodes.keys():
		if not keys.has(k):
			(_nodes[k] as Node3D).queue_free()
			_nodes.erase(k)
			loads.erase(k)
	_slow_local_player()
	if is_multiplayer_authority():
		_send += delta
		if _send >= SEND_EVERY:
			_send = 0.0
			for k: String in loads:
				_sync.rpc(k, loads[k]["pos"], loads[k]["yaw"], loads[k]["porteurs"])


func _simulate(k: String, o: Dictionary, _delta: float) -> void:
	var l := _host_load(k, o["charge"])
	var holders: Dictionary = l["porteurs"]
	for e: int in holders.keys():  # un porteur parti
		if _player(int(holders[e])) == null:
			holders.erase(e)
	var form := str(o["charge"]["forme"])
	if holders.size() == 2:
		var a := _player(int(holders[0])).global_position
		var b := _player(int(holders[1])).global_position
		if a.distance_to(b) > length_of(form) + BREAK_GAP:
			Log.info("charges", "%s tombe : les porteurs se sont éloignés" % o["charge"].get("texte", k))
			holders.clear()
			l["pos"] = Vector3(l["pos"].x, 0.0, l["pos"].z)
			return
		var c := carried_between(a, b)
		l["pos"] = c["pos"]
		l["yaw"] = c["yaw"]
	elif holders.size() == 1:
		var e: int = holders.keys()[0]
		var p := _player(int(holders[e])).global_position
		var center: Vector3 = l["pos"]
		var away := Vector3(center.x - p.x, 0, center.z - p.z)
		var dir := away.normalized() if away.length() > 0.05 else Vector3.RIGHT
		var half := length_of(form) / 2.0
		var c := Vector3(p.x, DRAG_Y, p.z) + dir * (half + 0.35)  # on tire par un bout, l'autre racle derrière
		l["pos"] = c
		l["yaw"] = atan2(-dir.z, dir.x) + (0.0 if e == 0 else PI)
	else:
		return
	var dest: Array = o["charge"]["destination"]
	var d := Vector2(l["pos"].x - float(dest[0]), l["pos"].z - float(dest[1])).length()
	if d <= float(o["charge"].get("rayon", 1.6)):
		_deliver(k, o)


func _deliver(k: String, o: Dictionary) -> void:
	var side := SideQuests.current()
	loads.erase(k)
	if side != null:
		side.used_spots = side.used_spots + [k]
	Log.info("charges", "%s est arrivé(e) à destination" % o["charge"].get("texte", k))
	var quests := QuestEngine.current()
	if quests != null and o["charge"].has("evenement"):
		quests.notify(str(o["charge"]["evenement"]))


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync(k: String, pos: Vector3, yaw: float, holders: Dictionary) -> void:
	_state[k] = [pos, yaw, holders]


## Le joueur de cet ordinateur porte-t-il quelque chose ? Il avance moins vite.
func _slow_local_player() -> void:
	var me: Player = null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			me = p
	if me == null:
		return
	var factor := 1.0
	for k: String in _nodes:
		var holders := _holders(k)
		if holders.values().has(me.peer_id):
			factor = SPEED_TWO if holders.size() >= 2 else SPEED_ALONE
	me.speed_factor = factor


func _player(peer: int) -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).peer_id == peer:
			return p
	return null


# ---------------------------------------------------------------- les formes (visuel B : volumes peints)

func _build(form: String) -> Node3D:
	var g := Node3D.new()
	g.name = "Charge_" + form
	var L := length_of(form)
	match form:
		"piano":
			Shapes.cbox(g, Vector3(L, 1.1, 0.55), Vector3(0, 0.55, 0), Color("2b2321"), 0.04)
			Shapes.cbox(g, Vector3(L * 0.9, 0.06, 0.22), Vector3(0, 0.72, 0.36), Palette.WHITE, 0.01)
			for i in 9:
				Shapes.cbox(g, Vector3(0.05, 0.03, 0.12), Vector3(-L * 0.4 + i * L * 0.1, 0.77, 0.34), Color("2b2321"), 0.005)
			Shapes.cbox(g, Vector3(0.3, 0.32, 0.03), Vector3(0, 0.98, 0.29), Palette.WOOD, 0.01)  # le pupitre
		"armoire":
			Shapes.cbox(g, Vector3(L, 1.9, 0.6), Vector3(0, 0.95, 0), Palette.WOOD_DARK, 0.04)
			for s: float in [-1.0, 1.0]:
				Shapes.cbox(g, Vector3(L * 0.46, 1.7, 0.04), Vector3(s * L * 0.245, 0.95, 0.31), Palette.WOOD, 0.02)
				Shapes.sphere(g, 0.04, Vector3(s * 0.06, 1.0, 0.35), Palette.YELLOW)
		"table":
			Shapes.cbox(g, Vector3(L, 0.08, 0.9), Vector3(0, 0.74, 0), Palette.WOOD, 0.02)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					Shapes.cbox(g, Vector3(0.07, 0.7, 0.07), Vector3(x * (L / 2.0 - 0.12), 0.35, z * 0.36), Palette.WOOD_DARK, 0.01)
		"tronc":  # le tronc scié (kit Blender, ticket #214)
			var t := Models.instance("tronc_scie", false)
			t.position.y = -0.02
			g.add_child(t)
		"panneau":
			Shapes.cbox(g, Vector3(L, 0.9, 0.06), Vector3(0, 0.75, 0), Palette.WHITE, 0.02)
			Shapes.cbox(g, Vector3(L * 0.9, 0.1, 0.07), Vector3(0, 1.1, 0), Palette.BLUE, 0.01)
			for s: float in [-1.0, 1.0]:
				Shapes.cbox(g, Vector3(0.06, 0.3, 0.06), Vector3(s * L * 0.4, 0.15, 0), Palette.METAL, 0.01)
		"canape":
			Shapes.cbox(g, Vector3(L, 0.45, 0.85), Vector3(0, 0.3, 0), Color("9b6fa8"), 0.06)
			Shapes.cbox(g, Vector3(L, 0.5, 0.2), Vector3(0, 0.7, -0.33), Color("9b6fa8"), 0.06)
			for s: float in [-1.0, 1.0]:
				Shapes.cbox(g, Vector3(0.18, 0.35, 0.85), Vector3(s * (L / 2.0 - 0.09), 0.6, 0), Color("86599a"), 0.05)
		_:
			Shapes.cbox(g, Vector3(0.6, 1.4, 0.6), Vector3(0, 0.7, 0), Palette.STONE, 0.05)
			Shapes.sphere(g, 0.3, Vector3(0, 1.65, 0), Palette.STONE)
	for s: float in [-1.0, 1.0]:  # les deux bouts à saisir : deux poignées jaunes
		Shapes.cbox(g, Vector3(0.08, 0.06, 0.3), Vector3(s * (L / 2.0 + 0.04), 0.6, 0), Palette.YELLOW, 0.02)
	return g
