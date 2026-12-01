extends RefCounted
## Le tutoriel (ticket #217) : ses étapes sont lisibles et finissent toutes par quelque chose que le jeu sait voir.

var tree: SceneTree


func test_les_etapes_du_tutoriel() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tutoriel.json"))
	var steps: Array = d["etapes"]
	if steps.size() < 8:
		return "au moins 8 étapes"
	var ends := ["bouger", "suite", "prendre_projet", "lire", "boite", "parler", "remettre", "carnet"]
	var seen := {}
	for s: Dictionary in steps:
		if str(s.get("texte", "")) == "" or str(s.get("titre", "")) == "":
			return "%s : il manque le titre ou le texte" % s.get("id", "?")
		if not ends.has(str(s.get("fin", ""))):
			return "%s : fin inconnue « %s »" % [s["id"], s.get("fin", "")]
		if s.has("ui") and not ["ephemeride", "pense_bete", "fiche", "defi", "carnet"].has(str(s["ui"])):
			return "%s : élément d'interface inconnu" % s["id"]
		if s.has("monde") and not ["banc", "boite", "habitant"].has(str(s["monde"])):
			return "%s : repère inconnu" % s["id"]
		seen[s["fin"]] = true
	for want: String in ["prendre_projet", "lire", "boite", "remettre"]:  # la première étape du rond-point, guidée
		if not seen.has(want):
			return "le tutoriel doit faire faire : %s" % want
	return ""
