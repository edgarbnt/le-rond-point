extends RefCounted
## Moteur de quêtes et quêtes en données (ticket #61).

const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

const Essai := preload("res://tests/quetes_essai.gd")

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


func test_la_quete_d_essai_se_termine_par_un_chemin_scripte() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var quests: Node = s["quests"]
	var msg := ""
	if not quests.start_data("essai", Essai.charger("essai")) or quests.step_index != 0:
		msg = "la quête d'essai doit commencer à la première étape"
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
	quests.start_data("essai", Essai.charger("essai"))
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



## Pendant une cinématique, pas d'indice : le joueur est déjà guidé (film du joueur virtuel du 03/12).
func test_pas_d_indice_pendant_une_cinematique() -> String:
	var s := _scene()
	var quests: Node = s["quests"]
	var cs := Node.new()
	cs.set_script(load("res://scripts/cinematic/cutscenes.gd"))
	tree.root.add_child(cs)
	cs.set("playing", "ouverture")
	quests.hint_delay = 0.2
	quests.start_data("essai", Essai.charger("essai"))
	await tree.create_timer(0.4).timeout
	var msg := "" if quests.last_hint == "" else "un indice en pleine cinématique"
	cs.set("playing", "")
	await tree.create_timer(0.35).timeout
	if msg == "" and quests.last_hint == "":
		msg = "la cinématique finie, le délai repart"
	cs.queue_free()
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
		if (d as Dictionary).get("moments", false):  # (les moments d'une étape ne sont pas des missions : on les vit,
			continue  # ils comptent au bilan, test_moments)
		var rewarded := false
		for a: Dictionary in (d["etapes"] as Array).back().get("a_la_fin", []):
			rewarded = rewarded or (a["type"] == "budget" and int(a["delta"]) > 0)
		for st: Dictionary in d["etapes"]:  # (ou ses stands : la recette de la fête du village, ticket #289)
			for poste: Dictionary in st.get("postes", []):
				rewarded = rewarded or int(poste.get("budget", 0)) > 0
		if not rewarded:
			return "%s ne rapporte rien au budget" % f
	return ""


## Rendre le chat, ramener Sylvie : l'habitant aidé se souvient du joueur qui a posé l'objet (« relation » à la fin
## de l'étape). Sans cela, Monique ne devait rien à personne pour son chat (partie scriptée, ticket #286).
func test_poser_un_objet_compte_pour_celui_qui_l_a_pose() -> String:
	var s := _scene()
	var rel: Node = RelationsForQuests.new()
	s["world"].add_child(rel)
	var plan: Prop = s["props"].find("plan")
	plan.last_carrier = 1  # le joueur 1 l'a porté et posé là
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "p", "objectifs": [
		{"id": "pose", "texte": "Poser", "condition": {"type": "poser", "document": "plan_situation", "pres_de": [0, 0],
			"rayon": 1.0}}], "a_la_fin": [{"type": "relation", "habitant": "monique", "evenement": "aide"}]}]}
	var before: int = rel.best_sympathy("monique")
	s["quests"].start_data("t", q)
	s["quests"]._physics_process(0.1)
	var msg := ""
	if not s["quests"].is_finished():
		msg = "l'objet posé devrait finir l'étape"
	elif rel.best_sympathy("monique") <= before:
		msg = "Monique ne se souvient pas de l'aide (%d, avant %d)" % [rel.best_sympathy("monique"), before]
	await _free(s)
	return msg


func test_une_pile_videe_par_les_joueurs_revient() -> String:
	var s := _scene()
	var quests: Node = s["quests"]
	var props: Node3D = s["props"]
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "e", "au_debut": [
		{"type": "poser_documents", "document": "projet_rond_point", "nombre": 2, "position": [0, 0.3, 3],
			"reassort": {"pnj": "secretaire", "replique": "secretaire_reassort"}},
		{"type": "poser_documents", "document": "convocation", "nombre": 1, "position": [2, 0.3, 3]}],
		"objectifs": [{"id": "ev", "texte": "a", "condition": {"type": "evenement", "nom": "jamais"}}]}]}
	var problems: Array = QuestScript.validate(q)
	if not problems.is_empty():
		await _free(s)
		return "la quête de test est mal écrite : %s" % problems[0]
	quests.start_data("t", q)
	var count := func(doc: String) -> int:
		var n := 0
		for p: Prop in props.all():
			if p.doc_type == doc:
				n += 1
		return n
	var msg := ""
	if count.call("projet_rond_point") != 2:
		msg = "l'étape pose deux feuilles du projet (%d)" % count.call("projet_rond_point")
	for p: Prop in props.all():
		if p.doc_type in ["projet_rond_point", "convocation"]:
			props.remove_prop(p.prop_id)  # tout glissé dans les boîtes, tout donné
	for i in 3:
		quests._physics_process(1.0)
	if msg == "" and count.call("projet_rond_point") != 0:
		msg = "la pile ne revient pas tout de suite (on laisse le temps de voir qu'il n'y en a plus)"
	for i in 5:
		quests._physics_process(1.0)
	if msg == "" and count.call("projet_rond_point") != 2:
		msg = "plus une feuille et l'objectif reste à faire : la pile du projet doit revenir (%d)" % count.call("projet_rond_point")
	if msg == "" and count.call("convocation") != 0:
		msg = "une pile sans « reassort » (la convocation envoyée) ne revient pas"
	await _free(s)
	return msg
