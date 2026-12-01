class_name QuestSpots
extends Node3D
## Les postes des quêtes secondaires (ticket #128), nœud « PostesDeQuete » : des endroits où l'on peut faire quelque
## chose pendant une étape (reboucher un nid-de-poule, mesurer une haie, trancher un différend), décrits dans la quête :
##   "postes": [{"id", "position": [x, z], "texte": "Reboucher le nid-de-poule", "evenement": "nid_rebouche",
##               "role": "agent" (facultatif), "une_fois": true, "decor": "nid_de_poule",
##               "dire": {"pnj": "bernard", "replique": "…"}, "relation": {"habitant": "bernard", "evenement": "aide"},
##               "budget": 4000, "popularite": 1, "geste": {…}, "a_deux": true, "rate": "…" (ticket #207)}]
## Une étape peut avoir son décor : "decor": [{"forme": "enclos_troue", "position": [x, z]}] (ticket #205).
## et, pour toute la quête une fois découverte : "decor": [{"forme": "haie", "position": [x, z]}].
## Sur tous les ordinateurs : les postes de l'étape en cours (état envoyé par SideQuests) sont affichés et proposés ;
## l'hôte fait l'action. Un poste « une_fois » disparaît quand il a servi.

const REACH := 1.4
const DECORS := ["nid_de_poule", "haie", "echelle_posee", "podium", "guirlande", "tables", "arche", "tracteur_panne", "lettre",
	"enclos", "enclos_troue", "tronc_couche", "rampe", "rampe_montee", "statue_sale", "baie_serveur"]

var _built := {}  ## « quête:poste » ou « quête:decor:i » -> Node3D
## Gestes à deux (ticket #207). (hôte) action -> {joueur: moment du dernier effort} ; action -> jauge (0 → 1)
var efforts := {}
var together := {}
var _clock := 0.0
var _send := 0.0
var _gesture_action := ""  ## (local) le poste dont le joueur fait le geste
const EFFORT_WINDOW := 0.45  ## un effort compte pendant 0,45 s
const TOGETHER_RATE := 0.14  ## jauge par seconde quand on force à deux (solo : un peu moins)
const TOGETHER_DECAY := 0.05


func _init() -> void:
	name = "PostesDeQuete"


func _ready() -> void:
	add_to_group("station")
	add_to_group("postes_de_quete")


static func current() -> QuestSpots:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("postes_de_quete") as QuestSpots if tree != null else null


## Les postes ouverts en ce moment (pur) : [{quete, poste}], d'après les quêtes découvertes, leur étape et les postes
## déjà utilisés.
static func open_spots(defs: Dictionary, discovered: Array, states: Dictionary, used: Array) -> Array:
	var out := []
	for id: String in discovered:
		var st: Dictionary = states.get(id, {})
		if st.get("finie", false) or not defs.has(id):
			continue
		var steps: Array = defs[id].get("etapes", [])
		var i := int(st.get("etape", 0))
		if i < 0 or i >= steps.size():
			continue
		for s: Dictionary in steps[i].get("postes", []):
			if not (s.get("une_fois", false) and used.has("%s:%s" % [id, s["id"]])):
				out.append({"quete": id, "poste": s})
	return out


func _process(delta: float) -> void:
	_update_together(delta)
	if _gesture_action != "" and spot_def(_gesture_action).is_empty() and Gestures.current() != null:
		Gestures.current().stop(true)  # le poste a servi (à deux : l'hôte l'a fait), ou il a disparu
	var side := SideQuests.current()
	if side == null:
		return
	var want := {}
	for o: Dictionary in open_spots(side.defs, side.discovered, side.states, side.used_spots):
		var s: Dictionary = o["poste"]
		if str(s.get("decor", "")) != "":
			want["%s:%s" % [o["quete"], s["id"]]] = [s["decor"], s["position"]]
	for k: String in side.used_spots:  # le décor de ce qui a été fait (podium monté, guirlandes…)
		if k.contains(":charge:"):  # (une charge livrée : HeavyLoads s'en occupe)
			continue
		var parts := k.split(":")
		for st: Dictionary in (side.defs.get(parts[0], {}) as Dictionary).get("etapes", []):
			for s: Dictionary in st.get("postes", []):
				if s["id"] == parts[-1] and str(s.get("decor_fait", "")) != "":
					want[k + ":fait"] = [s["decor_fait"], s.get("decor_fait_position", s["position"])]
	for id: String in side.discovered:  # le décor de l'étape en cours (ticket #205 : l'enclos troué…)
		var st: Dictionary = side.states.get(id, {})
		var steps: Array = (side.defs.get(id, {}) as Dictionary).get("etapes", [])
		var si := int(st.get("etape", -1))
		if not st.get("finie", false) and si >= 0 and si < steps.size():
			var sd: Array = steps[si].get("decor", [])
			for i in sd.size():
				want["%s:etape%d:%d" % [id, si, i]] = [sd[i]["forme"], sd[i]["position"]]
	for id: String in side.discovered:  # le décor de toute la quête
		var decor: Array = (side.defs.get(id, {}) as Dictionary).get("decor", [])
		for i in decor.size():
			want["%s:decor:%d" % [id, i]] = [decor[i]["forme"], decor[i]["position"]]
	for k: String in _built.keys():
		if not want.has(k):
			_built[k].queue_free()
			_built.erase(k)
	for k: String in want:
		if not _built.has(k):
			_built[k] = _build(str(want[k][0]), want[k][1])


func _build(shape: String, at: Array) -> Node3D:
	var n := Node3D.new()
	n.name = shape.capitalize().replace(" ", "")
	n.position = Vector3(float(at[0]), 0, float(at[1]))
	add_child(n)
	match shape:
		"nid_de_poule":  # un trou sombre dans la route, des éclats de goudron autour
			_box(n, Vector3(0.7, 0.02, 0.5), Vector3(0, 0.055, 0), Palette.INK.lightened(0.1))
			for c: Array in [[Vector3(0.42, 0, 0.1), 0.3], [Vector3(-0.38, 0, -0.18), 1.1], [Vector3(0.1, 0, 0.34), 2.0]]:
				_box(n, Vector3(0.1, 0.03, 0.08), (c[0] as Vector3) + Vector3(0, 0.05, 0), Palette.ROAD.darkened(0.25), c[1])
		"haie":  # une haie bien trop haute (2,6 m), en cubes de feuillage
			for i in 5:  # visuel B (ticket #155) : un pied, et des boules de feuillage
				_box(n, Vector3(0.82, 1.2, 0.6), Vector3(i * 0.85 - 1.7, 0.6, 0), Palette.LEAVES[i % 3].darkened(0.1), 0.05 * (i % 2))
				for k in 3:
					Shapes.sphere(n, 0.5, Vector3(i * 0.85 - 1.7 + (k - 1) * 0.12, 1.3 + k * 0.5, (k % 2) * 0.1), Palette.LEAVES[(i + k) % 3])
		"podium":  # le podium de la fête : une estrade, deux marches
			_box(n, Vector3(2.4, 0.4, 1.6), Vector3(0, 0.2, 0), Palette.WOOD)
			_box(n, Vector3(0.8, 0.2, 0.4), Vector3(0, 0.1, 1.0), Palette.WOOD_DARK)
			_box(n, Vector3(2.4, 0.12, 0.04), Vector3(0, 0.46, 0.81), Palette.RED)
		"guirlande":  # une guirlande de fanions entre deux mâts
			for x: float in [-2.0, 2.0]:
				_box(n, Vector3(0.08, 2.6, 0.08), Vector3(x, 1.3, 0), Palette.WOOD_DARK)
			for i in 9:
				var f := [Palette.BLUE, Palette.WHITE, Palette.RED][i % 3] as Color
				_box(n, Vector3(0.22, 0.24, 0.02), Vector3(-1.8 + i * 0.45, 2.3 - 0.12 * sin(i / 8.0 * PI), 0), f)
		"tables":  # deux grandes tables de banquet
			for z: float in [-0.7, 0.7]:
				_box(n, Vector3(2.6, 0.74, 0.8), Vector3(0, 0.37, z), Palette.WHITE)
		"arche":  # l'arche fleurie du mariage
			for x: float in [-0.9, 0.9]:
				_box(n, Vector3(0.12, 2.2, 0.12), Vector3(x, 1.1, 0), Palette.WHITE)
			_box(n, Vector3(1.95, 0.16, 0.14), Vector3(0, 2.25, 0), Palette.WHITE)
			for i in 7:
				_box(n, Vector3(0.16, 0.16, 0.16), Vector3(-0.9 + i * 0.3, 2.36, 0), [Palette.RED, Palette.YELLOW, Palette.WHITE][i % 3] as Color)
		"tracteur_panne":  # le tracteur de Sylvie, en panne au milieu du champ, qui fume
			var t := Vehicles.build_model("tracteur")
			t.rotation.y = 0.6
			n.add_child(t)
			for i in 3:
				_box(n, Vector3(0.3, 0.3, 0.3) * (1.0 + i * 0.4), Vector3(0.25 + i * 0.1, 1.9 + i * 0.45, 0.6), Palette.METAL.lightened(0.3 + i * 0.15))
		"lettre":  # une enveloppe oubliée sur le meuble du courrier
			_box(n, Vector3(0.3, 0.02, 0.2), Vector3(0, 0.83, 0), Palette.PAPER, 0.3)
			_box(n, Vector3(0.06, 0.022, 0.05), Vector3(0.08, 0.84, 0.05), Palette.RED, 0.3)
		"enclos", "enclos_troue":  # l'enclos des poules de Sylvie (ticket #205) ; troué : un grand trou dans le grillage
			for i in 8:
				var a := i * TAU / 8.0
				_box(n, Vector3(0.07, 0.8, 0.07), Vector3(cos(a) * 1.6, 0.4, sin(a) * 1.6), Palette.WOOD_DARK)
			for i in 8:
				if shape == "enclos_troue" and i == 2:
					continue
				var a := (i + 0.5) * TAU / 8.0
				_box(n, Vector3(1.22, 0.6, 0.02), Vector3(cos(a) * 1.48, 0.42, sin(a) * 1.48), Palette.METAL.lightened(0.45), -a + PI / 2.0)
			_box(n, Vector3(0.5, 0.4, 0.4), Vector3(0.4, 0.2, -0.5), Palette.WOOD)  # le poulailler
			_box(n, Vector3(0.56, 0.08, 0.46), Vector3(0.4, 0.44, -0.5), Palette.ROOF)
		"tronc_couche":  # un arbre tombé en travers de la route
			var tr := Shapes.cylinder(n, 0.26, 0.32, 3.2, Vector3(0, 0.3, 0), Color("6b4a33"), 10)
			tr.rotation.z = PI / 2.0  # en travers de la route (axe x)
			for k in 3:
				Shapes.sphere(n, 0.45, Vector3(1.9 + k * 0.1, 0.6, (k - 1) * 0.4), Palette.LEAVES[k % 3])
		"rampe", "rampe_montee":  # la rampe de skate de Kévin : des planches en tas, puis montée
			if shape == "rampe":
				for k in 4:
					_box(n, Vector3(2.0, 0.04, 0.3), Vector3(0, 0.04 + k * 0.05, (k - 1.5) * 0.32), Palette.WOOD, 0.05 * k)
			else:
				var r := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(2.0, 0.8, 1.6)
				pm.left_to_right = 1.0
				r.mesh = pm
				r.material_override = Painted.material(Palette.WOOD)
				r.position = Vector3(0, 0.4, 0)
				r.rotation.y = PI / 2.0
				n.add_child(r)
		"statue_sale":  # la statue du fondateur, couverte de mousse et de fientes
			for k in 5:
				_box(n, Vector3(0.18, 0.08, 0.16), Vector3(-0.2 + k * 0.1, 1.2 + (k % 2) * 0.3, 0.3), Color("6e8a4c"), k * 0.4)
		"baie_serveur":  # les câbles qui pendent, derrière l'ordinateur de la mairie
			for k in 6:
				_box(n, Vector3(0.03, 0.6 + k * 0.08, 0.03), Vector3(-0.25 + k * 0.1, 0.4, 0), [Palette.BLUE, Palette.RED, Palette.YELLOW][k % 3] as Color)
		"echelle_posee":  # l'échelle contre le mur
			var l := PropModels.build("echelle")
			l.rotation = Vector3(-1.25, 0, 0)
			l.position = Vector3(0, 0.95, 0)
			n.add_child(l)
	return n


func _box(parent: Node3D, s: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	m.rotation.y = rot_y
	parent.add_child(m)


# ---------------------------------------------------------------- station (Hands)

func prompt_for(player: Player) -> Dictionary:
	var spot := _near(player)
	if spot.is_empty():
		return {}
	return {"texte": str(spot["poste"]["texte"]), "action": "%s:%s" % [spot["quete"], spot["poste"]["id"]]}


func _near(player: Player) -> Dictionary:
	var side := SideQuests.current()
	if side == null:
		return {}
	var best := {}
	var best_d := REACH
	for o: Dictionary in open_spots(side.defs, side.discovered, side.states, side.used_spots):
		var at: Array = o["poste"]["position"]
		var d := Vector2(player.global_position.x - float(at[0]), player.global_position.z - float(at[1])).length()
		if d <= best_d:
			best = o
			best_d = d
	return best


func request(action: String) -> void:
	var spot := spot_def(action)
	var g := Gestures.current()
	if spot.has("geste") and g != null and not g.active():  # un geste d'abord (ticket #207)
		var gesture: Dictionary = (spot["geste"] as Dictionary).duplicate()
		gesture["a_deux"] = spot.get("a_deux", false)
		_gesture_action = action
		g.start(gesture, str(spot["texte"]), str(spot.get("rate", "")), func(ok: bool) -> void:
			_gesture_action = ""
			if ok and not gesture["a_deux"]:
				_send_act(action),
			func() -> void: _send_effort(action))
		return
	_send_act(action)


func _send_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Le poste « quête:poste » ouvert en ce moment ({} : aucun).
func spot_def(action: String) -> Dictionary:
	var side := SideQuests.current()
	if side == null:
		return {}
	for o: Dictionary in open_spots(side.defs, side.discovered, side.states, side.used_spots):
		if "%s:%s" % [o["quete"], o["poste"]["id"]] == action:
			return o["poste"]
	return {}


# ---------------------------------------------------------------- à deux (ticket #207)

func _send_effort(action: String) -> void:
	if is_multiplayer_authority():
		effort(multiplayer.get_unique_id(), action)
	else:
		_rpc_effort.rpc_id(1, action)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_effort(action: String) -> void:
	if is_multiplayer_authority():
		effort(multiplayer.get_remote_sender_id(), action)


## Hôte : ce joueur force sur ce poste.
func effort(peer: int, action: String) -> void:
	if spot_def(action).is_empty():
		return
	if not efforts.has(action):
		efforts[action] = {}
	efforts[action][peer] = _clock


## Combien forcent en ce moment (pur) ; il en faut deux (un seul si on joue seul).
static func helpers_now(by_peer: Dictionary, now: float, window: float) -> int:
	var n := 0
	for p: int in by_peer:
		if now - float(by_peer[p]) <= window:
			n += 1
	return n


## Hôte : la jauge des postes « à deux » avance quand assez de joueurs forcent ensemble ; pleine, le poste sert.
func _update_together(delta: float) -> void:
	_clock += delta
	if not is_multiplayer_authority() or efforts.is_empty():
		return
	var players := get_tree().get_nodes_in_group("player").size()
	var need := mini(2, maxi(players, 1))
	_send += delta
	var send := _send >= 0.1
	if send:
		_send = 0.0
	for action: String in efforts.keys():
		var n := helpers_now(efforts[action], _clock, EFFORT_WINDOW)
		var v := float(together.get(action, 0.0))
		if n >= need:
			v += delta * TOGETHER_RATE * (1.0 if need >= 2 else 0.7)
		else:
			v = maxf(v - delta * TOGETHER_DECAY, 0.0)
		together[action] = v
		if v >= 1.0:
			var first: int = (efforts[action] as Dictionary).keys()[0]
			efforts.erase(action)
			together.erase(action)
			act(first, action)
			_progress.rpc(action, 1.0, n)
		elif send:
			_progress.rpc(action, v, n)
		if n == 0 and v <= 0.0:
			efforts.erase(action)


@rpc("authority", "call_local", "unreliable_ordered")
func _progress(action: String, value: float, n: int) -> void:
	if action == _gesture_action and Gestures.current() != null:
		Gestures.current().set_shared(value, n)


## Hôte : le joueur `peer` utilise le poste « quête:poste ». Renvoie true si l'action a eu lieu.
func act(peer: int, action: String) -> bool:
	var side := SideQuests.current()
	if side == null:
		return false
	var parts := action.split(":")
	for o: Dictionary in open_spots(side.defs, side.discovered, side.states, side.used_spots):
		var s: Dictionary = o["poste"]
		if o["quete"] != parts[0] or s["id"] != parts[-1]:
			continue
		if s.has("role") and not Props.may(peer, str(s["role"])):
			Log.info("quetes", "Joueur %d : « %s », c'est le travail de : %s" % [peer, s["texte"], s["role"]])
			var who := Props.current()._player(peer) if Props.current() != null else null
			if who != null:
				Dialogue.say(who, "C'est le travail de l'agent technique." if s["role"] == "agent" else "Ce n'est pas mon rôle.")
			return false
		if s.get("une_fois", false):
			side.used_spots = side.used_spots + ["%s:%s" % [o["quete"], s["id"]]]
		var village := get_tree().get_first_node_in_group("village") as Village
		if s.has("dire") and village != null:
			var who := str(s["dire"].get("pnj", ""))
			var npc: Node3D = village.npcs.get(who, null)
			if who == "" and Props.current() != null:  # sans PNJ : c'est le joueur qui le dit (ticket #133)
				npc = Props.current()._player(peer)
			if npc != null:
				Dialogue.say_line(npc, str(s["dire"]["replique"]), who)
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		if state != null:  # un poste qui rapporte (ou coûte) : vendre le bois à M. Dubéton (ticket #205)
			state.budget += int(s.get("budget", 0))
			state.popularity += float(s.get("popularite", 0))
		for r: Dictionary in _list(s.get("relation", [])):
			if Relations.current() != null:
				Relations.current().record(peer, str(r["habitant"]), str(r["evenement"]))
		var quests := QuestEngine.current()
		if quests != null and s.has("evenement"):
			quests.notify(str(s["evenement"]), peer)
		Log.info("quetes", "Joueur %d : %s" % [peer, s["texte"]])
		return true
	return false


static func _list(v: Variant) -> Array:
	if v is Array:
		return v
	return [v] if v is Dictionary else []
