class_name Bench
extends Node
## Le banc de mesure des performances (ticket #319, docs/systemes/05-image.md) : `--banc` (ou `tools/godot.sh banc`).
## Pour chaque niveau de qualité, il pose la caméra sur les vues les plus chargées du village, laisse le rendu se
## stabiliser, puis mesure : temps d'image moyen et du 1 % le plus lent, temps GPU, appels de dessin, triangles.
## Le verdict compare au but du niveau (60 i/s en « haut », 30 i/s en « bas »). Le rapport va dans le journal et dans
## user://banc.txt ; le réglage du joueur n'est pas touché. La synchronisation verticale est coupée pendant la mesure.
##
##   --banc                  les trois niveaux
##   --banc=bas,haut         seulement ceux-là

const WARMUP := 1.5  ## secondes avant de mesurer une vue (shaders compilés, ombres posées)
const MEASURE := 4.0  ## secondes de mesure par vue
const REPORT := "user://banc.txt"
## Le but de chaque niveau, en millisecondes par image (docs/systemes/05-image.md : les machines visées).
const TARGET_MS := {"bas": 1000.0 / 30.0, "moyen": 1000.0 / 45.0, "haut": 1000.0 / 60.0}
## Les vues mesurées : la place au cadrage de la maquette, la place vue d'en haut comme en jeu, le village depuis les
## champs (tout le décor et la campagne), la rue de l'église (maisons et tilleuls de près).
const VIEWS := [
	{"nom": "place", "vue": "0,1.7,6.6:0,3.2,-6"},
	{"nom": "place en jeu", "vue": "0,9,14:0,0,-2"},
	{"nom": "village depuis les champs", "vue": "-20,6,40:-5,0,10"},
	{"nom": "rue de l'église", "vue": "-4,1.8,-4:-12,4,-17"},
]

var levels: Array[String] = []
var results: Array[Dictionary] = []
var _camera: Camera3D
var _level := 0
var _view := 0
var _t := 0.0
var _frames: PackedFloat32Array = []
var _gpu := 0.0
var _draws := 0
var _triangles := 0
var _objects := 0
var _saved_vsync := DisplayServer.VSYNC_ENABLED


## Les niveaux demandés par l'argument (`--banc`, `--banc=bas,haut`), dans l'ordre (pur).
static func parse_levels(arg: String) -> Array[String]:
	var out: Array[String] = []
	for l in arg.split(",", false):
		if Quality.LEVELS.has(l.strip_edges()) and not out.has(l.strip_edges()):
			out.append(l.strip_edges())
	if out.is_empty():
		out.assign(Quality.LEVELS)
	return out


## Le 1 % le plus lent : la moyenne des temps d'image du dernier centile (pur). C'est lui qu'on sent (saccades).
static func slow_percentile(frames: PackedFloat32Array) -> float:
	if frames.is_empty():
		return 0.0
	var sorted := frames.duplicate()
	sorted.sort()
	var n := maxi(1, int(ceil(sorted.size() * 0.01)))
	var sum := 0.0
	for i in n:
		sum += sorted[sorted.size() - 1 - i]
	return sum / n


## Le verdict d'une mesure (pur) : « tenu » si la moyenne tient le but et que le 1 % lent reste sous une fois et demie.
static func verdict(level: String, mean_ms: float, slow_ms: float) -> String:
	var target := float(TARGET_MS.get(level, 1000.0 / 30.0))
	if mean_ms <= target and slow_ms <= target * 1.5:
		return "tenu"
	return "trop lent" if mean_ms > target else "saccades"


func _init(wanted: Array[String] = []) -> void:
	name = "Banc"
	levels = wanted if not wanted.is_empty() else parse_levels("")
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_camera = Camera3D.new()
	_camera.name = "CameraBanc"
	_camera.fov = 50.0
	_camera.far = 400.0
	add_child(_camera)
	Log.info("banc", "Banc de mesure : %s, sur %s (%s)" % [", ".join(levels), RenderingServer.get_video_adapter_name(),
		RenderingServer.get_current_rendering_method()])
	_start_view()


## Les plus gros consommateurs de triangles du village (tous visibles, sans compter les ombres) : de quoi savoir quoi
## alléger d'abord. Regroupés par modèle (le nom du nœud sans son numéro).
func _log_heaviest() -> void:
	var by := {}
	var nodes := {}
	var total := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var count := 1
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			mesh = (g as MultiMeshInstance3D).multimesh.mesh
			count = (g as MultiMeshInstance3D).multimesh.visible_instance_count
			if count < 0:
				count = (g as MultiMeshInstance3D).multimesh.instance_count
		if mesh == null:
			continue
		var tris := 0
		for i in mesh.get_surface_count():
			var idx: Variant = mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] if mesh is ArrayMesh or mesh is PrimitiveMesh else null
			tris += (idx as PackedInt32Array).size() / 3 if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty() \
				else (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var key := _family(g)
		var top := _top(g)
		nodes[top] = int(nodes.get(top, 0)) + (1 if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 2)
		by[key] = int(by.get(key, 0)) + tris * count
		total += tris * count
	var keys := by.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(by[a]) > int(by[b]))
	Log.info("banc", "Triangles du village (sans les ombres) : %d" % total)
	for k: Variant in keys.slice(0, 14):
		Log.info("banc", "  %8d  %s" % [int(by[k]), k])
	# les appels de dessin : un par objet dessiné, plus un par découpe d'ombre s'il en projette une (compté double ici)
	var heavy := nodes.keys()
	heavy.sort_custom(func(a: Variant, b: Variant) -> bool: return int(nodes[a]) > int(nodes[b]))
	var calls := 0
	for k: Variant in heavy:
		calls += int(nodes[k])
	Log.info("banc", "Objets dessinés (ombre comptée double) : %d" % calls)
	for k: Variant in heavy.slice(0, 14):
		Log.info("banc", "  %8d  %s" % [int(nodes[k]), k])


## La famille d'un nœud dessiné : le chemin depuis le village, sans les numéros (« Village/Maison/Toit »).
static func _family(g: Node) -> String:
	var parts: Array[String] = []
	var n := g
	while n != null and parts.size() < 3 and str(n.name) != "Village" and str(n.name) != "Main":
		var nm := str(n.name)
		if nm.begins_with("@"):
			nm = nm.get_slice("@", 1)
		parts.push_front(nm.rstrip("0123456789_"))
		n = n.get_parent()
	return "/".join(parts)


## Le groupe d'un nœud dessiné : son ancêtre juste sous le village ou la scène, sans numéro (« Maison », « Fanions »).
static func _top(g: Node) -> String:
	var n := g
	while n.get_parent() != null and not str(n.get_parent().name) in ["Village", "Main", "root"]:
		n = n.get_parent()
	var nm := str(n.name)
	if nm.begins_with("@"):
		nm = nm.get_slice("@", 1)
	if nm == "Node3D" or nm == "MeshInstance3D":  # (un groupe sans nom : on le nomme par ce qu'il dessine)
		var leaf := str(g.name)
		return "%s/%s" % [nm, (leaf.get_slice("@", 1) if leaf.begins_with("@") else leaf).rstrip("0123456789_")]
	return nm.rstrip("0123456789_") + ("" if n.get_parent() == null else " (" + str(n.get_parent().name) + ")")


func _start_view() -> void:
	if _view == 0:
		Quality.set_level(levels[_level], false)
	var spec := str(VIEWS[_view]["vue"])
	var at := spec.get_slice(":", 0).split_floats(",")
	var to := spec.get_slice(":", 1).split_floats(",")
	_camera.look_at_from_position(Vector3(at[0], at[1], at[2]), Vector3(to[0], to[1], to[2]))
	_camera.make_current()
	_t = 0.0
	_frames = PackedFloat32Array()
	_gpu = 0.0
	_draws = 0
	_triangles = 0
	_objects = 0


func _process(delta: float) -> void:
	if _level >= levels.size():
		return
	_camera.make_current()  # (la caméra du joueur ne reprend pas la main pendant la mesure)
	_t += delta
	if _t < WARMUP:
		return
	if results.is_empty() and _frames.is_empty():
		_log_heaviest()  # (après la mise en route : les personnages ont reçu leur modèle de la fabrique)
	_frames.append(delta * 1000.0)
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_draws = maxi(_draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_triangles = maxi(_triangles, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	_objects = maxi(_objects, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	if _t < WARMUP + MEASURE:
		return
	_record()
	_view += 1
	if _view >= VIEWS.size():
		_view = 0
		_level += 1
	if _level >= levels.size():
		_finish()
	else:
		_start_view()


func _record() -> void:
	var sum := 0.0
	for f in _frames:
		sum += f
	var mean := sum / maxf(_frames.size(), 1.0)
	var slow := slow_percentile(_frames)
	var level := levels[_level]
	var r := {"niveau": level, "vue": VIEWS[_view]["nom"], "moyenne_ms": mean, "lent_ms": slow,
		"gpu_ms": _gpu / maxf(_frames.size(), 1.0), "appels": _draws, "triangles": _triangles, "objets": _objects,
		"verdict": verdict(level, mean, slow)}
	results.append(r)
	Log.info("banc", line(r))


## Une ligne du rapport (pur).
static func line(r: Dictionary) -> String:
	return "BANC %s · %s : %.1f ms (%.0f i/s), 1 %% lent %.1f ms, GPU %.1f ms · %d appels, %d triangles, %d objets · %s" % [
		r["niveau"], r["vue"], r["moyenne_ms"], 1000.0 / maxf(float(r["moyenne_ms"]), 0.001), r["lent_ms"],
		r["gpu_ms"], r["appels"], r["triangles"], r["objets"], r["verdict"]]


func _finish() -> void:
	DisplayServer.window_set_vsync_mode(_saved_vsync)
	var text := "Banc de mesure du %s · %s · %s\n" % [Time.get_datetime_string_from_system(),
		RenderingServer.get_video_adapter_name(), OS.get_name()]
	for r in results:
		text += line(r) + "\n"
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	Log.info("banc", "Rapport écrit : %s" % ProjectSettings.globalize_path(REPORT))
	get_tree().quit()
