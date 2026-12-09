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
	"enclos", "enclos_troue", "tronc_couche", "rampe", "rampe_montee", "statue_sale", "baie_serveur",
	"affiche_projet", "passage_pieton", "proces_verbal", "premiere_pierre", "permis_affiche"]  # (moments, #295)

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
		if st.get("finie", false) or st.get("rangee", false) or not defs.has(id):
			continue  # (une quête de moments rangée : son étape du rond-point est passée, ticket #295)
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


## Les décors faits dans le kit Blender (tools/kit/quetes.py, nature.py) : forme -> modèle.
const KIT := {"nid_de_poule": "nid_de_poule", "haie": "haie", "podium": "podium", "guirlande": "guirlande",
	"tables": "tables_banquet", "arche": "arche", "enclos": "enclos", "enclos_troue": "enclos_troue",
	"tronc_couche": "tronc_couche", "rampe": "rampe_planches", "rampe_montee": "rampe", "statue_sale": "statue_sale",
	"baie_serveur": "cables"}


func _build(shape: String, at: Array) -> Node3D:
	var n := Node3D.new()
	n.name = shape.capitalize().replace(" ", "")
	n.position = Vector3(float(at[0]), 0, float(at[1]))
	add_child(n)
	var kit: String = KIT.get(shape, "")
	if kit != "":  # le kit Blender (ticket #214)
		var m := Models.instance(kit)
		if shape == "rampe_montee":
			m.rotation.y = PI / 2.0
		n.add_child(m)
		return n
	match shape:
		"tracteur_panne":  # le tracteur de Sylvie, en panne au milieu du champ, qui fume
			var t := Vehicles.build_model("tracteur")
			t.rotation.y = 0.6
			n.add_child(t)
			for i in 3:
				_box(n, Vector3(0.3, 0.3, 0.3) * (1.0 + i * 0.4), Vector3(0.25 + i * 0.1, 1.9 + i * 0.45, 0.6), Palette.METAL.lightened(0.3 + i * 0.15))
		"lettre":  # une enveloppe oubliée sur le meuble du courrier
			_box(n, Vector3(0.3, 0.02, 0.2), Vector3(0, Proportions.CABINET_TOP + 0.01, 0), Palette.PAPER, 0.3)
			_box(n, Vector3(0.06, 0.022, 0.05), Vector3(0.08, Proportions.CABINET_TOP + 0.02, 0.05), Palette.RED, 0.3)
		# ---- ce qui reste d'un moment fort (ticket #295)
		"affiche_projet":  # l'affiche du projet sur un panneau de bois, un peu de travers (c'est voulu)
			for x in [-0.42, 0.42]:
				_box(n, Vector3(0.07, 1.6, 0.07), Vector3(x, 0.8, 0), Palette.WOOD_DARK)
			_box(n, Vector3(1.0, 0.75, 0.05), Vector3(0, 1.25, 0), Palette.WOOD)
			var poster := _box(n, Vector3(0.5, 0.66, 0.012), Vector3(0.03, 1.25, 0.032), Palette.PAPER)
			poster.rotation.z = 0.06
			_ring(n, Vector3(0.03, 1.3, 0.04), 0.13, Palette.RED)
			_box(n, Vector3(0.36, 0.05, 0.004), Vector3(0.03, 1.05, 0.04), Palette.INK)
		"passage_pieton":  # cinq bandes blanches toutes neuves (ne pas marcher dessus avant mardi)
			for i in 5:
				_box(n, Vector3(0.34, 0.06, 2.2), Vector3(-1.2 + i * 0.6, 0.03, 0), Palette.ROAD_LINE)  # (comme les routes)
		"proces_verbal":  # le procès-verbal sur la table du conseil, tamponné d'avance
			_box(n, Vector3(0.24, 0.02, 0.32), Vector3(0, Proportions.TABLE_TOP + 0.01, 0), Palette.PAPER, 0.2)
			_box(n, Vector3(0.07, 0.022, 0.07), Vector3(0.05, Proportions.TABLE_TOP + 0.021, 0.08), Palette.STAMP_INK, 0.2)
		"premiere_pierre":  # la première pierre sur son lit de mortier, sa plaque en laiton, la truelle oubliée dessus
			_box(n, Vector3(0.7, 0.06, 0.52), Vector3(0, 0.03, 0), Palette.ROAD)
			_box(n, Vector3(0.56, 0.38, 0.4), Vector3(0, 0.25, 0), Palette.STONE.darkened(0.06))
			_box(n, Vector3(0.5, 0.04, 0.34), Vector3(0, 0.46, 0), Palette.STONE)
			for side in [-1.0, 1.0]:  # la plaque, des deux côtés (on la lit d'où qu'on arrive)
				_box(n, Vector3(0.32, 0.17, 0.012), Vector3(0, 0.25, side * 0.206), Palette.YELLOW)
				_box(n, Vector3(0.22, 0.02, 0.014), Vector3(0, 0.27, side * 0.207), Palette.INK)
			_box(n, Vector3(0.16, 0.012, 0.11), Vector3(0.06, 0.486, 0.02), Palette.METAL, 0.5)  # la truelle
			_box(n, Vector3(0.11, 0.035, 0.035), Vector3(-0.07, 0.5, -0.04), Palette.WOOD, 0.5)
		"permis_affiche":  # le permis de construire sur la palissade, en trois exemplaires
			for x in [-0.6, 0.6]:
				_box(n, Vector3(0.08, 1.3, 0.08), Vector3(x, 0.65, 0), Palette.WOOD_DARK)
			_box(n, Vector3(1.4, 0.9, 0.04), Vector3(0, 0.75, 0), Palette.ORANGE)
			for i in 3:
				_box(n, Vector3(0.3, 0.4, 0.01), Vector3(-0.38 + i * 0.38, 0.85, 0.028), Palette.PAPER, 0.0)
		"echelle_posee":  # l'échelle contre le mur
			var l := PropModels.build("echelle")
			l.rotation = Vector3(-1.25, 0, 0)
			l.position = Vector3(0, 0.95, 0)
			n.add_child(l)
	return n


func _box(parent: Node3D, s: Vector3, pos: Vector3, color: Color, rot_y := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	m.rotation.y = rot_y
	parent.add_child(m)
	return m


## Un anneau dessiné (le rond-point sur l'affiche) : un tore aplati, face à +z.
func _ring(parent: Node3D, pos: Vector3, radius: float, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius * 0.7
	mesh.outer_radius = radius
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	m.rotation.x = PI / 2.0
	m.scale = Vector3(1, 0.15, 1)
	parent.add_child(m)


# ---------------------------------------------------------------- station (Hands)

func prompt_for(player: Player) -> Dictionary:
	var spot := _near(player)
	if spot.is_empty():
		return {}
	var at: Array = spot["poste"]["position"]
	return {"texte": str(spot["poste"]["texte"]), "action": "%s:%s" % [spot["quete"], spot["poste"]["id"]],
		"position": Vector3(float(at[0]), 0.0, float(at[1]))}  # la pastille sur le poste, pas à l'origine (#364)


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
			var first := _doer(spot_def(action), (efforts[action] as Dictionary).keys())
			efforts.erase(action)
			together.erase(action)
			act(first, action)
			_progress.rpc(action, 1.0, n)
		elif send:
			_progress.rpc(action, v, n)
		if n == 0 and v <= 0.0:
			efforts.erase(action)


## Celui des joueurs qui forcent ensemble au nom duquel le poste sert : le premier qui en a le rôle (l'agent qui
## tasse, l'autre tient la plaque : ticket #294), sinon le premier.
static func _doer(spot: Dictionary, peers: Array) -> int:
	for p: int in peers:
		if not spot.has("role") or Props.may(p, str(spot["role"])):
			return p
	return peers[0]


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
		if s.get("moment", false):  # un moment fort de son rôle (ticket #295) : compté pour le bilan, et fêté chez lui
			if Stats.current() != null:
				Stats.current().add(peer, "moments")
			if peer == multiplayer.get_unique_id():
				_moment_lived(str(s.get("vecu", s["texte"])))
			else:
				_rpc_moment_lived.rpc_id(peer, str(s.get("vecu", s["texte"])))
		return true
	return false


@rpc("authority", "call_remote", "reliable")
func _rpc_moment_lived(text: String) -> void:
	_moment_lived(text)


## Chez le joueur qui l'a vécu : une petite fanfare et une ligne qui le dit (« Moment vécu : la séance est ouverte »).
func _moment_lived(text: String) -> void:
	Audio.play("moment")
	Notifications.push("★ Moment vécu : %s" % text)


static func _list(v: Variant) -> Array:
	if v is Array:
		return v
	return [v] if v is Dictionary else []
