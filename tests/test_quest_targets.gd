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
