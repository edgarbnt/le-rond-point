class_name Relations
extends Node
## Le moteur de relations (ticket #124, fiche 12), nœud « Relations ». Données : data/relations.json.
## La popularité suit (ticket #126, décision de l'auteur) : popularité = opinion publique (campagne, quêtes, lettres)
## + la moyenne de ce que pensent les habitants de l'équipe (sympathie / 2, de −50 à +50 points). Chaque relation qui
## bouge fait donc bouger la popularité.
## Pour chaque habitant (data/habitants.json) et chaque joueur, désigné par sa place (stable d'une partie à l'autre) :
## sympathie (-100 à 100), confiance (0 à 100), dette, et les derniers souvenirs. Ce que font les joueurs (bousculer,
## tamponner, applaudir, aider, convaincre…) les fait bouger ; les goûts de l'habitant comptent.
## L'hôte fait autorité : la table est synchronisée (aussi pour ceux qui arrivent en cours de partie) et enregistrée.

const DATA_PATH := "res://data/relations.json"
const EMOTE_REACH := 3.0  ## une émote compte pour les habitants à moins de 3 m
const GREET_REACH := 2.0  ## un habitant salue le joueur qui arrive à moins de 2 m (ticket #125)
const GREET_COOLDOWN := 45.0  ## secondes avant de resaluer le même joueur
const FRIEND := 30  ## sympathie à partir de laquelle on est ami
const ANGRY := -20  ## sympathie en dessous de laquelle on est fâché

## État synchronisé (écrit par l'hôte) : « habitant:place » -> {s, c, d, m: [souvenirs]}.
var table := {}

var events := {}
var start := {"sympathie": 0, "confiance": 30, "dette": 0}
var memories_max := 3
var _today := {}  ## (hôte) « habitant:place:événement » déjà comptés aujourd'hui
var _near := {}  ## (hôte) « habitant:joueur » à portée de salut
var _greeted := {}  ## (hôte) « habitant:joueur » -> moment du dernier salut
var _cited := {}  ## (hôte) souvenirs déjà cités (« habitant:place:date:événement »)
var _clock := 0.0
var _check := 0.0


func _init() -> void:
	name = "Relations"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if d is Dictionary:
		events = (d as Dictionary).get("evenements", {})
		start = (d as Dictionary).get("depart", start)
		memories_max = int((d as Dictionary).get("souvenirs_max", 3))
	else:
		Log.error("relations", "Fichier illisible : " + DATA_PATH)
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:table")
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
	add_to_group("relations")
	add_to_group("bug_state")


static func current() -> Relations:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("relations") as Relations if tree != null else null


## La relation d'un habitant avec un joueur (par sa place) : {sympathie, confiance, dette, souvenirs}.
func get_relation(resident: String, place: int) -> Dictionary:
	var r: Dictionary = table.get("%s:%d" % [resident, place], {})
	return {"sympathie": int(r.get("s", start["sympathie"])), "confiance": int(r.get("c", start["confiance"])),
		"dette": int(r.get("d", start["dette"])), "souvenirs": r.get("m", [])}


## La sympathie d'un habitant pour l'équipe : la moyenne de ses relations avec les joueurs connus (ou celle de départ).
func team_sympathy(resident: String) -> float:
	var total := 0.0
	var n := 0
	for k: String in table:
		if k.begins_with(resident + ":"):
			total += float((table[k] as Dictionary).get("s", 0))
			n += 1
	return total / n if n > 0 else float(start["sympathie"])


## La variation de sympathie d'un événement pour cet habitant, selon ses goûts (pur).
static func sympathy_delta(event: Dictionary, resident: Dictionary) -> int:
	var delta := int(event.get("sympathie", 0))
	var taste := str(event.get("gout", ""))
	if taste == "":
		return delta
	if (resident.get("aime", []) as Array).has(taste):
		return delta * 2
	if (resident.get("deteste", []) as Array).has(taste):
		return -absi(delta) * 2
	return delta


## Hôte : le joueur `peer` a fait `event_name` à l'habitant `resident` (son identifiant).
func record(peer: int, resident: String, event_name: String) -> void:
	if not is_multiplayer_authority() or not events.has(event_name):
		return
	var h := Residents.by_id(resident)
	if h.is_empty():
		return
	var e: Dictionary = events[event_name]
	var place := _place_of(peer)
	var key := "%s:%d" % [resident, place]
	if e.get("une_fois_par_jour", false):
		var once := "%s:%s:%s" % [key, event_name, _day()]
		if _today.has(once):
			return
		_today[once] = true
	var r: Dictionary = (table.get(key, {}) as Dictionary).duplicate(true)
	r["s"] = clampi(int(r.get("s", start["sympathie"])) + sympathy_delta(e, h), -100, 100)
	r["c"] = clampi(int(r.get("c", start["confiance"])) + int(e.get("confiance", 0)), 0, 100)
	r["d"] = maxi(int(r.get("d", start["dette"])) + int(e.get("dette", 0)), 0)
	if e.has("souvenir"):
		var m: Array = r.get("m", [])
		m.append({"quoi": e["souvenir"], "evenement": event_name, "date": _date()})
		while m.size() > memories_max:
			m.pop_front()
		r["m"] = m
	_set_entry(key, r)
	Log.info("relations", "%s : %s (joueur %d) → sympathie %d, confiance %d" % [h["nom"], event_name, peer, r["s"], r["c"]])


## Hôte : un événement fait au PNJ n° `npc_index` du village (s'il est un habitant nommé).
func record_npc(peer: int, npc_index: int, event_name: String) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null or npc_index < 0 or npc_index >= village.all_npcs.size():
		return
	var resident := str(village.all_npcs[npc_index].get_meta("habitant", ""))
	if resident != "":
		record(peer, resident, event_name)


## Hôte : une émote compte pour les habitants proches (applaudir, râler, klaxonner).
func record_emote(peer: int, emote_name: String) -> void:
	var event_name := {"applaudir": "applaudi", "raler": "rale", "klaxon": "klaxon"}.get(emote_name, "") as String
	var props := Props.current()
	var village := get_tree().get_first_node_in_group("village") as Village
	var player := props._player(peer) if props != null else null
	if event_name == "" or village == null or player == null:
		return
	for i in village.all_npcs.size():
		if village.all_npcs[i].global_position.distance_to(player.global_position) < EMOTE_REACH:
			record_npc(peer, i, event_name)


func _place_of(peer: int) -> int:
	var roster := Roster.current()
	var m := roster.member(peer) if roster != null else {}
	return int(m.get("place", peer))


func _date() -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	return state.date if state != null else ""


func _day() -> String:
	return _date()


## Ce que pense l'habitant : « ami », « neutre » ou « fache » (pur).
static func mood(sympathy: int) -> String:
	if sympathy >= FRIEND:
		return "ami"
	return "fache" if sympathy <= ANGRY else "neutre"


## Ce que dit un habitant à ce joueur (pur) : un souvenir pas encore cité (le plus récent), sinon un salut selon
## l'humeur. Renvoie {replique, date (du souvenir), souvenir (clé à marquer comme cité)}.
static func greeting_for(relation: Dictionary, cited: Dictionary, key: String) -> Dictionary:
	var memories: Array = relation.get("souvenirs", [])
	if not memories.is_empty():
		var last: Dictionary = memories.back()
		var mk := "%s:%s:%s" % [key, last.get("date", ""), last.get("evenement", "")]
		if not cited.has(mk):
			return {"replique": "souvenir_" + str(last.get("evenement", "")), "date": str(last.get("date", "")), "souvenir": mk}
	return {"replique": "salut_" + mood(int(relation.get("sympathie", 0))), "date": "", "souvenir": ""}


## « 14 septembre » (pur).
static func short_date(d: String) -> String:
	var p := d.split("-")
	return "%d %s" % [int(p[2]), GameState.MONTHS[int(p[1]) - 1]] if p.size() == 3 else d


## Hôte : les habitants saluent les joueurs qui arrivent près d'eux, selon leur relation (ticket #125).
func _process(delta: float) -> void:
	_clock += delta
	_check += delta
	if _check < 0.5 or not is_multiplayer_authority():
		return
	_check = 0.0
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	for npc: PersonModel in village.all_npcs:
		var id := str(npc.get_meta("habitant", ""))
		if id == "" or Residents.by_id(id).has("parle"):  # ceux qui ont leur propre réplique la gardent
			continue
		for p in get_tree().get_nodes_in_group("player"):
			var player := p as Player
			var k := "%s:%d" % [id, player.peer_id]
			var near := player.global_position.distance_to(npc.global_position) <= GREET_REACH
			if near and not _near.has(k) and _clock - float(_greeted.get(k, -INF)) >= GREET_COOLDOWN:
				_greeted[k] = _clock
				_greet(npc, id, player.peer_id)
			if near:
				_near[k] = true
			else:
				_near.erase(k)


func _greet(npc: PersonModel, id: String, peer: int) -> void:
	var place := _place_of(peer)
	var g := greeting_for(get_relation(id, place), _cited, "%s:%d" % [id, place])
	var lines := Dialogue.lines_of(str(g["replique"]))
	if lines.is_empty():
		return
	if g["souvenir"] != "":
		_cited[g["souvenir"]] = true
	if not table.has("%s:%d" % [id, place]):
		record(peer, id, "rencontre")  # désormais dans le carnet du joueur (ticket #127)
	var h := Residents.by_id(id)
	var text := str(lines[randi() % lines.size()]).format({"date": short_date(str(g["date"]))})
	Dialogue.say(npc, text, "%s · %s" % [h["nom"], h.get("metier", "")])


## Hôte : réglage direct d'une relation (captures, tests : `--relation=kevin:-50`).
func set_sympathy(resident: String, place: int, value: int, memory := "") -> void:
	var key := "%s:%d" % [resident, place]
	var r: Dictionary = (table.get(key, {}) as Dictionary).duplicate(true)
	r["s"] = clampi(value, -100, 100)
	if memory != "" and events.has(memory):
		r["m"] = [{"quoi": events[memory].get("souvenir", ""), "evenement": memory, "date": _date()}]
	_set_entry(key, r)


## Hôte : écrit une relation, et la popularité suit la moyenne des relations (ticket #126).
func _set_entry(key: String, r: Dictionary) -> void:
	var before := mean_sympathy()
	var copy := table.duplicate(true)  # un nouveau dictionnaire : le synchroniseur voit le changement
	copy[key] = r
	table = copy
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState if is_inside_tree() else null
	if state != null:
		state.popularity += popularity_points(mean_sympathy()) - popularity_points(before)


## Ce que pensent les habitants de l'équipe, en moyenne (−100 à 100) : chaque habitant compte pour un.
func mean_sympathy() -> float:
	var all := Residents.all()
	if all.is_empty():
		return 0.0
	var total := 0.0
	for h: Dictionary in all:
		total += team_sympathy(str(h["id"]))
	return total / all.size()


## La part des habitants dans la popularité, en points (pur) : la moitié de la sympathie moyenne (−50 à +50).
static func popularity_points(mean: float) -> float:
	return mean / 2.0


func bug_state() -> Dictionary:
	return {"relations": table}


## Pour l'écran de débogage (F3) : la relation de l'habitant le plus proche avec ce joueur.
func describe_near(player: Node3D, peer: int) -> String:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null or player == null:
		return "—"
	var best: PersonModel = null
	for npc: PersonModel in village.all_npcs:
		if npc.has_meta("habitant") and (best == null or npc.global_position.distance_to(player.global_position)
				< best.global_position.distance_to(player.global_position)):
			best = npc
	if best == null:
		return "—"
	var id := str(best.get_meta("habitant"))
	var r := get_relation(id, _place_of(peer))
	return "%s : sympathie %d, confiance %d, dette %d, souvenirs %d · habitants : %+.1f pts de popularité" % [
		Residents.by_id(id).get("nom", id), r["sympathie"], r["confiance"], r["dette"], (r["souvenirs"] as Array).size(),
		popularity_points(mean_sympathy())]
