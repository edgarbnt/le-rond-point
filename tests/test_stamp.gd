extends RefCounted
## Le tampon : tamponner n'importe quoi (ticket #31).

const MarkScript := preload("res://scripts/objects/stamp_mark.gd")
const StampsScript := preload("res://scripts/objects/stamps.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func test_textes_des_tampons() -> String:
	if MarkScript.text_for("vu") != "VU" or MarkScript.text_for("copie") != "COPIE CONFORME":
		return "textes des tampons « VU » et « COPIE CONFORME »"
	var d: String = MarkScript.text_for("dateur", "2026-03-14")
	if d != "REÇU LE\n14 MARS 2026":
		return "le tampon dateur doit afficher la date de l'éphéméride (« %s »)" % d
	return "" if MarkScript.text_for("dateur", "2027-11-05") == "REÇU LE\n5 NOV. 2027" else "dateur de novembre"


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var stamps: Node3D = StampsScript.new()
	world.add_child(stamps)
	stamps.players_root = players
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1  # le joueur de cet ordinateur (solo)
	players.add_child(me)
	props.add_child(PropsScript.make_prop({"id": "tampon", "type": "tampon", "tampon": "vu", "position": [5, 0.1, 0]}))
	return {"world": world, "props": props, "stamps": stamps, "me": me, "players": players}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func test_sans_tampon_en_main_rien_ne_se_passe() -> String:
	var s := _scene()
	await tree.process_frame
	var text: String = s["stamps"].stamp(1, {"kind": "decor", "id": "", "pos": Vector3.ZERO, "normal": Vector3.UP})
	var n: int = s["stamps"].marks.size()
	await _free(s)
	return "" if text == "" and n == 0 else "sans tampon, pas de marque"


func test_tamponner_un_collegue() -> String:
	var s := _scene()
	var other := Player.new()
	other.name = "2"
	other.peer_id = 2
	s["players"].add_child(other)
	await tree.process_frame
	s["props"].pick(1, "tampon", false)
	var text: String = s["stamps"].stamp(1, {"kind": "joueur", "id": "2", "pos": Vector3(0, 0.6, 0.17), "normal": Vector3.BACK})
	var msg := ""
	if text != "VU":
		msg = "le tampon du maire tamponne « VU » (« %s »)" % text
	elif s["stamps"].marks_on(other.model) != 1:
		msg = "la marque doit être collée sur le collègue"
	await _free(s)
	return msg


func test_le_joueur_tamponne_s_enerve() -> String:
	var s := _scene()
	await tree.process_frame
	var me: Player = s["me"]
	s["stamps"]._rpc_mark(2, "joueur", "1", Vector3(0, 0.6, 0.17), Vector3.BACK, "VU", Color.RED, 0.1)
	var expr := me.model.expression
	await _free(s)
	return "" if expr == "enerve" else "tamponné, on s'énerve (%s)" % expr


func test_le_nombre_de_marques_est_plafonne() -> String:
	var s := _scene()
	await tree.process_frame
	var stamps: Node3D = s["stamps"]
	for i in stamps.MAX_MARKS + 5:
		stamps._rpc_mark(1, "decor", "", Vector3(i * 0.1, 0, 0), Vector3.UP, "VU", Color.RED, 0.0)
	var first: Node = stamps.marks[0]
	var n: int = stamps.marks.size()
	var x: float = (first as Node3D).position.x
	var most: int = stamps.MAX_MARKS
	await _free(s)
	if n != most:
		return "%d marques gardées au lieu de %d" % [n, most]
	return "" if x > 0.45 else "les plus anciennes marques doivent disparaître en premier"


func test_viser_ce_qui_est_devant_soi() -> String:
	var s := _scene()
	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, 2, 0.2)
	var col := CollisionShape3D.new()
	col.shape = shape
	wall.add_child(col)
	wall.position = Vector3(0, 1, 0.7)  # le joueur regarde vers +z
	s["world"].add_child(wall)
	var folder: Prop = PropsScript.make_prop({"id": "dossier", "type": "chemise", "position": [-3, 0.6, 0.45]})
	s["props"].add_child(folder)
	await tree.physics_frame
	await tree.physics_frame
	var aim: Dictionary = s["stamps"].aim(s["me"])
	var msg := ""
	if aim.get("kind", "") != "decor":
		msg = "face au mur, on tamponne le décor (%s)" % aim
	else:
		(s["me"] as Player).global_position = Vector3(-3, 0, 0)  # face à une chemise posée sur une table imaginaire
		folder.freeze = true
		await tree.physics_frame
		aim = s["stamps"].aim(s["me"])
		if aim.get("kind", "") != "objet" or aim.get("id", "") != "dossier":
			msg = "face à la chemise, on la tamponne (%s)" % aim
	await _free(s)
	return msg


func test_la_touche_utiliser_existe() -> String:
	var key := false
	var pad := false
	for ev in InputMap.action_get_events("use"):
		key = key or ev is InputEventKey
		pad = pad or ev is InputEventJoypadButton
	return "" if key and pad else "« utiliser » doit avoir une touche du clavier et un bouton de manette"


func test_la_marque_suit_le_collegue_qui_tombe() -> String:
	# Trouvé par la série de captures de la partie à deux : la marque restait en l'air pendant la chute.
	var s := _scene()
	var other := Player.new()
	other.name = "2"
	other.peer_id = 2
	s["players"].add_child(other)
	await tree.process_frame
	s["stamps"]._rpc_mark(1, "joueur", "2", Vector3(0, 0.6, 0.17), Vector3.BACK, "VU", Color.RED, 0.0)
	var mark: Node3D = s["stamps"].marks[0]
	var before := mark.global_position.y
	other.model.tumble(Vector3(1, 0, 0), 2.0)
	await tree.create_timer(0.8).timeout  # à plat
	var after := mark.global_position.y
	await _free(s)
	return "" if after < before - 0.2 else "la marque doit tomber avec le collègue (%.2f m → %.2f m)" % [before, after]
