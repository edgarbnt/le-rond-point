extends RefCounted
## La fête du village finance le rond-point (ticket #289) : elle s'ouvre quand le rond-point en est à « financer »,
## chaque rôle y a son stand, on y fait quelque chose à deux, elle commence et finit par une scène, et sa recette
## (avec les dons des habitants qui sont pour) paie le rond-point.

const SideScript := preload("res://scripts/core/side_quests.gd")
const EngineScript := preload("res://scripts/core/quest_engine.gd")
const DirectorScript := preload("res://scripts/cinematic/cutscenes.gd")
const DataScript := preload("res://scripts/cinematic/cutscene_data.gd")

var tree: SceneTree


func _fete() -> Dictionary:
	return EngineScript.load_quest("fete_du_village")


func test_elle_s_ouvre_a_l_etape_financer() -> String:
	var trigger: Dictionary = _fete()["decouverte"]
	var weekday := {"jour_semaine": "mardi", "sympathie": {}}
	if SideScript.triggered(trigger, weekday.merged({"etape_principale": "soutien"})):
		return "pas avant l'étape « financer » (un mardi, sans amitié de Monique)"
	if not SideScript.triggered(trigger, weekday.merged({"etape_principale": "financer"})):
		return "elle s'ouvre quand le rond-point en est à « financer »"
	if not SideScript.triggered(trigger, {"jour_semaine": "samedi", "sympathie": {"monique": 20}}):
		return "hors du chapitre : le week-end, quand Monique apprécie l'équipe"
	return ""


## Chaque rôle a quelque chose à faire ; au moins une action à deux ; chaque poste a un endroit (cible sur la carte).
func test_chaque_role_a_son_stand() -> String:
	var roles := {}
	var together := 0
	for st: Dictionary in _fete()["etapes"]:
		for s: Dictionary in st.get("postes", []):
			if s.has("role"):
				roles[str(s["role"])] = true
			if bool(s.get("a_deux", false)):
				together += 1
			if (s.get("position", []) as Array).size() != 2:
				return "le poste %s n'a pas d'endroit" % s["id"]
	for r: String in ["maire", "adjoint", "secretaire", "agent"]:
		if not roles.has(r):
			return "rien pour le rôle « %s »" % r
	return "" if together >= 1 else "au moins une action à deux"


## La recette des stands et les dons de quatre habitants qui sont pour suffisent à financer le rond-point.
func test_la_recette_finance_le_rond_point() -> String:
	var takings := 0
	for st: Dictionary in _fete()["etapes"]:
		for s: Dictionary in st.get("postes", []):
			takings += int(s.get("budget", 0))
	var main := EngineScript.load_quest("rond_point")
	var budget: Dictionary = {}
	for st: Dictionary in main["etapes"]:
		if st["id"] == "financer":
			budget = (st["objectifs"][0] as Dictionary)["condition"]
	var start := 260000
	var reached := start + takings + 4 * int(budget["don"])
	if takings < 15000:
		return "la fête rapporte %d €" % takings
	return "" if reached >= int(budget["montant"]) else "%d € réunis sur %d" % [reached, budget["montant"]]


## Un début et une fin annoncés par une scène (en données, lisibles sans erreur).
func test_un_debut_et_une_fin_en_scene() -> String:
	var steps: Array = _fete()["etapes"]
	var first: Array = (steps[0] as Dictionary).get("au_debut", [])
	var last: Array = (steps[-1] as Dictionary).get("a_la_fin", [])
	var opens := first.any(func(a: Dictionary) -> bool: return a["type"] == "cinematique" and a["id"] == "fete_debut")
	var closes := last.any(func(a: Dictionary) -> bool: return a["type"] == "cinematique" and a["id"] == "fete_fin")
	if not opens or not closes:
		return "la fête commence par « fete_debut » et finit par « fete_fin »"
	if first.any(func(a: Dictionary) -> bool: return a["type"] == "dire"):
		return "pas de bulle au début (Monique parle dans la scène, en sous-titre)"
	for id: String in ["fete_debut", "fete_fin"]:
		var errors: Array[String] = DataScript.validate(DataScript.read(id))
		if not errors.is_empty():
			return "%s : %s" % [id, "; ".join(errors)]
	return ""


## L'action de quête « cinematique » lance la scène ; une scène lancée pendant une autre attend son tour.
func test_l_action_lance_la_scene_et_les_scenes_attendent_leur_tour() -> String:
	var cs: Node = DirectorScript.new()
	tree.root.add_child(cs)
	var q: Node = EngineScript.new()
	tree.root.add_child(q)
	q._act({"type": "cinematique", "id": "fete_debut"})
	var msg := ""
	if cs.playing != "fete_debut":
		msg = "l'action lance la scène (%s)" % cs.playing
	else:
		cs.start("fete_fin")
		if cs.playing != "fete_debut":
			msg = "une scène ne coupe pas celle qui se joue"
		else:
			cs.end()
			if cs.playing != "fete_fin" or cs.runs != 2:
				msg = "la scène suivante se joue après (%s, %d)" % [cs.playing, cs.runs]
	q.free()
	cs.free()
	return msg
