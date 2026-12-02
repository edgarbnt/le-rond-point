class_name DebugOverlay
extends CanvasLayer
## Affichage de débogage (touche F3) : images par seconde, réseau, joueur local, erreurs.
## Une notification apparaît aussi quand un rapport de bug est créé (F8).

var _label: Label
var _toast: Label
var _toast_time := 0.0


func _ready() -> void:
	layer = 100
	add_to_group("debug_overlay")
	_label = Label.new()
	_label.position = Vector2(12, 60)
	_label.add_theme_font_override("font", Fonts.mono())
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	add_child(_label)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.position.y -= 90
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_color", Color.WHITE)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 5)
	_toast.visible = false
	add_child(_toast)
	BugReport.created.connect(func(folder: String) -> void:
		_toast.text = "Rapport de bug enregistré : " + folder
		_toast.visible = true
		_toast_time = 6.0)


## Affiche un message quelques secondes en bas de l'écran (ex. l'adresse à donner aux amis).
static func notify(text: String, seconds := 8.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for o in tree.get_nodes_in_group("debug_overlay"):
		(o as DebugOverlay).show_toast(text, seconds)


func show_toast(text: String, seconds := 6.0) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_time = seconds


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		_label.visible = not _label.visible
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), _label.visible)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.visible = _toast_time > 0.0
	if not _label.visible:
		return
	var me: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			me = p
	var amb := get_tree().get_first_node_in_group("ambiance") as Ambiance
	var objs: Props = null
	for n in get_tree().get_nodes_in_group("bug_state"):
		if n is Props:
			objs = n
	var lines := [
		"%d i/s · GPU %.1f ms · CPU %.1f ms · %s" % [Engine.get_frames_per_second(),
			RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
			RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()),
			RenderingServer.get_video_adapter_name()],
		"Image : %s · %s" % [Quality.describe(), RenderingServer.get_current_rendering_method()],
		"Réseau : %s" % _network_line(),
		"Joueurs : %d" % get_tree().get_nodes_in_group("player").size(),
		"Position : %s" % (str(me.global_position.snapped(Vector3(0.1, 0.1, 0.1))) if me != null else "—"),
		"Erreurs : %d · avertissements : %d" % [Log.error_count, Log.warning_count],
		"Journal : %s" % ProjectSettings.globalize_path(Log.path),
		"Ambiance : %s" % (amb.describe() if amb != null else "—"),
		"Objets : %s" % (objs.describe() if objs != null else "—"),
		"Relation : %s" % (Relations.current().describe_near(me, multiplayer.get_unique_id()) if Relations.current() != null else "—"),
		"Statistiques : %s" % (Stats.current().describe(multiplayer.get_unique_id()) if Stats.current() != null else "—"),
		"F4 : expression suivante · F5 : +1 h · F6 : saison suivante · F7 : étape suivante de la quête",
		"F8 : rapport de bug · F9 : qualité de l'image",
	]
	_label.text = "\n".join(lines)


## Mode réseau (anciennement l'encart en haut à gauche) : l'hôte y lit l'adresse à donner aux amis.
func _network_line() -> String:
	if not Net.is_online():
		return "solo"
	if multiplayer.is_server():
		var ips := Net.lan_addresses()
		return "hôte · adresse à donner aux amis : %s" % (ips[0] if ips.size() > 0 else "pas de réseau local détecté")
	return "client %d" % multiplayer.get_unique_id()
