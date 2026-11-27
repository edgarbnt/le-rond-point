extends RefCounted
## La pile qui vacille et qui tombe (ticket #29).

const SM := preload("res://scripts/objects/stack_math.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree

const EAST := Vector2(1, 0)
const NORTH := Vector2(0, -1)
const WEST := Vector2(-1, 0)


## Les façons de marcher : [nom, consignes, vitesse au départ].
func _walks() -> Dictionary:
	return {
		"démarrer": [[[0.0, EAST]], Vector2.ZERO],
		"ligne droite": [[[0.0, EAST]], EAST * 3.2],
		"s'arrêter": [[[0.0, EAST], [0.5, Vector2.ZERO]], EAST * 3.2],
		"virage à 90°": [[[0.0, EAST], [0.5, NORTH]], EAST * 3.2],
		"demi-tour": [[[0.0, EAST], [0.5, WEST]], EAST * 3.2],
	}


func _falls(count: int, walk: String) -> bool:
	var w: Array = _walks()[walk]
	return SM.simulate(count, w[0], 2.5, w[1])["falls"]


func test_trois_documents_ne_tombent_jamais() -> String:
	for walk: String in _walks():
		if _falls(3, walk):
			return "3 documents tombent : %s" % walk
	return ""


func test_six_documents_tiennent_en_ligne_droite_et_dans_un_virage() -> String:
	for walk in ["démarrer", "ligne droite", "s'arrêter", "virage à 90°"]:
		if _falls(6, walk):
			return "6 documents tombent : %s" % walk
	return ""


func test_au_dela_de_six_la_pile_tombe_dans_un_virage() -> String:
	if not _falls(6, "demi-tour"):
		return "6 documents devraient tomber dans un demi-tour rapide"
	for walk in ["virage à 90°", "demi-tour"]:
		if not _falls(7, walk):
			return "7 documents devraient tomber : %s" % walk
	return ""


func test_plus_la_pile_est_haute_plus_elle_penche() -> String:
	var w: Array = _walks()["virage à 90°"]
	var last := 0.0
	for n in [1, 2, 3, 4, 5, 6]:
		var peak: float = SM.simulate(n, w[0], 2.5, w[1])["peak"]
		if peak <= last:
			return "%d documents penchent moins (%.2f) que %d (%.2f)" % [n, peak, n - 1, last]
		last = peak
	return ""


func test_la_pile_se_redresse() -> String:
	var state := {}
	for i in 30:  # un coup de frein
		SM.step(state, Vector2(-40, 0), 5, 1.0 / 60.0)
	for i in 240:  # puis on marche tranquillement
		SM.step(state, Vector2.ZERO, 5, 1.0 / 60.0)
	var tilt: Vector2 = state["tilt"]
	return "" if tilt.length() < 0.02 else "la pile reste penchée (%.2f rad)" % tilt.length()


func test_la_pile_penche_a_l_oppose_de_l_acceleration() -> String:
	var state := {}
	for i in 10:
		SM.step(state, Vector2(20, 0), 4, 1.0 / 60.0)  # on accélère vers +x : le haut de la pile part vers -x
	return "" if (state["tilt"] as Vector2).x < 0.0 else "la pile penche du mauvais côté"


func test_la_pile_penchee_garde_son_pied_dans_les_mains() -> String:
	var players := Node3D.new()
	tree.root.add_child(players)
	var player := Player.new()
	player.name = "7"
	player.peer_id = 7
	players.add_child(player)
	await tree.process_frame
	var straight: Transform3D = player.carry_transform("chemise", 0)
	var top_straight: Transform3D = player.carry_transform("chemise", 5)
	player.stack_tilt = Vector2(0.4, 0)
	var bottom: Transform3D = player.carry_transform("chemise", 0)
	var top: Transform3D = player.carry_transform("chemise", 5)
	players.queue_free()
	await tree.process_frame
	if bottom.origin.distance_to(straight.origin) > 0.05:
		return "le bas de la pile ne doit presque pas bouger (%.2f m)" % bottom.origin.distance_to(straight.origin)
	if top.origin.x - top_straight.origin.x < 0.05:
		return "le haut de la pile doit partir vers +x quand elle penche vers +x"
	return ""


func test_quand_la_pile_tombe_les_documents_redeviennent_libres() -> String:
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	for i in 4:
		props.add_child(PropsScript.make_prop({"id": "c%d" % i, "type": "chemise", "position": [i, 0.02, 0]}))
	props.add_child(PropsScript.make_prop({"id": "t", "type": "tampon", "position": [5, 0.02, 0]}))
	for id in ["t", "c0", "c1", "c2", "c3"]:
		props.pick(7, id)
	var fallen: Array = props.topple(7, Vector2(1, 0))
	var held: Dictionary = props.carried_by(7)
	var msg := ""
	if fallen.size() != 4 or not (held["pile"] as Array).is_empty():
		msg = "les 4 documents doivent tomber (%d tombés)" % fallen.size()
	elif held["outil"] == null:
		msg = "l'outil doit rester dans la main"
	else:
		for p: RigidBody3D in fallen:
			if p.linear_velocity.x <= 0.0 or p.is_flying():
				msg = "%s doit partir du côté où penchait la pile, sans être une passe" % p.prop_id
	props.queue_free()
	return msg
