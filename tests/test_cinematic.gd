extends RefCounted
## La cinématique d'ouverture (ticket #77).

const CineScript := preload("res://scripts/world/cinematic.gd")
const AmbianceScript := preload("res://scripts/world/ambiance.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var amb: Node = AmbianceScript.new()
	world.add_child(amb)
	var cine: Node3D = CineScript.new()
	cine.time_scale = 0.01
	world.add_child(cine)
	return {"world": world, "cam": cam, "amb": amb, "cine": cine}


func test_la_cinematique_se_termine_et_rend_la_main() -> String:
	var s := _scene()
	var cine: Node3D = s["cine"]
	var fog_before: float = s["amb"].environment.fog_density
	var ended := [false]
	cine.finished.connect(func() -> void: ended[0] = true)
	cine.play(s["amb"])
	var msg := ""
	if tree.root.get_viewport().get_camera_3d() != cine.camera:
		msg = "pendant la cinématique, sa caméra filme"
	elif s["amb"].environment.fog_density <= fog_before:
		msg = "lundi 2 février, 7h52 : du brouillard"
	for i in 120:
		if ended[0]:
			break
		await tree.process_frame
	if msg == "" and not ended[0]:
		msg = "la cinématique doit se terminer (dernière étape : %s)" % cine.step
	elif msg == "" and cine.line_index != CineScript.LINES.size() - 1:
		msg = "toutes les répliques sont dites (%d)" % cine.line_index
	elif msg == "" and tree.root.get_viewport().get_camera_3d() != s["cam"]:
		msg = "à la fin, la caméra du jeu revient"
	elif msg == "" and not is_equal_approx(s["amb"].environment.fog_density, fog_before):
		msg = "à la fin, le brouillard se lève"
	for i in 5:
		await tree.process_frame
	s["world"].queue_free()
	await tree.process_frame
	return msg


func test_on_peut_la_passer() -> String:
	var s := _scene()
	var cine: Node3D = s["cine"]
	cine.time_scale = 1.0
	var ended := [false]
	cine.finished.connect(func() -> void: ended[0] = true)
	cine.play(s["amb"])
	Input.action_press("interact")
	await tree.create_timer(CineScript.SKIP_HOLD + 0.3).timeout
	Input.action_release("interact")
	var ok: bool = ended[0]
	for i in 5:
		await tree.process_frame
	s["world"].queue_free()
	await tree.process_frame
	return "" if ok else "maintenir la touche d'action passe la cinématique"


func test_les_repliques_existent_et_la_regle_est_sourcee() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues.json"))
	for id: String in CineScript.LINES:
		if not d["repliques"].has(id):
			return "réplique absente : " + id
	var rule: Dictionary = TruthCard.all_rules().get("ineligibilite-agents", {})
	return "" if TruthCard.displayable(rule) else "la règle ineligibilite-agents doit être affichable (sourcée)"
