extends RefCounted
## Les cinématiques (tickets #77, #262) : les fichiers de data/cinematiques/ se lisent sans erreur, le lecteur respecte
## les durées et joue tout, on passe seul ou à deux (quand tous les joueurs l'ont demandé).

const PlayerScript := preload("res://scripts/cinematic/cutscene_player.gd")
const DataScript := preload("res://scripts/cinematic/cutscene_data.gd")
const DirectorScript := preload("res://scripts/cinematic/cutscenes.gd")
const AmbianceScript := preload("res://scripts/world/ambiance.gd")
const SoundsScript := preload("res://scripts/core/sounds.gd")

## Une petite cinématique : deux plans fixes, une réplique, une reprise, un dernier plan.
const SMALL := {
	"id": "essai",
	"acteurs": [{"id": "auto", "type": "voiture", "couleur": "2d55a5", "position": [0, 0, 0], "cap": "-z"},
		{"id": "maire", "type": "personne", "role": "maire", "dans": "auto", "place": 0}],
	"plans": [
		{"id": "un", "duree": 1.0, "camera": {"position": [0, 3, 6], "vise": [0, 0, 0]},
			"evenements": [{"t": 0.0, "acteur": "auto", "avancer": 2.0, "duree": 1.0}]},
		{"id": "deux", "duree": 0.5, "camera": {"position": {"acteur": "auto", "decalage": [2, 1, 0]}, "vise": [0, 0, 0]},
			"evenements": [{"t": 0.1, "replique": "voiture_1", "acteur": "maire"}]},
		{"id": "trois", "duree": 1.5, "reprise": true, "camera": {"position": [0, 3, 6], "vise": [0, 0, 0]},
			"evenements": [{"t": 0.0, "carton": "ellipse", "texte": "Plus tard…", "duree": 1.0}]}
	]
}

var tree: SceneTree


func _player(source: Variant) -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var amb: Node = AmbianceScript.new()
	world.add_child(amb)
	var p: Node3D = PlayerScript.new()
	world.add_child(p)
	p.load_cutscene(source)
	p.set_process(false)  # le test avance le temps lui-même
	return {"world": world, "cam": cam, "amb": amb, "player": p}


func _free(s: Dictionary) -> void:
	Input.action_release("skip_cutscene")
	s["world"].queue_free()
	await tree.process_frame


func test_chaque_cinematique_se_lit_sans_erreur() -> String:
	var ids: Array[String] = DataScript.all_ids()
	if not ids.has("ouverture"):
		return "data/cinematiques/ouverture.json manque"
	for id in ids:
		var errors: Array[String] = DataScript.validate(DataScript.read(id))
		if not errors.is_empty():
			return "%s : %s" % [id, "; ".join(errors)]
	return ""


func test_le_validateur_voit_les_erreurs() -> String:
	var bad := SMALL.duplicate(true)
	bad["plans"][0]["evenements"].append({"t": 0.2, "son": "trompette_inexistante"})
	bad["plans"][1]["evenements"].append({"t": 0.2, "acteur": "fantome", "visible": false})
	bad["plans"][1]["evenements"].append({"t": 0.3, "replique": "replique_inexistante", "acteur": "maire"})
	var errors: Array[String] = DataScript.validate(bad)
	for want: String in ["trompette_inexistante", "fantome", "replique_inexistante"]:
		if not errors.any(func(e: String) -> bool: return e.contains(want)):
			return "erreur non vue : " + want
	return ""


func test_tous_les_sons_nommes_existent() -> String:
	for n: String in SoundsScript.NAMES:
		if SoundsScript.named(n) == null:
			return "son absent : " + n
	return ""


func test_le_lecteur_respecte_les_durees() -> String:
	var s := _player(SMALL)
	var p: Node3D = s["player"]
	var line_time: float = DataScript.reading_time(DataScript.line_text("voiture_1"))
	var shots: Array = p.timeline["shots"]
	var msg := ""
	if not is_equal_approx(float(shots[1]["start"]), 1.0):
		msg = "le deuxième plan commence à 1 s (%.2f)" % shots[1]["start"]
	elif not is_equal_approx(float(shots[1]["length"]), 0.1 + line_time + DataScript.AFTER):
		msg = "un plan dure au moins jusqu'à la fin de sa réplique (%.2f)" % shots[1]["length"]
	p.play(s["amb"])
	var changed_at := -1.0
	var car: Node3D = p.cast.actor("auto")
	var moved_half := 0.0
	while msg == "" and p.t < 3.0 and not p.done:
		p.advance(0.05)
		if is_equal_approx(p.t, 0.5):
			moved_half = car.position.z
		if changed_at < 0.0 and p.step == "deux":
			changed_at = p.t
	if msg == "" and absf(changed_at - 1.0) > 0.051:
		msg = "le plan « deux » arrive à 1 s (%.2f)" % changed_at
	elif msg == "" and absf(moved_half - (-1.0)) > 0.05:
		msg = "à mi-chemin, la voiture a avancé d'un mètre (%.2f)" % moved_half
	elif msg == "" and not is_equal_approx(car.position.z, -2.0):
		msg = "« avancer : 2 » la fait avancer de 2 m vers son avant (%.2f)" % car.position.z
	await _free(s)
	return msg


func test_l_ouverture_se_joue_jusqu_au_bout_et_rend_la_main() -> String:
	var s := _player("ouverture")
	var p: Node3D = s["player"]
	var fog_before: float = s["amb"].environment.fog_density
	var ended := [false]
	p.finished.connect(func() -> void: ended[0] = true)
	p.play(s["amb"])
	var msg := ""
	var lines := {}
	var bars_seen := false
	var fog_seen := false
	for i in 4000:
		if ended[0]:
			break
		p.advance(0.05)
		if tree.root.get_viewport().get_camera_3d() != p.camera and not ended[0] and p.step != "rendu":
			msg = "pendant la cinématique, sa caméra filme (plan %s)" % p.step
			break
		if p.subtitles.text != "":
			lines[p.subtitles.text] = p.subtitles.speaker
		bars_seen = bars_seen or p.bars.shown
		fog_seen = fog_seen or s["amb"].environment.fog_density > fog_before + 0.002
	if msg == "" and not ended[0]:
		msg = "la cinématique doit se terminer (dernier plan : %s)" % p.step
	elif msg == "" and lines.size() != 7:
		msg = "les sept répliques de la voiture sont dites en sous-titres (%d)" % lines.size()
	elif msg == "" and lines.values().has(""):
		msg = "chaque sous-titre dit qui parle"
	elif msg == "" and not bars_seen:
		msg = "des bandes noires pendant la cinématique"
	elif msg == "" and fog_seen:
		msg = "pas de brume ajoutée : elle délavait l'image (film du joueur virtuel, ticket #269)"
	elif msg == "" and tree.root.get_viewport().get_camera_3d() != s["cam"]:
		msg = "à la fin, la caméra du jeu revient"
	elif msg == "" and not is_equal_approx(s["amb"].environment.fog_density, fog_before):
		msg = "à la fin, le brouillard se lève"
	await _free(s)
	return msg


func test_on_peut_la_passer_seul() -> String:
	var s := _player(SMALL)
	var p: Node3D = s["player"]
	p.play(s["amb"])
	p.advance(0.2)
	Input.action_press("skip_cutscene")
	p._skip_input(0.6)
	var early: bool = p._dip >= 0.0
	p._skip_input(0.6)
	Input.action_release("skip_cutscene")
	var msg := ""
	if early:
		msg = "il faut maintenir 1 s"
	elif p._dip < 0.0:
		msg = "maintenir Échap 1 s passe la cinématique"
	else:
		for i in 20:
			p.advance(0.05)
		if p.step != "trois":
			msg = "on passe à la reprise suivante (le carton), pas plus loin (%s)" % p.step
	await _free(s)
	return msg


func test_la_premiere_fois_on_ne_passe_pas_avant_le_carton() -> String:
	var s := _player(SMALL)
	var p: Node3D = s["player"]
	p.first_time = true
	p.play(s["amb"])
	p.advance(0.2)
	Input.action_press("skip_cutscene")
	for i in 4:
		p._skip_input(0.5)
	var msg := ""
	if p._dip >= 0.0:
		msg = "la première fois, l'histoire ne se passe pas avant le carton"
	elif p.prompt.message == "":
		msg = "l'invite dit pourquoi on ne peut pas passer"
	Input.action_release("skip_cutscene")
	await _free(s)
	return msg


func test_a_deux_on_passe_quand_tout_le_monde_a_maintenu() -> String:
	var s := _player(SMALL)
	var p: Node3D = s["player"]
	var director: Node = DirectorScript.new()
	s["world"].add_child(director)
	director.participants_override = [1, 2]
	director.start("essai")
	p.director = director
	p.play(s["amb"])
	p.advance(0.2)
	Input.action_press("skip_cutscene")
	p._skip_input(1.1)  # ce joueur (1) a maintenu
	Input.action_release("skip_cutscene")
	for i in 3:
		await tree.process_frame
	var msg := ""
	if not director.has_voted(1):
		msg = "le vote du joueur arrive à l'hôte"
	elif p._dip >= 0.0:
		msg = "un seul joueur sur deux : on ne passe pas"
	elif p._dots().size() != 2 or not p._dots()[0]["voted"] or p._dots()[1]["voted"]:
		msg = "une pastille par joueur, pleine pour celui qui veut passer"
	if msg == "":
		director.host_vote(2)  # l'autre joueur maintient à son tour
		for i in 3:
			await tree.process_frame
		if p._dip < 0.0:
			msg = "les deux ont maintenu : on passe"
		elif not director.votes.is_empty():
			msg = "après un passage, les votes repartent de zéro"
	await _free(s)
	return msg


func test_everyone_voted() -> String:
	if DirectorScript.everyone_voted([1], [1, 2]):
		return "un sur deux ne suffit pas"
	if not DirectorScript.everyone_voted([2, 1], [1, 2]):
		return "deux sur deux suffisent"
	if DirectorScript.everyone_voted([], []):
		return "personne : on ne passe pas"
	return ""


## Dans la cinématique, la bouche de qui parle suit les syllabes de sa réplique (#369) ; elle se tait ensuite.
func test_la_bouche_suit_la_replique() -> String:
	var s := _player(SMALL)
	var p: Node3D = s["player"]
	p.play(s["amb"])
	await tree.process_frame  # (le modèle de la fabrique se pose à l'image suivante)
	var maire := Lips.model_of(p.cast.actor("maire"))
	var opened := 0
	var closed_during := 0
	var msg := ""
	while p.t < 30.0 and not p.done:
		p.advance(1.0 / 30.0)
		if maire == null or maire.rig == null:
			msg = "le maire de la cinématique a son modèle de la fabrique"
			break
		if p.subtitles.text != "":
			if maire.rig.mouth_open:
				opened += 1
			else:
				closed_during += 1
	if msg == "" and (opened < 3 or closed_during < 3):
		msg = "pendant la réplique, la bouche s'ouvre et se ferme (%d / %d)" % [opened, closed_during]
	elif msg == "" and maire.rig.mouth_open:
		msg = "après la réplique, la bouche est fermée"
	await _free(s)
	return msg
