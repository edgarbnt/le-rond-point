extends RefCounted
## Le stagiaire, en solo (ticket #93).

const PropsScript := preload("res://scripts/objects/props.gd")
const InternScript := preload("res://scripts/player/intern.gd")

var tree: SceneTree


func test_le_stagiaire_prend_et_rend_un_document_et_suit_le_joueur() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var players := Node3D.new()
	world.add_child(players)
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	var intern: Player = InternScript.new()
	intern.leader = me
	intern.position = Vector3(1.0, 0, 0)
	players.add_child(intern)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	for id in ["a", "b"]:
		props.add_child(PropsScript.make_prop({"id": id, "type": "chemise", "position": [0, 0.03, 0]}))
	props.pick(1, "a", false)
	props.pick(1, "b", false)
	var msg := ""
	if intern.prompt_for(me).get("action", "") != "donner":
		msg = "face au stagiaire, avec une pile : « Donner au stagiaire »"
	intern.act(1, "donner")
	if msg == "" and (props.find("b").carrier != InternScript.INTERN_ID or props.find("a").carrier != 1):
		msg = "il prend le document du dessus (et seulement lui)"
	intern.act(1, "donner")
	if msg == "" and intern.prompt_for(me).get("action", "") != "reprendre":
		msg = "le joueur n'a plus rien : « Reprendre »"
	intern.act(1, "reprendre")
	if msg == "" and props.find("a").carrier != 1:
		msg = "il rend le document"
	me.global_position = Vector3(6, 0, 0)  # le joueur s'éloigne : le stagiaire suit
	for i in 150:  # il marche (2,6 m/s)
		await tree.physics_frame
	var gap := Vector2(intern.global_position.x - me.global_position.x, intern.global_position.z - me.global_position.z).length()
	if msg == "" and gap > InternScript.FOLLOW + 0.3:
		msg = "le stagiaire suit le joueur (%.1f m)" % gap
	world.queue_free()
	await tree.process_frame
	return msg
