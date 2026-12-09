extends RefCounted
## Les petites scènes (ticket #332, docs/systemes/12-personnages-vivants.md) : ce que vit le joueur. Une scène dure
## de 1,5 à 3 s ; l'objet est dans une main à chaque image (ou dans la fente de la boîte) ; elle se déroule pareil
## chez deux joueurs ; interrompue, elle a sa suite drôle ; finie, elle rend les corps.

const Scene := preload("res://scripts/world/little_scene.gd")
const Engine3 := preload("res://scripts/world/little_scenes.gd")

const DT := 1.0 / 30.0

var tree: SceneTree


class Stage:
	var root: Node3D
	var engine: LittleScenes
	var giver: PersonModel
	var npc: PersonModel


## Un joueur et un habitant face à face, à 0,9 m (la portée d'une remise).
func _stage() -> Stage:
	var s := Stage.new()
	s.root = Node3D.new()
	tree.root.add_child(s.root)
	s.engine = Engine3.new()
	s.root.add_child(s.engine)
	s.engine.set_process(false)  # (le test avance la scène lui-même, image par image)
	s.giver = PersonModel.new()
	s.root.add_child(s.giver)
	s.npc = PersonModel.new()
	s.root.add_child(s.npc)
	s.giver.global_position = Vector3(0, 0, 0)
	s.npc.global_position = Vector3(0, 0, -0.9)
	s.giver.rotation.y = PI  # (il regarde vers -z, vers l'habitant)
	return s


func _free(s: Stage) -> void:
	Schedules.held.clear()
	s.root.free()


## Avance d'une image : la scène pose les corps, les corps s'animent.
func _frame(s: Stage, run: Dictionary) -> void:
	if s.engine.runs.has(run):
		s.engine._step(run, DT)
	await tree.process_frame


func _hands(models: Array) -> Array:
	var out := []
	for m: PersonModel in models:
		var r := m.right_hand().origin
		var l := m.left_hand().origin
		out.append_array([r, l, (r + l) * 0.5])
	return out


static func _nearest(at: Vector3, spots: Array) -> float:
	var best := INF
	for p: Vector3 in spots:
		best = minf(best, at.distance_to(p))
	return best


## Un geste qui compte prend son temps, sans traîner : chaque scène dure de 1,5 à 3 s.
func test_chaque_scene_dure_de_1_5_a_3_secondes() -> String:
	var ids := Scene.all_ids()
	if ids.size() < 3:
		return "seulement %d scène(s) dans data/scenes/ (au moins 3 attendues)" % ids.size()
	for id: String in ids:
		var sc := Scene.load_scene(id)
		if sc == null:
			return "scène illisible : " + id
		if sc.total < 1.5 or sc.total > 3.0:
			return "« %s » dure %.2f s" % [id, sc.total]
		for step: Dictionary in sc.steps:
			for role: String in (step.get("poses", {}) as Dictionary):
				if sc.pose_named(str(step["poses"][role])).is_empty():
					return "« %s », étape %s : pose « %s » inconnue" % [id, step["nom"], step["poses"][role]]
	return ""


## On donne le projet : à chaque image, la feuille est dans une main (ou entre deux mains qui se touchent), jamais
## téléportée ; elle finit dans celles de l'habitant.
func test_le_document_passe_de_main_en_main() -> String:
	var s := _stage()
	await tree.process_frame
	var run := s.engine.play("donner", {"donneur": s.giver, "receveur": s.npc}, {"kind": "chemise"})
	if run.is_empty():
		_free(s)
		return "la scène « donner » ne part pas"
	var obj: Node3D = run["object"]
	var msg := ""
	var last := obj.global_position
	var frames := 0
	var reached := false
	while s.engine.runs.has(run) and frames < 200:
		await _frame(s, run)
		frames += 1
		if not s.engine.runs.has(run):
			break
		var at := obj.global_position
		var d := _nearest(at, _hands([s.giver, s.npc]))
		if msg == "" and d > 0.2:
			msg = "à %.2f s, la feuille est à %.2f m de toute main" % [float(run["t"]), d]
		if msg == "" and at.distance_to(last) > 0.25:
			msg = "à %.2f s, la feuille saute de %.2f m d'un coup" % [float(run["t"]), at.distance_to(last)]
		if _nearest(at, _hands([s.npc])) < 0.12 and float(run["t"]) > 0.9:
			reached = true
		last = at
	if msg == "" and not reached:
		msg = "la feuille n'arrive jamais dans les mains de l'habitant"
	if msg == "" and s.engine.history.back() != ["donner", "jouee"]:
		msg = "la scène finit autrement : %s" % [s.engine.history.back()]
	_free(s)
	return msg


## En coop, chacun joue la scène chez lui : à la même heure de scène, mêmes étapes, mêmes poses, même place de la
## feuille, même si les ordinateurs n'ont pas le même nombre d'images par seconde.
func test_meme_deroule_chez_deux_joueurs() -> String:
	for id: String in Scene.all_ids():
		var a := Scene.load_scene(id)
		var b := Scene.load_scene(id)
		var names_a := _replay(a, 1.0 / 60.0)  # 60 images par seconde chez l'un…
		var names_b := _replay(b, 1.0 / 24.0)  # … 24 chez l'autre
		if names_a != names_b:
			return "« %s » : étapes %s chez l'un, %s chez l'autre" % [id, names_a, names_b]
		for t: float in [0.1, 0.5, 0.95, 1.4]:
			for role: String in a.roles():
				if str(a.pose_at(role, t)) != str(b.pose_at(role, t)):
					return "« %s » : la pose de %s diffère à %.2f s" % [id, role, t]
			if str(a.holder_at(t)) != str(b.holder_at(t)):
				return "« %s » : l'objet n'est pas au même endroit à %.2f s" % [id, t]
	return ""


static func _replay(sc: LittleScene, dt: float) -> Array:
	var names := []
	var t := -0.0001
	while t <= sc.total:
		for st: Dictionary in sc.events_between(t, t + dt):
			names.append(st["nom"])
		t += dt
	return names


## Le joueur s'en va pendant qu'il tend le projet : la feuille tombe, l'habitant se penche, la ramasse en râlant
## (visage méfiant) et la range. Rien ne bloque le joueur.
func test_partir_fait_tomber_le_projet() -> String:
	var s := _stage()
	await tree.process_frame
	var run := s.engine.play("donner", {"donneur": s.giver, "receveur": s.npc}, {"kind": "chemise"})
	var obj: Node3D = run["object"]
	var on_ground := false
	var bent := false
	var picked := false
	var frames := 0
	while s.engine.runs.has(run) and frames < 200:
		if float(run["t"]) > 0.3:
			s.giver.global_position.z += 0.2  # il recule, vite
		await _frame(s, run)
		frames += 1
		if not s.engine.runs.has(run):
			break
		if obj.global_position.y < 0.08:
			on_ground = true
		if s.npc.gesture == "pencher":
			bent = true
		if on_ground and bent and _nearest(obj.global_position, _hands([s.npc])) < 0.1:
			picked = true
	var msg := ""
	if s.engine.history.back() != ["donner", "interrompue:tombe"]:
		msg = "la scène finit ainsi : %s (la feuille devait tomber)" % [s.engine.history.back()]
	elif not on_ground:
		msg = "la feuille ne touche jamais le sol"
	elif not bent:
		msg = "l'habitant ne se penche pas pour la ramasser"
	elif not picked:
		msg = "l'habitant ne la reprend pas en main"
	elif s.npc.reactions.event == "" and s.npc.expression != "mefiant":
		msg = "l'habitant ramasse sans râler (visage : %s)" % s.npc.expression
	_free(s)
	return msg


## Une boîte aux lettres : la feuille va de la main à la fente, puis dedans ; si l'on part au moment de pousser, la
## boîte l'avale toute seule (et en saute).
func test_la_boite_avale_la_feuille() -> String:
	var msg := ""
	for leave: bool in [false, true]:
		var s := _stage()
		var box := Node3D.new()
		s.root.add_child(box)
		box.global_position = Vector3(0, 0, -0.6)
		await tree.process_frame
		var slot := box.global_transform * Props.MAILBOX_SLOT
		var places := {"fente": Transform3D(Basis.IDENTITY, slot), "dedans": Transform3D(Basis.IDENTITY, slot + Vector3(0, -0.03, -0.14))}
		var run := s.engine.play("glisser", {"posteur": s.giver}, {"kind": "chemise"}, places, {"boite": box})
		var obj: Node3D = run["object"]
		var frames := 0
		var last_inside := INF
		while s.engine.runs.has(run) and frames < 200:
			if leave and float(run["t"]) > 0.2:
				s.giver.global_position.z += 0.25
			await _frame(s, run)
			frames += 1
			if not s.engine.runs.has(run):
				break
			var spots := _hands([s.giver])
			spots.append_array([places["fente"].origin, places["dedans"].origin])
			var d := _nearest(obj.global_position, spots)
			var inside := obj.global_position.distance_to(places["dedans"].origin)
			if run["exit"] == "avale":  # aspirée : elle file droit dans la boîte
				if msg == "" and inside > last_inside + 0.001:
					msg = "(en partant) la feuille s'éloigne de la boîte au lieu d'y entrer"
				last_inside = inside
			elif msg == "" and d > 0.2 and obj.scale.x > 0.05:
				msg = "%sà %.2f s, la feuille flotte à %.2f m de la main et de la fente" % [
					"(en partant) " if leave else "", float(run["t"]), d]
		var want := "interrompue:avale" if leave else "jouee"
		if msg == "" and s.engine.history.back() != ["glisser", want]:
			msg = "glisser %s finit ainsi : %s" % ["en partant" if leave else "", s.engine.history.back()]
		_free(s)
		if msg != "":
			return msg
	return ""


## Le tampon : le coup part tout de suite (le jeu reste immédiat), puis on appuie, on regarde, on souffle ; on peut
## marcher pendant, et à la fin le corps est rendu (aucune pose qui reste coincée).
func test_le_tampon_puis_le_corps_est_rendu() -> String:
	var s := _stage()
	s.giver.hold = 1
	await tree.process_frame
	for i in 10:
		await tree.process_frame
	var rest := s.giver.arms[0].rotation
	s.giver.stamp_gesture()
	var run := s.engine.play("tamponner", {"tamponneur": s.giver})
	await _frame(s, run)
	var msg := ""
	if s.giver.stamp_time <= 0.0:
		msg = "le coup de tampon ne part pas tout de suite"
	var bowed := false
	var frames := 0
	while s.engine.runs.has(run) and frames < 200:
		await _frame(s, run)
		frames += 1
		if s.giver.scene_weight > 0.9 and s.giver.scene_pose.has("tete"):
			bowed = true
	if msg == "" and not bowed:
		msg = "on ne regarde jamais la marque"
	if msg == "" and absf(float(frames) * DT - Scene.load_scene("tamponner").total) > 0.1:
		msg = "la scène dure %.2f s" % (frames * DT)
	for i in 20:
		await tree.process_frame
	if msg == "" and (s.giver.scene_weight != 0.0 or s.giver.arms[0].rotation.distance_to(rest) > 0.05):
		msg = "après la scène, le bras reste à %s (repos : %s)" % [s.giver.arms[0].rotation, rest]
	_free(s)
	return msg
