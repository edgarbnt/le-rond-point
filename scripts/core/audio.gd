class_name Audio
extends Node
## Le son du jeu (tickets #280, #283 ; docs/systemes/07-son.md), nœud « Audio » (un par ordinateur : le son est local).
##
##   Audio.play("tamponner", position)      un bruitage dans l'espace (variante et hauteur au hasard)
##   Audio.play("notification")             un son d'interface (sans position)
##
## Bus : Musique, Ambiance, Effets, Voix, Interface (volumes dans user://reglages.cfg, section « son »).
## Sons : data/sons.json (nom -> bus, volume, variantes, hauteur, boucle), fichiers assets/sons/<nom>_<n>.ogg.
## Ambiances : la place (toujours), le carrefour (plus fort près de lui), la nuit (grillons), la mairie (dedans) ;
## la cloche sonne les heures. La musique et les ambiances baissent pendant une conversation.

const BUSES: Array[String] = ["Musique", "Ambiance", "Effets", "Voix", "Interface"]
const DATA_PATH := "res://data/sons.json"
const DIR := "res://assets/sons/"
const POOL_3D := 24
const POOL_2D := 8
const DUCK_DB := -9.0  ## musique et ambiances pendant une conversation
const CROSSROADS := Vector3(7.0, 0, 3.0)
const CHURCH := Vector3(-11.0, 6.0, -17.5)

static var data := {}
static var _streams := {}  ## « nom_n » -> AudioStream
static var _volumes := {}  ## bus -> volume retenu (dB)

var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _next3d := 0
var _next2d := 0
var _loops := {}  ## nom -> AudioStreamPlayer
var _duck := 0.0
var _hour := -1


func _init() -> void:
	name = "Audio"


func _ready() -> void:
	add_to_group("audio")
	setup_buses()
	_load_data()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 28.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool2d.append(p)


static func current() -> Audio:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("audio") as Audio if tree != null else null


## Les bus (créés une fois), avec les volumes retenus.
static func setup_buses() -> void:
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
		_volumes[b] = linear_to_db(float(cfg.get_value("son", b.to_lower(), 1.0)))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), _volumes[b])


static func _load_data() -> void:
	if not data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
	data = (parsed as Dictionary).get("sons", {}) if parsed is Dictionary else {}


static func stream(sound: String, variant: int) -> AudioStream:
	var key := "%s_%d" % [sound, variant]
	if not _streams.has(key):
		var path := DIR + key + ".ogg"
		_streams[key] = load(path) if ResourceLoader.exists(path) else null
	return _streams[key]


## Joue un son : dans l'espace si `at` est donné, sinon à plat (interface). Sans nœud Audio (tests), rien.
static func play(sound: String, at := Vector3.INF, volume_db := 0.0) -> void:
	var a := current()
	if a != null:
		a._play(sound, at, volume_db)


func _play(sound: String, at: Vector3, volume_db: float) -> void:
	var d: Dictionary = data.get(sound, {})
	if d.is_empty():
		return
	var s := stream(sound, randi() % maxi(int(d.get("variantes", 1)), 1))
	if s == null:
		return
	var pitch := 1.0 + randf_range(-1.0, 1.0) * float(d.get("hauteur", 0.0))
	var db := float(d.get("volume", 0.0)) + volume_db
	if at == Vector3.INF:
		var p := _pool2d[_next2d]
		_next2d = (_next2d + 1) % _pool2d.size()
		p.stream = s
		p.bus = str(d.get("bus", "Effets"))
		p.volume_db = db
		p.pitch_scale = pitch
		p.play()
	else:
		var p := _pool3d[_next3d]
		_next3d = (_next3d + 1) % _pool3d.size()
		p.stream = s
		p.bus = str(d.get("bus", "Effets"))
		p.volume_db = db
		p.pitch_scale = pitch
		p.global_position = at
		p.play()


# ---------------------------------------------------------------- ambiances, cloche, baisse pendant les conversations

func _process(delta: float) -> void:
	var focus := DialogueFocus.current()
	var talking := focus != null and focus.is_open()
	_duck = move_toward(_duck, DUCK_DB if talking else 0.0, delta * 18.0)
	for b in ["Musique", "Ambiance"]:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, _base_db(b) + _duck)
	var me := _me()
	var village := get_tree().get_first_node_in_group("village") as Village
	if me == null or village == null:
		return
	var amb := get_tree().get_first_node_in_group("ambiance") as Ambiance
	var night := amb != null and Ambiance.is_night(amb.hour)
	var d_cross := Vector2(me.global_position.x - CROSSROADS.x, me.global_position.z - CROSSROADS.z).length()
	_loop("amb_place", 0.0 if not night else -6.0, delta)
	_loop("amb_carrefour", lerpf(0.0, -24.0, clampf(d_cross / 22.0, 0.0, 1.0)), delta)
	_loop("amb_nuit", 0.0 if night else -60.0, delta)
	_loop("amb_mairie", 0.0 if village._inside_local else -60.0, delta)
	if amb != null:  # la cloche de l'église sonne les heures (de 8 h à 20 h)
		var h := int(floor(amb.hour))
		if _hour >= 0 and h != _hour and h >= 8 and h <= 20:
			play("cloche", CHURCH)
		_hour = h


func _loop(sound: String, target_db: float, delta: float) -> void:
	var d: Dictionary = data.get(sound, {})
	if d.is_empty():
		return
	var p: AudioStreamPlayer = _loops.get(sound)
	if p == null:
		var s := stream(sound, 0)
		if s == null:
			return
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		p = AudioStreamPlayer.new()
		p.stream = s
		p.bus = str(d.get("bus", "Ambiance"))
		p.volume_db = -60.0
		add_child(p)
		p.play()
		_loops[sound] = p
	var want := float(d.get("volume", 0.0)) + target_db
	p.volume_db = move_toward(p.volume_db, want, delta * 20.0)  # fondus doux


func _base_db(bus: String) -> float:
	return float(_volumes.get(bus, 0.0))


func _me() -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null
