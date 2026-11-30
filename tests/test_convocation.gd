extends RefCounted
## Convoquer le conseil municipal (ticket #102).

const PropsScript := preload("res://scripts/objects/props.gd")
const CopierScript := preload("res://scripts/world/photocopier.gd")
const MailScript := preload("res://scripts/objects/mail.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")

var tree: SceneTree


func test_trois_jours_francs() -> String:
	if GameState.clear_days("2026-09-14", "2026-09-18") != 3:
		return "lundi 14 → vendredi 18 : 3 jours francs (15, 16, 17)"
	if not GameState.regular_convocation("2026-09-14", "2026-09-18"):
		return "envoyée le lundi, la séance du vendredi est régulière"
	if GameState.regular_convocation("2026-09-15", "2026-09-18"):
		return "envoyée le mardi, la séance du vendredi n'est plus régulière (2 jours francs)"
	return "" if not GameState.regular_convocation("", "2026-09-18") else "pas envoyée : pas régulière"


func test_photocopier_puis_distribuer_ou_envoyer_par_courriel() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	state.date = "2026-09-14"
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "conv", "type": "chemise", "famille": "vert", "document": "convocation",
		"position": [0, 0.03, 0]}))
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start("detr")
	var mail: Node = MailScript.new()
	world.add_child(mail)
	var copier: Node3D = CopierScript.new()
	world.add_child(copier)
	props.find("conv").fill_box("signature", "ok", 1, "Dominique")
	props.pick(1, "conv", false)
	var copies: Array = copier.act(1, "photocopier")
	var msg := ""
	var pile: Array[Prop] = props.carried_by(1)["pile"]
	if copies.size() != CopierScript.COPIES or pile.size() != CopierScript.COPIES + 1:
		msg = "la photocopieuse donne %d exemplaires sur la pile (pile : %d)" % [CopierScript.COPIES, pile.size()]
	elif (copies[0] as Prop).boxes["signature"]["etat"] != "ok":
		msg = "une photocopie garde les cases remplies (la signature)"
	if msg == "":
		mail._distribute(copies[0])
		if mail.convocation_sent_on != "2026-09-14" or quests.progress.get("convocations", "") != "1/6":
			msg = "une convocation dans une boîte aux lettres : comptée, date d'envoi gardée (%s, %s)" % [mail.convocation_sent_on, quests.progress]
	if msg == "":
		mail.session_expired = true
		mail.platform(props.find("conv"))  # le reste par courriel, d'un coup
		if not quests.done.has("convocations"):
			msg = "par courriel, toutes les convocations partent d'un coup"
	world.queue_free()
	await tree.process_frame
	return msg
