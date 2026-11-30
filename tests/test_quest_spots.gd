extends RefCounted
## Les postes des quêtes secondaires et les trois premières quêtes (ticket #128).

const SpotsScript := preload("res://scripts/world/quest_spots.gd")
const SideScript := preload("res://scripts/core/side_quests.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")

var tree: SceneTree


func test_les_trois_quetes_sont_secondaires() -> String:
	var side: Node = SideScript.new()
	var ok := true
	for id: String in ["chat_monique", "nids_de_poule", "haie_discorde"]:
		ok = ok and side.defs.has(id) and not (side.defs[id].get("decouverte", {}) as Dictionary).is_empty()
	side.free()
	return "" if ok else "les trois quêtes secondaires doivent se charger, avec leur découverte"


func test_postes_ouverts() -> String:
	var side: Node = SideScript.new()
	var defs: Dictionary = side.defs
	side.free()
	var spots: Array = SpotsScript.open_spots(defs, ["nids_de_poule"], {"nids_de_poule": {"etape": 0}}, [])
	if spots.size() != 3:
		return "%d nids-de-poule (attendu 3)" % spots.size()
	spots = SpotsScript.open_spots(defs, ["nids_de_poule"], {"nids_de_poule": {"etape": 0}}, ["nids_de_poule:nid_2"])
	if spots.size() != 2:
		return "un nid rebouché ne doit plus être proposé"
	spots = SpotsScript.open_spots(defs, ["nids_de_poule"], {"nids_de_poule": {"etape": 0, "finie": true}}, [])
	return "" if spots.is_empty() else "une quête finie n'a plus de postes"


func test_reboucher_les_nids_fait_avancer_la_quete() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	side.discover("nids_de_poule")
	var msg := ""
	for i in 3:
		if not spots.act(1, "nids_de_poule:nid_%d" % (i + 1)):  # en solo, on a tous les rôles
			msg = "le nid %d ne se rebouche pas" % (i + 1)
	if msg == "" and spots.act(1, "nids_de_poule:nid_1"):
		msg = "un nid déjà rebouché ne se rebouche pas deux fois"
	side._refresh_states()
	if msg == "" and not side.states["nids_de_poule"]["finie"]:
		msg = "trois nids rebouchés : la quête doit être finie (%s)" % side.states["nids_de_poule"]
	spots.free()
	side.free()
	main.free()
	return msg


func test_la_haie_se_tranche_d_une_seule_facon() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	side.discover("haie_discorde")
	spots.act(1, "haie_discorde:mesure")
	side._refresh_states()
	var msg := ""
	if int(side.states["haie_discorde"]["etape"]) != 1:
		msg = "après la mesure, on tranche"
	elif not spots.act(1, "haie_discorde:tailler"):
		msg = "tailler la haie doit marcher"
	else:
		side._refresh_states()
		if spots.act(1, "haie_discorde:arracher"):
			msg = "une fois tranchée, on ne peut plus l'arracher"
		elif not side.states["haie_discorde"]["finie"]:
			msg = "la quête de la haie doit être finie"
	spots.free()
	side.free()
	main.free()
	return msg


func test_la_regle_de_la_haie_n_est_pas_presentee_comme_vraie() -> String:
	var all: Dictionary = TruthCard.all_rules()
	var r: Dictionary = all.get("distance-plantations", {})
	if r.is_empty():
		return "la règle distance-plantations doit exister"
	return "" if not TruthCard.displayable(r) else "règle non vérifiée : elle ne doit pas s'afficher"


## Ticket #133 : déclencheurs combinés, jour de la semaine, décor de ce qui est fait.
func test_declencheurs_et_jour() -> String:
	var t := {"type": "et", "conditions": [{"type": "relation", "habitant": "monique", "sympathie": 8},
		{"type": "jour", "jours": ["samedi", "dimanche"]}]}
	var saturday := {"sympathie": {"monique": 10}, "jour_semaine": "samedi"}
	var monday := {"sympathie": {"monique": 10}, "jour_semaine": "lundi"}
	var july14 := {"date": "2027-07-14"}
	if not SideScript.triggered(t, saturday) or SideScript.triggered(t, monday):
		return "la fête : le week-end, quand Monique nous apprécie"
	return "" if SideScript.triggered({"type": "jour", "jours": ["07-14"]}, july14) else "une date de fête (« 07-14 »)"


func test_la_fete_se_prepare_puis_s_ouvre() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	var spots: Node3D = SpotsScript.new()
	tree.root.add_child(spots)
	side.discover("fete_du_village")
	var msg := ""
	if spots.act(1, "fete_du_village:discours"):
		msg = "on n'ouvre pas la fête avant de l'avoir préparée"
	for id: String in ["tables", "guirlandes", "podium"]:
		if msg == "" and not spots.act(1, "fete_du_village:" + id):
			msg = "« %s » ne marche pas" % id
	side._refresh_states()
	if msg == "" and int(side.states["fete_du_village"]["etape"]) != 1:
		msg = "la place préparée : on ouvre la fête"
	if msg == "" and not spots.act(1, "fete_du_village:discours"):
		msg = "le discours doit ouvrir la fête"
	side._refresh_states()
	if msg == "" and not side.states["fete_du_village"]["finie"]:
		msg = "la fête doit être finie"
	for i in 2:  # le décor de ce qui a été fait (podium, tables, guirlandes)
		await tree.process_frame
	if msg == "" and spots.get_child_count() < 3:
		msg = "le podium, les tables et les guirlandes doivent rester (%d décors)" % spots.get_child_count()
	spots.free()
	side.free()
	main.free()
	return msg


func test_les_dix_quetes_secondaires_sont_valides() -> String:
	var side: Node = SideScript.new()
	var n: int = side.defs.size()
	var problems := []
	for id: String in side.defs:
		problems.append_array(QuestScript.validate(side.defs[id]))
	side.free()
	if n < 10:  # la première version : 10 quêtes secondaires (décision de l'auteur)
		return "%d quêtes secondaires (attendu au moins 10)" % n
	return "" if problems.is_empty() else str(problems[0])
