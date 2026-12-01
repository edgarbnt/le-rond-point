extends RefCounted
## Sauvegarde entre les journées (ticket #94).

const SaveScript := preload("res://scripts/core/save_game.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const StatsScript := preload("res://scripts/core/stats.gd")
const TEST_PATH := "user://test_sauvegarde.json"

const Essai := preload("res://tests/quetes_essai.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "att", "type": "chemise", "famille": "bleu",
		"document": "attestation_non_commencement", "position": [0, 0.03, 0]}))
	var stats: Node = StatsScript.new()
	world.add_child(stats)
	return {"world": world, "state": state, "quests": quests, "props": props, "stats": stats}


func test_enregistrer_puis_recharger_redonne_la_meme_partie() -> String:
	var before: String = SaveScript.path
	SaveScript.path = TEST_PATH
	var a := _scene()
	a["state"].budget = 123456
	a["state"].popularity = 61.0
	a["quests"].start("rond_point", 2)
	a["props"].find("att").fill_box("signature", "travers", 2, "Camille")
	a["stats"].add(2, "lancers", 4)
	SaveScript.write(SaveScript.snapshot(5, a["state"], a["quests"], a["props"], a["stats"], null, null))
	a["world"].queue_free()
	await tree.process_frame
	var b := _scene()
	var data: Dictionary = SaveScript.read()
	var msg := ""
	if data.is_empty() or int(data["journee"]) != 5:
		msg = "la sauvegarde se relit (journée à reprendre : %s)" % data.get("journee", "?")
	else:
		SaveScript.restore(data, b["state"], b["quests"], b["props"], b["stats"], null, null)
		if b["state"].budget != 123456 or not is_equal_approx(b["state"].popularity, 61.0):
			msg = "le budget et la popularité reviennent"
		elif b["quests"].quest_id != "rond_point" or b["quests"].step_index != 2:
			msg = "la quête reprend à la même étape (%s %d)" % [b["quests"].quest_id, b["quests"].step_index]
		elif b["props"].find("att").boxes["signature"]["etat"] != "travers":
			msg = "les cases remplies des documents reviennent"
		elif b["stats"].get_count(2, "lancers") != 4:
			msg = "les statistiques reviennent (pour les trophées)"
	b["world"].queue_free()
	await tree.process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	SaveScript.path = before
	return msg


func test_une_sauvegarde_abimee_donne_un_avertissement_et_une_nouvelle_partie() -> String:
	var before: String = SaveScript.path
	SaveScript.path = TEST_PATH
	var msg := ""
	for content in ["{ pas du JSON", "{\"version\": 99, \"journee\": 2}", "{\"version\": 1, \"journee\": 2}"]:
		var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		f.store_string(content)
		f.close()
		if not SaveScript.read().is_empty():
			msg = "une sauvegarde abîmée ne se charge pas (%s)" % content
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	if msg == "" and not SaveScript.read().is_empty():
		msg = "sans sauvegarde : rien à reprendre"
	SaveScript.path = before
	return msg
