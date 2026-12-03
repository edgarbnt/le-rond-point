extends RefCounted
## L'inauguration mise en scène (ticket #291) : la foule selon l'avis de chacun (les opposants boudent au fond),
## les rôles de la partie, le discours, le ruban coupé sous les confettis, la première voiture qui fait le tour ;
## jouée jusqu'au bout, puis le bilan.

const BuildScript := preload("res://scripts/cinematic/inauguration_cutscene.gd")
const DataScript := preload("res://scripts/cinematic/cutscene_data.gd")
const PlayerScript := preload("res://scripts/cinematic/cutscene_player.gd")
const DirectorScript := preload("res://scripts/cinematic/cutscenes.gd")
const SiteScript := preload("res://scripts/world/chantier.gd")
const AmbianceScript := preload("res://scripts/world/ambiance.gd")

const MIXED := {"avis": {"monique": "pour", "sylvie": "pour", "kevin": "neutre", "jean_pierre": "contre",
	"bernard": "contre"}, "roles": ["maire", "adjoint", "secretaire", "agent"]}
const ALL_FOR := {"avis": {"jean_pierre": "pour"}, "roles": ["maire"]}

var tree: SceneTree


func _ids(data: Dictionary) -> Array:
	return (data["acteurs"] as Array).map(func(a: Dictionary) -> String: return str(a["id"]))


func test_elle_se_lit_sans_erreur() -> String:
	for params: Dictionary in [MIXED, ALL_FOR]:
		var data := BuildScript.build(params)
		var errors: Array[String] = DataScript.validate(data)
		if not errors.is_empty():
			return "; ".join(errors)
		if JSON.stringify(data["plans"]).contains("\"@"):
			return "un groupe « @… » n'a pas été remplacé"
	return ""


## Tout le village est là : les pour et les indécis dans la foule, tournés vers le ruban ; les contre au fond, fâchés,
## avec leur plan ; sans opposant, pas de plan des boudeurs.
func test_la_foule_suit_l_avis_de_chacun() -> String:
	var data := BuildScript.build(MIXED)
	var ids := _ids(data)
	for h: Dictionary in Residents.all():
		if not ids.has(str(h["id"])):
			return "%s n'est pas venu" % h["id"]
	for a: Dictionary in data["acteurs"]:
		var at := CutsceneData.vec(a["position"])
		if str(a["id"]) in ["jean_pierre", "bernard"]:
			if at.z < 9.5 or str(a.get("expression", "")) != "enerve":
				return "%s boude au fond (z %.1f, %s)" % [a["id"], at.z, a.get("expression", "")]
		elif str(a["id"]) == "monique" and absf(at.x - 7.0) < 1.5:
			return "la foule laisse la route libre pour la première voiture (Monique en x %.1f)" % at.x
	var shots: Array = (data["plans"] as Array).map(func(s: Dictionary) -> String: return str(s["id"]))
	if not shots.has("boudeurs"):
		return "le plan des boudeurs"
	var calm: Array = (BuildScript.build(ALL_FOR)["plans"] as Array).map(func(s: Dictionary) -> String: return str(s["id"]))
	return "" if not calm.has("boudeurs") else "personne ne boude : pas de plan des boudeurs"


## Seuls les rôles de la partie sont là (le maire toujours), et rien ne vise un rôle absent.
func test_les_roles_de_la_partie() -> String:
	var data := BuildScript.build(ALL_FOR)
	var ids := _ids(data)
	if not ids.has("maire") or ids.has("adjoint") or ids.has("agent"):
		return "en solo maire : %s" % str(ids)
	var errors: Array[String] = DataScript.validate(data)
	return "" if errors.is_empty() else "; ".join(errors)


## Jouée jusqu'au bout (une quarantaine de secondes) : le ruban tendu puis coupé, le discours, des confettis, la
## première voiture qui fait le tour ; puis la caméra du jeu et le vrai carrefour reviennent.
func test_elle_se_joue_jusqu_au_bout() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var amb: Node = AmbianceScript.new()
	world.add_child(amb)
	var site: Node3D = SiteScript.new()
	world.add_child(site)
	site.phase = site.phases.size()
	site.inaugurated = true
	var p: Node3D = PlayerScript.new()
	world.add_child(p)
	p.load_cutscene(BuildScript.build(MIXED))
	p.set_process(false)
	var ended := [false]
	p.finished.connect(func() -> void: ended[0] = true)
	var length: float = p.total_length()
	p.play(amb)
	var lines := []
	var ribbon := false
	var cut := false
	var confetti := false
	var car_moved := 0.0
	var car: Node3D = p.cast.actor("premiere")
	var car_start := car.position
	for i in 2000:
		if ended[0]:
			break
		p.advance(0.05)
		if p.subtitles.text != "" and not lines.has(p.subtitles.text):
			lines.append(p.subtitles.text)
		if bool(site.view.get("ruban", false)):
			ribbon = true
		elif ribbon:
			cut = true
		confetti = confetti or p.get_node_or_null("Confettis") != null
		if is_instance_valid(car):
			car_moved = maxf(car_moved, car.position.distance_to(car_start))
	var msg := ""
	if length < 30.0 or length > 50.0:
		msg = "une quarantaine de secondes (%.1f s)" % length
	elif not ended[0]:
		msg = "elle se termine (plan %s)" % p.step
	elif not ribbon or not cut:
		msg = "le ruban tendu, puis coupé"
	elif not lines.has(DataScript.line_text("inauguration_discours")):
		msg = "le discours du maire (%s)" % str(lines)
	elif not lines.has(DataScript.line_text("inauguration_boudeur")):
		msg = "un opposant bougonne"
	elif not confetti:
		msg = "des confettis"
	elif car_moved < 8.0:
		msg = "la première voiture fait le tour (%.1f m)" % car_moved
	elif not site.view.is_empty() or tree.root.get_viewport().get_camera_3d() != cam:
		msg = "à la fin, le vrai carrefour et la caméra du jeu"
	world.queue_free()
	await tree.process_frame
	return msg


## Le ruban coupé lance la scène chez tout le monde ; le bilan attend qu'elle soit finie.
func test_le_ruban_lance_la_scene_puis_le_bilan() -> String:
	var cs: Node = DirectorScript.new()
	tree.root.add_child(cs)
	var site: Node3D = SiteScript.new()
	tree.root.add_child(site)
	site.phase = site.phases.size()
	site.cut_ribbon(1)
	var msg := ""
	if cs.playing != "inauguration" or not (cs.params as Dictionary).has("avis"):
		msg = "la scène « inauguration » est lancée avec l'avis des habitants (%s)" % cs.playing
	elif site.report != "":
		msg = "le bilan attend la fin de la scène"
	else:
		cs.end()
		site._process(0.0)
		if site.report == "":
			msg = "puis le bilan"
	site.free()
	cs.free()
	return msg
