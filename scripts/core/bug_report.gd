extends Node
## Rapports de bug (autoload « BugReport »). Touche F8 en jeu, ou BugReport.create("raison").
##
## Crée un dossier user://rapports/AAAAMMJJ_HHMMSS/ avec :
##   capture.png   ce qu'on voyait
##   journal.txt   les 500 dernières lignes du journal
##   etat.json     version, système, réseau, état de la partie (via le groupe « bug_state »)
## Le joueur joint ce dossier à un ticket GitHub (modèle « Bug »).

signal created(folder: String)

const DIR := "user://rapports"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bug_report"):
		create("touche F8")


func create(reason: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var folder := "%s/%s" % [DIR, stamp]
	DirAccess.make_dir_recursive_absolute(folder)
	var state := {
		"raison": reason,
		"date": Time.get_datetime_string_from_system(),
		"version": ProjectSettings.get_setting("application/config/version", "?"),
		"godot": Engine.get_version_info().get("string", "?"),
		"systeme": OS.get_name(),
		"affichage": DisplayServer.get_name(),
		"carte_graphique": RenderingServer.get_video_adapter_name(),
		"reseau": _network_state(),
		"erreurs": Log.error_count,
		"avertissements": Log.warning_count,
		"journal_complet": ProjectSettings.globalize_path(Log.path),
		"partie": {},
	}
	for n in get_tree().get_nodes_in_group("bug_state"):
		if n.has_method("bug_state"):
			state["partie"][n.name] = n.call("bug_state")
	var f := FileAccess.open(folder + "/etat.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(state, "  "))
	f.close()
	f = FileAccess.open(folder + "/journal.txt", FileAccess.WRITE)
	f.store_string("\n".join(Log.recent_lines()))
	f.close()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/capture.png")
	Log.info("bug", "Rapport créé (%s) : %s" % [reason, ProjectSettings.globalize_path(folder)])
	created.emit(ProjectSettings.globalize_path(folder))
	return folder


func _network_state() -> Dictionary:
	if not multiplayer.has_multiplayer_peer() or not Net.is_online():
		return {"mode": "solo"}
	return {
		"mode": "hôte" if multiplayer.is_server() else "client",
		"id": multiplayer.get_unique_id(),
		"pairs": Array(multiplayer.get_peers()),
	}
