extends RefCounted
## L'équipe et le lobby (ticket #90).

const RosterScript := preload("res://scripts/core/roster.gd")

var tree: SceneTree


func _roster() -> Node:
	var r: Node = RosterScript.new()
	tree.root.add_child(r)
	return r


func test_a_quatre_chacun_son_role() -> String:
	var r := _roster()
	for i in 4:
		r.add_member(10 + i, i)
	var roles := []
	for k: String in r.members:
		roles.append(r.members[k]["role"])
	var msg := ""
	roles.sort()
	if roles != ["adjoint", "agent", "maire", "secretaire"]:
		msg = "à 4, les quatre rôles sont distribués (%s)" % [roles]
	elif r.apply(11, "role", "maire"):
		msg = "deux joueurs ne peuvent pas prendre le même rôle"
	elif not r.can_start():
		msg = "chacun a un rôle différent : on peut lancer"
	r.queue_free()
	await tree.process_frame
	return msg


func test_changer_de_role_prenom_apparence() -> String:
	var r := _roster()
	r.add_member(1, 0)
	r.add_member(2, 1)
	var msg := ""
	if r.next_free_role(2) != "secretaire":
		msg = "▶ propose le rôle libre suivant (%s)" % r.next_free_role(2)
	elif not r.apply(2, "role", "agent") or r.member(2)["role"] != "agent":
		msg = "on peut prendre un rôle libre"
	elif not r.apply(2, "prenom", "   Gaëlle-Marie-Thérèse   ") or r.member(2)["prenom"] != "Gaëlle-Marie-T":
		msg = "le prénom est nettoyé et raccourci (%s)" % r.member(2)["prenom"]
	elif r.apply(2, "prenom", "  "):
		msg = "pas de prénom vide"
	elif not r.apply(2, "couleur", RosterScript.COLORS.size()) or r.member(2)["couleur"] != 0:
		msg = "la couleur fait le tour des couleurs proposées"
	else:
		r.start()
		if r.apply(2, "role", "secretaire"):
			msg = "une fois la partie lancée, les rôles ne changent plus"
		elif not r.apply(2, "prenom", "Gaëlle"):
			msg = "le prénom peut encore changer"
		elif r.describe() != "J1 maire Dominique, J2 agent Gaëlle":
			msg = "describe : %s" % r.describe()
	r.queue_free()
	await tree.process_frame
	return msg


func test_le_personnage_prend_l_apparence_choisie() -> String:
	var p := Player.new()
	p.slot = 1
	tree.root.add_child(p)
	var before := p.model
	p.apply_look({"role": "adjoint", "couleur": 0, "coiffure": -1, "prenom": "Camille"})
	var msg := ""
	if p.model != before:
		msg = "sans changement de rôle ni d'apparence, le personnage n'est pas refait"
	else:
		p.apply_look({"role": "agent", "couleur": 2, "coiffure": 0, "prenom": "Camille"})
		if p.model == before or p.model.role != "agent" or p.model.body_color != Color(RosterScript.COLORS[2]):
			msg = "le personnage prend le rôle et la couleur choisis"
		elif p.get_node_or_null("Etiquette") != null and (p.get_node("Etiquette") as Label3D).text != "Camille":
			msg = "le prénom au-dessus de la tête"
	p.queue_free()
	await tree.process_frame
	return msg
