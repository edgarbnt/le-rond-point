extends RefCounted
## Les quêtes d'essai des tests (tests/quetes/*.json) : elles éprouvent des mécaniques du moteur de quêtes (remettre,
## envoyer, dossier, comptage) sans être dans le jeu (ticket #200 : les anciennes quêtes de l'élection sont supprimées).

const DIR := "res://tests/quetes"


static func charger(id: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(id + ".json")))
	return d if d is Dictionary else {}
