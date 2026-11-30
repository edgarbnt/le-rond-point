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
