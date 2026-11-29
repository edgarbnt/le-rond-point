extends RefCounted
## Défis secrets entre coéquipiers (ticket #37).

const ChScript := preload("res://scripts/core/challenges.gd")
const StatsScript := preload("res://scripts/core/stats.gd")

var tree: SceneTree


func test_tous_les_defis_ont_un_texte_et_une_condition_connue() -> String:
	var list: Array = ChScript.load_catalog()
	if list.size() < 5:
		return "au moins 5 défis (un par joueur et par journée, sans répétition)"
	var solo := 0
	for c: Dictionary in list:
		if str(c.get("texte", "")) == "":
			return "%s : pas de texte" % c.get("id", "?")
		var cond: Dictionary = c.get("condition", {})
		if not cond.has("pnj") and not StatsScript.COUNTERS.has(str(cond.get("stat", ""))):
			return "%s : condition inconnue %s" % [c["id"], cond]
		solo += int(c.get("seul", false))
	return "" if solo >= 3 else "assez de défis qui se jouent seul (solo)"


func test_jamais_deux_fois_le_meme_et_en_solo_des_defis_sans_collegue() -> String:
	var list: Array = ChScript.load_catalog()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var used := []
	for i in list.size():
		var c: Dictionary = ChScript.pick(list, used, false, rng)
		if c.is_empty() or used.has(c["id"]):
			return "tirage %d : un défi déjà tiré (ou plus de défi)" % i
		used.append(c["id"])
	if not ChScript.pick(list, used, false, rng).is_empty():
		return "quand tout est tiré, plus de défi (pas de répétition)"
	for i in 20:
		var c: Dictionary = ChScript.pick(list, [], true, rng)
		if not c.get("seul", false):
			return "en solo, seulement des défis sans collègue (%s)" % c["id"]
	return ""


func test_un_defi_reussi_est_detecte_par_les_statistiques() -> String:
	var stats: Node = StatsScript.new()
	tree.root.add_child(stats)
	var players := Node.new()
	tree.root.add_child(players)
	var ch: Node = ChScript.new()
	ch.stats = stats
	ch.players_root = players
	ch.catalog = [{"id": "klaxon", "texte": "Klaxonne trois fois.", "condition": {"stat": "emote_klaxon", "nombre": 3}, "seul": true}]
	tree.root.add_child(ch)
	stats.add(1, "emote_klaxon", 5)  # avant le défi : ça ne compte pas
	ch.new_day(0)
	var msg := ""
	if ch.assign(1, true) != "klaxon" or ch.mine.get("texte", "") != "Klaxonne trois fois.":
		msg = "le joueur reçoit son défi (sur son post-it)"
	stats.add(1, "emote_klaxon", 2)
	ch.check(1)
	if msg == "" and ch.mine.get("fait", false):
		msg = "deux klaxons dans la journée ne suffisent pas (les 5 d'avant ne comptent pas)"
	stats.add(1, "emote_klaxon", 1)
	ch.check(1)
	if msg == "" and not ch.mine.get("fait", false):
		msg = "trois klaxons : défi réussi, coché"
	if msg == "" and not ch.history.back()["fait"]:
		msg = "l'historique garde le défi réussi (pour le bilan)"
	for n in [ch, players, stats]:
		n.queue_free()
	await tree.process_frame
	return msg
