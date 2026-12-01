extends RefCounted
## Courrier, envois et lettres de retour (ticket #62).

const MailScript := preload("res://scripts/objects/mail.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

const Essai := preload("res://tests/quetes_essai.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40, 1, 40)
	var col := CollisionShape3D.new()
	col.shape = shape
	floor_body.add_child(col)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "att", "type": "chemise", "famille": "bleu",
		"document": "attestation_non_commencement", "position": [3, 0.03, 3]}))
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start_data("essai", Essai.charger("essai"), 2)  # l'étape « envoyer l'attestation »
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


func test_un_document_incomplet_revient_avec_une_lettre_qui_cite_ses_cases() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var att: Prop = props.find("att")
	att.fill_box("signature", "ok", 1, "J. Bouchon")  # ni date ni tampon
	s["mail"].send(att)
	var msg := ""
	if props.find("att") != null:
		msg = "le document envoyé part (il disparaît de la mairie)"
	await tree.create_timer(0.5).timeout
	var back := _by_type(props, "attestation_non_commencement")
	var letter := _by_type(props, "lettre_retour")
	if msg == "" and (back == null or letter == null):
		msg = "le document doit revenir avec une lettre de retour"
	elif msg == "":
		var body: String = letter.letter.get("corps", "")
		if not ("date" in body and "tampon de la mairie" in body):
			msg = "la lettre doit citer les cases manquantes : « %s »" % body
		elif back.boxes["signature"]["etat"] != "ok":
			msg = "le document revient tel qu'il est parti (signé)"
		elif letter.family != "rouge":
			msg = "la lettre de retour est dans une chemise rouge"
		elif s["quests"].step_index != 2:
			msg = "un retour ne fait pas avancer la quête"
	await _free(s)
	return msg


func test_un_document_complet_produit_l_accuse_de_reception() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var att: Prop = props.find("att")
	for b: String in att.missing_boxes():
		att.fill_box(b, "ok", 1, "x")
	s["mail"].send(att)
	await tree.create_timer(0.5).timeout
	var msg := ""
	if _by_type(props, "accuse_reception") == null:
		msg = "un document complet attendu par la quête produit l'accusé de réception"
	elif _by_type(props, "lettre_retour") != null:
		msg = "pas de lettre de retour pour un document juste"
	elif not s["quests"].is_finished():
		msg = "l'objectif « envoyer » est fait à l'arrivée de la réponse"
	await _free(s)
	return msg


func test_poser_dans_la_bannette_envoie() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var att: Prop = props.find("att")
	await tree.physics_frame
	att.teleport(Transform3D(Basis.IDENTITY, MailScript.TRAYS["depart"] + Vector3.UP * 0.03))
	var gone := false
	for i in 30:
		await tree.physics_frame
		if props.find("att") == null:
			gone = true
			break
	await _free(s)
	return "" if gone else "un document posé dans la bannette « départ » part au courrier"


func test_lettre_la_plus_precise_et_valeur_fausse_citee() -> String:
	var letters: Array = MailScript.load_letters()
	var boxes := {"part_commune": {"etat": "faux", "valeur": "0 %"}}
	var l: Dictionary = MailScript.letter_for("plan_financement", boxes, {"kind": "retour", "manque": [], "faux": ["part_commune"]}, letters)
	if l.get("id", "") != "participation_minimale":
		return "part de la commune fausse : la lettre « participation minimale » (pas %s)" % l.get("id", "")
	var g: Dictionary = MailScript.letter_for("convocation", {"ordre_du_jour": {"etat": "faux", "valeur": "Pétanque"}},
		{"kind": "retour", "manque": [], "faux": ["ordre_du_jour"]}, letters)
	if not "Pétanque" in str(g.get("corps", "")):
		return "la lettre cite ce qui a été écrit de faux"
	var d: Dictionary = MailScript.letter_for("convocation", {}, {"kind": "destinataire"}, letters)
	return "" if d.get("id", "") == "destinataire_inconnu" else "un pli que personne n'attend : « destinataire inconnu »"


func test_plateforme_session_expiree_puis_transmission_puis_depot() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var mail: Node = s["mail"]
	var quests: Node = s["quests"]
	quests.start_data("dossier", Essai.charger("dossier"))  # l'étape du dossier
	props.add_child(PropsScript.make_prop({"id": "delib", "type": "chemise", "famille": "vert", "document": "deliberation",
		"position": [5, 0.03, 5]}))
	var delib: Prop = props.find("delib")
	var msg := ""
	mail.platform(delib)
	if props.find("delib") == null or not mail.session_expired:
		msg = "la première fois, la session a expiré : le document reste là"
	if msg == "":
		mail.platform(delib)
		if props.find("delib") == null or delib.boxes["transmission"]["etat"] != "ok":
			msg = "une délibération pas transmise est transmise (et reste là)"
	if msg == "":
		mail.platform(delib)
		if props.find("delib") != null:
			msg = "ensuite, elle est déposée comme pièce du dossier"
		elif quests.progress.get("dossier", "") != "1/7" or not quests.objectives()[0]["texte"].ends_with("(1/7)"):
			msg = "le pense-bête montre l'avancement du dossier (%s)" % [quests.progress]
		elif not mail.pending.is_empty():
			msg = "le dossier attend toutes ses pièces avant de partir"
	await _free(s)
	return msg


func test_un_dossier_incomplet_revient_en_entier() -> String:
	var objective := {"id": "d", "condition": {"type": "dossier", "reponse": "accuse_reception", "pieces": [
		{"document": "plan_situation"}, {"document": "deliberation", "cases": ["signature"]},
		{"document": "attestation_non_commencement"}]}}
	var items := [
		{"doc_type": "plan_situation", "boxes": {}},
		{"doc_type": "deliberation", "boxes": {"signature": {"etat": "ok"}, "objet": {"etat": "vide"}}},
		{"doc_type": "attestation_non_commencement", "boxes": {"signature": {"etat": "ok"}, "date": {"etat": "ok"},
			"tampon": {"etat": "vide"}}}]
	var v: Dictionary = MailScript.judge_dossier(items, objective)
	if v["kind"] != "retour" or v["piece"] != 2 or v["manque"] != ["tampon"]:
		return "l'attestation sans tampon fait revenir le dossier (pas la délibération : seule la signature compte) : %s" % v
	items[2]["boxes"]["tampon"] = {"etat": "ok"}
	v = MailScript.judge_dossier(items, objective)
	return "" if v["kind"] == "reponse" and v["reponse"] == "accuse_reception" else "complet, le dossier donne l'accusé de réception"


func test_le_projet_dans_une_boite_aux_lettres_est_distribue() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var village: Node3D = load("res://scripts/world/village.gd").new()
	world.add_child(village)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start("rond_point")  # le projet est posé sur le banc : une feuille dans chaque boîte aux lettres
	var mail: Node = MailScript.new()
	world.add_child(mail)
	await tree.physics_frame
	var msg := ""
	if village.house_mailboxes.size() < 3:
		msg = "chaque maison a sa boîte aux lettres"
	var tract: Prop = null
	for p: Prop in props.all():
		if p.doc_type == "projet_rond_point":
			tract = p
	if msg == "" and tract == null:
		msg = "la quête du rond-point pose les feuilles du projet"
	if msg == "":
		var id := tract.prop_id
		props.pick(1, id, false)  # ticket #234 : on la prend, puis [E] près de la boîte : on la glisse dedans
		if props.post(1, 0) != tract:
			msg = "la feuille tenue est glissée dans la boîte aux lettres"
		for i in 30:
			await tree.physics_frame
			if props.find(id) == null:
				break
		if props.find(id) != null:
			msg = "le projet posé sur la boîte aux lettres d'une maison est distribué (il disparaît)"
		elif quests.progress.get("boites", "") != "1/3":
			msg = "la quête compte le projet distribué (%s)" % [quests.progress]
	world.queue_free()
	await tree.process_frame
	return msg
