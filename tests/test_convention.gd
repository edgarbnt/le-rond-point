extends RefCounted
## La convention avec le Département (ticket #104, fiche 02 étapes 3 et 7) : paraphes, signature après le vote du
## conseil, lettre « signature sans habilitation » sinon, et le rendez-vous chez Mme Bitumier.

const MailScript := preload("res://scripts/objects/mail.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const GamesScript := preload("res://scripts/objects/doc_games.gd")
const DeptScript := preload("res://scripts/world/departement.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "conv", "type": "chemise", "famille": "jaune", "document": "convention",
		"position": [3, 0.03, 3]}))
	props.add_child(PropsScript.make_prop({"id": "delib", "type": "chemise", "famille": "vert", "document": "deliberation",
		"position": [4, 0.03, 3]}))
	for p: Prop in props.all():
		p.freeze = true
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start("detr", 2)  # l'étape « déposer la demande », où la convention repart au Département
	var mail: Node = MailScript.new()
	mail.delay = 0.3
	world.add_child(mail)
	return {"world": world, "props": props, "quests": quests, "mail": mail}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func _by_type(props: Node3D, doc_type: String) -> Prop:
	for p: Prop in props.all():
		if p.doc_type == doc_type:
			return p
	return null


## Le maire paraphe et signe la convention qu'il porte (comme à l'issue des mini-jeux).
func _sign(props: Node3D, conv: Prop) -> void:
	conv.carrier = 1
	props.fill(1, conv.prop_id, "paraphes", "ok", "J. Bouchon")
	props.fill(1, conv.prop_id, "signature", "ok", "J. Bouchon")
	conv.carrier = 0


func test_les_paraphes_une_page_apres_l_autre() -> String:
	var g := {}
	for i in 12:
		g = GamesScript.paraph_tick(g, 0.2, 12)
		g = GamesScript.paraph_press(g, 12)
	if int(g["page"]) != 12 or int(g.get("sautees", 0)) != 0 or GamesScript.paraph_result(0) != "ok":
		return "12 pages paraphées à temps : aucune sautée, c'est bon (%s)" % g
	g = {}
	g = GamesScript.paraph_press(g, 12)
	g = GamesScript.paraph_tick(g, GamesScript.PARAPH_PAGE_TIME + 0.01, 12)  # la page 2 tourne toute seule
	if int(g["sautees"]) != 1 or int(g["page"]) != 2 or (g["marques"] as Array) != [true, false]:
		return "une page qui tourne sans paraphe est sautée : %s" % g
	if GamesScript.paraph_result(1) != "faux":
		return "une page sautée : la convention reviendra"
	if GamesScript.paraph_value(2, 12, "J. B.") != "2 pages sur 12 sans paraphe":
		return "la case cite les pages sautées : %s" % GamesScript.paraph_value(2, 12, "J. B.")
	return ""


func test_signee_apres_le_vote_elle_passe() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	props.find("delib").fill_box("vote", "ok", 1, "pour 6, contre 1, abstention 1")  # le conseil a voté
	var conv: Prop = props.find("conv")
	_sign(props, conv)
	var msg := ""
	if conv.boxes["habilitation"]["etat"] != "ok" or str(conv.boxes["habilitation"]["valeur"]) == "":
		msg = "signée après le vote, la convention vise la délibération : %s" % conv.boxes["habilitation"]
	s["mail"].send(conv)
	await tree.create_timer(0.6).timeout
	if msg == "" and _by_type(props, "convention_recue") == null:
		msg = "le Département accuse réception de la convention"
	elif msg == "" and _by_type(props, "lettre_retour") != null:
		msg = "pas de lettre de retour pour une convention signée après le vote"
	elif msg == "" and not (s["quests"].done as Array).has("convention"):
		msg = "l'objectif « convention » est fait"
	await _free(s)
	return msg


func test_signee_avant_le_vote_la_lettre_revient() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var conv: Prop = props.find("conv")
	_sign(props, conv)  # le conseil n'a pas voté
	var msg := ""
	if conv.boxes["habilitation"]["etat"] != "faux":
		msg = "signée avant le vote : la convention ne vise aucune délibération (%s)" % conv.boxes["habilitation"]
	s["mail"].send(conv)
	await tree.create_timer(0.6).timeout
	var letter := _by_type(props, "lettre_retour")
	var back := _by_type(props, "convention")
	if msg == "" and (letter == null or back == null):
		msg = "la convention revient avec une lettre de retour"
	elif msg == "" and str(letter.letter.get("id", "")) != "signature_sans_habilitation":
		msg = "la lettre est « signature sans habilitation » : %s" % letter.letter.get("id", "")
	elif msg == "" and str(letter.letter.get("expediteur", "")) != "Département":
		msg = "la lettre vient du Département"
	elif msg == "":
		for b: String in ["paraphes", "signature", "habilitation"]:
			if back.boxes[b]["etat"] != "vide":
				msg = "la convention revient à refaire signer : « %s » doit être vide (%s)" % [b, back.boxes[b]]
	if msg == "" and (s["quests"].done as Array).has("convention"):
		msg = "un retour ne fait pas l'objectif"
	await _free(s)
	return msg


func test_une_page_sautee_revient_avec_les_paraphes_a_refaire() -> String:
	var redo: Dictionary = MailScript.to_redo("convention", {"paraphes": {"etat": "faux", "valeur": "1 page sur 12 sans paraphe"},
		"signature": {"etat": "ok", "valeur": "J. B."}, "habilitation": {"etat": "ok", "valeur": "18/09/2026"}})
	if redo["paraphes"]["etat"] != "vide" or redo["signature"]["etat"] != "ok":
		return "seuls les paraphes sont à refaire : %s" % redo
	var letter: Dictionary = MailScript.letter_for("convention", {"paraphes": {"etat": "faux", "valeur": "1 page sur 12 sans paraphe"}},
		{"kind": "retour", "faux": ["paraphes"], "manque": []}, MailScript.load_letters())
	if letter.get("id", "") != "paraphes_manquants" or not "1 page sur 12 sans paraphe" in str(letter.get("corps", "")):
		return "la lettre des paraphes cite les pages sautées : %s" % letter
	return ""


func test_le_rendez_vous_chez_mme_bitumier() -> String:
	var v: Node3D = (load("res://scripts/world/village.gd") as GDScript).new()
	tree.root.add_child(v)
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	var quests: Node = QuestScript.new()
	tree.root.add_child(quests)
	quests.start("detr", 0)
	var dept: Node3D = DeptScript.new()
	tree.root.add_child(dept)
	await tree.process_frame
	var msg := ""
	var npc: Node3D = dept.clerk()
	if npc == null or npc.global_position.distance_to(Village.DEPARTEMENT) > 2.5:
		msg = "Mme Bitumier est à la Maison du Département"
	elif Vector2(Village.DEPARTEMENT.x, Village.DEPARTEMENT.z).length() < 20.0:
		msg = "la Maison du Département est loin, au bout de la RD 12"
	if msg == "":
		var doc: Prop = dept.act(1, "rendez_vous")
		if doc == null or doc.doc_type != "convention":
			msg = "au rendez-vous, Mme Bitumier remet le projet de convention"
		elif not (quests.done as Array).has("rendez_vous_departement"):
			msg = "le rendez-vous fait l'objectif de la journée 2"
		elif dept.act(1, "rendez_vous") != null:
			msg = "une seule convention en circulation"
	for n: Node in [v, props, quests, dept]:
		n.queue_free()
	await tree.process_frame
	return msg
