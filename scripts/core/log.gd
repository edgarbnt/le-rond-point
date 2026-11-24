extends Node
## Journal du jeu (autoload « Log »).
##
## - Log.info("reseau", "Joueur connecté") / debug / warn / error
## - Écrit dans user://logs/partie_AAAAMMJJ_HHMMSS.log (les 10 dernières parties sont gardées)
## - Capture aussi les erreurs et avertissements du moteur (push_error, erreurs de script…)
## - Garde les 500 dernières lignes en mémoire pour les rapports de bug (F8)
##
## Emplacement de user:// : Windows %APPDATA%\Godot\app_userdata\Le Rond-Point,
## Linux ~/.local/share/godot/app_userdata/Le Rond-Point, macOS ~/Library/Application Support/Godot/app_userdata/Le Rond-Point

enum Level { DEBUG, INFO, WARN, ERROR }
const LEVEL_NAMES := ["DEBUG", "INFO ", "WARN ", "ERREUR"]
const LOG_DIR := "user://logs"
const KEEP_FILES := 10
const BUFFER_LINES := 500

var min_level := Level.DEBUG
var path := ""  ## fichier de la partie en cours
var error_count := 0
var warning_count := 0
var _file: FileAccess
var _buffer: PackedStringArray = []
var _mutex := Mutex.new()
var _capture: EngineCapture


## Reçoit les erreurs du moteur (appelé possiblement depuis d'autres fils d'exécution).
class EngineCapture extends Logger:
	var owner_log: Node

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtrace: Array[ScriptBacktrace]) -> void:
		var text := rationale if rationale != "" else code
		var where := "%s:%d (%s)" % [file.get_file(), line, function]
		var is_warning := error_type == Logger.ERROR_TYPE_WARNING
		owner_log.call("_from_engine", is_warning, "%s · %s" % [text, where])

	func _log_message(_message: String, _error: bool) -> void:
		pass  # les print() du jeu passent déjà par Log ; on ne double pas


func _enter_tree() -> void:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	_rotate()
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	path = "%s/partie_%s.log" % [LOG_DIR, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	_capture = EngineCapture.new()
	_capture.owner_log = self
	OS.add_logger(_capture)
	info("jeu", "Le Rond-Point %s · Godot %s · %s · %s" % [
		ProjectSettings.get_setting("application/config/version", "?"),
		Engine.get_version_info().get("string", "?"), OS.get_name(),
		"sans écran" if DisplayServer.get_name() == "headless" else "avec écran"])


func _exit_tree() -> void:
	if _capture != null:
		OS.remove_logger(_capture)
	if _file != null:
		_file.close()


func debug(category: String, message: String) -> void:
	_write(Level.DEBUG, category, message)


func info(category: String, message: String) -> void:
	_write(Level.INFO, category, message)


func warn(category: String, message: String) -> void:
	_write(Level.WARN, category, message)


func error(category: String, message: String) -> void:
	_write(Level.ERROR, category, message)


## Les dernières lignes, pour les rapports de bug.
func recent_lines() -> PackedStringArray:
	_mutex.lock()
	var copy := _buffer.duplicate()
	_mutex.unlock()
	return copy


func _from_engine(is_warning: bool, text: String) -> void:
	_write(Level.WARN if is_warning else Level.ERROR, "moteur", text, false)


func _write(level: Level, category: String, message: String, echo := true) -> void:
	if level < min_level:
		return
	var peer := 0
	if is_inside_tree() and multiplayer != null and multiplayer.has_multiplayer_peer():
		peer = multiplayer.get_unique_id()
	var t := Time.get_datetime_string_from_system(false, true)
	var ms := Time.get_ticks_msec() % 1000
	var line := "%s.%03d [%s] [%s] (j%d) %s" % [t, ms, LEVEL_NAMES[level], category, peer, message]
	_mutex.lock()
	if level == Level.ERROR:
		error_count += 1
	elif level == Level.WARN:
		warning_count += 1
	_buffer.append(line)
	if _buffer.size() > BUFFER_LINES:
		_buffer = _buffer.slice(_buffer.size() - BUFFER_LINES)
	if _file != null:
		_file.store_line(line)
		_file.flush()
	_mutex.unlock()
	if echo:  # la console reçoit nos messages ; ceux du moteur y sont déjà
		if level >= Level.WARN:
			printerr(line)
		else:
			print(line)


func _rotate() -> void:
	var files := Array(DirAccess.get_files_at(LOG_DIR)).filter(func(f: String) -> bool: return f.ends_with(".log"))
	files.sort()
	while files.size() >= KEEP_FILES:
		DirAccess.remove_absolute("%s/%s" % [LOG_DIR, files.pop_front()])
