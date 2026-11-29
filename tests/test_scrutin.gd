extends RefCounted
## Le scrutin du dimanche : bureau de vote, dépouillement (ticket #79).

const ScrutinScript := preload("res://scripts/world/scrutin.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func test_on_gagne_toujours_et_l_ecart_suit_la_popularite() -> String:
	for pop: float in [0.0, 50.0, 58.0, 65.0, 100.0]:
		var ours := 0
		for i in ScrutinScript.BALLOTS:
			if ScrutinScript.ballot_for(i, pop):
				ours += 1
		if ours * 2 <= ScrutinScript.BALLOTS:
			return "avec %.0f %% de popularité, on gagne quand même (%d voix sur %d)" % [pop, ours, ScrutinScript.BALLOTS]
	var low := 0
	var high := 0
	for i in ScrutinScript.BALLOTS:
		low += int(ScrutinScript.ballot_for(i, 50.0))
		high += int(ScrutinScript.ballot_for(i, 65.0))
	return "" if high > low else "plus la campagne est réussie, plus la victoire est large"


func test_le_dimanche_se_joue_jusqu_au_bout() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	var sc: Node3D = ScrutinScript.new()
	world.add_child(sc)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start("campagne", 1)  # le dimanche
	await tree.process_frame
	var msg := ""
	if not sc.open:
		msg = "le scrutin s'ouvre au début de l'étape du dimanche"
	var liste: Prop = null
	for p: Prop in props.all():
		if p.doc_type == "liste_emargement":
			liste = p
	if msg == "" and liste == null:
		msg = "la liste d'émargement est posée au secrétariat"
	if msg == "":
		liste.teleport(Transform3D(Basis.IDENTITY, Village.VOTE_TABLE + Vector3(0.4, 0.78, 0)))
		for i in ScrutinScript.VOTERS:
			sc.act(1, "voter")
		await tree.physics_frame
		await tree.physics_frame
		if sc.votes != ScrutinScript.VOTERS or quests.step_index != 2:
			msg = "5 électeurs ont voté et la liste est posée : on dépouille (votes %d, étape %d)" % [sc.votes, quests.step_index]
	if msg == "":
		sc.act(1, "voter")
		if sc.votes != ScrutinScript.VOTERS:
			msg = "pas plus d'électeurs que la file"
		for i in ScrutinScript.BALLOTS:
			sc.act(1, "depouiller")
		if sc.drawn != ScrutinScript.BALLOTS or sc.tally[0] <= sc.tally[1]:
			msg = "tous les bulletins sont sortis et on a gagné (%s)" % [sc.tally]
		elif quests.step_index != 3:
			msg = "après le dépouillement, l'installation (étape %d)" % quests.step_index
	world.queue_free()
	await tree.process_frame
	return msg
