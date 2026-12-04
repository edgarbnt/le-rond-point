extends RefCounted
## Lancer un objet, passe à un coéquipier (ticket #28).

const TM := preload("res://scripts/objects/throw_math.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _angle_deg(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(Vector3(a.x, 0, a.z).angle_to(Vector3(b.x, 0, b.z)))


func test_la_force_est_plafonnee() -> String:
	if TM.power(0.0) != 0.0 or TM.power(TM.CHARGE_TIME * 10.0) != 1.0:
		return "la force doit aller de 0 à 1, plafonnée"
	var vmax: Vector3 = TM.velocity(Vector3.FORWARD, 5.0)
	if absf(vmax.length() - TM.MAX_SPEED) > 0.001:
		return "force 5 : %.2f m/s au lieu du plafond %.2f" % [vmax.length(), TM.MAX_SPEED]
	var vmin: Vector3 = TM.velocity(Vector3.FORWARD, 0.0)
	if vmin.length() >= vmax.length() or vmin.y <= 0.0:
		return "une petite passe doit être plus lente et partir vers le haut"
	return ""


func test_l_hote_plafonne_aussi_la_vitesse_recue() -> String:
	var props: Node3D = PropsScript.new()
	tree.root.add_child(props)
	props.add_child(PropsScript.make_prop({"id": "fusee", "type": "chemise", "position": [0, 0.02, 0]}))
	props.pick(5, "fusee")
	var p: RigidBody3D = props.throw(5, Vector3(0, 0, -200))  # un client tricheur (ou un bug)
	var speed := p.linear_velocity.length()
	props.queue_free()
	return "" if speed <= TM.MAX_SPEED + 0.01 else "vitesse acceptée : %.1f m/s" % speed


func test_l_aide_a_la_visee_reste_discrete() -> String:
	var fwd := Vector3(0, 0, -1)
	# un coéquipier à 15° sur la droite, à 5 m : on tourne vers lui, de 6° au plus
	var mate := Vector3(0, 0, -5).rotated(Vector3.UP, deg_to_rad(-15))
	var d: Vector3 = TM.assist(fwd, Vector3.ZERO, [mate])
	var turned := _angle_deg(fwd, d)
	if turned > rad_to_deg(TM.ASSIST_MAX) + 0.01 or turned < 1.0:
		return "aide de %.1f° (attendu : un peu, 6° au plus)" % turned
	if _angle_deg(d, mate) >= 15.0:
		return "l'aide doit tourner vers le coéquipier"
	# un coéquipier à 3° : on vise pile sur lui
	var close := Vector3(0, 0, -5).rotated(Vector3.UP, deg_to_rad(3))
	if _angle_deg(TM.assist(fwd, Vector3.ZERO, [close]), close) > 0.01:
		return "un coéquipier presque dans l'axe doit être visé exactement"
	# hors du cône, derrière, trop loin, ou personne : rien ne change
	for others: Array in [[Vector3(0, 0, -5).rotated(Vector3.UP, deg_to_rad(40))], [Vector3(0, 0, 5)], [Vector3(0, 0, -30)], []]:
		if _angle_deg(TM.assist(fwd, Vector3.ZERO, others), fwd) > 0.01:
			return "l'aide ne doit pas jouer pour %s" % [others]
	return ""


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	return {"world": world, "players": players, "props": props}


func _player(players: Node, peer: int, pos: Vector3) -> Player:
	var p := Player.new()
	p.name = str(peer)
	p.peer_id = peer
	p.position = pos
	players.add_child(p)
	return p


func test_on_attrape_une_passe_les_mains_libres() -> String:
	var s := _scene()
	_player(s["players"], 8, Vector3(3, 0, 0))
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "passe", "type": "chemise", "position": [0, 2, 0]}))
	props.add_child(PropsScript.make_prop({"id": "deja", "type": "chemise", "position": [0, 2, 5]}))
	props.pick(8, "deja", false)  # il porte déjà une chemise : la passe va sur sa pile
	await tree.physics_frame
	var p: RigidBody3D = props.find("passe")
	p.launch(Transform3D(Basis.IDENTITY, Vector3(3, 0.6, 0.3)), Vector3(0, 0, -1), 9)
	await tree.physics_frame
	await tree.physics_frame
	var carrier: int = p.carrier
	var index: int = p.carry_index
	s["world"].queue_free()
	await tree.process_frame
	if carrier != 8:
		return "la passe n'a pas été attrapée (porteur %d)" % carrier
	return "" if index == 1 else "la passe doit aller sur la pile (place %d au lieu de 1)" % index


func test_avec_un_outil_en_main_la_passe_est_ratee() -> String:
	var s := _scene()
	_player(s["players"], 8, Vector3(3, 0, 0))
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "passe", "type": "chemise", "position": [0, 2, 0]}))
	props.add_child(PropsScript.make_prop({"id": "tampon", "type": "tampon", "position": [0, 2, 5]}))
	props.pick(8, "tampon", false)
	await tree.physics_frame
	var p: RigidBody3D = props.find("passe")
	p.launch(Transform3D(Basis.IDENTITY, Vector3(3, 0.6, 0.3)), Vector3(0, 0, -1), 9)
	for i in 3:
		await tree.physics_frame
	var carried: bool = p.is_carried()
	s["world"].queue_free()
	await tree.process_frame
	return "" if not carried else "avec le tampon en main, on ne doit pas attraper la passe"


func test_on_ne_rattrape_pas_ce_qu_on_vient_de_lancer() -> String:
	var s := _scene()
	_player(s["players"], 8, Vector3.ZERO)
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "boomerang", "type": "chemise", "position": [0, 0.02, 0]}))
	props.pick(8, "boomerang", false)
	await tree.physics_frame
	var p: RigidBody3D = props.throw(8, Vector3(0, 0.5, 0.3))  # presque à la verticale : il passe dans les bras
	await tree.physics_frame
	await tree.physics_frame
	var carried: bool = p.is_carried()
	s["world"].queue_free()
	await tree.process_frame
	return "" if not carried else "le lanceur a rattrapé son propre lancer aussitôt"


func test_un_objet_lance_sur_un_toit_y_reste() -> String:
	# Pas de téléportation « de sécurité » : sur un toit, l'objet reste sur le toit. (Un toit de 4 m : sur 2 m, la
	# chemise, lancée avec un peu de rotation au hasard, glissait parfois du bord et tombait sans fin, faute de sol
	# dans la scène de test ; CI du 04/12, ticket #323.)
	var s := _scene()
	var roof := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 1.6, 4)
	var col := CollisionShape3D.new()
	col.shape = shape
	roof.add_child(col)
	roof.position = Vector3(0, 0.8, -3)
	s["world"].add_child(roof)
	var props: Node3D = s["props"]
	props.add_child(PropsScript.make_prop({"id": "perdue", "type": "chemise", "position": [0, 0.02, 0]}))
	var p: RigidBody3D = props.find("perdue")
	await tree.physics_frame
	p.launch(Transform3D(Basis.IDENTITY, Vector3(0, 2.2, 0)), Vector3(0, 2, -4), 9)  # en cloche, retombe sur le toit
	for i in 150:
		await tree.physics_frame
	var pos := p.global_position
	var flying: bool = p.is_flying()
	s["world"].queue_free()
	await tree.process_frame
	if pos.y < 1.6 or absf(pos.z + 3.0) > 2.0 or absf(pos.x) > 2.0:
		return "la chemise devait rester sur le toit, elle est en %s" % pos
	return "" if not flying else "posée, la chemise n'est plus une passe"


func test_la_touche_lancer_existe() -> String:
	var key := false
	var pad := false
	for ev in InputMap.action_get_events("throw"):
		key = key or ev is InputEventKey
		pad = pad or ev is InputEventJoypadButton
	return "" if key and pad else "« lancer » doit avoir une touche du clavier et un bouton de manette"
