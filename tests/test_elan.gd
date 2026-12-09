extends RefCounted
## Le mouvement avec élan (ticket #296, docs/systemes/12-personnages-vivants.md) : ce que voit le joueur.
## Le corps est mené image par image à 60 i/s (son _process appelé à la main), pour des mesures reproductibles.

const PM := preload("res://scripts/world/person_model.gd")
const Motion := preload("res://scripts/world/body_motion.gd")
const DT := 1.0 / 60.0
const FEET_TOLERANCE := 0.03  ## (m) un pied « au sol »
const MIN_GAP := 0.04  ## (m) écart minimal entre le membre droit et le gauche (sinon : ils se croisent)

var tree: SceneTree


func _model(gait_name := "normale") -> PersonModel:
	var m: PersonModel = PM.new()
	m.apply_role("agent")
	tree.root.add_child(m)
	m.set_process(false)  # mené à la main
	m.gait = Motion.gait(gait_name)
	return m


## Fait vivre le corps `seconds` secondes : il avance de `speed` m/s vers `heading` (rad), en tournant de `turn` rad/s.
func _live(m: PersonModel, seconds: float, speed: float, turn := 0.0, phase := [0.0]) -> void:
	for i in int(seconds / DT):
		m.rotation.y += turn * DT
		var fwd := m.global_transform.basis.z
		m.global_position += fwd * speed * DT
		phase[0] += speed * DT * 3.4
		m.animate_walk(phase[0], clampf(speed / 2.0, 0.0, 1.0))
		m._process(DT)


## Un point du pivot, dans le repère du personnage.
func _local(m: PersonModel, n: Node3D, p: Vector3) -> Vector3:
	return m.global_transform.affine_inverse() * (n.global_transform * p)


func _foot(m: PersonModel, i: int) -> Vector3:
	return _local(m, m.knees[i], Vector3(0, -(PersonDetails.HIP + m.knees[i].position.y), 0))


func _hand(m: PersonModel, i: int) -> Vector3:
	return _local(m, m.elbows[i], Vector3(0, -0.15 * PersonDetails.ARMS - 0.05, 0))


## Les membres droits (arms[0], legs[0]) restent du côté droit (-X), les gauches du côté gauche.
func _crossed(m: PersonModel, what: String) -> String:
	var fr := _foot(m, 0)
	var fl := _foot(m, 1)
	if fl.x - fr.x < MIN_GAP:
		return "%s : les pieds se croisent (droit x = %.2f, gauche x = %.2f)" % [what, fr.x, fl.x]
	var hr := _hand(m, 0)
	var hl := _hand(m, 1)
	if hl.x - hr.x < MIN_GAP:
		return "%s : les mains se croisent (droite x = %.2f, gauche x = %.2f)" % [what, hr.x, hl.x]
	return ""


## Chaque démarche, après une marche et un arrêt : les deux pieds reposent sur le sol (aucun ne flotte ni ne s'enfonce).
func test_a_l_arret_les_pieds_touchent_le_sol() -> String:
	var msg := ""
	for g: String in Motion.data()["demarches"]:
		var m := _model(g)
		_live(m, 1.0, 0.0)
		_live(m, 1.5, 3.0)
		_live(m, 2.0, 0.0)
		for i in 2:
			var y := _foot(m, i).y
			if absf(y) > FEET_TOLERANCE and msg == "":
				msg = "démarche « %s » : le pied %d est à %.3f m du sol à l'arrêt" % [g, i, y]
		m.free()
	return msg


## Pendant l'arrêt, le corps se tasse (le bassin descend) : les pieds restent posés, ils ne s'enfoncent pas.
func test_en_se_tassant_les_pieds_restent_poses() -> String:
	var m := _model()
	_live(m, 1.5, 3.5)
	var deepest := 0.0
	var lowest_foot := 0.0
	for i in 40:
		_live(m, DT, 0.0)
		deepest = maxf(deepest, m.motion.squash)
		lowest_foot = minf(lowest_foot, minf(_foot(m, 0).y, _foot(m, 1).y))
	m.free()
	if deepest < 0.01:
		return "le corps ne se tasse pas à l'arrêt (%.3f)" % deepest
	if lowest_foot < -FEET_TOLERANCE:
		return "en se tassant, un pied s'enfonce dans le sol (%.3f m)" % lowest_foot
	return ""


## Ni en marchant, ni en tournant, ni sous une haute pile, ni en lançant, un membre ne passe de l'autre côté.
func test_aucun_membre_ne_se_croise() -> String:
	for g: String in Motion.data()["demarches"]:
		var m := _model(g)
		var phase := [0.0]
		for k in 24:
			_live(m, 0.05, 3.0, 0.0, phase)
			var msg := _crossed(m, "« %s » en marchant" % g)
			if msg == "":
				_live(m, 0.05, 3.0, 2.5, phase)
				msg = _crossed(m, "« %s » dans un virage" % g)
			if msg != "":
				m.free()
				return msg
		m.hold = 2
		m.carry = 14
		for k in 24:
			_live(m, 0.05, 2.0, 1.0, phase)
			var msg := _crossed(m, "« %s » sous une pile de 14 feuilles" % g)
			if msg != "":
				m.free()
				return msg
		m.hold = 0
		m.carry = 0
		m.play_gesture("lancer")
		for k in 12:
			_live(m, 0.035, 0.0)
			var msg := _crossed(m, "« %s » en lançant" % g)
			if msg != "":
				m.free()
				return msg
		m.free()
	return ""


## Démarrer penche le buste en avant ; à l'arrêt il dépasse encore vers l'avant, puis le ressort le ramène et il se pose.
func test_demarrer_et_s_arreter_ont_de_l_elan() -> String:
	var b: BodyMotion = Motion.new()
	var at := [Transform3D.IDENTITY]  # (un tableau : la fonction anonyme garde une copie des valeurs simples)
	var run := func(seconds: float, speed: float) -> Vector2:  # [plus en avant, plus en arrière]
		var hi := -1.0
		var lo := 1.0
		for i in int(seconds / DT):
			at[0].origin += Vector3(0, 0, speed * DT)
			b.step(DT, at[0])
			hi = maxf(hi, b.pitch)
			lo = minf(lo, b.pitch)
		return Vector2(hi, lo)
	run.call(0.5, 0.0)
	var start: Vector2 = run.call(0.3, 3.5)
	if start.x < 0.04:
		return "au démarrage, le buste ne part pas en avant (%.3f rad)" % start.x
	var cruise: Vector2 = run.call(1.5, 3.5)
	if absf(b.pitch) > 0.01:
		return "à vitesse constante, le buste reste penché (%.3f rad)" % b.pitch
	var stop: Vector2 = run.call(0.4, 0.0)
	if stop.x < 0.04:
		return "à l'arrêt, l'élan ne pousse pas le buste en avant (%.3f rad)" % stop.x
	var after: Vector2 = run.call(1.0, 0.0)
	if minf(stop.y, after.y) > -0.003:
		return "après l'arrêt, le buste ne rebondit pas en revenant (au plus en arrière : %.4f rad)" % minf(stop.y, after.y)
	run.call(1.0, 0.0)
	if absf(b.pitch) > 0.005 or b.squash > 0.002:
		return "le corps ne se pose pas après l'arrêt (tangage %.3f, tassement %.3f)" % [b.pitch, b.squash]
	return ""


## Dans un virage, le corps s'incline vers l'intérieur, et d'autant plus qu'on va vite.
func test_dans_un_virage_on_s_incline_vers_l_interieur() -> String:
	var tilt := []
	for speed: float in [1.5, 4.0]:
		var b: BodyMotion = Motion.new()
		var pose := Transform3D.IDENTITY
		for i in int(1.5 / DT):
			pose.basis = pose.basis.rotated(Vector3.UP, 1.2 * DT)  # vers la gauche du personnage (+X)
			pose.origin += pose.basis.z * speed * DT
			b.step(DT, pose)
		var head := Basis.from_euler(Vector3(b.pitch, 0, b.roll)) * Vector3.UP  # dans le repère du personnage
		if head.x <= 0.0:
			return "à %.1f m/s, le corps penche vers l'extérieur du virage (tête en x = %.3f)" % [speed, head.x]
		tilt.append(head.x)
	if tilt[1] < tilt[0] * 1.5:
		return "en allant plus vite, on ne s'incline pas davantage (%.3f puis %.3f)" % tilt
	return ""


## Une pile haute : on se cambre en arrière, et on titube en marchant ; une petite pile ne fait presque rien.
func test_une_haute_pile_cambre_et_fait_tituber() -> String:
	var lean := {}
	var sway := {}
	for n: int in [2, 14]:
		var b: BodyMotion = Motion.new()
		var pose := Transform3D.IDENTITY
		var lo := 1.0
		var hi := -1.0
		for i in int(3.0 / DT):
			pose.origin += Vector3(0, 0, 2.0 * DT)
			b.step(DT, pose, n, 1.0)
			if i > 60:
				lo = minf(lo, b.total_roll())
				hi = maxf(hi, b.total_roll())
		lean[n] = b.pitch
		sway[n] = hi - lo
	if lean[14] > -0.08:
		return "sous 14 feuilles, on ne se cambre pas (%.3f rad)" % lean[14]
	if lean[2] < lean[14] * 0.4:
		return "deux feuilles cambrent presque autant que quatorze (%.3f contre %.3f)" % [lean[2], lean[14]]
	if sway[14] < 0.06 or sway[2] > 0.01:
		return "le titubement ne suit pas la hauteur de la pile (%.3f sous 2, %.3f sous 14)" % [sway[2], sway[14]]
	return ""


## Quoi qu'on leur donne (téléportations, positions qui sautent, images très longues), les ressorts restent bornés.
func test_les_ressorts_restent_bornes() -> String:
	var b: BodyMotion = Motion.new()
	var pose := Transform3D.IDENTITY
	var rng := RandomNumberGenerator.new()
	rng.seed = 296
	for i in 3000:
		pose.origin += Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.4, 0.4))
		if i % 500 == 0:
			pose.origin += Vector3(30, 0, 0)
		pose.basis = pose.basis.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		b.step(rng.randf_range(0.001, 0.25), pose, rng.randi_range(0, 30), rng.randf())
		for v: float in [b.pitch, b.total_roll(), b.squash]:
			if is_nan(v) or absf(v) > 0.6:
				return "un ressort s'emballe (tangage %.3f, roulis %.3f, tassement %.3f)" % [b.pitch, b.total_roll(), b.squash]
	return ""


## Le pliage de la jambe garde le pied à la verticale de la hanche, à la bonne distance.
func test_la_jambe_plie_sans_que_le_pied_glisse() -> String:
	for drop: float in [0.01, 0.05, 0.12]:
		var f: Vector2 = PM.leg_fold(0.26, 0.21, drop)
		var knee := Basis(Vector3.RIGHT, -f.x) * Vector3(0, -0.26, 0)
		var foot := knee + Basis(Vector3.RIGHT, -f.x + f.y) * Vector3(0, -0.21, 0)
		if absf(foot.z) > 0.002 or absf(-foot.y - (0.47 - drop)) > 0.002:
			return "hanche basse de %.2f : le pied part en (%.3f ; %.3f)" % [drop, foot.y, foot.z]
	return ""


## Chaque démarche nommée dans les habitants existe ; les caractères de la fiche ont chacun la leur.
func test_chaque_caractere_a_sa_demarche() -> String:
	var known: Dictionary = Motion.data()["demarches"]
	for h: Dictionary in Residents.all():
		var g := str(h.get("demarche", "normale"))
		if not known.has(g):
			return "%s : démarche inconnue « %s »" % [h["id"], g]
	for id: String in ["gerard", "kevin", "calculo", "monique", "dubeton", "jean_pierre"]:
		if str(Residents.by_id(id).get("demarche", "normale")) == "normale":
			return "%s n'a pas de démarche à lui" % id
	return ""


## La pile suit le buste : cambré et titubant sous 14 feuilles, le point où elle repose reste à la même distance des mains.
func test_la_pile_reste_dans_les_mains() -> String:
	var m := _model()
	m.hold = 2
	_live(m, 0.5, 0.0)
	var seat := Vector3(0, Player.STACK_BASE, Player.STACK_AHEAD)
	var gap0 := m.body_frame() * seat - (_hand(m, 0) + _hand(m, 1)) / 2.0
	m.carry = 14
	var worst := 0.0
	var phase := [0.0]
	for k in 60:
		_live(m, DT * 3.0, 1.5, 0.6, phase)
		var gap := m.body_frame() * seat - (_hand(m, 0) + _hand(m, 1)) / 2.0
		worst = maxf(worst, absf(gap.length() - gap0.length()))  # (le buste tourne : l'écart tourne avec lui)
	m.free()
	if worst > 0.03:
		return "la pile se décolle des mains de %.3f m quand on se cambre et titube" % worst
	return ""
