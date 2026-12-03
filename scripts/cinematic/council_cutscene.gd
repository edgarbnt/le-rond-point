class_name CouncilCutscene
extends RefCounted
## La séance du conseil mise en scène (ticket #288) : `data/cinematiques/conseil.json` complété d'après le vrai vote
## (Council.last_vote : {votes: {conseiller: « pour » | « contre » | « abstention »}, pour, contre, abstention,
## adopte}). Pur : le même vote donne la même cinématique sur tous les ordinateurs.
##
## - Un évènement {"mains": "pour", "pas": 0.8, "tenir": 1.8, "geste"} devient une main levée par acteur qui a voté
##   ainsi, dans l'ordre des acteurs, chacune un peu plus tard que la précédente (le suspense) ; le plan dure jusqu'à
##   ce que la dernière main soit redescendue (« tenir »).
## - Un plan avec « si » n'est gardé que si c'est vrai : « adopte », « rejete », ou une clé des voix (« abstention » :
##   s'il y en a au moins une).
## - « valeurs » : « voix » devient {pour, contre, abstention}.

const ID := "conseil"
const STEP := 0.8  ## secondes entre deux mains
const SLOWER := 0.12  ## chaque main suivante se fait attendre un peu plus
const HOLD := 1.8  ## après la dernière main
const GESTURE := "lever_main"


static func build(vote: Dictionary) -> Dictionary:
	var data := CutsceneData.read(ID).duplicate(true)
	if data.is_empty():
		return {}
	var values := {"pour": int(vote.get("pour", 0)), "contre": int(vote.get("contre", 0)),
		"abstention": int(vote.get("abstention", 0))}
	var adopted := bool(vote.get("adopte", false))
	var cast_votes := votes_of(data.get("acteurs", []), vote.get("votes", {}))
	var plans: Array = []
	for s: Dictionary in data.get("plans", []):
		if not keep(str(s.get("si", "")), values, adopted):
			continue
		var shot := s.duplicate(true)
		shot.erase("si")
		var events: Array = []
		var length := float(s.get("duree", 0.0))
		for e: Dictionary in s.get("evenements", []):
			if e.has("mains"):
				var hands := raise_hands(e, data.get("acteurs", []), cast_votes)
				events.append_array(hands)
				var last := float(e.get("t", 0.0)) if hands.is_empty() else float(hands.back()["t"])
				length = maxf(length, last + float(e.get("tenir", HOLD)))
				continue
			var ev := e.duplicate(true)
			if str(ev.get("valeurs", "")) == "voix":
				ev["valeurs"] = values
			events.append(ev)
		shot["evenements"] = events
		shot["duree"] = length
		plans.append(shot)
	data["plans"] = plans
	return data


## Le vote de chaque acteur : les élus (« elu ») votent pour ; un conseiller vote comme au conseil ; les autres rien.
static func votes_of(actors: Array, votes: Dictionary) -> Dictionary:
	var out := {}
	for a: Dictionary in actors:
		if bool(a.get("elu", false)):
			out[str(a["id"])] = "pour"
		elif a.has("conseiller"):
			out[str(a["id"])] = str(votes.get(str(a["conseiller"]), "abstention"))
	return out


## Les mains levées d'un évènement « mains » : une par acteur qui a voté ainsi, de plus en plus espacées.
static func raise_hands(e: Dictionary, actors: Array, cast_votes: Dictionary) -> Array:
	var out: Array = []
	var which := str(e["mains"])
	var t := float(e.get("t", 0.0))
	var step := float(e.get("pas", STEP))
	for a: Dictionary in actors:
		var id := str(a.get("id", ""))
		if cast_votes.get(id, "") != which:
			continue
		var gesture := str(a.get("geste_" + which, e.get("geste", GESTURE)))
		out.append({"t": t, "acteur": id, "geste": gesture})
		t += step * (1.0 + SLOWER * (out.size() - 1))
	return out


## Garder ce plan ? (« si » vide : toujours.)
static func keep(condition: String, values: Dictionary, adopted: bool) -> bool:
	match condition:
		"":
			return true
		"adopte":
			return adopted
		"rejete":
			return not adopted
	return int(values.get(condition, 0)) > 0
