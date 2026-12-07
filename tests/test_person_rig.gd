extends RefCounted
## Les personnages de la fabrique dans le jeu (tickets #313, #314, docs/systemes/13-nouvelle-image.md) : ce que voit
## le joueur.

const PM := preload("res://scripts/world/person_model.gd")
const Rig := preload("res://scripts/world/person_rig.gd")

var tree: SceneTree


func _model(role: String) -> PersonModel:
	var m: PersonModel = PM.new()
	m.apply_role(role)
	tree.root.add_child(m)
	return m


func _settle() -> void:
	for i in 3:
		await tree.process_frame


## Chaque rôle et chaque habitant nommé a son modèle de la fabrique (plus de personnage à cubes).
func test_chaque_role_et_habitant_a_son_modele() -> String:
	var missing: Array[String] = []
	for r: String in PersonModel.ROLES:
		if not Rig.exists(r):
			missing.append(r)
	for h: Dictionary in Residents.all():
		var id := str(h["id"])
		if not Rig.exists(str(PersonModel.LOOK_OF.get(id, id))):
			missing.append(id)
	return "" if missing.is_empty() else "sans modèle : " + ", ".join(missing)


## Avec le modèle, l'ancien personnage à cubes ne se voit plus ; le squelette a tous ses os.
func test_le_modele_remplace_les_cubes() -> String:
	var m := _model("maire")
	await _settle()
	var msg := ""
	if m.rig == null:
		msg = "le maire n'a pas son modèle"
	else:
		for b: String in Rig.BONES + ["main_d", "main_g"]:
			if m.rig.skeleton.find_bone(b) < 0:
				msg = "os absent : " + b
		for mi: Node in m._root.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).is_visible_in_tree():
				msg = "un cube de l'ancien modèle se voit encore : " + str(mi.get_path())
				break
	m.free()
	return msg


## Le squelette suit l'animation : un bras levé (le pivot) lève la main du modèle, du bon côté.
func test_le_squelette_suit_les_pivots() -> String:
	var m := _model("agent")
	await _settle()
	if m.rig == null:
		m.free()
		return "l'agent n'a pas son modèle"
	var rest := m.right_hand().origin
	m.arms[0].rotation = Vector3(-1.5, 0, 0)  # le bras droit tendu devant soi
	m.rig.update()
	var up := m.right_hand().origin
	var local_rest := m.global_transform.affine_inverse() * rest
	var local_up := m.global_transform.affine_inverse() * up
	m.free()
	if local_up.y < local_rest.y + 0.15:
		return "la main ne monte pas (%.2f → %.2f)" % [local_rest.y, local_up.y]
	if local_up.z < local_rest.z + 0.15:
		return "la main ne passe pas devant (%.2f → %.2f)" % [local_rest.z, local_up.z]
	if local_up.x > 0.05:
		return "la main droite passe du côté gauche (x = %.2f)" % local_up.x
	return ""


## Au repos, les pieds sont au sol et la tête à la hauteur de la table des proportions.
func test_debout_aux_cotes() -> String:
	var m := _model("secretaire")
	await _settle()
	if m.rig == null:
		m.free()
		return "la secrétaire n'a pas son modèle"
	var lo := INF
	var hi := -INF
	for mi: Node in m.rig.scene.find_children("*", "MeshInstance3D", true, false):
		var a := (mi as MeshInstance3D).get_aabb()
		var t := m.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform
		var box := t * a
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	m.free()
	if absf(lo) > 0.03:
		return "les pieds ne sont pas au sol (bas à %.3f m)" % lo
	if absf(hi - Proportions.CHARACTER_HEIGHT) > Proportions.CHARACTER_HEIGHT * 0.08:
		return "hauteur %.2f m au lieu de %.2f m" % [hi, Proportions.CHARACTER_HEIGHT]
	return ""


func _shown_faces(m: PersonModel) -> Array[String]:
	var out: Array[String] = []
	for f: String in m.rig._faces:
		for pm: Array in m.rig._faces[f]:
			if (pm[1] as MeshInstance3D).visible and str(pm[0]) == "tete_peau" and not out.has(f):
				out.append(f)
	return out


## Les neuf visages (#315) : chaque personnage les a tous ; un seul se voit à la fois.
func test_les_neuf_visages() -> String:
	var m := _model("maire")
	await _settle()
	var msg := ""
	if m.rig == null:
		msg = "le maire n'a pas son modèle"
	else:
		for f: String in ["neutre", "content", "fache", "etonne", "endormi", "gene", "mefiant", "ennuye", "ebloui"]:
			if not m.rig._faces.has(f):
				msg = "visage absent : " + f
		if msg == "" and _shown_faces(m).size() != 1:
			msg = "visages montrés ensemble : %s" % str(_shown_faces(m))
	m.free()
	return msg


## Changer d'expression change le visage, pendant un clignement (jamais deux visages, jamais de visage sans peau).
func test_l_expression_change_le_visage() -> String:
	var m := _model("agent")
	await _settle()
	if m.rig == null:
		m.free()
		return "l'agent n'a pas son modèle"
	m.set_expression("enerve")
	var msg := ""
	var t := 0.0
	while t < PersonRig.BLINK * 2.0:
		m.rig.update(1.0 / 60.0)
		t += 1.0 / 60.0
		if _shown_faces(m).size() != 1:
			msg = "pendant le clignement : %s" % str(_shown_faces(m))
			break
	var shown := _shown_faces(m)
	if msg == "" and (shown.size() != 1 or shown[0] != "fache"):
		msg = "« enerve » montre %s au lieu du visage fâché" % str(shown)
	m.free()
	return msg
