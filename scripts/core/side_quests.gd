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
##
## Les quêtes de moments (ticket #295, docs/systemes/11-le-chapitre.md) : « moments »: true, des postes réservés à un
## rôle (« moment »: true), découvertes avec une étape du rond-point et rangées sans bruit quand elle passe
## (« pendant » : les étapes où elles restent ouvertes, sinon celle de la découverte). Chaque joueur lit son moment au
## début de l'étape ; le carnet ne lui montre que les siens.
##
## Une demande à la fois (ticket #384, docs/systemes/18-le-jeu-qui-comprend.md §4) : une « demande » est une quête
## qu'un habitant nous confie (découverte en lui parlant, par une réponse en conversation, ou par l'amitié d'un
## habitant ; « demande »: true/false dans la quête l'emporte). Chaque joueur en a une ouverte au plus : une demande
## découverte quand toutes les places sont prises attend (`waiting`) ; son habitant en parle sans la confier (réplique
## « attente_dit ») et la confie quand on revient lui parler avec une place libre. Une conversation confie une
## demande au plus. Les quêtes de moments et les événements du chapitre ne sont pas des demandes.

const CHECK_EVERY := 0.5
const TALK_REACH := 2.2

## État synchronisé (écrit par l'hôte).
var targets := {}  ## où avancer les quêtes découvertes (carte du carnet, ticket #278) : {quête: {titre, cibles: {objectif: [Vector3]}}}
var discovered: Array = []  ## identifiants des quêtes découvertes, dans l'ordre
var states := {}  ## identifiant -> {etape, faits, progression, finie}
var used_spots: Array = []  ## postes « une fois » déjà utilisés (« quête:poste », QuestSpots, ticket #128)
var retired: Array = []  ## quêtes de moments rangées : leur étape du rond-point est passée (ticket #295)
var waiting: Array = []  ## demandes en attente, dans l'ordre : [{quete, habitant}] (ticket #384)
var givers := {}  ## demande -> l'habitant qui l'a confiée (ticket #384)

var defs := {}  ## identifiant -> quête (données), les quêtes secondaires seulement
var _check := 0.0
var _engines := {}  ## (hôte) identifiant -> QuestEngine
var _moments_told := {}  ## « quête:étape » dont les moments ont été annoncés sur cet ordinateur
var _talk_gave := {}  ## (hôte) habitant -> la demande qu'il a confiée pendant la conversation en cours (ticket #384)


func _init() -> void:
	name = "QuetesSecondaires"
	_load()
	var cfg := SceneReplicationConfig.new()
	for prop in [":discovered", ":states", ":used_spots", ":targets", ":retired", ":waiting", ":givers"]:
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
	# (une nouvelle quête s'annonce par sa carte, StepCard, sur chaque ordinateur : ticket #363)
	_tell_moments()
	if not is_multiplayer_authority():
		return
	var ctx := _context("")
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), ctx):
			offer(id, "")
	_retire_moments(str(ctx.get("etape_principale", "")))
	_refresh_states()


# ---------------------------------------------------------------- les moments par rôle (ticket #295)

static func is_moments(q: Dictionary) -> bool:
	return bool(q.get("moments", false))


## Les étapes du rond-point pendant lesquelles une quête de moments reste ouverte (pur).
static func moment_steps(q: Dictionary) -> Array:
	var during: Array = q.get("pendant", [])
	if not during.is_empty():
		return during
	return _step_triggers(q.get("decouverte", {}))


## Les étapes du rond-point nommées dans une découverte, même dans un « ou » (la fête : à « financer », ou un
## week-end où Monique vous aime bien).
static func _step_triggers(trigger: Dictionary) -> Array:
	match str(trigger.get("type", "")):
		"etape":
			return [str(trigger.get("etape", ""))]
		"et", "ou":
			var out := []
			for c: Dictionary in trigger.get("conditions", []):
				out.append_array(_step_triggers(c))
			return out
	return []


## Les moments de cette étape d'une quête pour ces rôles (pur) : les textes des postes « moment » réservés à l'un
## d'eux, puis ceux des « annonces » (un moment qu'un autre mécanisme fait vivre : le stand de la fête, le ruban).
## `who` : le rôle en clair à la suite (« Ouvrir la séance (le maire) »), quand on en cumule plusieurs.
static func moments_for(step: Dictionary, roles: Array, who := false) -> Array:
	var out := []
	var items: Array = (step.get("postes", []) as Array).filter(func(s: Dictionary) -> bool: return s.get("moment", false))
	items.append_array(step.get("annonces", []))
	for s: Dictionary in items:
		var r := str(s.get("role", ""))
		if roles.has(r):
			var text := str(s.get("annonce", s.get("texte", "")))
			out.append("%s (%s)" % [text, ROLE_NAMES.get(r, r)] if who else text)
	return out


const ROLE_NAMES := {"maire": "le maire", "adjoint": "l'adjoint", "secretaire": "la secrétaire", "agent": "l'agent"}


## Les rôles du joueur de cet ordinateur (sans équipe, en test : tous).
static func my_roles() -> Array:
	var roster := Roster.current()
	var tree := Engine.get_main_loop() as SceneTree
	var me := tree.root.multiplayer.get_unique_id() if tree != null else 1
	if roster == null or roster.member(me).is_empty():
		return Roster.ROLES.duplicate()
	return roster.roles_of(me)


## Sur tous les ordinateurs : au début d'une étape qui a des moments, chacun lit les siens, une seule fois.
func _tell_moments() -> void:
	for id: String in discovered:
		if retired.has(id) or not defs.has(id):
			continue
		var st: Dictionary = states.get(id, {})
		if st.is_empty() or st.get("finie", false):
			continue
		var i := int(st.get("etape", 0))
		var steps: Array = defs[id].get("etapes", [])
		var key := "%s:%d" % [id, i]
		if _moments_told.has(key) or i < 0 or i >= steps.size():
			continue
		_moments_told[key] = true
		var roles := my_roles()
		var mine := moments_for(steps[i], roles, roles.size() > 1)
		if not mine.is_empty():  # (ils s'écrivent sur l'ordre de mission, qui les annonce lui-même : ticket #334)
			Log.info("quetes", "Moments annoncés (%s) : %s" % [key, " · ".join(mine)])


## Hôte : les quêtes de moments dont l'étape du rond-point est passée se rangent (ni ratées, ni rappelées).
func _retire_moments(main_step: String) -> void:
	var next := retired.duplicate()
	for id: String in discovered:
		if not next.has(id) and defs.has(id) and is_moments(defs[id]) and not moment_steps(defs[id]).has(main_step):
			next.append(id)
			Log.info("quetes", "Moments rangés : %s (étape « %s »)" % [defs[id].get("titre", id), main_step])
	if next != retired:
		retired = next


## Ce joueur voit-il cet objectif ? Un objectif de moment ne se montre qu'à qui en a le rôle (pur).
static func objective_shown(o: Dictionary, roles: Array) -> bool:
	return not o.has("role") or roles.has(str(o["role"]))


static func _in_tutorial() -> bool:
	var t := Tutorial.current()
	return t != null and t.active()


## Hôte : un joueur vient d'engager la conversation avec cet habitant (sur E) : la demande qu'il gardait en attente
## (s'il y a une place), puis ses quêtes « parler », se découvrent. Renvoie la demande en attente qu'il vient de confier
## ("" : aucune) : il le dit (Conversations.talk).
func notify_talk(resident: String) -> String:
	if not is_multiplayer_authority() or resident == "" or _in_tutorial():
		return ""
	_talk_gave.erase(resident)  # une nouvelle conversation
	var from_queue := ""
	for w: Dictionary in waiting:
		if str(w["habitant"]) == resident:
			from_queue = str(w["quete"])
			break
	if from_queue != "" and not offer(from_queue, resident):
		from_queue = ""
	var ctx := _context("")
	ctx["parle_a"] = resident
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), ctx):
			offer(id, resident)
	return from_queue


# ---------------------------------------------------------------- une demande à la fois (ticket #384)

## Une demande d'habitant ? (pur) Ni les moments, ni les événements du chapitre (un lieu, une heure, une étape).
static func is_request(q: Dictionary) -> bool:
	if q.has("demande"):
		return bool(q["demande"])
	if is_moments(q):
		return false
	var trigger: Dictionary = q.get("decouverte", {})
	return str(trigger.get("type", "")) == "conversation" or giver_of(trigger) != ""


## L'habitant nommé dans une découverte (« parler », « relation », même dans un « et » ou un « ou ») ; "" sinon (pur).
static func giver_of(trigger: Dictionary) -> String:
	match str(trigger.get("type", "")):
		"parler", "relation":
			return str(trigger.get("habitant", ""))
		"et", "ou":
			for c: Dictionary in trigger.get("conditions", []):
				var g := giver_of(c)
				if g != "":
					return g
	return ""


## Les demandes ouvertes : découvertes, ni finies ni rangées.
func open_requests() -> Array:
	return discovered.filter(func(id: String) -> bool:
		return defs.has(id) and is_request(defs[id]) and not retired.has(id) \
			and not bool((states.get(id, {}) as Dictionary).get("finie", false)))


## Une demande ouverte par joueur au plus (en solo : une).
func slots() -> int:
	return maxi(1, get_tree().get_nodes_in_group("player").size()) if is_inside_tree() else 1


func open_slots() -> int:
	return slots() - open_requests().size()


## Cet habitant peut-il nous confier une demande maintenant ? Une place libre, et rien confié dans cette conversation.
func can_confide(resident: String) -> bool:
	return open_slots() > 0 and (resident == "" or not _talk_gave.has(resident))


## Hôte : une quête se découvre ; une demande n'est ouverte que s'il reste une place, sinon elle attend. Renvoie vrai
## si la quête est (ou était déjà) ouverte.
func offer(id: String, resident: String) -> bool:
	if discovered.has(id):
		return true
	if not defs.has(id):
		return false
	if not is_request(defs[id]):
		discover(id)
		return true
	var who := resident if resident != "" else giver_of(defs[id].get("decouverte", {}))
	if not can_confide(resident):
		if not waiting.any(func(w: Dictionary) -> bool: return w["quete"] == id):
			waiting = waiting + [{"quete": id, "habitant": who}]
			Log.info("quetes", "Demande en attente : %s (%s)" % [defs[id].get("titre", id), who])
		return false
	if resident != "":
		_talk_gave[resident] = id
	waiting = waiting.filter(func(w: Dictionary) -> bool: return w["quete"] != id)
	if who != "":
		var g := givers.duplicate()
		g[id] = who
		givers = g
	discover(id)
	return true


## Cet habitant a-t-il une demande en attente ?
func waiting_for(resident: String) -> String:
	for w: Dictionary in waiting:
		if str(w["habitant"]) == resident:
			return str(w["quete"])
	return ""


## Avec qui est-on occupé ? Le nom de l'habitant de la première demande ouverte (« Monique »), ou son titre.
func busy_with() -> String:
	for id: String in open_requests():
		var who := str(givers.get(id, giver_of(defs[id].get("decouverte", {}))))
		if who != "":
			return str(Residents.by_id(who).get("nom", who))
		return str(defs[id].get("titre", ""))
	return ""


## Hôte : un événement du jeu peut faire découvrir une quête.
func notify(event_name: String, _peer := 0) -> void:
	if not is_multiplayer_authority():
		return
	for id: String in defs:
		if not discovered.has(id) and triggered(defs[id].get("decouverte", {}), {"evenement": event_name}):
			offer(id, "")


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
		next[id] = {"etape": e.step_index, "faits": e.done, "progression": e.progress, "finie": e.is_finished(),
			"rangee": retired.has(id)}
		if not e.is_finished() and not retired.has(id) and not e.targets.is_empty():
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
		if retired.has(id):
			continue  # (un moment manqué est simplement manqué : ticket #295)
		var q: Dictionary = defs.get(id, {})
		var st: Dictionary = states.get(id, {})
		out.append(entry_for(q, st, my_roles()))
	return out


## Une quête du carnet (pur) : son titre, les objectifs de l'étape en cours (cochés), terminée ou non.
static func entry_for(q: Dictionary, st: Dictionary, roles: Array = Roster.ROLES) -> Dictionary:
	var steps: Array = q.get("etapes", [])
	var i := int(st.get("etape", 0))
	var done: Array = st.get("faits", [])
	var progress: Dictionary = st.get("progression", {})
	var objectives := []
	if not st.get("finie", false) and i >= 0 and i < steps.size():
		for o: Dictionary in steps[i].get("objectifs", []):
			if not objective_shown(o, roles):
				continue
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
	return {"decouvertes": discovered, "etapes": steps, "postes_utilises": used_spots, "en_attente": waiting,
		"confiees_par": givers}


func restore(data: Dictionary) -> void:
	used_spots = data.get("postes_utilises", [])
	waiting = data.get("en_attente", [])
	givers = data.get("confiees_par", {})
	for id: String in data.get("decouvertes", []):
		discover(id, int((data.get("etapes", {}) as Dictionary).get(id, 0)))


func bug_state() -> Dictionary:
	return {"decouvertes": discovered, "etats": states, "en_attente": waiting}
