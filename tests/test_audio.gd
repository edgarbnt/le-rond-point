extends RefCounted
## Le son (tickets #280, #281) : chaque son déclaré a ses fichiers ; chaque geste, chaque écran a son son ; les pas
## suivent le sol.

const PlayerScript := preload("res://scripts/player/player.gd")

var tree: SceneTree


func test_chaque_son_a_ses_fichiers() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sons.json"))
	for name: String in d["sons"]:
		for v in int(d["sons"][name]["variantes"]):
			if not ResourceLoader.exists("res://assets/sons/%s_%d.ogg" % [name, v]):
				return "il manque le fichier %s_%d.ogg" % [name, v]
	for needed in ["prendre", "poser", "glisser", "donner", "lancer", "tamponner", "bousculer", "chute", "atterrir",
			"pas_route", "pas_herbe", "pas_bois", "notification", "carnet", "onglet", "epingle", "arrivee", "coche",
			"ui_entree", "ui_sortie", "ui_action", "cloche", "amb_place", "amb_carrefour", "amb_nuit", "amb_mairie",
			"voix_grave", "voix_medium", "voix_aigu", "voix_tres_aigu", "voix_chevrotant",
			"musique_explore", "musique_nuit", "musique_chantier", "musique_conseil", "musique_inauguration", "musique_titre"]:
		if not (d["sons"] as Dictionary).has(needed):
			return "son manquant : " + needed
	return ""


func test_les_pas_suivent_le_sol() -> String:
	if PlayerScript.step_sound(Vector3(0, 0, -6.5)) != "pas_bois":
		return "dans la mairie : le plancher"
	if PlayerScript.step_sound(Vector3(-15, 0, 3.0)) != "pas_route":
		return "sur la route : le gravier"
	if PlayerScript.step_sound(Vector3(-12, 0, 12)) != "pas_herbe":
		return "dans l'herbe : l'herbe"
	return ""
