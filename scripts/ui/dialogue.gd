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
const HEARING_DISTANCE := 6.0  ## mètres (plus de voix au loin, ticket #276)
const READ_TIME := 1.6  ## temps de lecture minimum après la frappe (secondes) ...
const READ_TIME_PER_CHAR := 0.045  ## ... plus un peu par lettre, avant que la bulle se ferme seule
const GAP := 6.0  ## (ticket #193) écart minimal entre deux bulles
const MARGIN := 8.0  ## bord de l'écran
const GLIDE := 14.0  ## vitesse à laquelle une bulle glisse vers sa place
const SIDE_COST := 1.25  ## (ticket #253) un pas de côté compte un peu plus qu'un pas vers le haut ou le bas
const OBSTACLES_EVERY := 0.05  ## (ticket #253) on relit la place de l'interface à éviter toutes les 0,15 s

var chars_per_second := 40.0  ## vitesse de frappe (réglable)
var muted := false  ## (local) la cinématique se joue : les bulles du village attendent (ticket #218)
var received_count := 0  ## répliques reçues (même hors de portée de voix) : sert au test de coop
var _data: Dictionary = {}
var _queues: Dictionary = {}  ## personnage -> répliques en attente [{header, text}]
var _bubbles: Dictionary = {}  ## personnage -> SpeechBubble affichée
var _linger: Dictionary = {}  ## personnage -> temps restant avant fermeture automatique
## (un élément qui glisse, lu une image trop tôt, mordait de 6 px sur la bulle de Brigitte : la fiche cartonnée,
## essai du chapitre en CI, 04/12 ; la bulle garde ses distances)
const OBSTACLE_MARGIN := 8.0
var _obstacles: Array[Rect2] = []  ## (ticket #253) l'interface au-dessus des bulles : elles l'évitent
var _obstacles_age := INF
var _obstacles_screen := Vector2.ZERO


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
	for text: String in to_say(line):
		say(speaker, text.format(params), header)
	var quests := QuestEngine.current()  # rien ne se perd : la phrase utile s'inscrit sur l'ordre de mission (#336)
	if line.has("retenir") and quests != null and quests.is_authority():
		quests.remember(str(line["retenir"]).format(params))


## Ce qu'une réplique fait dire : toutes ses lignes, l'une après l'autre (un discours) ; ou, avec « au_choix », une
## seule tirée au hasard (des variantes : Calculo disait ses trois réactions d'affilée, la dernière quand le joueur
## était déjà loin, film du joueur virtuel du 03/12).
static func to_say(line: Dictionary) -> Array:
	var all: Array = line.get("lignes", [])
	if bool(line.get("au_choix", false)) and not all.is_empty():
		return [all[randi() % all.size()]]
	return all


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
	for text: String in to_say(line):
		d._show(speaker, header, text)


## Les lignes d'une réplique (data/dialogues.json), [] si elle n'existe pas.
static func lines_of(line_id: String) -> Array:
	var d := current()
	return (d._data.get("repliques", {}).get(line_id, {}) as Dictionary).get("lignes", []) if d != null else []


## Hôte : ce personnage s'interrompt (chez tout le monde) : sa bulle et ses répliques en attente disparaissent
## (une conversation commence, ticket #206).
static func interrupt(speaker: Node3D) -> void:
	var d := current()
	if d == null or speaker == null:
		return
	if d.multiplayer.has_multiplayer_peer() and not d.multiplayer.is_server():
		return
	d._interrupt.rpc(d.get_path_to(speaker))


## Sur cet ordinateur seulement : ce personnage se tait (la conversation est finie : ses répliques en attente ne
## continuent pas dans le dos du joueur, ticket #276).
func hush_local(speaker: Node3D) -> void:
	if speaker != null:
		_interrupt(get_path_to(speaker))


@rpc("authority", "call_local", "reliable")
func _interrupt(speaker_path: NodePath) -> void:
	var speaker := get_node_or_null(speaker_path) as Node3D
	if speaker == null:
		return
	_queues.erase(speaker)
	if _bubbles.has(speaker):
		_close(_bubbles[speaker])
		_bubbles.erase(speaker)
		_linger.erase(speaker)


## Range toutes les bulles (fin d'une cinématique).
static func clear() -> void:
	var d := current()
	if d == null:
		return
	d._queues.clear()
	for b: SpeechBubble in d._bubbles.values():
		d._close(b)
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
	layer = 9  # sous l'interface (10) : document, pense-bête, cartons passent devant (ticket #245)
	process_priority = 100  # les bulles se placent après l'interface de l'image (une ligne apparue juste avant compte)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		Log.error("dialogues", "Fichier illisible : " + DATA_PATH)


func _ready() -> void:
	add_to_group("dialogues")
	add_child(DialogueFocus.new())  # l'écran de dialogue (ticket #193), au clic sur une bulle


## Ouvre l'écran de dialogue sur la bulle de ce personnage (ticket #193). Local à ce joueur.
func focus(speaker: Node3D) -> void:
	var b := bubble_of(speaker)
	var f := get_node_or_null("DialogueEnGrand") as DialogueFocus
	if b != null and f != null:
		f.open(speaker, b)


## Placement sans chevauchement (pur, ticket #193). `rects` : la place voulue de chaque bulle, de la plus ancienne à
## la plus récente. La plus récente garde sa place ; les autres s'empilent au-dessus de celles qu'elles gênent, ou en
## dessous, ou sur le côté : la place libre la plus proche, dans l'écran. `obstacles` (ticket #253) : l'interface
## (pense-bête, fiche, carnet…), que toutes les bulles évitent de la même façon. Renvoie les positions.
static func resolve(rects: Array, screen: Vector2, obstacles: Array[Rect2] = []) -> Array:
	var placed: Array[Rect2] = obstacles.duplicate()
	var out := []
	out.resize(rects.size())
	for i in range(rects.size() - 1, -1, -1):
		var r := _place(rects[i], placed, screen)
		out[i] = r.position
		placed.append(r)
	return out


## La place voulue si elle est libre ; sinon (tickets #193, #253) la place libre la plus proche dans l'écran, collée
## au bord d'une autre bulle ou d'un élément d'interface (empilée au-dessus, en dessous, sur le côté) ; sinon (écran
## plein) la place voulue, ramenée dans l'écran : la plus récente passe devant.
static func _place(want: Rect2, placed: Array[Rect2], screen: Vector2) -> Rect2:
	var area := Rect2(Vector2.ONE * MARGIN, screen - Vector2.ONE * MARGIN * 2.0)
	if area.encloses(want) and _overlap(want, placed) < 0:
		return want
	var free := _nearest_free(want, placed, area)
	if free.position.x != INF:
		return free
	var best := want
	best.position = want.position.clamp(area.position, (area.end - want.size).max(area.position))
	return best


## La place libre la plus proche de `want`, dans `area` : on essaie les positions collées aux bords des autres
## rectangles (et aux bords de l'écran), en ligne et en colonne ; un pas de côté compte un peu plus qu'un pas vers le
## haut ou le bas (on empile d'abord). Un rectangle à l'infini s'il n'y en a aucune.
static func _nearest_free(want: Rect2, placed: Array[Rect2], area: Rect2) -> Rect2:
	var hi := (area.end - want.size).max(area.position)
	var xs := [clampf(want.position.x, area.position.x, hi.x), area.position.x, hi.x]
	var ys := [clampf(want.position.y, area.position.y, hi.y), area.position.y, hi.y]
	for p in placed:
		xs.append_array([p.end.x + GAP, p.position.x - want.size.x - GAP])
		ys.append_array([p.end.y + GAP, p.position.y - want.size.y - GAP])
	var best := Rect2(Vector2.INF, want.size)
	var best_cost := INF
	for x: float in xs:
		if x < area.position.x or x > hi.x:
			continue
		for y: float in ys:
			if y < area.position.y or y > hi.y:
				continue
			var at := Vector2(x, y)
			var cost := ((at - want.position) * Vector2(SIDE_COST, 1.0)).length()
			if cost >= best_cost:
				continue
			var r := Rect2(at, want.size)
			if _overlap(r, placed) < 0:
				best = r
				best_cost = cost
	return best


static func _overlap(r: Rect2, placed: Array[Rect2]) -> int:
	for k in placed.size():
		if r.grow(GAP / 2.0 - 0.01).intersects(placed[k].grow(GAP / 2.0 - 0.01)):
			return k
	return -1


@rpc("authority", "call_local", "reliable")
func _broadcast(speaker_path: NodePath, header: String, text: String) -> void:
	var speaker := get_node_or_null(speaker_path) as Node3D
	if speaker == null:
		return
	received_count += 1
	if muted or not can_hear(speaker):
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


## Les répliques qui attendent derrière la bulle de ce personnage.
func queued(speaker: Node3D) -> int:
	return (_queues.get(speaker, []) as Array).size()


## Passe à la réplique suivante de ce personnage (ici seulement : l'écran de dialogue, ticket #206).
func skip(speaker: Node3D) -> void:
	if _bubbles.has(speaker):
		_next(speaker)


## Bulle affichée pour ce personnage (null s'il ne parle pas).
func bubble_of(speaker: Node3D) -> SpeechBubble:
	return _bubbles.get(speaker) as SpeechBubble


## Une bulle s'en va (ticket #252) : elle s'efface en glissant un peu, puis disparaît.
func _close(b: SpeechBubble) -> void:
	if is_instance_valid(b):
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE  # plus de clic sur une bulle qui part
		UiAudit.mark(b, UiAudit.IGNORED)  # elle s'efface : la suivante peut prendre sa place (ticket #286)
		UiMotion.leave(b, true, UiMotion.LEAVE_SLIDE * -1.0, true)


func _next(speaker: Node3D) -> void:
	if _bubbles.has(speaker):
		_close(_bubbles[speaker])
		_bubbles.erase(speaker)
		_linger.erase(speaker)
	var queue: Array = _queues.get(speaker, [])
	if queue.is_empty():
		_queues.erase(speaker)
		line_finished.emit(speaker)
		return
	var line: Dictionary = queue.pop_front()
	var b := SpeechBubble.new()
	b.name = ("Bulle " + str(line["header"]).get_slice(" · ", 0)).validate_node_name()  # lisible dans les rapports
	b.managed = true
	b.setup(speaker, line["header"], line["text"], chars_per_second)
	b.letter_typed.connect(func(ch: String) -> void: letter_typed.emit(speaker, ch))
	b.clicked.connect(func(_b: SpeechBubble) -> void: focus(speaker))
	add_child(b)
	move_child(b, get_child_count() - 1)
	b.pivot_offset = b.tail_pivot()  # elle grandit depuis sa pointe
	# elle grandit depuis sa pointe, sans glisser : en glissant, elle passait quelques images sur la bulle d'en dessous
	# (essai du chapitre, ticket #286)
	UiMotion.enter(b, Vector2.ZERO, true)
	_bubbles[speaker] = b
	_linger[speaker] = READ_TIME + READ_TIME_PER_CHAR * String(line["text"]).length()


func _process(delta: float) -> void:
	var ui := get_tree().get_first_node_in_group("interface") as Interface
	visible = not (ui != null and ui.notebook != null and ui.notebook.visible)  # carnet ouvert : on lit (ticket #278)
	for key: Variant in _bubbles.keys():  # (pas typé : un joueur qui part laisse une clé libérée)
		if not is_instance_valid(key):
			_close(_bubbles[key])
			_bubbles.erase(key)
			_linger.erase(key)
			_queues.erase(key)
			continue
		var speaker: Node3D = key
		var b: SpeechBubble = _bubbles[speaker]
		if b.is_typing():
			continue
		var focus := DialogueFocus.current()
		if focus != null and focus.is_open() and focus.speaker == speaker:
			continue  # en conversation (écran en grand) : la réplique attend que le joueur appuie (ticket #259)
		_linger[speaker] = float(_linger[speaker]) - delta
		if float(_linger[speaker]) <= 0.0:
			_next(speaker)
	_arrange(delta)


## Les bulles ne se chevauchent pas (ticket #193) : la plus récente devant et à sa place, celle qu'on survole au
## premier plan. Elles glissent vers leur place (pas de saut).
func _arrange(delta: float) -> void:
	var shown: Array[SpeechBubble] = []
	# tant que l'écran de conversation est là (jusqu'à la fin de son effacement), les bulles des autres attendent :
	# l'indice de la secrétaire s'est posé sur le nom en grand qui s'effaçait (24 px, joueur distrait, ticket #337)
	var focus := DialogueFocus.current()
	var talking_to: Variant = focus.speaker if focus != null and focus.visible else null
	for key: Variant in _bubbles.keys():
		var b: SpeechBubble = _bubbles[key]
		if not is_instance_valid(b) or not b.is_inside_tree():
			continue
		var placed: bool = b.on_screen and b.desired != Vector2.ZERO and (talking_to == null or key == talking_to)
		b.visible = placed  # (pas encore placée : jamais une image dans le coin de l'écran, essai du chapitre, #286)
		if placed:
			shown.append(b)
	shown.sort_custom(func(a: SpeechBubble, b: SpeechBubble) -> bool: return a.born < b.born)
	var rects := []
	for b in shown:
		rects.append(Rect2(b.desired, b.size))
	var screen := get_viewport().get_visible_rect().size
	_obstacles_age += delta
	# (une bulle qui naît se place sur l'interface telle qu'elle est à cet instant, jamais sur une lecture d'avant : la
	# fiche cartonnée revenue après une cinématique, sous une bulle neuve, essai du chapitre, CI du 04/12)
	var newborn := shown.any(func(b: SpeechBubble) -> bool: return b.position == Vector2.ZERO)
	if not shown.is_empty() and (newborn or _obstacles_age >= OBSTACLES_EVERY or screen != _obstacles_screen):
		_obstacles.clear()
		for o: Rect2 in UiAudit.obstacles(get_viewport(), layer):
			_obstacles.append(o.grow(OBSTACLE_MARGIN))
		_obstacles_age = 0.0
		_obstacles_screen = screen
	var at := resolve(rects, screen, _obstacles)
	var k := minf(1.0, delta * GLIDE)
	var targets: Array[Rect2] = []
	for i in shown.size():
		targets.append(Rect2(at[i], shown[i].size))
	for i in shown.size():
		var b := shown[i]
		var target: Vector2 = at[i]
		var placed := b.position - UiMotion.offset(b)  # (le glissement d'entrée s'ajoute à la place, ticket #252)
		var here := Rect2(placed.lerp(target, k), b.size).grow(-0.5)  # (l'audit tolère 2 px : on ne laisse rien passer)
		var covers := _obstacles.any(func(o: Rect2) -> bool: return o.intersects(here))
		# (une autre bulle prend sa place : elle va tout de suite à la sienne, pas d'image où elles se recouvrent,
		# trouvé par le joueur virtuel sur tout le chapitre, ticket #286)
		for j in targets.size():
			covers = covers or (j != i and targets[j].intersects(here))
		# (un élément d'interface vient d'apparaître sous la bulle : elle saute à sa place libre au lieu de glisser,
		# jamais une image de chevauchement, trouvé par le joueur virtuel, ticket #269)
		placed = target if b.position == Vector2.ZERO or covers or placed.distance_to(target) > 400.0 else placed.lerp(target, k)
		b.position = placed + UiMotion.offset(b)
		b.z_index = 100 if b.hovered else i  # la plus récente devant ; survolée : au premier plan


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
