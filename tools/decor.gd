extends SceneTree
## Le rapport du contrôle géométrique du décor (ticket #160) : `tools/godot.sh decor [assemblage]`.
## (Les scripts du jeu sont chargés après la première image : les autoloads, dont Log, existent alors.)


func _initialize() -> void:
	await process_frame
	var assemblies: GDScript = load("res://scripts/core/decor_assemblies.gd")
	var check: GDScript = load("res://scripts/core/decor_check.gd")
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a
	var total := 0
	for name: String in assemblies.all():
		if only != "" and name != only:
			continue
		var root: Node3D = assemblies.build(name)
		var t := Time.get_ticks_msec()
		var errors: Array = assemblies.errors_of(name, root)
		print(check.report(name, errors) + "   (%d pièces, %d ms)" % [check.pieces(root).size(), Time.get_ticks_msec() - t])
		total += errors.size()
		root.free()
	print("Décor : %d erreur(s) au total" % total)
	quit()
