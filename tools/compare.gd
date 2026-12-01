extends SceneTree
## Compare deux séries de captures (ticket #164), appelé par tools/captures.py :
##   godot --headless -s res://tools/compare.gd -- AVANT APRES DIFF nom1 nom2…
## Pour chaque nom : une ligne « nom<TAB>état<TAB>part<TAB>zone » ; l'image de différence dans DIFF/nom.png.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("usage : -- AVANT APRES DIFF noms…")
		quit(2)
		return
	var differ: GDScript = load("res://scripts/core/image_diff.gd")
	DirAccess.make_dir_recursive_absolute(args[2])
	for name: String in args.slice(3):
		var before := Image.load_from_file(args[0].path_join(name + ".png")) if FileAccess.file_exists(args[0].path_join(name + ".png")) else null
		var after := Image.load_from_file(args[1].path_join(name + ".png")) if FileAccess.file_exists(args[1].path_join(name + ".png")) else null
		if after == null:
			print("%s\tmanquante\t\t" % name)
			continue
		if before == null:
			print("%s\tnouvelle\t\t" % name)
			continue
		var r: Dictionary = differ.call("compare", before, after)
		if int(r["changes"]) == 0:
			print("%s\tidentique\t0\t" % name)
			continue
		(r["image"] as Image).save_png(args[2].path_join(name + ".png"))
		var z: Rect2i = r["zone"]
		print("%s\t%s\t%f\t%d,%d %dx%d" % [name, "taille" if r["tailles_differentes"] else "changee", float(r["part"]),
			z.position.x, z.position.y, z.size.x, z.size.y])
	quit(0)
