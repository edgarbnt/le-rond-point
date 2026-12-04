extends RefCounted
## Les sensations (ticket #252) : courbes de Feel et de UiMotion, particules, secousse, gestes, et le retour de chaque
## geste sur les objets (docs/systemes/06-sensations.md).

const FeelScript := preload("res://scripts/core/feel.gd")
const Motion := preload("res://scripts/ui/ui_motion.gd")
const Rig := preload("res://scripts/player/camera_rig.gd")
const PM := preload("res://scripts/world/person_model.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout


# ---------------------------------------------------------------- Feel : courbes

func test_pop_monte_a_1_15_et_revient_a_1() -> String:
	var peak := 0.0
	for i in 41:
		var t := FeelScript.POP_TIME * i / 40.0
		var s: float = FeelScript.pop_scale(t)
		if s < 0.999:
			return "le pop ne rapetisse jamais (%.3f à %.3f s)" % [s, t]
		peak = maxf(peak, s)
	if not is_equal_approx(FeelScript.POP_TIME, 0.2):
		return "un pop dure 0,2 s"
	if absf(peak - 1.15) > 0.005:
		return "le pop monte à 1,15 (%.3f)" % peak
	var start: float = FeelScript.pop_scale(0.0)
	var end: float = FeelScript.pop_scale(FeelScript.POP_TIME)
	var early: float = FeelScript.pop_scale(0.03)
	if start != 1.0 or end != 1.0:
		return "le pop part de 1 et revient à 1 (%.3f, %.3f)" % [start, end]
	return "" if early > 1.08 else "le pop part vite (%.3f à 0,03 s)" % early


func test_ecrasement_tasse_puis_reprend_sa_forme() -> String:
	var hit: Vector3 = FeelScript.squash_scale(0.0)
	if not (hit.y < 0.85 and hit.x > 1.05 and hit.z > 1.05):
		return "au choc, tassé en hauteur et élargi (%s)" % hit
	var side: Vector3 = FeelScript.squash_scale(0.0, Vector3.RIGHT)
	if not (side.x < 0.85 and side.y > 1.05):
		return "écrasé le long de l'axe demandé (%s)" % side
	var stretched := false
	for i in 40:
		if FeelScript.squash_scale(FeelScript.SQUASH_TIME * i / 40.0).y > 1.01:
			stretched = true  # le rebond : un instant étiré
	var end: Vector3 = FeelScript.squash_scale(FeelScript.SQUASH_TIME)
	if not stretched:
		return "après le choc, un petit rebond étiré"
	return "" if end.is_equal_approx(Vector3.ONE) else "il reprend sa forme (%s)" % end


func test_pop_sur_un_noeud_revient_a_son_echelle() -> String:
	var n := Node3D.new()
	n.scale = Vector3.ONE * 2.0
	tree.root.add_child(n)
	FeelScript.pop(n)
	FeelScript.pop(n)  # deux de suite : pas de dérive
	# Le plus grand agrandissement, image par image : une seule mesure à 0,08 s tombait après le pop quand la
	# première image du lanceur est longue (tests lancés seuls, TESTS=test_feel).
	var during := 0.0
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		during = maxf(during, n.scale.x)
	var after := n.scale
	n.queue_free()
	if during <= 2.05:
		return "pendant le pop, le nœud grandit (%.3f)" % during
	return "" if after.is_equal_approx(Vector3.ONE * 2.0) else "après le pop, l'échelle de départ (%s)" % after


# ---------------------------------------------------------------- Feel : particules, secousse, micro-arrêt

func test_chaque_sorte_de_particules_a_sa_recette() -> String:
	for kind: String in ["poussiere", "papier", "encre", "etincelles", "coeurs", "feuilles"]:
		if not FeelScript.KINDS.has(kind):
			return "sorte prévue par le document de système absente : " + kind
	for kind: String in FeelScript.KINDS:
		var r: Dictionary = FeelScript.recipe(kind)
		if r.is_empty() or (r["couleurs"] as Array).is_empty():
			return "%s : pas de recette ou pas de couleurs" % kind
		var e: CPUParticles3D = FeelScript.make_emitter(kind)
		var ok := e.one_shot and e.amount > 0 and e.mesh != null and not e.local_coords
		e.free()
		if not ok:
			return "%s : émetteur mal réglé" % kind
	return ""


func test_une_gerbe_se_joue_avec_des_emetteurs_reutilises() -> String:
	var before := int(FeelScript.bursts.get("papier", 0))
	for i in FeelScript.POOL + 2:
		FeelScript.burst("papier", Vector3(i, 0, 0))
	var root: Node3D = FeelScript._effects
	var count := 0
	for c in root.get_children():
		if str(c.name).begins_with("papier_"):
			count += 1
	var played := int(FeelScript.bursts.get("papier", 0)) - before
	if played != FeelScript.POOL + 2:
		return "gerbes jouées : %d" % played
	if count != FeelScript.POOL:
		return "les émetteurs sont réutilisés (%d émetteurs de papier)" % count
	var last: Dictionary = FeelScript.last_burst
	return "" if last["kind"] == "papier" and (last["at"] as Vector3).is_equal_approx(Vector3(FeelScript.POOL + 1, 0, 0)) \
		else "la dernière gerbe : %s" % [last]


func test_secousse_desactivable() -> String:
	var rig: Node3D = Rig.new()
	tree.root.add_child(rig)
	var was: bool = FeelScript.shakes_enabled()
	FeelScript.set_shakes_enabled(false, false)
	FeelScript.shake(0.5)
	var off: float = rig.trauma
	FeelScript.set_shakes_enabled(true, false)
	FeelScript.shake(0.5)
	var on: float = rig.trauma
	FeelScript.set_shakes_enabled(was, false)
	rig.queue_free()
	if off != 0.0:
		return "secousses désactivées : la caméra ne bouge pas"
	return "" if is_equal_approx(on, 0.5) else "secousse reçue par la caméra : %.2f" % on


func test_la_secousse_s_eteint_et_reste_mesuree() -> String:
	if Rig.shake_offset(0.0, 1.3) != Vector3.ZERO:
		return "sans secousse, pas de décalage"
	var big := 0.0
	var small := 0.0
	for i in 60:
		var t := i * 0.013
		big = maxf(big, Vector2(Rig.shake_offset(1.0, t).x, Rig.shake_offset(1.0, t).y).length())
		small = maxf(small, Vector2(Rig.shake_offset(0.2, t).x, Rig.shake_offset(0.2, t).y).length())
	if big > 0.25 or big < 0.05:
		return "une grosse secousse se sent sans donner le mal de mer (%.3f m)" % big
	return "" if small < big * 0.1 else "une petite secousse reste discrète (%.3f m)" % small


func test_micro_arret_puis_le_temps_repart() -> String:
	var before := Engine.time_scale
	FeelScript.hitstop(0.05)
	var during := Engine.time_scale
	await tree.create_timer(0.15, true, false, true).timeout
	var after := Engine.time_scale
	if during >= before * 0.5:
		return "pendant le micro-arrêt, le temps ralentit (%.2f)" % during
	return "" if is_equal_approx(after, before) else "après le micro-arrêt, le temps repart (%.2f)" % after


# ---------------------------------------------------------------- UiMotion : courbes

func test_les_durees_de_l_interface() -> String:
	var expected := [Motion.ENTER_TIME, Motion.LEAVE_TIME, Motion.PULSE_TIME, Motion.COUNT_TIME]
	return "" if expected == [0.2, 0.15, 0.3, 0.6] else "durées entrer, sortir, pulse, compter : %s" % [expected]


func test_entrer_glisse_en_fondu_avec_un_leger_depassement() -> String:
	var start: Dictionary = Motion.enter_at(0.0)
	var end: Dictionary = Motion.enter_at(Motion.ENTER_TIME)
	if start["alpha"] != 0.0 or (start["offset"] as Vector2) != Motion.ENTER_SLIDE or start["scale"] >= 1.0:
		return "au départ : transparent, décalé, un peu petit (%s)" % [start]
	if end["alpha"] != 1.0 or (end["offset"] as Vector2) != Vector2.ZERO or not is_equal_approx(end["scale"], 1.0):
		return "à la fin : à sa place (%s)" % [end]
	var over := 0.0
	for i in 41:
		over = maxf(over, Motion.ease_out_back(i / 40.0))
	if over <= 1.0 or over > 1.06:
		return "un dépassement léger (%.3f)" % over
	var mid: Dictionary = Motion.enter_at(Motion.ENTER_TIME / 2.0)
	return "" if mid["alpha"] > 0.7 and (mid["offset"] as Vector2).y < Motion.ENTER_SLIDE.y * 0.3 \
		else "à mi-chemin, déjà presque là (sortie douce) : %s" % [mid]


func test_sortir_accelere() -> String:
	var early: Dictionary = Motion.leave_at(Motion.LEAVE_TIME * 0.3)
	var end: Dictionary = Motion.leave_at(Motion.LEAVE_TIME)
	if early["alpha"] < 0.9:
		return "une sortie part doucement (ease in) : %s" % [early]
	return "" if end["alpha"] == 0.0 and (end["offset"] as Vector2) == Motion.LEAVE_SLIDE else "à la fin, parti : %s" % [end]


func test_pulse_et_compter() -> String:
	if Motion.pulse_at(0.0) != 1.0 or Motion.pulse_at(Motion.PULSE_TIME) != 1.0:
		return "le pulse part de 1 et y revient"
	if absf(Motion.pulse_at(Motion.PULSE_TIME / 2.0) - Motion.PULSE_PEAK) > 0.001:
		return "au milieu du pulse, le plus gros (%.3f)" % Motion.pulse_at(Motion.PULSE_TIME / 2.0)
	var last := 120000.0
	for i in 31:
		var v: float = Motion.count_at(120000.0, 95000.0, Motion.COUNT_TIME * i / 30.0)
		if v > last + 0.001:
			return "un nombre qui descend ne remonte pas"
		last = v
	if Motion.count_at(120000.0, 95000.0, Motion.COUNT_TIME) != 95000.0:
		return "le nombre arrive sur la nouvelle valeur"
	var third: float = Motion.count_at(0.0, 100.0, Motion.COUNT_TIME / 3.0)
	return "" if third > 60.0 else "les chiffres défilent vite au début (%.1f au tiers)" % third


# ---------------------------------------------------------------- UiMotion : sur de vrais éléments

func test_un_element_entre_puis_sort_sans_apparition_seche() -> String:
	var c := Control.new()
	c.position = Vector2(100, 200)
	c.size = Vector2(50, 50)
	tree.root.add_child(c)
	Motion.enter(c)
	var alpha_start := c.modulate.a
	var pos_start := c.position
	await _wait(Motion.ENTER_TIME + 0.1)
	var msg := ""
	if alpha_start > 0.2 or pos_start.y <= 200.0:
		msg = "à l'entrée : transparent et sous sa place (%.2f, %s)" % [alpha_start, pos_start]
	elif c.modulate.a != 1.0 or c.position != Vector2(100, 200) or c.scale != Vector2.ONE:
		msg = "entré : à sa place (%.2f, %s, %s)" % [c.modulate.a, c.position, c.scale]
	if msg == "":
		Motion.leave(c)
		var still := c.visible
		await _wait(Motion.LEAVE_TIME + 0.1)
		if not still:
			msg = "une sortie ne cache pas d'un coup"
		elif c.visible or c.position != Vector2(100, 200):
			msg = "sorti : caché et remis à sa place pour la prochaine fois (%s)" % c.position
	c.queue_free()
	return msg


func test_une_bulle_s_efface_avant_de_disparaitre() -> String:
	var d: Node = Dialogue.current()
	var mine := d == null
	if mine:
		d = (load("res://scripts/ui/dialogue.gd") as GDScript).new()
		tree.root.add_child(d)
	var who := Node3D.new()
	tree.root.add_child(who)
	d.say_line_local(who, "remise_merci")
	var b: Control = d.bubble_of(who)
	var msg := ""
	if b == null:
		msg = "une bulle aurait dû apparaître"
	else:
		var a0 := b.modulate.a
		d.skip(who)
		await _wait(0.05)
		var leaving := is_instance_valid(b) and b.is_inside_tree()
		await _wait(Motion.LEAVE_TIME + 0.1)
		if a0 > 0.5:
			msg = "la bulle entre en fondu (%.2f)" % a0
		elif not leaving:
			msg = "la bulle s'efface au lieu de disparaître d'un coup"
		elif is_instance_valid(b):
			msg = "une fois effacée, la bulle est libérée"
	who.queue_free()
	if mine:
		d.queue_free()
	await tree.process_frame
	return msg


# ---------------------------------------------------------------- gestes et retours sur les objets

func test_un_geste_se_prepare_tient_et_revient() -> String:
	var d := 0.5
	if PM.gesture_weight(0.0, d) != 0.0 or PM.gesture_weight(d, d) != 0.0:
		return "un geste part de rien et revient à rien"
	if PM.gesture_weight(d * 0.45, d) != 1.0:
		return "au milieu, le geste est complet"
	for g: String in ["pencher", "tendre", "enfoncer", "lancer"]:
		if not PM.GESTURES.has(g):
			return "geste manquant : " + g
	return ""


func test_se_pencher_pour_poser() -> String:
	var m: Node3D = PM.new()
	tree.root.add_child(m)
	await tree.process_frame
	m.play_gesture("pencher")
	await _wait(0.2)
	var bend: float = m._body.rotation.x
	await _wait(0.5)
	var after: float = m._body.rotation.x
	var pos: Vector3 = m._body.position
	m.queue_free()
	if bend < 0.25:
		return "le buste se penche (%.2f rad)" % bend
	return "" if after < 0.1 and absf(pos.z) < 0.001 else "puis se redresse (%.2f rad, %s)" % [after, pos]


func test_chaque_geste_sur_un_objet_a_son_retour() -> String:
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "a", "type": "chemise", "famille": "rose", "position": [0, 0.02, 0]}))
	props.add_child(PropsScript.make_prop({"id": "b", "type": "chemise", "famille": "vert", "position": [0.4, 0.02, 0]}))
	props.pick(7, "a")
	props.pick(7, "b")
	props.drop(7)
	props.topple(7, Vector2(1, 0))
	var events := []
	for e: Array in props.feel_events:
		events.append(e[0])
	var dust := int(FeelScript.bursts.get("poussiere", 0))
	await _wait(0.3)  # la poussière, quand l'objet touche
	var dust_after := int(FeelScript.bursts.get("poussiere", 0))
	props.queue_free()
	if events != ["prendre", "prendre", "poser", "eparpiller"]:
		return "retours joués : %s" % [events]
	return "" if dust_after > dust else "poser soulève un peu de poussière"
