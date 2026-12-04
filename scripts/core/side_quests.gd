class_name SideQuests
extends Node
## Les quêtes secondaires à découvrir (ticket #127, fiche 12), nœud « QuetesSecondaires ».
## Une quête secondaire est un fichier de data/quetes/ avec « secondaire »: true et une « decouverte » :
##   {"type": "parler", "habitant": "monique"}                    un joueur parle à cet habitant (sur E ; avant le
##                                                                 ticket #269 : s'en approcher, ce qui le faisait parler
##                                                                 de son problème au passage) ;
##   {"type": "lieu", "position": [x, z], "rayon": 2, "heure_min": 13.1, "heure_max": 13.4}   au bon endroit
##                                                                 (et au bon moment : heures facultatives) ;
##   {"type": "relation", "habitant": "kevin", "sympathie": 40}   un habitant aime assez un joueur ;
##   {"type": "evenement", "nom": "plainte_nids_de_poule"}         un événement du jeu (QuestEngine.notify) ;
##   {"type": "conversation"}                                      seulement par une réponse en conversation (#206) ;
##   {"type": "et" | "ou", "conditions": [...]}                    toutes, ou l'une d'elles.
## Jamais sur une carte avec un point d'exclamation : on les trouve en vivant dans le village.
## L'hôte découvre les quêtes et mène chacune avec son propre QuestEngine (secondaire) ; l'état de toutes est envoyé
## aux autres ordinateurs (`discovered`, `states`) pour le carnet.

const CHECK_EVERY := 0.5
const TALK_REACH := 2.2

## État synchronisé (écrit par l'hôte).
var targets := {}  ## où avancer les quêtes découvertes (carte du carnet, ticket #278) : {quête: {titre, cibles: {objectif: [Vector3]}}}
var discovered: Array = []  ## identifiants des quêtes découvertes, dans l'ordre
var states := {}  ## identifiant -> {etape, faits, progression, finie}
var used_spots: Array = []  ## postes « une fois » déjà utilisés (« quête:poste », QuestSpots, ticket #128)

var defs := {}  ## identifiant -> quête (données), les quêtes secondaires seulement
var _check := 0.0
var _engines := {}  ## (hôte) identifiant -> QuestEngine
var _announced := {}


func _init() -> void:
	name = "QuetesSecondaires"
	_load()
	var cfg := SceneReplicationConfig.new()
	for prop in [":discovered", ":states", ":used_spots", ":targets"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.5
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("quetes_a_decouvrir")
	add_to_group("bug_state")


static func current() -> SideQuests:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("quetes_a_decouvrir") as SideQuests if tree != null else null


func _load() -> void:
	for f in DirAccess.get_files_at(QuestEngine.DIR):
		if not f.ends_with(".json"):
			continue
		var q := QuestEngine.load_quest(f.trim_suffix(".json"))
		if q.get("secondaire", false):
			defs[f.trim_suffix(".json")] = q


## Ajoute une quête secondaire (tests).
func register(id: String, q: Dictionary) -> void:
	defs[id] = q


## La découverte est-elle déclenchée ? (pur) `ctx` : {joueurs: [Vector3], habitants: {id: Vector3}, heure: float,
## sympathie: {habitant: la meilleure sympathie envers un joueur}, evenement: nom ou "", etape_principale: id}.
static func triggered(trigger: Dictionary, ctx: Dictionary) -> bool:
	match str(trigger.get("type", "")):
		"parler":  # on lui a parlé (Conversations.talk → notify_talk) ; jamais en passant à côté
			return str(ctx.get("parle_a", "")) != "" and ctx["parle_a"] == trigger.get("habitant", "")
		"lieu":
			var h := float(ctx.get("heure", 0.0))
			if h < float(trigger.get("heure_min", -1.0)) or h > float(trigger.get("heure_max", 99.0)):
				return false
			var pos: Array = trigger.get("position", [0, 0])
			for p: Vector3 in ctx.get("joueurs", []):
				if Vector2(p.x, p.z).distance_to(Vector2(float(pos[0]), float(pos[1]))) <= float(trigger.get("rayon", 2.0)):
					return true
		"et":  # toutes les conditions (ticket #133) : {"type": "et", "conditions": [...]}
			for c: Dictionary in trigger.get("conditions", []):
				if not triggered(c, ctx):
					return false
			return not (trigger.get("conditions", []) as Array).is_empty()
		"ou":  # l'une des conditions (ticket #294) : {"type": "ou", "conditions": [...]}
			return (trigger.get("conditions", []) as Array).any(func(c: Dictionary) -> bool: return triggered(c, ctx))
		"etape":  # la quête du rond-point en est à cette étape (ticket #289 : la fête finance le projet)
			return str(ctx.get("etape_principale", "")) == str(trigger.get("etape", "?"))
		"heure":  # à partir d'une heure (et jusqu'à une autre) : {"type": "heure", "min": 15.0, "max": 17.0}
			var h := float(ctx.get("heure", 0.0))
			return h >= float(trigger.get("min", 0.0)) and h <= float(trigger.get("max", 99.0))
		"jour":  # un jour de la semaine (« samedi », « dimanche »…) ou une date (« 07-14 ») : week-end et fêtes
			var days: Array = trigger.get("jours", [])
			return days.has(str(ctx.get("jour_semaine", ""))) or days.has(str(ctx.get("date", "")).right(5))
		"relation":
			var s: Variant = (ctx.get("sympathie", {}) as Dictionary).get(str(trigger.get("habitant", "")), null)
			return s != null and int(s) >= int(trigger.get("sympathie", 40))
		"evenement":
			return str(ctx.get("evenement", "")) != "" and ctx["evenement"] == trigger.get("nom", "")
	return false


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _process(delta: float) -> void:
	_check += delta
	if _check < CHECK_EVERY:
		return
	_check = 0.0
	if _in_tutorial():
		return  # pendant le tuto, rien d'autre ne s'annonce ni ne se découvre (le joueur apprend : ticket #269)
	for id: String in discovered:  # sur tous les ordinateurs : on annonce chaque nouvelle quête
		if not _announced.has(id):
			_announced[id] = true
			if defs.has(id):
				Notifications.push("Nouvelle quête dans le carnet (J) : %s" % defs[id].get("titre", id), 5.0)
	if not is_multiplayer_authority():
		return
	var ctx := _context("")
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), ctx):
			discover(id)
	_refresh_states()


static func _in_tutorial() -> bool:
	var t := Tutorial.current()
	return t != null and t.active()


## Hôte : un joueur vient d'engager la conversation avec cet habitant (sur E) : ses quêtes « parler » se découvrent.
func notify_talk(resident: String) -> void:
	if not is_multiplayer_authority() or resident == "" or _in_tutorial():
		return
	var ctx := _context("")
	ctx["parle_a"] = resident
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), ctx):
			discover(id)


## Hôte : un événement du jeu peut faire découvrir une quête.
func notify(event_name: String, _peer := 0) -> void:
	if not is_multiplayer_authority():
		return
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), {"evenement": event_name}):
			discover(id)


## Hôte : la quête est découverte ; elle commence (à l'étape `step` : partie reprise).
func discover(id: String, step := 0) -> void:
	if discovered.has(id) or not defs.has(id):
		return
	var engine := QuestEngine.new(true)
	engine.name = "Quete_" + id
	add_child(engine)
	engine.start_data(id, defs[id], step)
	_engines[id] = engine
	discovered = discovered + [id]
	Log.info("quetes", "Quête secondaire découverte : %s" % defs[id].get("titre", id))
	_refresh_states()


func _refresh_states() -> void:
	var next := {}
	var where := {}
	for id: String in _engines:
		var e: QuestEngine = _engines[id]
		next[id] = {"etape": e.step_index, "faits": e.done, "progression": e.progress, "finie": e.is_finished()}
		if not e.is_finished() and not e.targets.is_empty():
			where[id] = {"titre": str(defs[id].get("titre", id)), "cibles": e.targets}
	if next != states:
		states = next
	if where != targets:
		targets = where


func _context(event_name: String) -> Dictionary:
	var players := []
	for p in get_tree().get_nodes_in_group("player"):
		players.append((p as Node3D).global_position)
	var residents := {}
	var village := get_tree().get_first_node_in_group("village") as Village
	if village != null:
		for npc: PersonModel in village.all_npcs:
			if npc.has_meta("habitant"):
				residents[str(npc.get_meta("habitant"))] = npc.global_position
	var sympathy := {}
	var rel := Relations.current()
	if rel != null:
		for k: String in rel.table:
			var id := k.split(":")[0]
			sympathy[id] = maxi(int(sympathy.get(id, -100)), int((rel.table[k] as Dictionary).get("s", 0)))
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	return {"joueurs": players, "habitants": residents, "heure": state.hour if state != null else 0.0,
		"sympathie": sympathy, "evenement": event_name, "jour_semaine": state.weekday_name() if state != null else "",
		"date": state.date if state != null else "", "etape_principale": _main_step()}


## L'étape en cours de la quête principale (« financer »…), "" sans quête.
func _main_step() -> String:
	var q := QuestEngine.current()
	if q == null or q.quest.is_empty() or q.is_finished():
		return ""
	return str(q.current_step().get("id", ""))


## Pour le carnet, sur tous les ordinateurs : [{titre, objectifs: [{texte, fait}], finie}].
func entries() -> Array:
	var out := []
	for id: String in discovered:
		var q: Dictionary = defs.get(id, {})
		var st: Dictionary = states.get(id, {})
		out.append(entry_for(q, st))
	return out


## Une quête du carnet (pur) : son titre, les objectifs de l'étape en cours (cochés), terminée ou non.
static func entry_for(q: Dictionary, st: Dictionary) -> Dictionary:
	var steps: Array = q.get("etapes", [])
	var i := int(st.get("etape", 0))
	var done: Array = st.get("faits", [])
	var progress: Dictionary = st.get("progression", {})
	var objectives := []
	if not st.get("finie", false) and i >= 0 and i < steps.size():
		for o: Dictionary in steps[i].get("objectifs", []):
			var text := str(o["texte"])
			if str(progress.get(o["id"], "")) != "":
				text += " (%s)" % progress[o["id"]]
			objectives.append({"texte": text, "fait": done.has(o["id"])})
	return {"titre": str(q.get("titre", "?")), "objectifs": objectives, "finie": bool(st.get("finie", false))}


## Sauvegarde : les quêtes découvertes et leur étape.
func snapshot() -> Dictionary:
	var steps := {}
	for id: String in states:
		steps[id] = int(states[id].get("etape", 0))
	return {"decouvertes": discovered, "etapes": steps, "postes_utilises": used_spots}


func restore(data: Dictionary) -> void:
	used_spots = data.get("postes_utilises", [])
	for id: String in data.get("decouvertes", []):
		discover(id, int((data.get("etapes", {}) as Dictionary).get(id, 0)))


func bug_state() -> Dictionary:
	return {"decouvertes": discovered, "etats": states}
