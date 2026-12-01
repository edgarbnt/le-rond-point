extends SceneTree
## La planche catalogue du kit Blender (ticket #214) : chaque modèle de assets/modeles/ rendu sous 4 angles (trois
## quarts avant gauche et droit, trois quarts arrière, de haut), dans la lumière du jeu, sur le sol peint ; une image
## par modèle (2 × 2), à regarder avant d'utiliser le modèle. Lancé par `tools/godot.sh planche [modèles…]`.
## (Les classes du jeu sont chargées à l'exécution : en mode script, elles se compilent avant les autoloads.)

var out_dir := ""
var cam: Camera3D
var stage: Node3D
const VIEWS := [Vector3(-0.8, 0.5, 1.0), Vector3(0.9, 0.5, 1.0), Vector3(-0.7, 0.55, -1.0), Vector3(0.35, 1.6, 0.6)]
const CELL := Vector2i(480, 360)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	var names: Array = args.slice(1)
	if names.is_empty():
		for f in DirAccess.get_files_at("res://assets/modeles/"):
			if f.ends_with(".glb"):
				names.append(f.get_basename())
	var models: GDScript = load("res://scripts/core/models.gd")
	var amb: Node = load("res://scripts/world/ambiance.gd").new()
	root.add_child(amb)
	amb.call("set_season", "projet")
	amb.call("set_hour", 11.0, false)
	var painted: GDScript = load("res://scripts/core/painted.gd")
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = painted.call("material", Color("9cc27e"))
	root.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	for n: String in names:
		var model := Node3D.new()  # « eglise_murs+eglise_toit » : plusieurs modèles ensemble (un bâtiment entier)
		for part in n.split("+"):
			model.add_child(models.call("instance", part))
		root.add_child(model)
		var box := _aabb(model)
		var sheet := Image.create(CELL.x * 2, CELL.y * 2, false, Image.FORMAT_RGB8)
		for i in VIEWS.size():
			var dir: Vector3 = VIEWS[i].normalized()
			var c := box.get_center()
			cam.position = c + dir * box.size.length() * 0.5 / tan(deg_to_rad(cam.fov / 2.0)) * 1.08
			cam.look_at(c, Vector3.UP)
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(CELL.x, CELL.y)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % 2) * CELL.x, (i / 2) * CELL.y))
		sheet.save_png("%s/%s.png" % [out_dir, n.replace("+", "_et_")])
		print("planche : ", n)
		model.queue_free()
		await process_frame
	quit()


func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible:
			continue
		var b := mi.global_transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
