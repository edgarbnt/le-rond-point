extends SceneTree
## Le rapport du contrôle géométrique du décor (ticket #160) : `tools/godot.sh decor [assemblage]`.


func _initialize() -> void:
	await process_frame
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a
	var total := 0
	for name: String in DecorAssemblies.all():
		if only != "" and name != only:
			continue
		var root := DecorAssemblies.build(name)
		var t := Time.get_ticks_msec()
		var errors := DecorAssemblies.errors_of(name, root)
		print(DecorCheck.report(name, errors) + "   (%d pièces, %d ms)" % [DecorCheck.pieces(root).size(), Time.get_ticks_msec() - t])
		total += errors.size()
		root.free()
	print("Décor : %d erreur(s) au total" % total)
	quit()
