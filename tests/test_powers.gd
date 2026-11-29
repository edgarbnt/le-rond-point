extends RefCounted
## Pouvoirs exclusifs des rôles (ticket #92).

const PropsScript := preload("res://scripts/objects/props.gd")
const MailScript := preload("res://scripts/objects/mail.gd")
const RosterScript := preload("res://scripts/core/roster.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var roster: Node = RosterScript.new()
	world.add_child(roster)
	roster.add_member(1, 0)  # maire (+ adjoint)
	roster.add_member(2, 1)  # secrétaire (+ agent)
	roster.start()
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	for id in ["att1", "att2"]:
		props.add_child(PropsScript.make_prop({"id": id, "type": "chemise", "famille": "bleu",
			"document": "attestation_non_commencement", "position": [0, 0.03, 0]}))
	return {"world": world, "roster": roster, "props": props}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func test_seul_le_maire_signe_les_autres_imitent() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	props.pick(1, "att1", false)
	props.pick(2, "att2", false)
	props.fill(1, "att1", "signature", "ok", "Dominique")
	props.fill(2, "att2", "signature", "ok", "Camille")
	var a: String = props.find("att1").boxes["signature"]["etat"]
	var b: String = props.find("att2").boxes["signature"]["etat"]
	await _free(s)
	if a != "ok":
		return "le maire signe « ok » (%s)" % a
	return "" if b == "travers" else "un autre que le maire imite la signature : « de travers » (%s)" % b


func test_seule_la_secretaire_depose_sur_la_plateforme() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var mail: Node = MailScript.new()
	s["world"].add_child(mail)
	mail.session_expired = true  # le gag a déjà eu lieu
	var a: Prop = props.find("att1")
	props.pick(1, "att1", false)  # le maire le pose sur l'ordinateur
	props.drop(1)
	mail.platform(a)
	var msg := ""
	if props.find("att1") == null:
		msg = "le maire n'a pas le mot de passe : le document reste sur le bureau"
	if msg == "":
		var b: Prop = props.find("att2")
		props.pick(2, "att2", false)  # la secrétaire générale
		props.drop(2)
		mail.platform(b)
		if props.find("att2") != null:
			msg = "la secrétaire générale dépose en ligne"
	await _free(s)
	return msg


func test_en_solo_tous_les_pouvoirs() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var roster: Node = RosterScript.new()
	world.add_child(roster)
	roster.add_member(1, 0)
	roster.start()
	var ok: bool = PropsScript.may(1, "maire") and PropsScript.may(1, "secretaire") and PropsScript.may(1, "agent")
	world.queue_free()
	await tree.process_frame
	return "" if ok else "en solo, on a tous les pouvoirs"
