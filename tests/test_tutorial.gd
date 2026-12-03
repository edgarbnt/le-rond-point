extends RefCounted
## Le tutoriel (ticket #217) : ses étapes sont lisibles et finissent toutes par quelque chose que le jeu sait voir.

const TutorialScript := preload("res://scripts/ui/tutorial.gd")

var tree: SceneTree


func test_les_etapes_du_tutoriel() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tutoriel.json"))
	var steps: Array = d["etapes"]
	if steps.size() < 8:
		return "au moins 8 étapes"
	if str(steps[1].get("fin", "")) != "parler_secretaire":
		return "la mission vient de la secrétaire, juste après les premiers pas (ticket #261)"
	var ends := ["bouger", "suite", "prendre_projet", "lire", "boite", "parler", "parler_secretaire", "remettre", "carnet"]
	var seen := {}
	for s: Dictionary in steps:
		if str(s.get("texte", "")) == "" or str(s.get("titre", "")) == "":
			return "%s : il manque le titre ou le texte" % s.get("id", "?")
		if not ends.has(str(s.get("fin", ""))):
			return "%s : fin inconnue « %s »" % [s["id"], s.get("fin", "")]
		if s.has("ui") and not ["ephemeride", "pense_bete", "fiche", "defi", "carnet"].has(str(s["ui"])):
			return "%s : élément d'interface inconnu" % s["id"]
		if s.has("monde") and not ["banc", "boite", "habitant", "secretaire"].has(str(s["monde"])):
			return "%s : repère inconnu" % s["id"]
		seen[s["fin"]] = true
	for want: String in ["prendre_projet", "lire", "boite", "remettre"]:  # la première étape du rond-point, guidée
		if not seen.has(want):
			return "le tutoriel doit faire faire : %s" % want
	return ""


## Ticket #236 : le voile couvre tout l'écran sauf l'élément montré.
func test_le_voile_laisse_un_trou_sur_l_element_montre() -> String:
	var screen := Rect2(0, 0, 1280, 720)
	var hole := Rect2(100, 50, 200, 100)
	var rects: Array[Rect2] = TutorialScript.veil(screen, hole)
	var area := 0.0
	for r in rects:
		area += r.get_area()
		if r.intersects(hole):
			return "le voile ne couvre pas l'élément montré"
	return "" if is_equal_approx(area, screen.get_area() - hole.get_area()) else "le voile couvre tout le reste de l'écran"
