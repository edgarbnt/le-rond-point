extends RefCounted
## Le portrait de l'écran de conversation en grand (tickets #193, #237) : on y voit l'habitant qui parle, un seul
## modèle, un seul visage (bug du 08/12 : depuis les personnages de la fabrique, #314, la copie se reconstruisait et
## montrait deux modèles l'un dans l'autre, dont un avec tous ses visages).

const PM := preload("res://scripts/world/person_model.gd")
const DialogueScript := preload("res://scripts/ui/dialogue.gd")

var tree: SceneTree


func test_le_portrait_montre_l_habitant() -> String:
	var npc: PersonModel = PM.new()
	npc.set_meta("habitant", "kevin")
	npc.glasses = true
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	for i in 2:
		await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()
	DialogueFocus.forced_style = DialogueFocus.BIG  # (le portrait : la conversation en grand, ticket #349)
	DialogueScript.say(npc, "Bonjour.", "Kévin Dumoulin · 24 ans")
	await tree.process_frame
	dlg.focus(npc)
	for i in 3:
		await tree.process_frame
	var msg := ""
	var p := f._double as PersonModel
	if p == null:
		msg = "pas de portrait"
	elif npc.rig != null and p.rig == null:
		msg = "le portrait n'a pas le modèle de la fabrique"
	elif p.find_children("*", "Skeleton3D", true, false).size() != 1:
		msg = "le portrait a %d modèles de la fabrique" % p.find_children("*", "Skeleton3D", true, false).size()
	elif not p.glasses or p.get_meta("habitant", "") != "kevin":
		msg = "le portrait n'a pas l'apparence de l'habitant"
	else:
		var shown := 0
		for mi: Node in p.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.is_visible_in_tree() and f._cam.is_position_in_frustum(m.global_transform * m.get_aabb().get_center()):
				shown += 1
		if shown == 0:
			msg = "rien du portrait n'est dans le cadre"
		# la peau translucide effaçait tout le personnage dans l'écran à fond transparent (Forward+)
		for mi: Node in p.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for k in (m.mesh.get_surface_count() if m.mesh != null else 0):
				var mat := m.get_active_material(k) as StandardMaterial3D
				if mat != null and mat.subsurf_scatter_enabled:
					msg = "la peau du portrait est translucide : sur fond transparent, il disparaît"
	DialogueFocus.forced_style = ""
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg
