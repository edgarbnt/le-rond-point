extends RefCounted
## Visages peints : textures par expression, changement d'expression.

const FA := preload("res://scripts/world/face_art.gd")
const PM := preload("res://scripts/world/person_model.gd")

var tree: SceneTree


func test_chaque_expression_a_sa_texture() -> String:
	var seen := {}
	for e: String in FA.EXPRESSIONS:
		var t: ImageTexture = FA.texture(Color("f0c9a6"), e)
		if t == null or t.get_width() != FA.SIZE:
			return "texture absente pour %s" % e
		var img := t.get_image()
		img.clear_mipmaps()
		var h := hash(img.get_data())
		if seen.has(h):
			return "%s et %s ont le même visage" % [e, seen[h]]
		seen[h] = e
	return ""


func test_textures_en_cache() -> String:
	var a: ImageTexture = FA.texture(Color("d9a07a"), "fier", true)
	var b: ImageTexture = FA.texture(Color("d9a07a"), "fier", true)
	var c: ImageTexture = FA.texture(Color("d9a07a"), "fier", false)
	if a != b:
		return "la même combinaison doit réutiliser la texture"
	return "" if a != c else "les lunettes doivent donner une autre texture"


func test_les_yeux_sont_peints() -> String:
	var img: Image = FA.new().paint(Color("f0c9a6"), "content")
	# centre de l'œil gauche (planche : 84, 112, agrandi de 1,3 autour de 128, 140), à la taille de l'image
	var eye := ((Vector2(84, 112) - Vector2(128, 140)) * 1.3 + Vector2(128, 140)) * FA.SIZE / 256.0
	var c := img.get_pixelv(Vector2i(eye))
	return "" if c.get_luminance() < 0.3 else "pas d'œil sombre à l'endroit attendu (%s)" % c


func test_set_expression_change_le_visage() -> String:
	var m: Node3D = PM.new()
	m.apply_role("adjoint")
	tree.root.add_child(m)
	var face: MeshInstance3D = m.head.get_node("Visage")
	var before := face.material_override
	m.set_expression("panique")
	var after := face.material_override
	var ok: bool = m.expression == "panique" and before != after
	m.free()
	return "" if ok else "le matériau du visage n'a pas changé"


func test_expression_inconnue_repli_sur_content() -> String:
	var m: Node3D = PM.new()
	tree.root.add_child(m)
	var warnings := Log.warning_count
	m.set_expression("hilare")
	var ok: bool = m.expression == "content" and Log.warning_count == warnings + 1
	m.free()
	return "" if ok else "repli attendu sur « content » avec un avertissement"


func test_endormi_affiche_les_z() -> String:
	var m: Node3D = PM.new()
	m.expression = "endormi"
	tree.root.add_child(m)
	var z: Label3D = m.head.get_node("Zzz")
	var asleep := z.visible
	m.set_expression("content")
	var ok := asleep and not z.visible
	m.free()
	return "" if ok else "les « Z » doivent suivre l'expression endormi"


func test_pinçon_dort() -> String:
	var v: Node3D = load("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var ok: bool = v.npcs["conseil_0"].expression == "endormi" and v.npcs["maire"].expression == "content"
	v.free()
	return "" if ok else "Gérard Pinçon doit dormir, les autres sourire"
