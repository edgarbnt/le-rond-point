class_name SaveGame
extends RefCounted
## La sauvegarde entre les journées (ticket #94). À chaque fin de journée (carton d'ellipse), l'hôte enregistre la
## partie dans un fichier JSON lisible (`user://partie.json`) ; « Reprendre la partie » (menu) la relance au début de la
## journée suivante. Un fichier illisible, abîmé ou d'une autre version donne un avertissement clair et une nouvelle
## partie : jamais de plantage.

const PATH := "user://partie.json"
const VERSION := 1

static var path := PATH  ## les tests et les essais peuvent utiliser un autre fichier (--sauvegarde=)


static func exists() -> bool:
	return FileAccess.file_exists(path)


## Ce qu'on garde de la partie (pur, à partir des nœuds de la partie) ; `next_day` : l'indice de la journée à reprendre.
static func snapshot(next_day: int, state: GameState, quests: QuestEngine, props: Props, stats: Stats,
		challenges: Challenges, roster: Roster) -> Dictionary:
	var docs := {}
	if props != null:
		for p in props.all():
			if p.is_document() and p.letter.is_empty():
				var filled := {}
				for box: String in p.boxes:
					if (p.boxes[box] as Dictionary).get("etat", "vide") != "vide":
						filled[box] = p.boxes[box]
				if not filled.is_empty():
					docs[p.prop_id] = filled
	var names := {}
	if roster != null:
		for k: String in roster.members:
			names[str(int(roster.members[k].get("place", 0)))] = roster.members[k]["prenom"]
	return {
		"version": VERSION,
		"journee": next_day,
		"budget": state.budget if state != null else 0,
		"popularite": state.popularity if state != null else 0.0,
		"decalage_date": state.date_offset if state != null else 0,
		"enregistree_le": GameState.today(),  ## la date réelle de l'enregistrement (ticket #136)
		"mode": roster.mode if roster != null else "libre",  ## partie libre ou d'une heure (ticket #135)
		"quete": {"id": quests.quest_id, "etape": quests.step_index, "finie": quests.is_finished(),
			"entendu": quests.memo} if quests != null else {},  # (ce qu'on m'a dit : relu à la reprise, ticket #336)
		"documents": docs,
		"statistiques": stats.table if stats != null else {},
		"relations": Relations.current().table if Relations.current() != null else {},
		"partisans": Relations.current().acquired if Relations.current() != null else {},  ## convaincus (#383)
		"quetes_secondaires": SideQuests.current().snapshot() if SideQuests.current() != null else {},
		"chantier": Chantier.current().snapshot() if Chantier.current() != null else {},  ## le rond-point reste (#176)
		"defis_tires": challenges._used if challenges != null else {},
		"prenoms": names,
	}


static func write(data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		Log.warn("sauvegarde", "Impossible d'écrire %s : %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "  "))
	Log.info("sauvegarde", "Partie enregistrée (reprise à la journée n° %d) : %s" % [int(data["journee"]) + 1, path])
	return true


## La sauvegarde lue et vérifiée, ou {} (avec un avertissement) si elle est absente, illisible ou d'une autre version.
static func read() -> Dictionary:
	if not exists():
		return {}
	var json := JSON.new()  # (sans message d'erreur du moteur : on prévient nous-mêmes)
	var d: Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	if not d is Dictionary:
		Log.warn("sauvegarde", "Sauvegarde illisible (%s) : nouvelle partie" % path)
		return {}
	var data: Dictionary = d
	if int(data.get("version", -1)) != VERSION:
		Log.warn("sauvegarde", "Sauvegarde d'une autre version (%s) : nouvelle partie" % data.get("version", "?"))
		return {}
	for key in ["journee", "budget", "popularite", "quete"]:
		if not data.has(key):
			Log.warn("sauvegarde", "Sauvegarde abîmée (il manque « %s ») : nouvelle partie" % key)
			return {}
	return data


## Hôte : remet la partie dans l'état enregistré (la journée elle-même est lancée par l'appelant).
static func restore(data: Dictionary, state: GameState, quests: QuestEngine, props: Props, stats: Stats,
		challenges: Challenges, roster: Roster) -> void:
	if state != null:
		state.budget = int(data["budget"])
		state.popularity = float(data["popularite"])
	var q: Dictionary = data.get("quete", {})
	if quests != null and str(q.get("id", "")) != "" and not bool(q.get("finie", false)):
		quests.start(str(q["id"]), int(q.get("etape", 0)))
		quests.memo = (q.get("entendu", []) as Array).duplicate()
	if props != null:
		var docs: Dictionary = data.get("documents", {})
		for id: String in docs:
			var p := props.find(id)
			if p == null:
				continue
			for box: String in docs[id]:
				var b: Dictionary = docs[id][box]
				p.fill_box(box, str(b.get("etat", "ok")), int(b.get("par", 0)), str(b.get("valeur", "")))
	if stats != null:
		stats.table = data.get("statistiques", {})
	if Relations.current() != null:
		Relations.current().table = data.get("relations", {})
		Relations.current().acquired = data.get("partisans", {})
		Relations.current()._announce_ready = false  # (les partisans enregistrés ne s'annoncent pas à la reprise)
	if roster != null:
		roster.mode = str(data.get("mode", "libre"))
	if SideQuests.current() != null:
		SideQuests.current().restore(data.get("quetes_secondaires", {}))
	if Chantier.current() != null:  # après la quête : la phase enregistrée l'emporte (ticket #176)
		Chantier.current().restore(data.get("chantier", {}))
	if challenges != null:
		var used := {}
		for k: String in data.get("defis_tires", {}):
			used[int(k)] = data["defis_tires"][k]
		challenges._used = used
	if roster != null:
		for k: String in roster.members:
			var place := str(int(roster.members[k].get("place", 0)))
			if (data.get("prenoms", {}) as Dictionary).has(place):
				roster.apply(int(k), "prenom", data["prenoms"][place])
	Log.info("sauvegarde", "Partie reprise : journée n° %d, budget %d, popularité %.1f %%" % [int(data["journee"]) + 1,
		int(data["budget"]), float(data["popularite"])])
