class_name Voices
extends RefCounted
## Chacun sa voix (ticket #385, docs/systemes/18-le-jeu-qui-comprend.md §5) : les répliques propres à chaque habitant,
## dans data/voix/<habitant>.json, et la mémoire des répliques dites récemment dans tout le village.
##   repliques : {identifiant de data/dialogues.json : [ses variantes]} : il les dit à la place des répliques communes
##               (salutations, avis sur le projet, dons, bêtises…) ;
##   sujets    : {sujet de data/conversations/commun.json : {dit: [variantes], reponses: [une par choix]}} ;
##   bavardage : ses phrases à lui quand il n'a pas de sujet.
## Les passants gardent les textes communs. Le village ne répète jamais une des 40 dernières répliques dites, quand il
## a le choix (hôte : c'est lui qui fait parler les habitants).

const DIR := "res://data/voix/"
const MEMORY := 40

static var _voices := {}
static var _loaded := false
static var recent: Array = []  ## les dernières répliques dites dans le village (les plus anciennes d'abord)


static func of(resident: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		for f in DirAccess.get_files_at(DIR):
			if f.ends_with(".json"):
				var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + f))
				if d is Dictionary:
					_voices[f.trim_suffix(".json")] = d
	return _voices.get(resident, {})


static func residents() -> Array:
	of("")
	return _voices.keys()


## Ses variantes de cette réplique commune ([] : il n'en a pas, on prend celles de tout le monde).
static func lines_for(resident: String, line_id: String) -> Array:
	return (of(resident).get("repliques", {}) as Dictionary).get(line_id, []) if resident != "" else []


## Ses variantes de ce qu'on dit en ouvrant un sujet commun ([] : le texte commun).
static func topic_lines(resident: String, topic_id: String) -> Array:
	return ((of(resident).get("sujets", {}) as Dictionary).get(topic_id, {}) as Dictionary).get("dit", []) \
		if resident != "" else []


## Sa réponse au choix `choice` d'un sujet commun ("" : la réponse commune).
static func topic_reply(resident: String, topic_id: String, choice: int) -> String:
	if resident == "":
		return ""
	var replies: Array = ((of(resident).get("sujets", {}) as Dictionary).get(topic_id, {}) as Dictionary).get("reponses", [])
	return str(replies[choice]) if choice >= 0 and choice < replies.size() else ""


static func chatter(resident: String) -> Array:
	return of(resident).get("bavardage", []) if resident != "" else []


## Une réplique au choix, qui n'a pas été dite récemment dans le village (s'il en reste) ; elle est retenue.
static func pick(lines: Array, roll := -1.0) -> String:
	if lines.is_empty():
		return ""
	var fresh := lines.filter(func(l: Variant) -> bool: return not recent.has(str(l)))
	if fresh.is_empty():  # tout a été dit : la plus ancienne revient
		var oldest: Variant = lines[0]
		for l: Variant in lines:
			if recent.find(str(l)) < recent.find(str(oldest)):
				oldest = l
		fresh = [oldest]
	var r := randf() if roll < 0.0 else roll
	var line := str(fresh[mini(int(r * fresh.size()), fresh.size() - 1)])
	remember(line)
	return line


static func remember(line: String) -> void:
	recent.erase(line)
	recent.append(line)
	while recent.size() > MEMORY:
		recent.pop_front()


## Ses variantes s'il en a, sinon les communes ; au choix, sans répéter.
static func say(resident: String, line_id: String, common: Array) -> String:
	var own := lines_for(resident, line_id)
	return pick(own if not own.is_empty() else common)
