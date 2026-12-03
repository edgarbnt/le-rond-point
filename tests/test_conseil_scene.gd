extends RefCounted
## Le conseil municipal mis en scène (ticket #288) : la cinématique suit le vrai vote (qui lève la main, dans quel
## ordre, le résultat, la fin adoptée ou rejetée), se joue jusqu'au bout et rend la main ; le vote la lance.

const SceneScript := preload("res://scripts/cinematic/council_cutscene.gd")
const DataScript := preload("res://scripts/cinematic/cutscene_data.gd")
const PlayerScript := preload("res://scripts/cinematic/cutscene_player.gd")
const DirectorScript := preload("res://scripts/cinematic/cutscenes.gd")
const CouncilScript := preload("res://scripts/world/council.gd")
const AmbianceScript := preload("res://scripts/world/ambiance.gd")

## Un vote adopté (comme au conseil : élus et suiveurs pour, Jean-Pierre contre, deux qui hésitent).
const ADOPTED := {"pour": 7, "contre": 2, "abstention": 2, "adopte": true, "votes": {
	"gerard": "pour", "monique": "abstention", "nadia": "pour", "conseiller_a": "pour", "jean_pierre": "contre",
	"sylvie": "pour", "kevin": "contre", "bernard": "abstention", "conseiller_b": "pour"}}
const REJECTED := {"pour": 2, "contre": 6, "abstention": 0, "adopte": false, "votes": {
	"gerard": "contre", "monique": "contre", "nadia": "contre", "conseiller_a": "contre", "jean_pierre": "contre",
	"sylvie": "contre", "kevin": "contre", "bernard": "contre", "conseiller_b": "contre"}}

var tree: SceneTree


func _shots(data: Dictionary) -> Array:
	return (data["plans"] as Array).map(func(s: Dictionary) -> String: return str(s["id"]))


func _hands(data: Dictionary, shot: String) -> Array:
	for s: Dictionary in data["plans"]:
		if s["id"] == shot:
			return (s["evenements"] as Array).filter(func(e: Dictionary) -> bool: return e.has("geste"))
	return []


func test_elle_se_lit_sans_erreur_dans_les_deux_cas() -> String:
	for vote: Dictionary in [ADOPTED, REJECTED]:
		var errors: Array[String] = DataScript.validate(SceneScript.build(vote))
		if not errors.is_empty():
			return "; ".join(errors)
	return ""


func test_la_fin_suit_le_resultat() -> String:
	var a := _shots(SceneScript.build(ADOPTED))
	var r := _shots(SceneScript.build(REJECTED))
	if not a.has("adopte") or a.has("rejete") or not a.has("abstention"):
		return "adopté : %s" % str(a)
	if not r.has("rejete") or r.has("adopte") or r.has("abstention"):  # (personne ne s'abstient : pas de « qui s'abstient ? »)
		return "rejeté : %s" % str(r)
	return ""


## Les mains levées sont celles du vote : les deux élus d'abord, puis chaque conseiller qui a voté pour ; Jean-Pierre
## lève les deux bras contre ; de plus en plus lentement (le suspense).
func test_les_mains_suivent_les_votes() -> String:
	var data := SceneScript.build(ADOPTED)
	var pour := _hands(data, "pour").map(func(e: Dictionary) -> String: return str(e["acteur"]))
	if pour != ["maire", "adjoint", "gerard", "nadia", "sylvie", "conseiller_a", "conseiller_b"]:
		return "pour : %s" % str(pour)
	var contre := _hands(data, "contre")
	if contre.map(func(e: Dictionary) -> String: return str(e["acteur"])) != ["kevin", "jean_pierre"]:
		return "contre : %s" % str(contre)
	if str(contre[1]["geste"]) != "lever_deux_mains" or str(contre[0]["geste"]) != "lever_main":
		return "Jean-Pierre lève les deux bras, Kévin une main"
	if _hands(data, "abstention").any(func(e: Dictionary) -> bool: return e["geste"] != "hausser"):
		return "on s'abstient en haussant les épaules"
	var hands := _hands(data, "pour")
	var gap := 0.0
	for i in range(1, hands.size()):
		var g := float(hands[i]["t"]) - float(hands[i - 1]["t"])
		if g <= gap:
			return "chaque main se fait attendre un peu plus (écart %.2f après %.2f)" % [g, gap]
		gap = g
	return ""


## Le plan dure jusqu'à ce que la dernière main soit redescendue.
func test_le_plan_attend_la_derniere_main() -> String:
	var data := SceneScript.build(ADOPTED)
	for s: Dictionary in data["plans"]:
		if s["id"] == "pour":
			var last := float(_hands(data, "pour").back()["t"])
			return "" if float(s["duree"]) >= last + 1.5 else "le plan « pour » s'arrête à %.1f s, la dernière main à %.1f s" % [s["duree"], last]
	return "pas de plan « pour »"


## Jouée jusqu'au bout : le résultat avec les vraies voix, la fin qui va avec, les mains levées, puis la main rendue.
func test_elle_se_joue_avec_les_vraies_voix() -> String:
	for vote: Dictionary in [ADOPTED, REJECTED]:
		var world := Node3D.new()
		tree.root.add_child(world)
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.current = true
		var amb: Node = AmbianceScript.new()
		world.add_child(amb)
		var p: Node3D = PlayerScript.new()
		world.add_child(p)
		p.load_cutscene(SceneScript.build(vote))
		p.set_process(false)
		var ended := [false]
		p.finished.connect(func() -> void: ended[0] = true)
		p.play(amb)
		var lines := []
		var raised := {}
		for i in 3000:
			if ended[0]:
				break
			p.advance(0.05)
			if p.subtitles.text != "" and not lines.has(p.subtitles.text):
				lines.append(p.subtitles.text)
			for id: String in ["maire", "jean_pierre", "gerard"]:
				var actor: Node = p.cast.actor(id)
				if actor != null and str(actor.get("gesture")).begins_with("lever"):
					raised[id] = true
		var msg := ""
		var result := "Pour : %d. Contre : %d. Abstentions : %d." % [vote["pour"], vote["contre"], vote["abstention"]]
		var ending := DataScript.line_text("conseil_adopte" if vote["adopte"] else "conseil_rejete")
		if not ended[0]:
			msg = "la cinématique doit se terminer (plan %s)" % p.step
		elif not lines.has(result):
			msg = "le doyen annonce « %s » (entendu : %s)" % [result, str(lines)]
		elif not lines.has(ending):
			msg = "la fin « %s »" % ending
		elif not raised.has("maire") or not raised.has("jean_pierre"):
			msg = "on voit les mains se lever (%s)" % str(raised.keys())
		elif vote["adopte"] and raised.has("gerard") == false:
			msg = "Gérard a voté pour : il lève la main"
		elif tree.root.get_viewport().get_camera_3d() != cam:
			msg = "à la fin, la caméra du jeu revient"
		world.queue_free()
		await tree.process_frame
		if msg != "":
			return ("adopté : " if vote["adopte"] else "rejeté : ") + msg
	return ""


## Le vote (projet posé sur la table) lance la séance chez tout le monde, avec les votes de chacun.
func test_le_vote_lance_la_seance() -> String:
	var cs: Node = DirectorScript.new()
	tree.root.add_child(cs)
	var council: Node = CouncilScript.new()
	tree.root.add_child(council)
	var r: Dictionary = council.hold_vote()
	var msg := ""
	if cs.playing != "conseil":
		msg = "la cinématique « conseil » est lancée (%s)" % cs.playing
	elif (cs.params.get("votes", {}) as Dictionary).size() != council.members.size():
		msg = "elle reçoit le vote de chaque conseiller"
	elif bool(cs.params["adopte"]) != bool(r["adopte"]) or cs.runs != 1:
		msg = "le résultat et le compte des cinématiques"
	council.free()
	cs.free()
	return msg
