extends RefCounted
## Les animaux (ticket #300, docs/systemes/12-personnages-vivants.md) : ce que vit le joueur. Les pigeons s'envolent
## quand on court (un bruit d'ailes par volée) ; Pompon suit ses habitudes, se laisse porter, attend sur le toit.

const Pg := preload("res://scripts/world/pigeons.gd")
const Cat := preload("res://scripts/world/pompon.gd")
const PropScript := preload("res://scripts/objects/prop.gd")

const DT := 1.0 / 30.0

var tree: SceneTree


func _pigeons(passer: Array) -> Pigeons:
	var p: Pigeons = Pg.new()
	p.scarers = func() -> Array: return passer
	tree.root.add_child(p)
	p.set_process(false)
	return p


## On peut s'approcher des pigeons en marchant ; en courant, ils partent de loin, dans un seul bruit d'ailes.
func test_les_pigeons_fuient_qui_court() -> String:
	var passer: Array = []
	var p := _pigeons(passer)
	for b: Dictionary in p.birds:  # toute la volée serrée au même coin
		(b["node"] as Node3D).position = Vector3(0.0, Pg.GROUND_Y, -1.0) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	passer.append(Vector4(2.3, 0, -1.0, 3.2))  # il marche, à 2,3 m
	for i in 30:
		p.step(DT)
	var msg := ""
	if p.flying() != 0:
		msg = "les pigeons s'envolent devant quelqu'un qui marche à 2,3 m"
	passer[0] = Vector4(2.3, 0, -1.0, 5.6)  # il court
	for i in 30:
		p.step(DT)
	if msg == "" and p.flying() < Pg.COUNT - 1:
		msg = "seulement %d pigeon(s) en l'air devant quelqu'un qui court" % p.flying()
	if msg == "" and p.wing_sounds != 1:
		msg = "%d bruits d'ailes pour une volée (un seul attendu)" % p.wing_sounds
	p.free()
	return msg


class Scene:
	var cat: Prop
	var pompon: Pompon
	var hour := 11.0
	var holder: Node


func _scene(at: Vector3, hour: float) -> Scene:
	var s := Scene.new()
	s.hour = hour
	s.holder = Node3D.new()
	tree.root.add_child(s.holder)
	var c: Prop = PropScript.new()
	c.setup("chat_1", "chat", PropModels.DEFAULT_FAMILY, Transform3D(Basis(), at + Vector3.UP * 0.12))
	s.holder.add_child(c)
	c.set_physics_process(false)  # (le test mène le chat lui-même : pas de chute pendant qu'on regarde)
	s.cat = c
	var p: Pompon = Cat.new()
	p.cat = c
	p.nav = NavGrid.build(Node3D.new())  # un village vide : tout est libre
	p.ground = func(_x: float, _z: float) -> float: return 0.0
	p.hour_source = func() -> float: return s.hour
	s.holder.add_child(p)
	p.set_physics_process(false)
	s.pompon = p
	return s


func _run(s: Scene, seconds: float) -> Array:
	var poses := {}
	for i in int(seconds / DT):
		s.pompon.step(DT)
		poses[s.pompon.pose] = true
	return poses.keys()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## À 11 h, il flâne sur la place (on le voit marcher, il chasse) ; à 20 h, il rentre dormir devant chez Monique.
func test_pompon_suit_ses_habitudes() -> String:
	var s := _scene(Vector3(2.3, 0, -3.0), 11.0)
	var msg := ""
	var poses := _run(s, 20.0)
	var place: Array = Cat.habit(Cat.slot_at(11.0)).get("points", [])
	var near := INF
	for p: Array in place:
		near = minf(near, _flat(s.cat.global_position, Vector3(float(p[0]), 0, float(p[1]))))
	if not poses.has("marche"):
		msg = "à 11 h, Pompon ne se promène pas (poses : %s)" % str(poses)
	elif near > 0.3 and s.pompon.route.is_empty():
		msg = "à 11 h, Pompon s'arrête à %.1f m de ses points de la place" % near
	s.hour = 20.0
	_run(s, 60.0)
	var home: Array = Cat.habit(Cat.slot_at(20.0)).get("ou", [0, 0])
	var d := _flat(s.cat.global_position, Vector3(float(home[0]), 0, float(home[1])))
	if msg == "" and d > 0.3:
		msg = "à 20 h, Pompon est à %.1f m de chez Monique" % d
	if msg == "" and s.pompon.pose != "dormir":
		msg = "rentré le soir, Pompon est « %s » au lieu de dormir" % s.pompon.pose
	if msg == "" and absf(s.cat.global_position.y - PropModels.size("chat").y / 2.0) > 0.01:
		msg = "Pompon flotte ou s'enfonce (%.2f m)" % s.cat.global_position.y
	s.holder.free()
	return msg


## Porté : il se laisse faire (il ne marche plus, il pendouille) ; posé, il reste assis un moment, puis repart.
func test_pompon_se_laisse_porter() -> String:
	var s := _scene(Vector3(2.3, 0, -3.0), 11.0)
	_run(s, 2.0)
	var msg := ""
	if not s.pompon.driving:
		msg = "Pompon ne vit pas sa vie (pas mené par l'hôte)"
	s.cat.hold_by(2, -1)
	var held_at := s.cat.global_position
	_run(s, 2.0)
	if msg == "" and (s.pompon.driving or s.pompon.pose != "porte"):
		msg = "porté, Pompon continue sa route (pose « %s »)" % s.pompon.pose
	if msg == "" and _flat(s.cat.global_position, held_at) > 0.01:
		msg = "porté, Pompon se déplace tout seul"
	s.cat.release_at(Transform3D(Basis(), Vector3(0, 0.12, 0)))
	_run(s, float(Cat.data().get("pause", 6.0)) - 1.0)
	if msg == "" and _flat(s.cat.global_position, Vector3.ZERO) > 0.01:
		msg = "posé, Pompon repart aussitôt (il devrait s'asseoir un moment)"
	_run(s, 6.0)
	if msg == "" and not s.pompon.driving:
		msg = "posé, Pompon ne repart jamais"
	s.holder.free()
	return msg


## Sa quête : coincé sur le toit (« fige »), il n'en descend pas seul ; descendu (« attend »), il attend qu'on le porte.
func test_pompon_attend_sur_le_toit() -> String:
	var s := _scene(Vector3(-10.0, 4.4, -5.8), 11.0)
	s.cat.set_meta("fige", true)
	_run(s, 10.0)
	var msg := ""
	if _flat(s.cat.global_position, Vector3(-10.0, 0, -5.8)) > 0.01 or s.pompon.driving:
		msg = "Pompon descend tout seul du toit"
	s.cat.remove_meta("fige")
	s.cat.set_meta("attend", true)
	s.cat.global_position = Vector3(-10.4, 0.12, -5.0)
	_run(s, 15.0)
	if msg == "" and _flat(s.cat.global_position, Vector3(-10.4, 0, -5.0)) > 0.01:
		msg = "descendu du toit, Pompon s'en va avant qu'on le rapporte à Monique"
	s.cat.hold_by(2, -1)
	_run(s, 0.5)
	if msg == "" and s.cat.has_meta("attend"):
		msg = "porté, Pompon attend toujours (il ne reprendra jamais sa vie)"
	s.holder.free()
	return msg


## Ses poses se voient : il marche (les pattes vont et viennent), il dort (roulé en boule, plus bas qu'assis).
func test_pompon_marche_et_dort() -> String:
	var s := _scene(Vector3(2.3, 0, -3.0), 11.0)
	var leg: Node3D = null
	var low := INF
	var high := -INF
	for i in int(8.0 / DT):
		s.pompon.step(DT)
		if leg == null:
			leg = s.pompon._rig.get("patte_av_g") as Node3D
		if leg != null and s.pompon.pose == "marche":
			low = minf(low, leg.rotation.z)
			high = maxf(high, leg.rotation.z)
	var msg := ""
	if s.pompon._rig.size() != Cat.PIVOTS.size():
		msg = "le modèle du chat n'a que %d pièces mobiles sur %d" % [s.pompon._rig.size(), Cat.PIVOTS.size()]
	elif high - low < 0.6:
		msg = "en marchant, les pattes bougent à peine (%.2f rad)" % (high - low)
	s.pompon.route.clear()  # (immobile le temps de comparer : on regarde les poses, pas le chemin)
	s.pompon.driving = false
	s.pompon._pause = 999.0
	var sitting := 0.0
	var sleeping := 0.0
	s.hour = 11.0
	for i in 60:
		s.pompon.step(DT)
	sitting = s.pompon._body.position.y
	s.hour = 14.0
	for i in 60:
		s.pompon.step(DT)
	sleeping = s.pompon._body.position.y
	if msg == "" and s.pompon.pose != "dormir":
		msg = "à l'heure de la sieste, Pompon est « %s »" % s.pompon.pose
	if msg == "" and sleeping > sitting - 0.05:
		msg = "roulé en boule, Pompon n'est pas plus bas qu'assis (%.3f contre %.3f)" % [sleeping, sitting]
	s.holder.free()
	return msg
