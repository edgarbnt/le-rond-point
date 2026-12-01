extends RefCounted
## Moteur de quêtes et quêtes en données (ticket #61).

const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "plan", "type": "chemise", "famille": "orange", "document": "plan_situation",
		"position": [0, 0.3, 0]}))
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	return {"world": world, "props": props, "quests": quests}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func test_les_quetes_du_jeu_sont_bien_ecrites() -> String:
	var dir := DirAccess.open(QuestScript.DIR)
	if dir == null:
		return "dossier des quêtes introuvable"
	var n := 0
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		n += 1
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(QuestScript.DIR.path_join(f)))
		if not d is Dictionary:
			return "%s : JSON illisible" % f
		var problems: Array = QuestScript.validate(d)
		if not problems.is_empty():
			return "%s : %s" % [f, problems[0]]
		if str((d as Dictionary)["id"]) + ".json" != f:
			return "%s : l'identifiant doit être le nom du fichier" % f
	return "" if n > 0 else "aucune quête dans " + QuestScript.DIR


func test_une_quete_mal_ecrite_avertit_sans_planter() -> String:
	var bad := {"id": "x", "titre": "X", "etapes": [
		{"id": "a", "objectifs": [{"id": "o", "texte": "", "condition": {"type": "teleporter"}}],
			"regles": ["article-invente"], "a_la_fin": [{"type": "dire", "replique": "inconnue"}]},
		{"titre": "sans id"}]}
	var problems: Array = QuestScript.validate(bad)
	if problems.size() < 4:
		return "il manque des avertissements : %s" % [problems]
	if not QuestScript.validate({}).size() > 0:
		return "une quête vide doit être refusée"
	var s := _scene()
	var started: bool = s["quests"].start("quete_qui_n_existe_pas")
	var step: int = s["quests"].step_index
	await _free(s)
	return "" if not started and step == -1 else "une quête introuvable ne doit pas commencer"


func test_la_quete_d_exemple_se_termine_par_un_chemin_scripte() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var quests: Node = s["quests"]
	var msg := ""
	if not quests.start("exemple") or quests.step_index != 0:
		msg = "la quête d'exemple doit commencer à la première étape"
	if msg == "":
		props.pick(5, "plan", false)
		var wrong: String = quests.give(5, props.find("plan"), "maire")
		var right: String = quests.give(5, props.find("plan"), "calculo")
		if wrong != "pas_pour_moi":
			msg = "le maire ne doit pas accepter le plan (%s)" % wrong
		elif right != "" or quests.step_index != 1:
			msg = "M. Calculo doit accepter le plan et la quête passer à l'étape 2 (%s, étape %d)" % [right, quests.step_index]
		elif props.find("plan") != null:
			msg = "M. Calculo garde le plan"
	var estimation: Prop = null
	if msg == "":
		await tree.process_frame
		for p: Prop in props.all():
			if p.doc_type == "estimation":
				estimation = p
		if estimation == null:
			msg = "à la fin de l'étape 1, M. Calculo donne l'estimation"
		elif estimation.carrier != 5:
			msg = "l'estimation va dans les bras de celui qui a remis le plan"
	if msg == "":
		var refused: String = quests.give(5, estimation, "secretaire")
		if not refused.begins_with("incomplet:") or quests.step_index != 1:
			msg = "une estimation pas tamponnée doit être refusée (%s)" % refused
		else:
			estimation.fill_box("tampon_recu", "ok", 5, "REÇU")
			var ok: String = quests.give(5, estimation, "secretaire")
			if ok != "" or quests.step_index != 2:
				msg = "tamponnée, la secrétaire l'accepte et la quête passe à l'étape 3 (%s, étape %d)" % [ok, quests.step_index]
	await _free(s)
	return msg


func test_conditions_evenement_delai_document_complet() -> String:
	var s := _scene()
	var quests: Node = s["quests"]
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "att", "type": "chemise", "document": "attestation_non_commencement",
		"position": [2, 0.3, 0]}))
	quests.quest = {"id": "t", "titre": "T", "etapes": [
		{"id": "e1", "objectifs": [{"id": "ev", "texte": "a", "condition": {"type": "evenement", "nom": "courrier_poste"}}]},
		{"id": "e2", "objectifs": [{"id": "de", "texte": "b", "condition": {"type": "delai", "secondes": 0.2}}]},
		{"id": "e3", "objectifs": [{"id": "dc", "texte": "c", "condition": {"type": "document_complet",
			"document": "attestation_non_commencement"}}]}]}
	quests.quest_id = "t"
	quests._enter_step(0)
	var msg := ""
	quests.notify("autre_chose")
	if quests.step_index != 0:
		msg = "un autre événement ne fait rien"
	quests.notify("courrier_poste")
	if msg == "" and quests.step_index != 1:
		msg = "l'événement attendu termine l'étape"
	if msg == "":
		await tree.create_timer(0.4).timeout
		if quests.step_index != 2:
			msg = "le délai écoulé termine l'étape"
	if msg == "":
		await tree.create_timer(0.1).timeout
		if quests.step_index != 2:
			msg = "un document incomplet ne termine pas l'étape"
		var att: Prop = props.find("att")
		for b: String in att.missing_boxes():
			att.fill_box(b, "ok", 1, "x")
		await tree.create_timer(0.1).timeout
		if msg == "" and not quests.is_finished():
			msg = "le document complet termine la quête"
	await _free(s)
	return msg


func test_sans_progres_la_secretaire_donne_les_indices_du_vague_au_precis() -> String:
	var s := _scene()
	var quests: Node = s["quests"]
	quests.hint_delay = 0.2
	quests.start("exemple")
	var hints: Array = quests.current_step()["indices"]
	var msg := ""
	if hints.size() < 2:
		msg = "l'étape a au moins deux indices (du vague au précis)"
	await tree.create_timer(0.1).timeout
	if msg == "" and quests.last_hint != "":
		msg = "pas d'indice avant le délai"
	await tree.create_timer(0.2).timeout
	if msg == "" and quests.last_hint != hints[0]:
		msg = "après le délai sans progrès, le premier indice (le plus vague) : « %s »" % quests.last_hint
	await tree.create_timer(0.25).timeout
	if msg == "" and quests.last_hint != hints[1]:
		msg = "puis le suivant, plus précis"
	if msg == "":
		quests.force_next_step()  # du progrès : on repart du premier indice de la nouvelle étape
		await tree.create_timer(0.1).timeout
		if quests.last_hint != hints[1]:
			msg = "un progrès remet le délai à zéro"
		await tree.create_timer(0.2).timeout
		if msg == "" and quests.last_hint != quests.current_step()["indices"][0]:
			msg = "nouvelle étape : on repart de l'indice le plus vague"
	await _free(s)
	return msg


func test_la_campagne_se_termine_par_un_chemin_scripte() -> String:
	var s := _scene()
	var quests: Node = s["quests"]
	var props: Node3D = s["props"]
	var state := GameState.new()
	tree.root.add_child(state)
	var pop_before := state.popularity
	quests.start("campagne")
	await tree.process_frame
	var tracts := []
	for p: Prop in props.all():
		if p.doc_type == "tract":
			tracts.append(p)
	var msg := ""
	if tracts.size() != 6:
		msg = "au début de la campagne, 6 tracts sont posés (%d)" % tracts.size()
	for i in 3:  # trois tracts distribués dans les boîtes aux lettres
		quests.notify("tract_distribue")
	if msg == "" and not quests.done.has("tracts"):
		msg = "3 tracts distribués : l'objectif est fait"
	if msg == "":
		props.pick(5, tracts[3].prop_id, false)
		quests.give(5, tracts[3], "habitant", 1)
		props.pick(5, tracts[4].prop_id, false)
		if quests.give(5, tracts[4], "habitant", 1) != "deja":
			msg = "on ne convainc pas deux fois le même habitant"
		elif quests.progress.get("habitants", "") != "1/3":
			msg = "le pense-bête montre « 1/3 » (%s)" % [quests.progress]
		else:
			quests.give(5, tracts[4], "habitant", 2)
			props.pick(5, tracts[5].prop_id, false)
			quests.give(5, tracts[5], "habitant", 3)
			if not quests.done.has("habitants") or not is_equal_approx(state.popularity, pop_before + 1.5):
				msg = "3 habitants convaincus : objectif fait et +0,5 de popularité chacun (%.1f)" % state.popularity
	if msg == "":
		for p: Prop in props.all():
			if p.doc_type == "affiche":
				p.teleport(Transform3D(Basis.IDENTITY, Vector3(4.3, 0.03, -3.0)))
			if p.doc_type == "carte_electorale":
				p.fill_box("tampon", "ok", 5, "REÇU")
		await tree.physics_frame
		await tree.physics_frame
		if quests.step_index != 1:
			msg = "affiches collées et cartes tamponnées : on passe au dimanche, le scrutin (étape %d)" % quests.step_index
	state.queue_free()
	await _free(s)
	return msg


func test_popularite_de_depart_selon_la_campagne() -> String:
	var state := GameState.new()
	if not is_equal_approx(state.campaign_points("habitant_convaincu"), 0.5) or not is_equal_approx(state.campaign_points("tracts_mairie"), -5.0):
		state.free()
		return "le barème de la fiche 01 : habitant convaincu +0,5, tracts imprimés à la mairie −5"
	var r := state.start_range
	state.free()
	for c: Array in [[48.0, 50.0], [51.5, 51.5], [72.0, 65.0]]:
		if not is_equal_approx(GameState.starting_popularity(c[0], r), c[1]):
			return "fin de campagne à %.1f %% : popularité de départ %.1f %% (bornée entre 50 et 65)" % [c[0], c[1]]
	# la campagne réelle : 3 habitants convaincus partant de 50 %, puis le scrutin s'ouvre
	var s := _scene()
	var quests: Node = s["quests"]
	var props: Node3D = s["props"]
	var gs := GameState.new()
	tree.root.add_child(gs)
	gs.popularity = gs.campaign_popularity
	quests.start("campagne")
	await tree.process_frame
	var tracts: Array = props.all().filter(func(p: Prop) -> bool: return p.doc_type == "tract")
	for i in 3:
		props.pick(5, tracts[i].prop_id, false)
		quests.give(5, tracts[i], "habitant", i)
	var msg := "" if is_equal_approx(gs.popularity, 51.5) else "3 habitants convaincus : 51,5 %% (pas %.1f)" % gs.popularity
	gs.queue_free()
	await _free(s)
	return msg


# ---------------------------------------------------------------- soutien des habitants (ticket #172)

const RelationsForQuests := preload("res://scripts/world/relations.gd")


func test_soutien_se_remplit_quand_les_relations_montent() -> String:
	var s := _scene()
	var rel: Node = RelationsForQuests.new()
	s["world"].add_child(rel)
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "s", "objectifs": [
		{"id": "soutien", "texte": "Rallier", "condition": {"type": "soutien", "nombre": 3}}]}]}
	s["quests"].start_data("t", q)
	s["quests"]._physics_process(0.1)
	var msg := ""
	if s["quests"].progress.get("soutien", "") != "0/3":
		msg = "au départ : %s (attendu 0/3)" % s["quests"].progress
	rel.record(1, "kevin", "aide")  # un joueur aide Kévin
	rel.record(2, "monique", "aide")  # l'autre aide Monique : un seul joueur suffit par habitant
	rel.record(1, "gerard", "applaudi")  # applaudir ne suffit pas à le convaincre
	s["quests"]._physics_process(0.1)
	if msg == "" and s["quests"].progress.get("soutien", "") != "2/3":
		msg = "après deux aides : %s (attendu 2/3)" % s["quests"].progress
	rel.record(1, "sylvie", "aide")
	s["quests"]._physics_process(0.1)
	if msg == "" and not s["quests"].is_finished():
		msg = "trois habitants pour : l'étape devrait être finie (%s)" % s["quests"].progress
	await _free(s)
	return msg


func test_un_habitant_fache_est_contre_le_projet() -> String:
	var rel: Node = RelationsForQuests.new()
	tree.root.add_child(rel)
	rel.record(1, "kevin", "aide")
	rel.record(1, "gerard", "bouscule")
	rel.record(1, "gerard", "bouscule")
	var kevin: String = RelationsForQuests.project_stance(rel.best_sympathy("kevin"))
	var gerard: String = RelationsForQuests.project_stance(rel.best_sympathy("gerard"))
	var nadia: String = RelationsForQuests.project_stance(rel.best_sympathy("nadia"))
	var supporters: Array = rel.supporters()
	rel.free()
	if kevin != "pour" or gerard != "contre" or nadia != "hesite":
		return "Kévin %s, Gérard %s, Nadia %s (attendu pour, contre, hésite)" % [kevin, gerard, nadia]
	return "" if supporters == ["kevin"] else "soutiens : %s" % [supporters]


func test_la_quete_du_rond_point_demande_le_soutien() -> String:
	var q: Dictionary = QuestScript.load_quest("rond_point")
	for step: Dictionary in q.get("etapes", []):
		for o: Dictionary in step["objectifs"]:
			if o["condition"]["type"] == "soutien" and int(o["condition"]["nombre"]) >= 3:
				return ""
	return "la quête rond_point n'a pas d'étape « soutien »"


# ---------------------------------------------------------------- financer le rond-point (ticket #174)

const StateForQuests := preload("res://scripts/core/game_state.gd")


func test_le_budget_termine_l_etape_au_seuil() -> String:
	var s := _scene()
	var state: Node = StateForQuests.new()
	s["world"].add_child(state)
	var rel: Node = RelationsForQuests.new()
	s["world"].add_child(rel)
	state.budget = 290000
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "f", "objectifs": [
		{"id": "budget", "texte": "Financer", "condition": {"type": "budget", "montant": 300000, "don": 2000}}]}]}
	s["quests"].start_data("t", q)
	s["quests"]._physics_process(0.1)
	var msg := ""
	if s["quests"].is_finished() or not str(s["quests"].progress.get("budget", "")).begins_with("290"):
		msg = "à 290 000 € : pas fini, avancement affiché (%s)" % s["quests"].progress
	rel.record(1, "kevin", "aide")  # Kévin soutient le projet : il donne, une fois
	var first: int = rel.donate("kevin")
	var again: int = rel.donate("kevin")
	var nadia: int = rel.donate("nadia")  # Nadia hésite : elle ne donne pas
	if msg == "" and (first != 2000 or again != 0 or nadia != 0 or state.budget != 292000):
		msg = "dons : Kévin %d puis %d, Nadia %d, budget %d" % [first, again, nadia, state.budget]
	s["quests"]._act({"type": "budget", "delta": 8000})  # une quête secondaire finie
	s["quests"]._physics_process(0.1)
	if msg == "" and not s["quests"].is_finished():
		msg = "300 000 € atteints : l'étape devrait être finie (budget %d)" % state.budget
	await _free(s)
	return msg


func test_les_quetes_secondaires_rapportent() -> String:
	var dir := DirAccess.open(QuestScript.DIR)
	for f in dir.get_files():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(QuestScript.DIR.path_join(f)))
		if not d is Dictionary or not (d as Dictionary).get("secondaire", false):
			continue
		var rewarded := false
		for a: Dictionary in (d["etapes"] as Array).back().get("a_la_fin", []):
			rewarded = rewarded or (a["type"] == "budget" and int(a["delta"]) > 0)
		if not rewarded:
			return "%s ne rapporte rien au budget" % f
	return ""
