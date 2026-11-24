extends Node3D
## Point d'entrée : lumière, village, joueur, caméra.
## Arguments utiles, à passer après « -- » (voir tools/godot.sh) :
##   --screenshot=/chemin.png   capture une image puis quitte
##   --autowalk=2.5             marche tout droit pendant N secondes de jeu
##   --spawn=x,z                position de départ du joueur
##   --yaw=0.6                  angle de la caméra (radians)
##   --shot-at=1.0              moment de la capture (secondes de jeu)

var player: Player
var rig: CameraRig
var village: Village
var _args := {}
var _sim_time := 0.0
var _shooting := false


func _ready() -> void:
	_args = _parse_args()
	_build_environment()
	village = Village.new()
	add_child(village)
	player = Player.new()
	player.position = Vector3(0, 0, 2)
	if _args.has("spawn"):
		var p := str(_args["spawn"]).split(",")
		player.position = Vector3(float(p[0]), 0, float(p[1]))
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	if _args.has("yaw"):
		rig.yaw = float(_args["yaw"])
	add_child(rig)
	player.camera_rig = rig
	if _args.has("autowalk"):
		player.forced_input = Vector2(0, 1)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff6e8")
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Palette.BG
	env.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 40, 0)
	sun.light_color = Color("fff0da")
	sun.light_energy = 0.78
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	add_child(sun)


func _physics_process(delta: float) -> void:
	_sim_time += delta
	if _args.has("autowalk") and _sim_time > float(_args["autowalk"]):
		player.forced_input = Vector2.ZERO
		_args.erase("autowalk")


func _process(_delta: float) -> void:
	if not _args.has("screenshot") or _shooting:
		return
	var at := float(_args.get("shot-at", 1.0))
	if _args.has("autowalk"):
		at = maxf(at, float(_args["autowalk"]) + 1.0)
	if _sim_time >= at:
		_shooting = true
		_take_screenshot(str(_args["screenshot"]))


func _take_screenshot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Capture enregistrée : ", path)
	get_tree().quit()


func _parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else "true"
	return out
