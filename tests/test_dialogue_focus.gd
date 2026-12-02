extends RefCounted
## L'écran de dialogue (tickets #193, #237) : le personnage en grand, seul, de face, son nom au-dessus.

const PM := preload("res://scripts/world/person_model.gd")
const FocusScript := preload("res://scripts/ui/dialogue_focus.gd")

var tree: SceneTree


func test_le_portrait_est_un_double_seul_et_de_face() -> String:
	var m: Node3D = PM.new()
	m.add_to_group("pnj")
	m.rotation.y = 2.0
	tree.root.add_child(m)
	var f: CanvasLayer = FocusScript.new()
	tree.root.add_child(f)
	await tree.process_frame
	f._show_double(m, "Kévin Dumoulin · 24 ans")
	var d: Node3D = f._double
	var msg := ""
	if d == null or d == m:
		msg = "un double du personnage, pas le personnage lui-même"
	elif d.is_in_group("pnj"):
		msg = "le double n'est dans aucun groupe (le village ne le prend pas pour un habitant)"
	elif not d.transform.basis.is_equal_approx(Basis.IDENTITY):
		msg = "le double est de face"
	elif f._name != "Kévin Dumoulin":
		msg = "son nom au-dessus (%s)" % f._name
	f.queue_free()
	m.queue_free()
	await tree.process_frame
	return msg
