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
const GREET_ANY := 4.0  ## un joueur n'est salué que par un habitant à la fois (salle du conseil pleine)
const FRIEND := 30  ## sympathie à partir de laquelle on est ami
const ANGRY := -20  ## sympathie en dessous de laquelle on est fâché
const WITNESS_REACH := 6.0  ## un habitant à moins de 6 m voit la scène (ticket #132)
const RUMORS_MAX := 20
const SUPPORT := 14  ## sympathie (avec au moins un joueur) à partir de laquelle un habitant soutient le projet (#172) :
## une quête rendue (« aide », +15) suffit ; la remise du projet (+3) et quelques mots aimables, non (essai du chapitre,
## ticket #286 : le soutien de cinq habitants s'obtenait en 54 s, sans aucune quête)
const PROJECT_QUEST := "rond_point"  ## la quête principale du chapitre 1 : les habitants en parlent (ticket #172)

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
var rumors: Array = []  ## (hôte) [{evenement, qui, place, date, temoins, repandue}] (ticket #132)
var rumor_witness := 3  ## un témoin : un tiers de la variation
var rumor_village := 5  ## le reste du village, le lendemain : un cinquième
var _last_date := ""
var _check := 0.0
var donors := {}  ## (hôte) habitants qui ont déjà donné pour le rond-point (ticket #174)


func _init() -> void:
	name = "Relations"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if d is Dictionary:
		events = (d as Dictionary).get("evenements", {})
		start = (d as Dictionary).get("depart", start)
		memories_max = int((d as Dictionary).get("souvenirs_max", 3))
		rumor_witness = int((d as Dictionary).get("rumeur_temoin", 3))
		rumor_village = int((d as Dictionary).get("rumeur_village", 5))
	else:
		Log.error("relations", "Fichier illisible : " + DATA_PATH)
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:table")
	cfg.add_property(path)
	# envoyée quand elle change, de façon fiable : la table dépasse vite la taille d'un paquet (ticket #178)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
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


## La meilleure sympathie d'un habitant pour un des joueurs (ou celle de départ) : il suffit qu'un joueur l'ait
## convaincu pour qu'il soutienne le projet (ticket #172).
func best_sympathy(resident: String) -> int:
	var best := -INF
	for k: String in table:
		if k.begins_with(resident + ":"):
			best = maxf(best, float((table[k] as Dictionary).get("s", 0)))
	return int(best) if best > -INF else int(start["sympathie"])


## Son avis sur le projet (pur) : « pour » (soutien), « contre » (fâché) ou « hesite ».
static func project_stance(sympathy: int, threshold := SUPPORT) -> String:
	if sympathy >= threshold:
		return "pour"
	return "contre" if sympathy <= ANGRY else "hesite"


## L'avis d'un habitant sur le rond-point : d'après sa meilleure sympathie envers l'équipe, mais selon son caractère
## (ticket #277, « avis_projet » de data/habitants.json) : {"base": "contre", "pour_si": 75} : Jean-Pierre, l'opposant,
## reste contre tant qu'on ne l'a pas vraiment conquis ; {"base": "pour"} : M. Calculo, qui a chiffré le projet.
func stance(resident: String, threshold := SUPPORT) -> String:
	var s := best_sympathy(resident)
	var persona: Dictionary = Residents.by_id(resident).get("avis_projet", {})
	if persona.is_empty():
		return project_stance(s, threshold)
	if s >= int(persona.get("pour_si", threshold)):
		return "pour"
	return str(persona.get("base", project_stance(s, threshold)))


## Les habitants qui soutiennent le projet (leurs identifiants) : condition de quête « soutien » (ticket #172).
func supporters(threshold := SUPPORT) -> Array:
	var out := []
	for h: Dictionary in Residents.all():
		if stance(str(h["id"]), threshold) == "pour":
			out.append(str(h["id"]))
	return out


## La quête du rond-point est-elle en cours ? (Les habitants en parlent.)
static func project_in_progress() -> bool:
	var q := QuestEngine.current()
	return q != null and q.quest_id == PROJECT_QUEST and not q.is_finished()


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
	record_place(_place_of(peer), resident, event_name)


## Hôte : comme `record`, pour le joueur à cette place (une promesse qui échoit, ticket #206).
func record_place(place: int, resident: String, event_name: String) -> void:
	if not is_multiplayer_authority() or not events.has(event_name):
		return
	var h := Residents.by_id(resident)
	if h.is_empty():
		return
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village != null:
		village.face_event(resident, event_name)  # son visage réagit (ticket #297), même si c'est déjà compté aujourd'hui
	var e: Dictionary = events[event_name]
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
	Log.info("relations", "%s : %s (place %d) → sympathie %d, confiance %d" % [h["nom"], event_name, place, r["s"], r["c"]])
	if e.get("rumeur", false):
		_witness_place(place, resident, event_name)


## Hôte : un petit coup de pouce (ou de griffe) à une relation, sans souvenir ni rumeur : la nuance d'une réponse
## (ticket #206), ou ce qu'en pense un voisin rival.
func adjust(resident: String, place: int, sympathy: int, trust := 0, debt := 0) -> void:
	if Residents.by_id(resident).is_empty() or (sympathy == 0 and trust == 0 and debt == 0):
		return
	var key := "%s:%d" % [resident, place]
	var r: Dictionary = (table.get(key, {}) as Dictionary).duplicate(true)
	r["s"] = clampi(int(r.get("s", start["sympathie"])) + sympathy, -100, 100)
	r["c"] = clampi(int(r.get("c", start["confiance"])) + trust, 0, 100)
	r["d"] = maxi(int(r.get("d", start["dette"])) + debt, 0)
	_set_entry(key, r)


## La place (stable) d'un joueur.
func place_of(peer: int) -> int:
	return _place_of(peer)


# ---------------------------------------------------------------- rumeurs (ticket #132)

## Hôte : les habitants qui ont vu la scène (à moins de WITNESS_REACH) en tiennent un peu compte tout de suite ; la
## rumeur part au café et fera le tour du village au début de la journée suivante (_spread_rumors).
func _witness_place(place: int, about: String, event_name: String) -> void:
	var rumor := {"evenement": event_name, "qui": about, "place": place, "date": _date(), "temoins": [], "repandue": false}
	var village := get_tree().get_first_node_in_group("village") as Village
	var victim: PersonModel = village.npcs.get(str(Residents.by_id(about).get("pnj", "")), null) if village != null else null
	if victim != null:
		for npc: PersonModel in village.all_npcs:
			var id := str(npc.get_meta("habitant", ""))
			if id != "" and id != about and npc.global_position.distance_to(victim.global_position) <= WITNESS_REACH:
				rumor["temoins"].append(id)
				_nudge(id, place, event_name, rumor_witness)
	rumors.append(rumor)
	if rumors.size() > RUMORS_MAX:
		rumors.pop_front()


## Hôte : la relation d'un habitant qui n'était pas concerné bouge un peu (une fraction de la variation).
func _nudge(resident: String, place: int, event_name: String, divisor: int) -> void:
	var h := Residents.by_id(resident)
	var delta := roundi(float(sympathy_delta(events[event_name], h)) / maxf(divisor, 1))
	if delta == 0 or h.is_empty():
		return
	var key := "%s:%d" % [resident, place]
	var r: Dictionary = (table.get(key, {}) as Dictionary).duplicate(true)
	r["s"] = clampi(int(r.get("s", start["sympathie"])) + delta, -100, 100)
	_set_entry(key, r)


## Hôte : au début d'une nouvelle journée, les rumeurs de la veille ont fait le tour du village (le café).
func _spread_rumors() -> void:
	for rumor: Dictionary in rumors:
		if rumor["repandue"]:
			continue
		rumor["repandue"] = true
		for h: Dictionary in Residents.all():
			var id := str(h["id"])
			if id != rumor["qui"] and not (rumor["temoins"] as Array).has(id):
				_nudge(id, int(rumor["place"]), str(rumor["evenement"]), rumor_village)
		Log.info("relations", "La rumeur fait le tour du village : %s, %s" % [rumor["evenement"], rumor["qui"]])


## La rumeur dont cet habitant parlerait à ce joueur (pure) : la plus récente qu'il connaît (témoin, ou répandue),
## sur ce joueur, à propos d'un autre habitant, pas encore citée. {} s'il n'y en a pas.
static func rumor_for(rumor_list: Array, resident: String, place: int, cited: Dictionary) -> Dictionary:
	for i in range(rumor_list.size() - 1, -1, -1):
		var r: Dictionary = rumor_list[i]
		var ck := "rumeur:%s:%d:%s:%s:%s" % [resident, place, r["evenement"], r["qui"], r["date"]]
		if int(r["place"]) == place and r["qui"] != resident and not cited.has(ck) \
				and (r["repandue"] or (r["temoins"] as Array).has(resident)):
			return r.merged({"cle": ck})
	return {}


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


## Une date dite par un habitant, par rapport à aujourd'hui (pur) : « tout à l'heure », « hier », « avant-hier »,
## « il y a 4 jours », puis « le 14 septembre » (ticket #277 : « vous m'avez tamponné le 3 décembre » le jour même).
static func relative_date(d: String, today_date: String) -> String:
	if d == "" or today_date == "":
		return short_date(d)
	var days := GameState.days_between(d, today_date)
	match days:
		0:
			return "tout à l'heure"
		1:
			return "hier"
		2:
			return "avant-hier"
	return "il y a %d jours" % days if days > 2 and days <= 6 else "le " + short_date(d)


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
	var d := _date()
	if _last_date != "" and d != _last_date:  # une nouvelle journée : la rumeur a fait le tour du village
		_spread_rumors()
	_last_date = d
	if Roster.current() != null and not Roster.current().started:
		return  # dans le lobby, personne ne salue encore
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	for npc: PersonModel in village.all_npcs:
		var id := str(npc.get_meta("habitant", ""))
		if id == "":
			continue
		for p in get_tree().get_nodes_in_group("player"):
			var player := p as Player
			var k := "%s:%d" % [id, player.peer_id]
			var near := player.global_position.distance_to(npc.global_position) <= GREET_REACH
			if near and not _near.has(k) and _clock - float(_greeted.get(k, -INF)) >= GREET_COOLDOWN \
					and _clock - float(_greeted.get(player.peer_id, -INF)) >= GREET_ANY:  # pas tout le monde à la fois
				_greeted[k] = _clock
				_greeted[player.peer_id] = _clock
				_greet(npc, id, player.peer_id)
			if near:
				_near[k] = true
			else:
				_near.erase(k)


func _greet(npc: PersonModel, id: String, peer: int) -> void:
	var place := _place_of(peer)
	var g := greeting_for(get_relation(id, place), _cited, "%s:%d" % [id, place])
	var about := ""
	if g["souvenir"] == "":  # pas de souvenir à lui ? peut-être une rumeur (ticket #132)
		var rumor := rumor_for(rumors, id, place, _cited)
		if not rumor.is_empty() and Dialogue.lines_of("rumeur_" + str(rumor["evenement"])).size() > 0:
			g = {"replique": "rumeur_" + str(rumor["evenement"]), "date": rumor["date"], "souvenir": rumor["cle"]}
			about = str(Residents.by_id(str(rumor["qui"])).get("nom", ""))
	# (son avis sur le rond-point et ses dons ne se disent plus en passant : en conversation, sur E, ticket #259)
	var lines := Dialogue.lines_of(str(g["replique"]))
	if lines.is_empty():
		return
	if g["souvenir"] != "":
		_cited[g["souvenir"]] = true
	if not table.has("%s:%d" % [id, place]):
		record(peer, id, "rencontre")  # désormais dans le carnet du joueur (ticket #127)
	var h := Residents.by_id(id)
	var when := relative_date(str(g["date"]), _date())
	var text := str(lines[randi() % lines.size()]).format({"date": short_date(str(g["date"])), "quand": when, "qui": about,
		"montant": GameState.format_euros(int(donors.get(id, 0)))})
	var att := Attention.current()
	if att != null and not att.may_remark(id, peer, text):
		return  # le régisseur de l'attention : pas maintenant (ticket #276)
	if att != null:
		att.remarked(id, peer, text)
	Dialogue.say(npc, text, "%s · %s" % [h["nom"], h.get("metier", "")])


## Hôte : ce qu'un habitant dit du rond-point quand on lui parle (ticket #259 ; avant : en passant, tickets #172, #174) :
## son don s'il en fait un, sinon son avis. "" s'il n'y a pas de projet en cours.
func project_remark(id: String) -> String:
	if not project_in_progress():
		return ""
	var line_id := "don_projet" if donate(id) > 0 else "avis_projet_" + stance(id)
	var lines := Dialogue.lines_of(line_id)
	if lines.is_empty():
		return ""
	return str(lines[randi() % lines.size()]).format({"montant": GameState.format_euros(int(donors.get(id, 0)))})


## Hôte : il donnerait s'il en avait l'occasion (pour le projet, l'étape prévoit des dons, pas encore donné).
func would_donate(resident: String) -> bool:
	var q := QuestEngine.current()
	return q != null and q.donation() > 0 and not donors.has(resident) and stance(resident) == "pour"


## Hôte : un habitant qui soutient le projet donne pour le rond-point, une fois, si l'étape en cours de la quête
## prévoit des dons. Renvoie le montant (0 : il ne donne pas).
func donate(resident: String) -> int:
	var q := QuestEngine.current()
	var amount := q.donation() if q != null else 0
	if amount <= 0 or donors.has(resident) or stance(resident) != "pour":
		return 0
	donors[resident] = amount
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		state.budget += amount
	Log.info("relations", "%s donne %d € pour le rond-point" % [Residents.by_id(resident).get("nom", resident), amount])
	return amount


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
