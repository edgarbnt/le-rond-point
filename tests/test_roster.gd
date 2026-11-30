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
	if r.member(2)["role"] != "secretaire":
		msg = "à 2, le deuxième joueur est secrétaire générale par défaut (%s)" % r.member(2)["role"]
	elif r.next_free_role(2) != "agent":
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
		elif r.describe() != "J1 maire+adjoint Dominique, J2 agent+secretaire Gaëlle":
			msg = "describe : %s" % r.describe()
	r.queue_free()
	await tree.process_frame
	return msg


func test_le_personnage_prend_l_apparence_choisie() -> String:
	var p := Player.new()
	p.slot = 1
	tree.root.add_child(p)
	var before := p.model
	p.apply_look({"role": "secretaire", "couleur": 0, "coiffure": -1, "prenom": "Camille"})  # le rôle de la place 2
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


func test_a_1_2_3_et_4_joueurs_chaque_role_a_exactement_un_joueur() -> String:
	var cases := {
		1: {"a": ["maire", "adjoint", "secretaire", "agent"]},
		2: {"a": ["maire", "adjoint"], "b": ["secretaire", "agent"]},
		3: {"a": ["maire", "adjoint"], "b": ["secretaire"], "c": ["agent"]},
		4: {"a": ["maire"], "b": ["adjoint"], "c": ["secretaire"], "d": ["agent"]},
	}
	var mains := {1: {"a": "maire"}, 2: {"a": "maire", "b": "secretaire"}, 3: {"a": "maire", "b": "secretaire", "c": "agent"},
		4: {"a": "maire", "b": "adjoint", "c": "secretaire", "d": "agent"}}
	for n: int in cases:
		var order: Array = (mains[n] as Dictionary).keys()
		var got: Dictionary = RosterScript.distribute(mains[n], order)
		var all := []
		for k: String in got:
			all.append_array(got[k])
		all.sort()
		if all != ["adjoint", "agent", "maire", "secretaire"]:
			return "à %d joueur(s), chaque rôle a exactement un joueur (%s)" % [n, got]
		for k: String in cases[n]:
			var want: Array = cases[n][k]
			var have: Array = got[k]
			if want.duplicate() != have.duplicate():
				var w := want.duplicate()
				var h := have.duplicate()
				w.sort()
				h.sort()
				if w != h:
					return "à %d joueur(s), %s : %s au lieu de %s (docs/roles-et-mecaniques.md)" % [n, k, have, want]
	return ""


func test_au_lancement_les_roles_sont_cumules() -> String:
	var r := _roster()
	r.add_member(1, 0)
	r.add_member(2, 1)  # secrétaire par défaut
	r.start()
	var msg := ""
	if not r.has_role(1, "adjoint") or not r.has_role(2, "agent") or r.has_role(1, "agent"):
		msg = "à 2 : maire + adjoint et secrétaire + agent (%s)" % r.describe()
	r.add_member(3, 2)  # un troisième arrive en cours de partie : il prend un rôle libre
	if msg == "" and r.describe() != "J1 maire+adjoint Dominique, J2 secretaire Camille, J3 agent Claude":
		msg = "un joueur qui arrive en cours de partie prend un rôle libre (%s)" % r.describe()
	r.remove_member(2)
	if msg == "" and not r.has_role(3, "secretaire"):
		msg = "un joueur qui part : ses rôles sont repris (%s)" % r.describe()
	r.queue_free()
	await tree.process_frame
	return msg


func test_refait_le_personnage_garde_ses_marques_de_tampon() -> String:
	var p := Player.new()
	p.slot = 0
	tree.root.add_child(p)
	var mark := StampMark.make("VU", Color.RED, 0.0)
	p.model.mark_anchor().add_child(mark)
	p.apply_look({"role": "agent", "couleur": 2, "coiffure": -1, "prenom": "Sacha"})
	await tree.process_frame
	var ok: bool = is_instance_valid(mark) and mark.get_parent() == p.model.mark_anchor()
	p.queue_free()
	await tree.process_frame
	return "" if ok else "un personnage refait garde ses marques de tampon"
