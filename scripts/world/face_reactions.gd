class_name FaceReactions
extends RefCounted
## Les visages qui réagissent (ticket #297, docs/systemes/12-personnages-vivants.md) : un événement joue une courte
## suite d'expressions (data/visages.json), puis le visage revient à l'humeur du moment. Pur calcul : on lui dit ce
## qui arrive, il dit le visage à montrer (PersonModel l'applique, le changement se fait pendant un clignement).

const DATA := "res://data/visages.json"

static var _data: Dictionary = {}

var rest := ""  ## le visage de repos (celui qu'on avait avant de réagir, ou que le jeu a posé depuis)
var mood_face := ""  ## le visage de l'humeur envers le joueur ("" : aucune) : un habitant fâché reste méfiant
var event := ""  ## l'événement en cours ("" : aucun)
var _steps: Array = []  ## [[visage, secondes], …] restants
var _left := 0.0  ## secondes restantes dans l'étape en cours
var _priority := -1
var _since := 999.0  ## secondes depuis le début de la réaction en cours
var _shown := ""  ## le dernier visage imposé ("" : on n'impose rien)


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			Log.error("personnages", "Réactions des visages illisibles : %s" % DATA)
			return {"reactions": {}, "humeur": {}}
		_data = parsed
	return _data


## La suite d'expressions d'un événement ([] : il ne fait rien au visage).
static func sequence(event_name: String) -> Array:
	return (data()["reactions"].get(event_name, {}) as Dictionary).get("suite", [])


## Le visage de l'humeur (« fache », « ami », « neutre » : Relations.mood) pour un visage de repos donné.
## Un visage de repos particulier (endormi, méfiant…) reste tel quel.
static func mood_for(mood: String, rest_face: String) -> String:
	if not rest_face in data().get("humeur_remplace", ["neutre", "content"]):
		return ""
	return str(data()["humeur"].get(mood, ""))


func is_reacting() -> bool:
	return event != ""


## Quelque chose arrive. Renvoie false si cela ne change rien (événement sans visage, doublon, ou une réaction plus
## importante en cours).
func react(event_name: String, current_face: String) -> bool:
	var e: Dictionary = data()["reactions"].get(event_name, {})
	if e.is_empty():
		return false
	var p := int(e.get("priorite", 1))
	if event == event_name and _since < float(data().get("doublon", 1.0)):
		return false  # le même, reçu deux fois (localement puis par le réseau)
	if event != "" and p < _priority:
		return false
	if event == "" and _shown == "":
		rest = current_face  # (le visage d'humeur qu'on impose n'est pas le visage de repos)
	event = event_name
	_priority = p
	_since = 0.0
	_steps = (e["suite"] as Array).duplicate(true)
	_left = float(_steps[0][1])
	return true


## Avance de `delta` ; rend le visage à montrer, ou "" quand on n'a rien à imposer (le jeu garde la main).
func step(delta: float, current_face: String) -> String:
	_since += delta
	if event == "":
		if _shown != "" and current_face != _shown:
			_shown = ""  # le jeu a changé le visage depuis (une cinématique, un joueur) : il garde la main
		if _shown == "":
			rest = current_face
		var want := mood_face if mood_face != "" else rest
		if want == current_face or (_shown == "" and mood_face == ""):
			return ""
		_shown = want if mood_face != "" else ""  # (l'humeur passée : on rend le visage de repos, puis la main)
		return want
	_left -= delta
	while _left <= 0.0 and not _steps.is_empty():
		_steps.pop_front()
		if not _steps.is_empty():
			_left += float(_steps[0][1])
	if _steps.is_empty():
		event = ""
		_priority = -1
		_shown = mood_face if mood_face != "" else rest
		return _shown
	_shown = str(_steps[0][0])
	return _shown
