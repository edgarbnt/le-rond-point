extends RefCounted
## Personnages : rôles, attributs, corps articulé (ticket #115), animation.

const PM := preload("res://scripts/world/person_model.gd")

var tree: SceneTree


func _make(role_name: String) -> Node3D:
	var m: Node3D = PM.new()
	m.apply_role(role_name)
	tree.root.add_child(m)  # _ready construit le modèle
	return m


func test_chaque_role_cree_son_attribut() -> String:
	for r: String in PM.ROLES:
		var m := _make(r)
		var attr: Node3D = m.role_attribute()
		var ok: bool = attr != null and attr.name == PM.ATTRIBUTE_NODES[r] and attr.get_child_count() > 0
		m.free()
		if not ok:
			return "le rôle %s n'a pas son attribut %s" % [r, PM.ATTRIBUTE_NODES[r]]
	return ""


func test_agent_a_sa_casquette() -> String:
	var m := _make("agent")
	var ok: bool = m.head.find_child("Casquette", true, false) != null
	m.free()
	return "" if ok else "casquette absente"


func test_attribut_fixe_meme_avec_tenue_personnalisee() -> String:
	var m: Node3D = PM.new()
	m.apply_role("maire")
	m.body_color = Color("7a9cc6")  # tenue changée (lobby, plus tard)
	m.sash = false
	tree.root.add_child(m)
	var ok: bool = m.role_attribute() != null
	m.free()
	return "" if ok else "l'écharpe du maire doit rester"


func test_sans_role_pas_d_attribut() -> String:
	var m := _make("")
	var ok: bool = m.role_attribute() == null and m.find_child("Echarpe", true, false) == null
	m.free()
	return "" if ok else "un PNJ sans rôle ne doit pas avoir d'attribut"


func test_role_inconnu_tenue_libre() -> String:
	var m := _make("astronaute")
	var ok: bool = m.role_attribute() == null and m.legs.size() == 2
	m.free()
	return "" if ok else "un rôle inconnu doit donner une tenue libre"


## Les grosses têtes (ticket #312) : la hauteur et la tête de la table des cotes ; la tête fait environ 40 %.
func test_grosse_tete_aux_cotes() -> String:
	var head_h: float = PM.HEAD_SIZE.y * PM.HEAD_SCALE * PM.SCALE
	var ratio: float = head_h / PM.HEIGHT
	if absf(PM.HEIGHT - Proportions.CHARACTER_HEIGHT) > 0.005:
		return "hauteur %.3f m (table : %.2f m)" % [PM.HEIGHT, Proportions.CHARACTER_HEIGHT]
	if absf(head_h - Proportions.HEAD_HEIGHT) > 0.005:
		return "tête %.3f m (table : %.2f m)" % [head_h, Proportions.HEAD_HEIGHT]
	return "" if ratio > 0.35 and ratio < 0.45 else "tête = %.2f de la hauteur" % ratio


func test_genoux_et_coudes() -> String:
	var m := _make("maire")
	var msg := ""
	if m.knees.size() != 2 or m.elbows.size() != 2:
		msg = "%d genoux, %d coudes" % [m.knees.size(), m.elbows.size()]
	else:
		m.animate_walk(0.0, 1.0)  # la jambe 0 revient vers l'avant : son genou plie
		if maxf(m.knees[0].rotation.x, m.knees[1].rotation.x) < 0.5:
			msg = "en marchant, aucun genou ne plie"
		elif m.elbows[0].rotation.x > -0.3:
			msg = "en marchant, le coude ne plie pas"
	m.free()
	return msg


func test_assis_les_genoux_plient() -> String:
	var m := _make("agent")
	m.sitting = true
	m._process(0.016)
	var ok: bool = m.knees[0].rotation.x > 1.0 and m.legs[0].rotation.x < -1.0
	m.free()
	return "" if ok else "assis : cuisses à l'horizontale et genoux pliés attendus"


func test_sourcils_suivent_l_expression() -> String:
	var m := _make("adjoint")
	m._process(0.016)
	var calm: float = m.brows[0].rotation.z
	m.set_expression("enerve")
	m._process(0.016)
	var angry: float = m.brows[0].rotation.z
	m.free()
	return "" if absf(angry - calm) > 0.3 else "les sourcils ne bougent pas avec la colère"


func test_main_au_bout_du_bras() -> String:
	var m := _make("secretaire")
	var hand: Vector3 = m.right_hand().origin
	var ok := absf(hand.y - Proportions.HAND_HEIGHT) < 0.03 and absf(hand.x) > 0.15  # (bras le long du corps)
	m.free()
	return "" if ok else "main droite à %s" % hand


func test_roles_des_places() -> String:
	var got := []
	for s in 5:
		got.append(PM.role_for_slot(s))
	# l'ordre d'arrivée de l'équipe (ticket #91) : à 2, maire et secrétaire ; à 4, l'adjoint arrive en dernier
	return "" if got == ["maire", "secretaire", "agent", "adjoint", "maire"] else str(got)


func test_marche_anime_bras_et_jambes() -> String:
	var m := _make("adjoint")
	m.animate_walk(PI / 2.0, 1.0)
	var ok: bool = absf(m.legs[0].rotation.x) > 0.5 and absf(m.arms[0].rotation.x) > 0.5 \
		and signf(m.legs[0].rotation.x) != signf(m.legs[1].rotation.x)
	m.free()
	return "" if ok else "bras et jambes immobiles"
