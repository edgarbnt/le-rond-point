class_name Playtest
extends Node
## Le joueur virtuel (ticket #269) : il joue le début du chapitre comme un débutant, pour que Claude puisse **voir** une
## partie (film : `tools/godot.sh film`) et mesurer ce que vit le joueur. Il ne lit que ce qu'un joueur voit : l'étape du
## tuto et sa flèche, le pense-bête, la liste des actions (en bas à droite), l'écran de conversation ; il n'agit qu'en
## appuyant sur les touches que la liste affiche (vrais évènements de touche, comme un clavier).
##
## Rapport dans le journal (catégorie « essai ») : durée de chaque étape, moments bloqué, défauts d'interface vus.
## Lancé par `--essai` (voir main.gd) ; `--essai=240` : il s'arrête au plus tard après 240 s de jeu.

const DECIDE_EVERY := 0.25
const PRESS_GAP := 0.7  ## jamais deux appuis plus rapprochés (on laisse le jeu répondre, comme un humain)
const STUCK_TIME := 2.5  ## sans se rapprocher de sa cible pendant ce temps : il est bloqué, il contourne
const AUDIT_EVERY := 2.0

var player: Player
var max_time := 300.0
var _t := 0.0
var _decide := 0.0
var _last_press := -INF
var _step_id := ""
var _step_start := 0.0
var _durations: Array[String] = []
var _stuck_events := 0
var _best_dist := INF
var _since_closer := 0.0
var _detour := 0.0
var _detour_dir := 1.0
var _audit_t := 0.0
var _ui_defects := 0
var _served_boxes: Array[Vector3] = []  ## boîtes aux lettres déjà servies
var _given: Array[Node3D] = []  ## habitants à qui il a déjà donné le projet
var _finished := false
var _roam := Vector3.INF
var _close_notebook_at := 0.0
var _heard := {}  ## bulle (instance) déjà comptée
var _texts := {}  ## phrase -> fois entendue
var _unasked := 0  ## bulles d'habitants entendues sans rien avoir demandé (ni conversation ni remise depuis 4 s)
var _repeats := 0
var _nav: NavGrid
var _route: Array[Vector3] = []  ## le chemin vers la cible en cours (NavGrid)
var _route_to := Vector3.INF


func _init() -> void:
	name = "JoueurVirtuel"


func _ready() -> void:
	Log.info("essai", "Le joueur virtuel commence (au plus %d s)" % int(max_time))


func _physics_process(delta: float) -> void:
	if _finished or player == null or not is_instance_valid(player):
		return
	_t += delta
	_audit_t += delta
	if _audit_t >= AUDIT_EVERY:
		_audit_t = 0.0
		var r := UiAudit.audit(get_viewport())
		var n := (r.get("defauts", []) as Array).size()
		if n > 0:
			_ui_defects += n
			Log.warn("essai", "Interface à %.0f s : %s" % [_t, UiAudit.report_text(r)])
	if _t >= max_time:
		_finish("temps écoulé")
		return
	if fmod(_t, 10.0) < delta:  # (suivi) où il en est
		var f := DialogueFocus.current()
		Log.info("essai", "à %.0f s : en (%.1f ; %.1f), commande %s, figé %s, conversation %s" % [_t, player.global_position.x,
			player.global_position.z, player.forced_input, player.frozen, f != null and f.is_open()])
	_listen()
	if player.frozen:  # cinématique : on regarde
		player.forced_input = Vector2.ZERO
		return
	if _close_notebook_at > 0.0 and _t >= _close_notebook_at:
		_close_notebook_at = 0.0
		_last_press = -INF
		_press("carnet")
	_decide += delta
	if _decide < DECIDE_EVERY:
		return
	_decide = 0.0
	_think()


# ---------------------------------------------------------------- décider

func _think() -> void:
	var tuto := Tutorial.current()
	var step := tuto.step() if tuto != null and tuto.active() else {}
	var id := str(step.get("id", "mission")) if not step.is_empty() else "mission"
	if id != _step_id:
		if _step_id != "":
			_durations.append("%s %.0f s" % [_step_id, _t - _step_start])
			Log.info("essai", "Étape « %s » faite en %.0f s" % [_step_id, _t - _step_start])
		_step_id = id
		_step_start = _t
		_best_dist = INF
	var focus := DialogueFocus.current()
	if focus != null and focus.is_open():  # en conversation : lire, puis répondre (la première réponse)
		_walk(Vector3.INF)
		if focus.choices_ready():
			_press_key(KEY_1)
		else:
			_press("interact")
		return
	match str(step.get("fin", "")) if not step.is_empty() else "mission":
		"bouger":  # quelques pas, en contournant ce qui gêne (il peut apparaître devant le banc)
			if _roam == Vector3.INF:
				_roam = player.global_position + Vector3(0, 0, 4)
			_walk(_roam)
		"suite":
			_walk(Vector3.INF)
			_press("interact")
		"parler_secretaire":
			_go_and_do(_resident("brigitte"), "parler")
		"prendre_projet":
			_fetch_sheet()
		"lire":
			_walk(Vector3.INF)
			_do("lire")
		"boite":
			_post_or_fetch()
		"parler":
			_go_and_do(_nearest_resident(), "parler")
		"remettre":
			_give_or_fetch()
		"carnet":
			_walk(Vector3.INF)
			_press("carnet")
			_close_notebook_at = _t + 3.0  # il le lit, puis le referme
		_:
			_mission()


## Après le tuto : finir l'étape 1 du rond-point (3 boîtes, 2 habitants), en lisant le pense-bête.
func _mission() -> void:
	var quests := QuestEngine.current()
	if quests == null or quests.quest.is_empty():
		_finish("pas de mission")
		return
	if quests.step_index > 0:
		_finish("étape 1 du rond-point finie")
		return
	if not quests.done.has("boites"):
		_post_or_fetch()
	elif not quests.done.has("en_parler"):
		_give_or_fetch()


func _post_or_fetch() -> void:
	if not _holds_sheet():
		_fetch_sheet()
		return
	var box := _nearest_box()
	var pin := WorldPin.current()
	if pin != null and pin.has_pin():  # il suit l'épingle, comme un joueur (ticket #274)
		box = pin.target
	if _go_and_do_at(box, "glisser"):
		_served_boxes.append(box)


func _give_or_fetch() -> void:
	if not _holds_sheet():
		_fetch_sheet()
		return
	var who := _nearest_resident(true)
	if who != null and _go_and_do(who, "donner"):
		_given.append(who)


func _fetch_sheet() -> void:
	var props := Props.current()
	var best: Prop = null
	if props != null:
		for p: Prop in props.all():
			if p.doc_type == "projet_rond_point" and p.carrier == 0 and \
					(best == null or _flat(p.global_position) < _flat(best.global_position)):
				best = p
	if best == null:
		_walk(Vector3.INF)
		return
	_go_and_do(best, "prendre")  # (la feuille, pas le stylo d'à côté)


# ---------------------------------------------------------------- aller, puis appuyer

## Marcher jusqu'à ce que l'action apparaisse dans la liste, puis appuyer sur sa touche. Vrai si appuyé.
func _go_and_do(target: Node3D, action_id: String) -> bool:
	if target == null:
		_walk(Vector3.INF)
		return false
	var a := _action(action_id)
	if a != null and a.target == target:  # la bonne personne (pas celle qu'on croise en chemin)
		_walk(Vector3.INF)
		return _do(action_id)
	_walk(target.global_position)
	return false


func _go_and_do_at(at: Vector3, action_id: String) -> bool:
	if at == Vector3.INF:
		_walk(Vector3.INF)
		return false
	if _action(action_id) != null:
		_walk(Vector3.INF)
		return _do(action_id)
	_walk(at)
	return false


## La direction vers la cible, convertie en touches de déplacement (relatives à la caméra), avec un contournement
## quand il ne se rapproche plus.
func _walk(at: Vector3) -> void:
	if at == Vector3.INF:
		player.forced_input = Vector2.ZERO
		return
	var to := at - player.global_position
	to.y = 0.0
	var d := to.length()
	if d < _best_dist - 0.3:
		_best_dist = d
		_since_closer = 0.0
	else:
		_since_closer += DECIDE_EVERY
	if _since_closer > STUCK_TIME and _detour <= 0.0:
		_stuck_events += 1
		_detour = 1.2
		_detour_dir = -_detour_dir
		_since_closer = 0.0
		_best_dist = d
		Log.info("essai", "Bloqué vers (%.1f ; %.1f) à %.0f s : il contourne" % [at.x, at.z, _t])
	var dir := _route_dir(at, d)
	if _detour > 0.0:
		_detour -= DECIDE_EVERY
		dir = dir.rotated(Vector3.UP, _detour_dir * PI / 2.0)
	if d < 0.35:
		player.forced_input = Vector2.ZERO
		return
	var yaw: float = player.camera_rig.yaw if player.camera_rig != null else 0.0
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	player.forced_input = Vector2(dir.dot(right), dir.dot(forward)).limit_length(1.0)


## La direction à suivre : vers le prochain point du chemin (recalculé si la cible bouge ou s'il est bloqué).
func _route_dir(at: Vector3, dist: float) -> Vector3:
	var flat := Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z)
	if _nav == null:
		var village := get_tree().get_first_node_in_group("village")
		if village != null:
			_nav = NavGrid.for_root(village)
	if _nav == null or dist < 1.0:
		return flat.normalized()
	if _route_to == Vector3.INF or _route_to.distance_to(at) > 0.6 or _route.is_empty() or _since_closer > 1.5:
		_route = _nav.path(player.global_position, at)
		_route_to = at
	while not _route.is_empty() and Vector2(_route[0].x - player.global_position.x, _route[0].z - player.global_position.z).length() < 0.35:
		_route.pop_front()
	if _route.is_empty():
		return flat.normalized()
	var next := _route[0]
	return Vector3(next.x - player.global_position.x, 0, next.z - player.global_position.z).normalized()


## L'action de ce type dans la liste affichée (Hands.actions : ce que montre la liste en bas à droite), ou null.
func _action(action_id: String) -> InteractionAction:
	var hands := player.get_node_or_null("Mains") as Hands
	if hands == null:
		return null
	for a in hands.actions:
		if a.id == action_id and a.enabled:
			return a
	return null


func _do(action_id: String) -> bool:
	var a := _action(action_id)
	return a != null and _press(a.key)


## Appuie (puis relâche) une touche du jeu, par le vrai chemin des évènements.
func _press(input_action: String) -> bool:
	if _t - _last_press < PRESS_GAP:
		return false
	_last_press = _t
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = input_action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	return true


func _press_key(code: Key) -> void:
	if _t - _last_press < PRESS_GAP:
		return
	_last_press = _t
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)


# ---------------------------------------------------------------- ce qu'il voit

func _holds_sheet() -> bool:
	var props := Props.current()
	if props == null:
		return false
	for p: Prop in props.carried_by(player.peer_id)["pile"]:
		if p.doc_type == "projet_rond_point":
			return true
	return false


func _nearest_box() -> Vector3:
	var village := get_tree().get_first_node_in_group("village") as Village
	var best := Vector3.INF
	if village == null:
		return best
	for mb: Vector3 in village.house_mailboxes:
		if _served_boxes.any(func(s: Vector3) -> bool: return s.distance_to(mb) < 0.5):
			continue
		if best == Vector3.INF or _flat(mb) < _flat(best):
			best = mb
	return best


func _resident(id: String) -> Node3D:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return null
	for npc: PersonModel in village.all_npcs:
		if str(npc.get_meta("habitant", "")) == id:
			return npc
	return null


func _nearest_resident(not_given := false) -> Node3D:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return null
	var best: Node3D = null
	for npc: PersonModel in village.all_npcs:
		if not Conversations.can_talk(npc) or (not_given and _given.has(npc)):
			continue
		if best == null or _flat(npc.global_position) < _flat(best.global_position):
			best = npc
	return best


func _flat(at: Vector3) -> float:
	return Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()


## Le bruit du monde (ticket #276) : chaque nouvelle bulle d'un habitant, demandée ou non, répétée ou non.
func _listen() -> void:
	var d := Dialogue.current()
	if d == null:
		return
	var focus := DialogueFocus.current()
	for sp: Variant in d._bubbles.keys():
		var b: SpeechBubble = d._bubbles[sp]
		if not is_instance_valid(b) or _heard.has(b.get_instance_id()) or sp == player:
			continue
		_heard[b.get_instance_id()] = true
		var asked := (focus != null and focus.is_open()) or _t - _last_press < 4.0
		if not asked:
			_unasked += 1
			Log.info("essai", "Entendu sans rien demander à %.0f s : %s" % [_t, b.text.left(60)])
		_texts[b.text] = int(_texts.get(b.text, 0)) + 1
		if int(_texts[b.text]) == 2:
			_repeats += 1


func _finish(why: String) -> void:
	_finished = true
	player.forced_input = Vector2.ZERO
	if _step_id != "":
		_durations.append("%s %.0f s" % [_step_id, _t - _step_start])
	Log.info("essai", "RAPPORT_ESSAI fin (%s) à %.0f s · étapes : %s · bloqué %d fois · défauts d'interface : %d · bulles non demandées : %d · phrases répétées : %d" %
		[why, _t, ", ".join(_durations), _stuck_events, _ui_defects, _unasked, _repeats])
	get_tree().create_timer(2.0).timeout.connect(func() -> void: get_tree().quit())
