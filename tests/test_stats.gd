extends RefCounted
## Statistiques de chaos pour les trophées (ticket #32).

const StatsScript := preload("res://scripts/core/stats.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const StampsScript := preload("res://scripts/objects/stamps.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var stamps: Node3D = StampsScript.new()
	world.add_child(stamps)
	var stats: Node = StatsScript.new()
	world.add_child(stats)
	stats.watch(props, stamps, null)
	return {"world": world, "players": players, "props": props, "stats": stats}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func _catcher(players: Node, peer: int, pos: Vector3) -> void:
	var p := Player.new()
	p.name = str(peer)
	p.peer_id = peer
	p.position = pos
	players.add_child(p)


func test_une_passe_attrapee_compte_un_lancer_et_une_passe() -> String:
	var s := _scene()
	_catcher(s["players"], 8, Vector3(0, 0, 1.2))
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "passe", "type": "chemise", "position": [0, 0.6, 0]}))
	props.pick(9, "passe", false)
	await tree.physics_frame
	props.throw(9, Vector3(0, 0.6, 2.2))
	for i in 60:
		await tree.physics_frame
	var stats: Node = s["stats"]
	var msg := ""
	if stats.get_count(9, "lancers") != 1 or stats.get_count(9, "passes") != 1:
		msg = "passe attrapée : %d lancer(s), %d passe(s) (attendu 1 et 1)" % [stats.get_count(9, "lancers"), stats.get_count(9, "passes")]
	await _free(s)
	return msg


func test_une_passe_ratee_ne_compte_qu_un_lancer() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "perdue", "type": "chemise", "position": [0, 0.6, 0]}))
	props.pick(9, "perdue", false)
	await tree.physics_frame
	props.throw(9, Vector3(0, 0.6, 2.2))  # personne pour l'attraper
	for i in 30:
		await tree.physics_frame
	var stats: Node = s["stats"]
	var msg := ""
	if stats.get_count(9, "lancers") != 1 or stats.get_count(9, "passes") != 0:
		msg = "passe ratée : %d lancer(s), %d passe(s) (attendu 1 et 0)" % [stats.get_count(9, "lancers"), stats.get_count(9, "passes")]
	await _free(s)
	return msg


func test_piles_tombees_et_documents_perdus() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	for i in 3:
		props.add_child(PropsScript.make_prop({"id": "c%d" % i, "type": "chemise", "position": [i, 0.02, 0]}))
	props.pick(4, "c0", false)
	props.pick(4, "c1", false)
	props.topple(4, Vector2(1, 0))  # la pile tombe toute seule
	props.pick(4, "c2", false)
	props.scatter(4, Vector2(1, 0))  # puis il se fait bousculer
	var stats: Node = s["stats"]
	var msg := ""
	if stats.get_count(4, "piles_tombees") != 1:
		msg = "une pile tombée (et une bousculade, qui n'en est pas une) : %d" % stats.get_count(4, "piles_tombees")
	elif stats.get_count(4, "documents_perdus") != 3:
		msg = "3 documents perdus attendus, %d comptés" % stats.get_count(4, "documents_perdus")
	await _free(s)
	return msg


func test_bousculades_et_coups_de_tampon() -> String:
	var s := _scene()
	var stats: Node = s["stats"]
	stats._count_bump(2, 3)
	stats._count_bump(2, -1)  # un PNJ
	stats.count_stamp(2, "joueur")
	stats.count_stamp(2, "objet")
	stats.count_stamp(2, "pnj", "calculo")
	stats.count_stamp(2, "decor")
	var msg := ""
	if stats.get_count(2, "bousculades") != 2 or stats.get_count(3, "chutes") != 1:
		msg = "bousculades : %d données, %d chute(s) du joueur 3" % [stats.get_count(2, "bousculades"), stats.get_count(3, "chutes")]
	else:
		for c in ["tampon_collegues", "tampon_documents", "tampon_pnj", "tampon_decor"]:
			if stats.get_count(2, c) != 1:
				msg = "%s : %d au lieu de 1" % [c, stats.get_count(2, c)]
		var names: Dictionary = stats.table["2"].get("pnj_tamponnes", {})
		if msg == "" and names.get("calculo", 0) != 1:
			msg = "le PNJ tamponné doit être noté par son rôle (%s)" % names
	await _free(s)
	return msg


func test_les_seuils_des_trophees() -> String:
	var list: Array = StatsScript.load_trophies()
	if list.size() < 6:
		return "seulement %d trophées dans data/trophees.json" % list.size()
	for t: Dictionary in list:
		if not t.has("nom") or not t.has("condition") or not (t.has("compteur") or t.has("pnj")):
			return "trophée incomplet : %s" % t
		if t.has("compteur") and not StatsScript.COUNTERS.has(t["compteur"]):
			return "%s : compteur inconnu « %s »" % [t["nom"], t["compteur"]]
	var s := _scene()
	var stats: Node = s["stats"]
	for i in 4:
		stats.count_stamp(5, "joueur")
	var got: Array = stats.earned(5)
	await _free(s)
	if not got.has("Tamponneur fou"):
		return "4 collègues tamponnés : « Tamponneur fou » attendu (%s)" % [got]
	return "" if got.size() == 1 else "trophées en trop : %s" % [got]
