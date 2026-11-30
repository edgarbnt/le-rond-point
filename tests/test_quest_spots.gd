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
