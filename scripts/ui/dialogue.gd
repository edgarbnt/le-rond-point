class_name Dialogue
extends CanvasLayer
## Dialogues en bulles tapées à la machine (nœud « Dialogues », même chemin sur tous les ordinateurs).
##
##   Dialogue.say(personnage, "Texte", "M. Calculo · bureau d'études")
##   Dialogue.say_line(personnage, "calculo_estimation")      réplique de data/dialogues.json
##
## Réseau : l'hôte fait parler les PNJ et envoie la réplique à tout le monde ; chaque ordinateur affiche la bulle
## si son joueur est à portée de voix (HEARING_DISTANCE) : tous les joueurs proches entendent, comme dans la vraie vie.
## La touche d'action est locale : elle termine la frappe, puis passe à la réplique suivante.
## Le signal letter_typed est prêt pour la voix en charabia (P15).

signal letter_typed(speaker: Node3D, character: String)
signal line_finished(speaker: Node3D)

const DATA_PATH := "res://data/dialogues.json"
const HEARING_DISTANCE := 8.0  ## mètres
const READ_TIME := 1.6  ## temps de lecture minimum après la frappe (secondes) ...
const READ_TIME_PER_CHAR := 0.045  ## ... plus un peu par lettre, avant que la bulle se ferme seule

var chars_per_second := 40.0  ## vitesse de frappe (réglable)
var received_count := 0  ## répliques reçues (même hors de portée de voix) : sert au test de coop
var _data: Dictionary = {}
var _queues: Dictionary = {}  ## personnage -> répliques en attente [{header, text}]
var _bubbles: Dictionary = {}  ## personnage -> SpeechBubble affichée
var _linger: Dictionary = {}  ## personnage -> temps restant avant fermeture automatique


## Fait parler un personnage. À appeler sur l'hôte pour les PNJ (envoyé à tous) ; en solo, partout.
static func say(speaker: Node3D, text: String, header := "") -> void:
	var d := current()
	if d == null or speaker == null:
		return
	if d.multiplayer.has_multiplayer_peer() and not d.multiplayer.is_server():
		Log.warn("dialogues", "Seul l'hôte fait parler les PNJ : réplique ignorée")
		return
	d._broadcast.rpc(d.get_path_to(speaker), header, text)


## Fait dire une réplique de data/dialogues.json (toutes ses lignes, l'une après l'autre).
## `who` : le personnage qui parle (data/dialogues.json, « personnages »), si la réplique n'en fixe pas un
## (les répliques communes à tous les PNJ). `params` remplace les {clés} du texte.
static func say_line(speaker: Node3D, line_id: String, who := "", params := {}) -> void:
	var d := current()
	if d == null:
		return
	var line: Dictionary = d._data.get("repliques", {}).get(line_id, {})
	if line.is_empty():
		Log.warn("dialogues", "Réplique inconnue : " + line_id)
		return
	var header := header_of(str(line.get("personnage", who)))
	for text: String in line.get("lignes", []):
		say(speaker, text.format(params), header)


## Comme say_line, mais seulement sur cet ordinateur et sans portée de voix (cinématiques, ticket #77).
static func say_line_local(speaker: Node3D, line_id: String) -> void:
	var d := current()
	if d == null or speaker == null:
		return
	var line: Dictionary = d._data.get("repliques", {}).get(line_id, {})
	if line.is_empty():
		Log.warn("dialogues", "Réplique inconnue : " + line_id)
		return
	var header := header_of(str(line.get("personnage", "")))
	for text: String in line.get("lignes", []):
		d._show(speaker, header, text)


## Les lignes d'une réplique (data/dialogues.json), [] si elle n'existe pas.
static func lines_of(line_id: String) -> Array:
	var d := current()
	return (d._data.get("repliques", {}).get(line_id, {}) as Dictionary).get("lignes", []) if d != null else []


## Range toutes les bulles (fin d'une cinématique).
static func clear() -> void:
	var d := current()
	if d == null:
		return
	d._queues.clear()
	for b: SpeechBubble in d._bubbles.values():
		b.queue_free()
	d._bubbles.clear()
	d._linger.clear()


## L'en-tête de bulle d'un personnage : « M. Calculo · bureau d'études ».
static func header_of(character: String) -> String:
	var d := current()
	if d == null:
		return ""
	var all: Dictionary = d._data.get("personnages", {})
	var resident := Residents.by_npc(character)  # un habitant nommé (data/habitants.json) : son nom, son métier
	if not all.has(character) and not resident.is_empty() and not str(resident["nom"]).begins_with("Un"):
		return "%s · %s" % [resident["nom"], resident.get("metier", "")]
	var who: Dictionary = all.get(character, all.get(character.rsplit("_", true, 1)[0], {}))  # « conseil_2 » → « conseil »
	if who.is_empty():  # un habitant (data/habitants.json, ticket #128) : son nom et son métier
		var h := Residents.by_npc(character)
		return "%s · %s" % [h["nom"], h.get("metier", "")] if not h.is_empty() else ""
	return "%s · %s" % [who.get("nom", "?"), who.get("fonction", "")] if who.has("fonction") else str(who.get("nom", ""))


## Une réplique existe-t-elle ? (validation des quêtes)
static func has_line(line_id: String) -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return parsed is Dictionary and (parsed as Dictionary).get("repliques", {}).has(line_id)


static func current() -> Dialogue:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("dialogues") as Dialogue if tree != null else null


func _init() -> void:
	name = "Dialogues"
	layer = 12
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		Log.error("dialogues", "Fichier illisible : " + DATA_PATH)


func _ready() -> void:
	add_to_group("dialogues")


@rpc("authority", "call_local", "reliable")
func _broadcast(speaker_path: NodePath, header: String, text: String) -> void:
	var speaker := get_node_or_null(speaker_path) as Node3D
	if speaker == null:
		return
	received_count += 1
	if not can_hear(speaker):
		return
	_show(speaker, header, text)


func _show(speaker: Node3D, header: String, text: String) -> void:
	Log.info("dialogues", "%s : « %s »" % [header, text])
	if not _queues.has(speaker):
		_queues[speaker] = []
	(_queues[speaker] as Array).append({"header": header, "text": text})
	if not _bubbles.has(speaker):
		_next(speaker)


## Le joueur de cet ordinateur est-il à portée de voix ? (Sans joueur, par exemple en capture : oui.)
func can_hear(speaker: Node3D) -> bool:
	var me: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			me = p
	return me == null or me.global_position.distance_to(speaker.global_position) <= HEARING_DISTANCE


## Bulle affichée pour ce personnage (null s'il ne parle pas).
func bubble_of(speaker: Node3D) -> SpeechBubble:
	return _bubbles.get(speaker) as SpeechBubble


func _next(speaker: Node3D) -> void:
	if _bubbles.has(speaker):
		(_bubbles[speaker] as SpeechBubble).queue_free()
		_bubbles.erase(speaker)
		_linger.erase(speaker)
	var queue: Array = _queues.get(speaker, [])
	if queue.is_empty():
		_queues.erase(speaker)
		line_finished.emit(speaker)
		return
	var line: Dictionary = queue.pop_front()
	var b := SpeechBubble.new()
	b.setup(speaker, line["header"], line["text"], chars_per_second)
	b.letter_typed.connect(func(ch: String) -> void: letter_typed.emit(speaker, ch))
	add_child(b)
	_bubbles[speaker] = b
	_linger[speaker] = READ_TIME + READ_TIME_PER_CHAR * String(line["text"]).length()


func _process(delta: float) -> void:
	for speaker: Node3D in _bubbles.keys():
		if not is_instance_valid(speaker):
			(_bubbles[speaker] as SpeechBubble).queue_free()
			_bubbles.erase(speaker)
			continue
		var b: SpeechBubble = _bubbles[speaker]
		if b.is_typing():
			continue
		_linger[speaker] = float(_linger[speaker]) - delta
		if float(_linger[speaker]) <= 0.0:
			_next(speaker)


## Touche d'action : termine la frappe des bulles, sinon passe à la réplique suivante.
func _unhandled_input(event: InputEvent) -> void:
	if _bubbles.is_empty() or not event.is_action_pressed("interact"):
		return
	advance()
	get_viewport().set_input_as_handled()


func advance() -> void:
	var typing := false
	for b: SpeechBubble in _bubbles.values():
		if b.is_typing():
			b.finish()
			typing = true
	if typing:
		return
	for speaker: Node3D in _bubbles.keys():
		_next(speaker)
