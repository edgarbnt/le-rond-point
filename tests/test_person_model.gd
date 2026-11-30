extends RefCounted
## Personnages « grosse tête » : rôles, attributs, animation.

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


func test_grosse_tete_un_tiers() -> String:
	var head_h: float = PM.HEAD_SIZE.y * PM.SCALE
	var ratio: float = head_h / PM.HEIGHT
	return "" if ratio > 0.3 and ratio < 0.45 else "tête = %.2f de la hauteur" % ratio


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
