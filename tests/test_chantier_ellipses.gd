extends RefCounted
## Le chantier mis en scène (ticket #290) : chaque phase s'ouvre sur un carton d'ellipse et se ferme sur un accéléré
## où le carrefour change sous nos yeux ; à deux, on guide l'engin et ça va plus vite.

const BuildScript := preload("res://scripts/cinematic/chantier_cutscene.gd")
const DataScript := preload("res://scripts/cinematic/cutscene_data.gd")
const PlayerScript := preload("res://scripts/cinematic/cutscene_player.gd")
const SiteScript := preload("res://scripts/world/chantier.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const AmbianceScript := preload("res://scripts/world/ambiance.gd")

const ORDER := ["baliser", "creuser", "bordures", "enrobe", "centre"]

var tree: SceneTree


func _shots(data: Dictionary) -> Array:
	return (data.get("plans", []) as Array).map(func(s: Dictionary) -> String: return str(s["id"]))


## Chaque passage se lit sans erreur ; le premier n'a pas d'accéléré, le dernier n'a pas de carton.
func test_chaque_passage_se_lit_sans_erreur() -> String:
	var cases: Array = [{"suivante": "baliser"}, {"fini": "centre"}]
	for i in range(1, ORDER.size()):
		cases.append({"fini": ORDER[i - 1], "suivante": ORDER[i]})
	for params: Dictionary in cases:
		var data := BuildScript.build(params)
		var errors: Array[String] = DataScript.validate(data)
		if not errors.is_empty():
			return "%s : %s" % [str(params), "; ".join(errors)]
		var shots := _shots(data)
		if shots.has("accelere") != params.has("fini") or shots.has("carton") != params.has("suivante"):
			return "%s : plans %s" % [str(params), str(shots)]
	return ""


## Le carton dit le temps passé et ce qui arrive, propre à chaque phase ; la découverte montre la nouvelle tâche.
func test_chaque_phase_a_son_carton_et_sa_camera() -> String:
	var seen := {}
	for id: String in ORDER:
		var phase: Dictionary = BuildScript.phase_data(id)
		var e: Dictionary = phase.get("ellipse", {})
		if str(e.get("texte", "")) == "" or str(e.get("sous_titre", "")) == "" or not phase.has("camera"):
			return "la phase « %s » a son ellipse (texte, sous-titre) et sa caméra" % id
		if seen.has(e["texte"]):
			return "deux phases ont le même carton « %s »" % e["texte"]
		seen[e["texte"]] = true
		var data := BuildScript.build({"suivante": id})
		var card := ""
		for s: Dictionary in data["plans"]:
			for ev: Dictionary in s["evenements"]:
				if str(ev.get("carton", "")) == "ellipse":
					card = str(ev["texte"])
		if card != str(e["texte"]):
			return "« %s » : le carton dit « %s »" % [id, card]
	return ""


## La quête lance le passage au bon moment : après le début de chaque phase, et l'accéléré de la fin avant
## l'inauguration.
func test_la_quete_lance_chaque_passage() -> String:
	var q := QuestScript.load_quest("rond_point")
	var expected := {}
	for i in ORDER.size():
		expected[ORDER[i]] = {"suivante": ORDER[i]} if i == 0 else {"fini": ORDER[i - 1], "suivante": ORDER[i]}
	expected["inauguration"] = {"fini": "centre"}
	for st: Dictionary in q["etapes"]:
		if not expected.has(st["id"]):
			continue
		var acts: Array = st.get("au_debut", [])
		var at := -1
		var site := -1
		for k in acts.size():
			if acts[k]["type"] == "cinematique" and acts[k]["id"] == "chantier":
				at = k
				if acts[k].get("params", {}) != expected[st["id"]]:
					return "« %s » : %s" % [st["id"], str(acts[k].get("params", {}))]
			if acts[k]["type"] == "chantier":
				site = k
		if at < 0 or at < site:
			return "« %s » lance le passage (après le début de la phase)" % st["id"]
	return ""


## L'accéléré joué : le carrefour refait la phase finie, emplacement par emplacement, puis devient celui
## d'aujourd'hui ; la caméra du jeu revient à la fin.
func test_l_accelere_refait_la_phase_sous_nos_yeux() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var amb: Node = AmbianceScript.new()
	world.add_child(amb)
	var site: Node3D = SiteScript.new()
	world.add_child(site)
	site.phase = site.index_of("bordures")
	var p: Node3D = PlayerScript.new()
	world.add_child(p)
	p.load_cutscene(BuildScript.build({"fini": "creuser", "suivante": "bordures"}))
	p.set_process(false)
	var ended := [false]
	p.finished.connect(func() -> void: ended[0] = true)
	p.play(amb)
	var counts := []
	var live_again := false
	var dig: int = site.index_of("creuser")
	for i in 600:
		if ended[0]:
			break
		p.advance(0.05)
		if not site.view.is_empty():
			if int(site.view["phase"]) != dig:
				counts = ["mauvaise phase %d" % site.view["phase"]]
				break
			var n: int = (site.view["faits"] as Array).size()
			if counts.is_empty() or counts.back() != n:
				counts.append(n)
		elif not counts.is_empty():
			live_again = true
	var msg := ""
	if counts != [0, 1, 2, 3, 4]:
		msg = "les zones se creusent une à une (%s)" % str(counts)
	elif not live_again:
		msg = "puis le carrefour d'aujourd'hui revient, pendant la cinématique"
	elif not ended[0]:
		msg = "la cinématique se termine (plan %s)" % p.step
	elif not site.view.is_empty() or tree.root.get_viewport().get_camera_3d() != cam:
		msg = "à la fin, le vrai carrefour et la caméra du jeu"
	world.queue_free()
	await tree.process_frame
	return msg


## À deux : les phases d'engin ont leur aide ; sans personne à pied à côté, personne ne guide.
func test_a_deux_on_guide_l_engin() -> String:
	var site: Node3D = SiteScript.new()
	tree.root.add_child(site)
	var msg := ""
	for id: String in ["creuser", "enrobe"]:
		var p: Dictionary = site.phases[site.index_of(id)]
		if float((p.get("aide", {}) as Dictionary).get("facteur", 1.0)) <= 1.0:
			msg = "« %s » : guider l'engin le fait aller plus vite" % id
		elif site.helper_near(Vector2(7, 3), p, 1) != 0:
			msg = "personne à pied : personne ne guide"
	site.free()
	return msg
