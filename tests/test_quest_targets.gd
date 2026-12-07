extends RefCounted
## Les cibles de mission (ticket #272) : chaque objectif du chapitre 1 dit où il se fait, ou n'a volontairement pas de
## lieu ; la carte et l'épingle s'en servent.

const TargetsScript := preload("res://scripts/core/quest_targets.gd")
const VillageScript := preload("res://scripts/world/village.gd")

var tree: SceneTree


func test_chaque_objectif_du_chapitre_dit_ou_il_se_fait() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var ch: Node = Chantier.new()
	tree.root.add_child(ch)
	var rel: Node = Relations.new()
	tree.root.add_child(rel)
	await tree.process_frame
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quetes/rond_point.json"))
	var msg := ""
	for e: Dictionary in q["etapes"]:
		for o: Dictionary in e["objectifs"]:
			if TargetsScript.has_no_place(o):
				continue
			var at: Array = TargetsScript.of(o, null)
			if at.is_empty() and str((o["condition"] as Dictionary).get("type", "")) != "remettre":
				msg = "%s / %s : aucune cible" % [e["id"], o["id"]]
	ch.free()
	rel.free()
	v.free()
	return msg


## L'étape des dons : l'épingle mène aux habitants pour le projet qui n'ont pas donné, puis, quand ils ont tous
## donné, à ceux qu'il reste à convaincre (elle restait vide 4 min, essai du chapitre en CI du 04/12).
func test_les_dons_menent_aux_habitants_puis_a_ceux_a_convaincre() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var rel: Relations = Relations.new()
	tree.root.add_child(rel)
	await tree.process_frame
	var o := {"id": "budget", "condition": {"type": "budget", "montant": 285000, "don": 2500}}
	var msg := ""
	var ids: Array[String] = []
	for npc: PersonModel in (v as Village).all_npcs:
		if str(npc.get_meta("habitant", "")) != "":
			ids.append(str(npc.get_meta("habitant")))
	for id in ids:  # deux habitants conquis ; les autres hésitent ou sont contre
		rel.set_sympathy(id, 0, 60 if ids.find(id) < 2 else 0)
	var pour: Array = ids.filter(func(id: String) -> bool: return rel.stance(id) == "pour")
	if TargetsScript.has_no_place(o):
		msg = "un budget avec dons doit avoir des cibles"
	elif pour.is_empty():
		msg = "aucun habitant pour le projet (%d habitants dans le village)" % ids.size()
	elif (TargetsScript.of(o, null) as Array).size() != pour.size():
		msg = "d'abord les %d habitants pour le projet : %d cibles" % [pour.size(), (TargetsScript.of(o, null) as Array).size()]
	else:
		for id: String in pour:
			rel.donors[id] = 2500
		var after: Array = TargetsScript.of(o, null)
		if after.is_empty():
			msg = "tous ont donné : l'épingle doit mener à ceux qu'il reste à convaincre"
		elif not TargetsScript.has_no_place({"condition": {"type": "budget", "montant": 1}}):
			msg = "un budget sans dons reste sans lieu"
	rel.free()
	v.free()
	return msg


## Un habitant rentré chez lui (caché) n'est plus une cible : l'épingle montrait la place vide de Gérard, rentré
## dormir (150 s sans progrès, joueur distrait en CI, ticket #337).
func test_un_habitant_rentre_chez_lui_n_est_plus_une_cible() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var rel: Relations = Relations.new()
	tree.root.add_child(rel)
	await tree.process_frame
	var o := {"id": "budget", "condition": {"type": "budget", "montant": 285000, "don": 2500}}
	var npcs: Array[PersonModel] = []
	for npc: PersonModel in (v as Village).all_npcs:
		if str(npc.get_meta("habitant", "")) != "":
			npcs.append(npc)
			rel.set_sympathy(str(npc.get_meta("habitant")), 0, 60)  # tous pour : tous à voir
	var present := npcs.filter(func(n: PersonModel) -> bool:
		return n.is_visible_in_tree() and rel.stance(str(n.get_meta("habitant"))) == "pour")
	var before := (TargetsScript.of(o, null) as Array).size()
	var msg := ""
	if present.is_empty() or before != present.size():
		msg = "la scène : %d habitants présents et pour, %d cibles" % [present.size(), before]
	(present[0] as PersonModel).visible = false  # il rentre chez lui
	var after: Array = TargetsScript.of(o, null)
	for n: PersonModel in npcs:  # tous ceux qui donneraient sont rentrés : on va dormir, devant les portes
		n.visible = false
	var night: Array = TargetsScript.of(o, null)
	var doors := (v as Village).house_mailboxes.size()
	if msg == "" and (doors == 0 or night.size() != doors):
		msg = "tous rentrés : les portes des maisons (%d cibles, %d portes)" % [night.size(), doors]
	if msg == "" and after.size() != before - 1:
		msg = "rentré chez lui, il reste une cible (%d cibles au lieu de %d)" % [after.size(), before - 1]
	rel.free()
	v.free()
	return msg


## Une charge à porter (le tronc de la VC 3) : l'épingle mène à la charge (l'étape n'avait aucune cible et l'épingle
## menait ailleurs, essai du chapitre, ticket #311).
func test_une_charge_a_porter_a_sa_cible() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	var engine := QuestEngine.new()
	engine.quest_id = "tronc_vc3"
	engine.quest = QuestEngine.load_quest("tronc_vc3")
	engine.step_index = 1  # (porter)
	var o: Dictionary = engine.current_step()["objectifs"][0]
	var at: Array = TargetsScript.of(o, engine)
	var msg := ""
	if at.size() != 1:
		msg = "une cible pour « %s » : %s" % [o["texte"], at]
	elif (at[0] as Vector3).distance_to(Vector3(7.0, 0, 14.2)) > 0.1:
		msg = "la cible est le tronc, à son départ : %s" % at[0]
	engine.free()
	v.free()
	return msg
