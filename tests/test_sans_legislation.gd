extends RefCounted
## Décision de l'auteur du 01/12/2026 (ticket #171) : le jeu se joue sans rien connaître des lois françaises.
## Ce qui s'affiche en jeu (documents, lettres, répliques, quêtes du parcours, habitants, trophées…) ne cite aucune loi,
## préfecture, procédure réelle ni « C'est vrai ? ». Les clés qui commencent par « _ » (notes pour les développeurs)
## ne s'affichent pas.

const SHOWN := ["documents.json", "lettres.json", "dialogues.json", "journees.json", "objets.json", "habitants.json",
	"relations.json", "conseillers.json", "defis.json", "trophees.json", "depart.json"]
## Quêtes gardées pour tester des mécaniques (scénarios), hors du parcours du chapitre 1.
const OFF_PATH := ["detr.json", "campagne.json", "exemple.json"]
const FORBIDDEN := ["préfecture", "prefecture", "code électoral", "code général", "legifrance", "légifrance", "detr",
	"contrôle de légalité", "jours francs", "quorum", "c'est vrai", "décret", "législation", "article l", "article r",
	"loi du", "réglementation", "élection", "électora", "sous-préfet", "maître d'ouvrage"]


func _scan(v: Variant, where: String, out: Array) -> void:
	if v is Dictionary:
		for k: Variant in v:
			if not str(k).begins_with("_"):
				_scan(v[k], where + "." + str(k), out)
	elif v is Array:
		for i in (v as Array).size():
			_scan(v[i], "%s[%d]" % [where, i], out)
	elif v is String:
		var low := (v as String).to_lower()
		for w: String in FORBIDDEN:
			if low.contains(w):
				out.append("%s : « %s »" % [where, w])


func test_aucune_legislation_dans_ce_qui_s_affiche() -> String:
	var found := []
	var files := []
	for f: String in SHOWN:
		files.append("res://data/" + f)
	for f: String in DirAccess.get_files_at("res://data/quetes"):
		if f.ends_with(".json") and not OFF_PATH.has(f):
			files.append("res://data/quetes/" + f)
	for path: String in files:
		if not FileAccess.file_exists(path):
			continue
		_scan(JSON.parse_string(FileAccess.get_file_as_string(path)), path.get_file(), found)
	return "" if found.is_empty() else "législation réelle affichée : %s" % ", ".join(found.slice(0, 5))


func test_plus_de_c_est_vrai() -> String:
	if InputMap.has_action("cest_vrai") or FileAccess.file_exists("res://data/regles.json"):
		return "« C'est vrai ? » et les règles réelles sont retirés du jeu"
	return ""


func test_une_nouvelle_partie_mene_le_rond_point() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/journees.json"))
	var first: Dictionary = (d["journees"] as Array)[0]
	if str(first.get("quete", "")) != "rond_point":
		return "la journée 1 commence la quête « Le rond-point » (%s)" % first.get("quete", "")
	return "" if FileAccess.file_exists("res://data/quetes/rond_point.json") else "data/quetes/rond_point.json manquant"
