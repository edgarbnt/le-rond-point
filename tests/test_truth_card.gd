extends RefCounted
## « C'est vrai ? » : la fiche bristol des règles réelles (ticket #63).

const Card := preload("res://scripts/ui/truth_card.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")

var tree: SceneTree


func _ids_with(statut: String) -> Array:
	var out := []
	for id: String in Card.all_rules():
		if Card.all_rules()[id]["statut"] == statut:
			out.append(id)
	return out


func test_une_regle_a_verifier_n_est_jamais_affichee() -> String:
	var unchecked := _ids_with("a_verifier")
	if unchecked.is_empty():
		return ""  # rien à vérifier pour l'instant
	# même citée par une étape de quête (avec une règle affichable à côté)
	var quests: Node = QuestScript.new()
	tree.root.add_child(quests)
	quests.quest = {"id": "t", "titre": "T", "etapes": [{"id": "e", "objectifs": [], "regles": unchecked + ["quorum"]}]}
	quests.quest_id = "t"
	quests.step_index = 0
	var ids: Array = Card.context_ids(null, quests)
	quests.queue_free()
	var card: Control = Card.new()
	card.open(ids)
	var msg := ""
	for r: Dictionary in card.rules:
		if r["statut"] == "a_verifier":
			msg = "la règle « %s » n'est pas vérifiée : elle ne doit pas s'afficher" % r["id"]
	if msg == "" and card.rules.size() != 1:
		msg = "seule la règle affichable reste (%d)" % card.rules.size()
	card.open(unchecked)
	if msg == "" and card.shown_text() != Card.NOT_YET:
		msg = "seulement des règles pas vérifiées : « On vérifie et on vous dit. » (pas « %s »)" % card.shown_text()
	card.free()
	return msg


func test_chaque_regle_affichee_a_une_source_et_une_reference() -> String:
	for id: String in Card.all_rules():
		var r: Dictionary = Card.all_rules()[id]
		if not Card.displayable(r):
			continue
		if (r["sources"] as Array).is_empty() or str(r["reference"]).strip_edges() == "":
			return "règle %s affichable sans source ou sans référence" % id
		for s: String in r["sources"]:
			if not s.begins_with("https://"):
				return "règle %s : source qui n'est pas un lien (%s)" % [id, s]
	return ""


func test_une_regle_sans_source_n_est_pas_affichable() -> String:
	return "" if not Card.displayable({"statut": "verifie", "sources": []}) and not Card.displayable({"statut": "a_verifier",
		"sources": ["https://www.legifrance.gouv.fr"]}) else "statut vérifié ET au moins une source"


func test_le_document_porte_donne_ses_regles_et_on_les_fait_defiler() -> String:
	var doc := Prop.new()
	doc.doc_type = "plan_financement"  # participation-20, detr-pieces
	var ids: Array = Card.context_ids(doc, null)
	doc.free()
	var card: Control = Card.new()
	card.open(ids)
	var msg := ""
	if card.rules.size() != 2 or not card.shown_text().contains("20 %"):
		msg = "le plan de financement montre ses deux règles, d'abord la participation minimale (%s)" % card.shown_text()
	elif not card.next() or card.index != 1:
		msg = "la touche passe à la règle suivante"
	elif card.next() or card.visible:
		msg = "après la dernière règle, la fiche se range"
	card.free()
	return msg


func test_la_fiche_n_arrete_pas_le_jeu() -> String:
	var card: Control = Card.new()
	tree.root.add_child(card)
	card.open(["quorum"])
	var ok: bool = not tree.paused and card.mouse_filter == Control.MOUSE_FILTER_IGNORE and card.visible
	card.queue_free()
	await tree.process_frame
	return "" if ok else "la fiche s'affiche sans mettre le jeu en pause ni prendre la souris"
