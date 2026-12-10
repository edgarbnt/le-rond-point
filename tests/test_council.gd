extends RefCounted
## Les conseillers municipaux et leurs lubies (ticket #103).

const CouncilScript := preload("res://scripts/world/council.gd")

var tree: SceneTree


func _doc(doc_type: String) -> Prop:
	var p := Prop.new()
	p.doc_type = doc_type
	return p


func test_montrer_le_plan_de_financement_a_gerard() -> String:
	var c: Node = CouncilScript.new()
	var plan := _doc("plan_financement")
	var before: int = c.gauges["gerard"]
	var reply: String = c.show(1, "conseil_0", plan)
	var msg := ""
	if reply != "Et c'est l'État qui paie ?" or c.gauges["gerard"] <= before:
		msg = "Gérard Pinçon, avec le plan de financement : « Et c'est l'État qui paie ? » et sa jauge monte (%s)" % reply
	elif c.opinion("gerard") != "pour":
		msg = "convaincu, il est « pour » (%d)" % c.gauges["gerard"]
	else:
		var g: int = c.gauges["gerard"]
		c.show(1, "conseil_0", plan)
		if c.gauges["gerard"] != g:
			msg = "le même document ne le convainc qu'une fois"
	plan.free()
	c.free()
	return msg


func test_jean_pierre_ne_bouge_pas_nadia_aime_les_courriels() -> String:
	var c: Node = CouncilScript.new()
	var plan := _doc("plan_financement")
	var reply: String = c.show(1, "opposant", plan)
	var msg := ""
	if c.gauges["jean_pierre"] != 0 or not reply.contains("mode"):
		msg = "Jean-Pierre Opposant reste contre (« c'est une mode »)"
	c.notify("convocation_courriel")
	if msg == "" and c.gauges["nadia"] != 75:
		msg = "la convocation par courriel fait monter Nadia Fibre (%d)" % c.gauges["nadia"]
	if msg == "" and c.show(1, "habitant_quelconque", plan) != "":
		msg = "un PNJ qui n'est pas conseiller : pas de réponse du conseil"
	plan.free()
	c.free()
	return msg


func test_les_conseillers_existent_dans_le_village() -> String:
	var c: Node = CouncilScript.new()
	var v: Node3D = load("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var msg := ""
	if c.members.size() != 9:
		msg = "9 conseillers PNJ (avec le maire et l'adjoint : 11) : %d" % c.members.size()
	for m: Dictionary in c.members:
		if not v.npcs.has(m["pnj"]):
			msg = "%s : pas de personnage « %s » dans le village" % [m["nom"], m["pnj"]]
		var conv: Dictionary = m.get("convaincre", {})
		if conv.has("document") and Documents.get_type(conv["document"]).is_empty():
			msg = "%s : document inconnu %s" % [m["nom"], conv["document"]]
	v.queue_free()
	c.free()
	await tree.process_frame
	return msg


# ---------------------------------------------------------------- le vote du projet (ticket #173)

const QuestsForCouncil := preload("res://scripts/core/quest_engine.gd")
const RelationsForCouncil := preload("res://scripts/world/relations.gd")
const PropsForCouncil := preload("res://scripts/objects/props.gd")


func test_vote_perdu_au_depart() -> String:
	var c: Node = CouncilScript.new()
	var r: Dictionary = CouncilScript.tally(c.members, c.gauges, c.thresholds, {})
	c.free()
	if r["adopte"]:
		return "personne n'est convaincu : le vote devrait être perdu (%s)" % r
	return "" if r["votes"]["jean_pierre"] == "contre" and r["votes"]["conseiller_a"] == "contre" \
		else "Jean-Pierre vote contre, les sans-lubie suivent la majorité : %s" % r["votes"]


func test_vote_gagne_avec_les_habitants_convaincus() -> String:
	var c: Node = CouncilScript.new()
	var stances := {"kevin": "pour", "sylvie": "pour", "monique": "pour", "jean_pierre": "pour"}
	var r: Dictionary = CouncilScript.tally(c.members, c.gauges, c.thresholds, stances)
	c.free()
	if not r["adopte"]:
		return "trois conseillers aidés : le vote devrait passer (%s)" % r
	if r["votes"]["jean_pierre"] != "contre":
		return "Jean-Pierre Opposant vote toujours contre"
	if r["votes"]["conseiller_b"] != "pour":
		return "les sans-lubie suivent la majorité : %s" % r["votes"]
	return "" if r["pour"] + r["contre"] + r["abstention"] == 11 else "le conseil compte 11 voix : %s" % r


func test_le_vote_fait_avancer_la_quete() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var rel: Node = RelationsForCouncil.new()
	world.add_child(rel)
	var c: Node = CouncilScript.new()
	world.add_child(c)
	var quests: Node = QuestsForCouncil.new()
	world.add_child(quests)
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "conseil", "objectifs": [
		{"id": "convoquer", "texte": "Convoquer", "condition": {"type": "evenement", "nom": "convocation_distribuee"}},
		{"id": "vote", "texte": "Voter", "condition": {"type": "vote"}}]}]}
	quests.start_data("t", q)
	var msg := ""
	if CouncilScript.vote_expected(quests):
		msg = "pas de vote avant la convocation"
	quests.notify("convocation_distribuee")
	if msg == "" and not CouncilScript.vote_expected(quests):
		msg = "convoqué : le conseil attend le projet"
	var lost: Dictionary = c.hold_vote()
	quests._physics_process(0.1)
	if msg == "" and (lost["adopte"] or quests.is_finished()):
		msg = "vote perdu : la quête attend (%s)" % lost
	for id in ["kevin", "sylvie", "monique"]:
		rel.record(1, id, "aide")
	var won: Dictionary = c.hold_vote()
	quests._physics_process(0.1)
	if msg == "" and (not won["adopte"] or not quests.is_finished()):
		msg = "trois conseillers aidés : vote gagné, étape finie (%s)" % won
	world.queue_free()
	await tree.process_frame
	return msg


## Ticket #397 (retour de l'auteur sur 0.4.0) : le projet posé sur la table AVANT la convocation. Le jeu le dit
## (le doyen : « nous n'avons pas été convoqués »), et la convocation partie, le vote a lieu tout seul, sans reposer
## le projet.
func test_le_projet_pose_avant_la_convocation() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var rel: Node = RelationsForCouncil.new()
	world.add_child(rel)
	var props: Node3D = PropsForCouncil.new()
	world.add_child(props)
	var c: Node = CouncilScript.new()
	c.staged = false
	world.add_child(c)
	var quests: Node = QuestsForCouncil.new()
	world.add_child(quests)
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "conseil", "objectifs": [
		{"id": "convoquer", "texte": "Convoquer", "condition": {"type": "evenement", "nom": "convocation_distribuee"}},
		{"id": "vote", "texte": "Voter", "condition": {"type": "vote"}}]}]}
	quests.start_data("t", q)
	await tree.process_frame
	props.spawn_document(CouncilScript.VOTE_DOC, Vector3(CouncilScript.TABLE.x, 0.6, CouncilScript.TABLE.y))
	var msg := ""
	if not CouncilScript.waiting_for_convocation(quests):
		msg = "avant la convocation, l'étape attend la convocation"
	c._check_table()
	if msg == "" and (not c.last_vote.is_empty() or c._not_convened != 0.0):
		msg = "projet posé trop tôt : pas de vote, mais le rappel (vote %s)" % [c.last_vote]
	quests.notify("convocation_distribuee")
	c._check_table()
	if msg == "" and c.last_vote.is_empty():
		msg = "la convocation partie, le projet déjà sur la table est mis au vote sans le reposer"
	world.queue_free()
	await tree.process_frame
	return msg
