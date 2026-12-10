class_name Playtest
extends Node
## Le joueur virtuel (ticket #269) : il joue le début du chapitre comme un débutant, pour que Claude puisse **voir** une
## partie (film : `tools/godot.sh film`) et mesurer ce que vit le joueur. Il ne lit que ce qu'un joueur voit : l'étape du
## tuto et sa flèche, le pense-bête, les pastilles de touche, l'écran de conversation ; il n'agit qu'en
## appuyant sur les touches que la liste affiche (vrais évènements de touche, comme un clavier).
##
## Rapport dans le journal (catégorie « essai ») : durée de chaque étape, moments bloqué, défauts d'interface vus.
## Lancé par `--essai` (voir main.gd) ; `--essai=240` : il s'arrête au plus tard après 240 s de jeu.

const DECIDE_EVERY := 0.25
const PRESS_GAP := 0.7  ## jamais deux appuis plus rapprochés (on laisse le jeu répondre, comme un humain)
const STUCK_TIME := 2.5  ## sans se rapprocher de sa cible pendant ce temps : il est bloqué, il contourne
const AUDIT_EVERY := 2.0
const READ_CARD := 1.5  ## (s) le temps de lire une carte d'étape avant de la fermer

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
var _ui_detail_logged := false
var _served_boxes: Array[Vector3] = []  ## boîtes aux lettres déjà servies
var _given: Array[Node3D] = []  ## habitants à qui il a déjà donné le projet
var _finished := false
var _roam := Vector3.INF
var _close_notebook_at := 0.0
var _reading_order := false  ## A maintenue : il relit son ordre de mission (tuto, ticket #334)
var _heard := {}  ## bulle (instance) déjà comptée
var _texts := {}  ## phrase -> fois entendue
var _unasked := 0  ## bulles d'habitants entendues sans rien avoir demandé (ni conversation ni remise depuis 4 s)
var _repeats := 0
var _nav: NavGrid
var _route: Array[Vector3] = []  ## le chemin vers la cible en cours (NavGrid)
var _route_to := Vector3.INF
var _unreachable_at := Vector3.INF  ## la dernière cible qu'aucun chemin n'atteint (ticket #326)


func _init() -> void:
	name = "JoueurVirtuel"
	StepCard.enabled_override = 1  # il lit les cartes d'étape et les ferme, comme un joueur (ticket #363)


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
			if not _ui_detail_logged:  # la première fois : tous les éléments et leur place (pour comprendre le défaut)
				_ui_detail_logged = true
				for e: Dictionary in r.get("elements", []):
					Log.warn("essai", "  élément %s : %s" % [e.get("nom", ""), str(e.get("rect", []))])
	if _t >= max_time:
		_finish("temps écoulé")
		return
	if _unreachable_at != Vector3.INF:
		_no_path_t += delta
	if fmod(_t, 10.0) < delta:  # (suivi) où il en est
		var f := DialogueFocus.current()
		Log.info("essai", "à %.0f s : en (%.1f ; %.1f), commande %s, figé %s, conversation %s" % [_t, player.global_position.x,
			player.global_position.z, player.forced_input, player.frozen, f != null and f.is_open()])
	_listen()
	var gesture := Gestures.current()
	if gesture != null and gesture.active():  # un geste (fouiller, réparer…) : il le joue, comme un joueur, au clavier
		_play_gesture(gesture, delta)
		_pause_idle(delta)
		return
	if player.frozen:  # cinématique : on regarde (ce temps-là n'est pas un temps mort)
		player.forced_input = Vector2.ZERO
		_pause_idle(delta)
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
	var card := StepCard.current()
	if card != null and card.is_open():  # une carte d'étape : il la lit, puis la ferme (E), comme un joueur
		_walk(Vector3.INF)
		if card.open_time() >= READ_CARD:
			_press("interact")
		return
	var focus := DialogueFocus.current()
	if focus != null and focus.is_open():  # en conversation : lire, puis répondre la réponse choisie (la première)
		_walk(Vector3.INF)
		if distracted and _skip_talk(focus):
			return
		_pick_argument(focus)
		_press("interact")  # (sans chiffres, ticket #349 : E continue, ou répond la bulle choisie)
		return
	if _skipping_tuto and (tuto == null or not tuto.active()):  # le tuto passé : il lâche Échap
		_send("ui_cancel", false, true)
		_skipping_tuto = false
		Log.info("essai", "Il a passé la fin du tuto (Échap maintenu) à %.0f s" % _t)
	var end := str(step.get("fin", "")) if not step.is_empty() else ""  # (après le tuto : la mission, plus bas)
	if _reading_order and end != "mission":  # la feuille relue : il lâche A
		_send("mission", false, true)
		_reading_order = false
	match end:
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
		"mission":  # l'ordre de mission (ticket #334) : il maintient A, sur place, le temps que la feuille vienne en main
			_walk(Vector3.INF)
			if not _reading_order:
				_send("mission", true, false)
				_reading_order = true
		"carnet":
			_walk(Vector3.INF)
			if distracted:  # il n'ouvre jamais le carnet : il passe la fin du tuto (Échap maintenu, comme un joueur pressé)
				if not _skipping_tuto:
					_send("ui_cancel", true, false)
					_skipping_tuto = true
				return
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
	if chapter:
		_chapter(quests)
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
	var pin := Destination.current()
	if pin != null and pin.has_pin():  # il suit la destination, comme un joueur (tickets #274, #368)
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
	# tout près : une place libre d'où on lui parle, tourné vers lui (assis à la table du conseil, il poussait la table,
	# CI du 04/12) ; jusqu'à la portée de voix, jamais derrière une cloison (Gérard, au fond de la table, CI du 04/12)
	# (ticket #326) loin, mais aucun chemin jusqu'à lui (assis au fond de la table du conseil) : une place d'où lui parler
	var no_way := _flat_between(_unreachable_at, target.global_position) < 0.3
	if target is PersonModel and (_flat(target.global_position) < 4.0 or no_way):
		_approach(target.global_position, REACH_PERSON, true)
	else:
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
	var dir := _route_dir(at, d)
	var left := _route_left(d)  # (le chemin qui reste, pas la distance à vol d'oiseau : pour sortir de la mairie, on
	# s'éloigne d'abord de la cible vers la porte ; il se croyait bloqué et contournait contre le mur, CI du 04/12)
	if left < _best_dist - 0.3:
		_best_dist = left
		_since_closer = 0.0
	else:
		_since_closer += DECIDE_EVERY
	if _since_closer > STUCK_TIME and _detour <= 0.0 and _escape <= 0.0:
		_stuck_events += 1
		_note_stuck()
		_detour = 1.2
		_detour_dir = -_detour_dir
		_since_closer = 0.0
		_best_dist = left
		Log.info("essai", "Bloqué vers (%.1f ; %.1f) à %.0f s : il contourne (en %s, contre %s ; la liste : %s ; autour : %s)" % [
			at.x, at.z, _t, _v3(player.global_position), _against(), ", ".join(_list_labels()), _people_around()])
	if _escape > 0.0:
		_escape -= DECIDE_EVERY
		dir = _escape_dir
	elif _detour > 0.0:
		_detour -= DECIDE_EVERY
		dir = dir.rotated(Vector3.UP, _detour_dir * PI / 2.0)
	if d < 0.35:
		player.forced_input = Vector2.ZERO
		return
	var yaw: float = player.camera_rig.yaw if player.camera_rig != null else 0.0
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	player.forced_input = Vector2(dir.dot(right), dir.dot(forward)).limit_length(1.0)


## Coincé : plusieurs détours de suite sans bouger (dans le coin de la ramette, entre deux meubles, 250 s, CI du
## 04/12, ticket #311). Il essaie seize directions et part par celle qui est libre sur 60 cm, la plus proche de son
## chemin ; une seconde et demie, puis il reprend sa route.
const WEDGED_EVENTS := 3
const ESCAPE_TIME := 1.5
var _wedged_at := Vector3.INF
var _wedged_count := 0
var _escape := 0.0
var _escape_dir := Vector3.ZERO


func _note_stuck() -> void:
	var here := player.global_position
	if _wedged_at == Vector3.INF or _flat_between(here, _wedged_at) > 0.3:
		_wedged_at = here
		_wedged_count = 0
	_wedged_count += 1
	if _wedged_count < WEDGED_EVENTS:
		return
	_wedged_count = 0
	var want := Vector3(_route[0].x - here.x, 0, _route[0].z - here.z).normalized() if not _route.is_empty() else Vector3.FORWARD
	# (libre pour la physique, et pour la grille : les voitures arrêtées ne sont pas des corps, CI du 09/12)
	var dir := escape_direction(func(d: Vector3) -> bool: return not player.test_move(player.global_transform, d * 0.6) \
			and (_nav == null or _nav.is_free(here + d * 0.6)), want)
	if dir == Vector3.ZERO:
		return
	_escape_dir = dir
	_escape = ESCAPE_TIME
	_detour = 0.0
	Log.info("essai", "Coincé en %s : il se dégage vers (%.1f ; %.1f)" % [_v3(here), dir.x, dir.z])


## La direction libre (`free_dir(d)` : vrai si on peut y avancer) la plus proche de `want`, parmi seize ; zéro si
## aucune (pur).
static func escape_direction(free_dir: Callable, want: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dot := -INF
	for i in 16:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		if free_dir.call(d) and d.dot(want) > best_dot:
			best = d
			best_dot = d.dot(want)
	return best


## La direction à suivre : vers le prochain point du chemin (recalculé si la cible bouge ou s'il est bloqué).
var _route_nav: NavGrid  ## la grille du chemin suivi (avec ou sans les habitants)
var _nav_free: NavGrid  ## la grille sans les habitants (seulement quand ils l'enferment)
var _nav_free_at := -INF


func _route_dir(at: Vector3, dist: float) -> Vector3:
	var flat := Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z)
	var village := get_tree().get_first_node_in_group("village")
	if village != null:
		_nav = NavGrid.for_root(village)  # (recalculée de temps en temps : les habitants changent de place)
	if _nav == null or dist < 1.0:
		return flat.normalized()
	if _route_to == Vector3.INF or _route_to.distance_to(at) > 0.6 or _route.is_empty() or _since_closer > 1.5:
		_route_nav = _nav
		_route = _nav.path(player.global_position, at, false, _sees_from(at), _reachable())
		if _route.is_empty() and village != null:
			# enfermé par des habitants (Gérard rassis devant le coin de Marianne : il poussait contre les murs, 600 s,
			# CI du 04/12) : le chemin sans les habitants passe à travers eux ; il pousse contre l'un et se faufile
			if _nav_free == null or _t - _nav_free_at > NavGrid.REFRESH:
				_nav_free = NavGrid.build(village, false)
				_nav_free_at = _t
			_route_nav = _nav_free
			_route = _nav_free.path(player.global_position, at, false, _sees_from(at), _reachable())
			if _route.is_empty():  # aucune case d'où l'on voit la cible (une conseillère assise entre la table et ses
				# voisins) : au plus près sans la voir ; l'approche fait les derniers pas (167 s sans chemin, CI du 07/12)
				_route = _nav.path(player.global_position, at, false, Callable(), _reachable())
			if _route_to.distance_to(at) > 0.6:  # (une fois par cible : le journal se répétait à chaque décision)
				Log.info("essai", ("Enfermé par des habitants en %s : il passe entre eux (vers %.1f ; %.1f)" if not _route.is_empty()
					else "Aucun chemin de %s jusqu'à un endroit d'où l'on voit (%.1f ; %.1f)") % [_v3(player.global_position), at.x, at.z])
		# (ticket #326) une cible qu'aucun chemin n'atteint : on le sait, au lieu de pousser droit dessus contre un mur
		_unreachable_at = at if _route.is_empty() else Vector3.INF
		_route_to = at
	while not _route.is_empty() and Vector2(_route[0].x - player.global_position.x, _route[0].z - player.global_position.z).length() < 0.35:
		_route.pop_front()
	if _route.is_empty():
		return flat.normalized()
	# la case la plus lointaine qu'il voit sans obstacle (au plus 12 devant) : viser un virage lointain en ligne droite
	# frôlait les coins (coincé entre la cloison et la photocopieuse, CI du 04/12)
	var see := 0
	for k in range(mini(_route.size(), 12) - 1, 0, -1):
		if _route_nav.segment_free(player.global_position, _route[k]):
			see = k
			break
	for k in see:
		_route.pop_front()
	var next := _route[0]
	return Vector3(next.x - player.global_position.x, 0, next.z - player.global_position.z).normalized()


## Ce que le personnage touche en ce moment (pour comprendre un blocage dans le journal).
func _against() -> String:
	var names: Array[String] = []
	for i in player.get_slide_collision_count():
		var c := player.get_slide_collision(i).get_collider() as Node
		if c != null and not names.has(str(c.name)):
			names.append("%s/%s" % [c.get_parent().name if c.get_parent() != null else "", c.name])
	return "rien" if names.is_empty() else ", ".join(names)


## La longueur du chemin qui reste jusqu'à la cible (la distance `straight` s'il n'y a pas de chemin).
func _route_left(straight: float) -> float:
	if _route.is_empty():
		return straight
	var here := Vector3(player.global_position.x, 0, player.global_position.z)
	var total := here.distance_to(Vector3(_route[0].x, 0, _route[0].z))
	for i in range(1, _route.size()):
		total += Vector3(_route[i].x, 0, _route[i].z).distance_to(Vector3(_route[i - 1].x, 0, _route[i - 1].z))
	return total


## L'action de ce type dans la liste affichée (Hands.actions : ce que disent les pastilles de touche), ou null.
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
	var hands := player.get_node_or_null("Mains") as Hands if player != null else null
	if hands != null:  # à qui il s'adresse : sa réponse, même un peu plus tard, est demandée
		for a in hands.actions:
			if a.enabled and a.key == input_action and a.target != null and is_instance_valid(a.target):
				_addressed[a.target] = _t
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = input_action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	return true


## Joue le geste en cours selon ses règles (de vraies touches, pas le raccourci des tests) : alterner ◀ ▶, suivre la
## suite de touches, frapper au milieu de la mesure, maintenir jusqu'au milieu de la zone. (Essai du chapitre, #286 :
## sans ça, « Fouiller les archives » le laissait figé.)
func _play_gesture(g: Gestures, delta: float) -> void:
	_gesture_cool -= delta
	if _gesture_cool > 0.0:
		return
	var def := g.def
	match str(def.get("type", "")):
		"alterner":
			_send("move_right" if g.last_side == "move_left" else "move_left", true, true)
			_gesture_cool = 0.1
		"sequence":
			if g.seq_pos < g.seq.size():
				_send(str(g.seq[g.seq_pos]), true, true)
				_gesture_cool = 0.25
		"marteler":
			var tempo := float(def.get("tempo", 0.9))
			if absf(Gestures.beat_cursor(g.t, tempo) - 0.5) < Gestures.HIT_WINDOW * 0.5:
				_send("interact", true, true)
				_gesture_cool = tempo * 0.6
		"maintenir":
			var zone: Array = def.get("zone", [0.6, 0.8])
			if not g.holding:
				_send("interact", true, false)
				_gesture_cool = 0.05
			elif g.progress >= (float(zone[0]) + float(zone[1])) / 2.0:
				_send("interact", false, true)
				_gesture_cool = 0.6


func _send(input_action: String, down: bool, up: bool) -> void:
	for pressed: bool in [true, false]:
		if (pressed and down) or (not pressed and up):
			var ev := InputEventAction.new()
			ev.action = input_action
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


## (diagnostic) Les habitants à moins de 3 m : qui, où, et s'il est arrêté par une conversation (Schedules.held).
func _people_around() -> String:
	var out: Array[String] = []
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return "-"
	var ids := {}
	for id: String in village.npcs:
		ids[village.npcs[id]] = id
	for npc: PersonModel in village.all_npcs:
		if npc.visible and _flat(npc.global_position) < 3.0:
			out.append("%s (%.1f ; %.1f)%s%s" % [ids.get(npc, npc.name), npc.global_position.x, npc.global_position.z,
				" retenu" if Schedules.held.has(npc) else "", " pressé" if Schedules._late.has(npc) else ""])
	return ", ".join(out) if not out.is_empty() else "personne"


## Ce que « Prendre » vise couvre la feuille voulue : posé presque dessus, et lui juste à côté (il est arrivé).
static func covers(offered: Vector3, wanted: Vector3, me: Vector3) -> bool:
	var flat := func(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
	return flat.call(offered, wanted) < 0.45 and flat.call(me, wanted) < Props.PICK_AHEAD + Props.PICK_REACH


func _flat(at: Vector3) -> float:
	return Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()


## Le bruit du monde (ticket #276) : chaque nouvelle bulle d'un habitant, demandée ou non, répétée ou non.
var _addressed := {}  ## habitant -> instant où il lui a parlé, donné, montré quelque chose
const ADDRESSED_FOR := 20.0  ## (sa réponse attend parfois la fin de sa phrase en cours)
var _hint_seen := ""
var _hint_t := -INF  ## le dernier indice (la secrétaire l'annonce : « Un indice : »)


func _listen() -> void:
	var d := Dialogue.current()
	if d == null:
		return
	var focus := DialogueFocus.current()
	# chacun son tour (ticket #365) : deux répliques d'une conversation ne s'écrivent jamais en même temps
	var typing := 0
	for b: Variant in d._bubbles.values():
		if is_instance_valid(b) and (b as SpeechBubble).is_typing() and str((b as SpeechBubble).get_meta("sorte", "")) \
				== Dialogue.CONVERSATION:
			typing += 1
	if typing > 1:
		_ui_defects += 1
		Log.warn("essai", "Deux répliques s'écrivent en même temps à %.0f s" % _t)
	for sp: Variant in d._bubbles.keys():
		var b: SpeechBubble = d._bubbles[sp]
		if not is_instance_valid(b) or _heard.has(b.get_instance_id()) or sp == player:
			continue
		_heard[b.get_instance_id()] = true
		var asked := (focus != null and focus.is_open()) or _t - _last_press < 4.0 \
			or (_addressed.has(sp) and _t - float(_addressed[sp]) < ADDRESSED_FOR) \
			or (Mischief.current() != null and Mischief.current().reacting(sp))  # « Pardon ! » : il l'a bousculé
		var q := QuestEngine.current()
		if q != null and q.last_hint != _hint_seen:
			_hint_seen = q.last_hint
			_hint_t = _t
		# une conséquence de ce qu'il vient de faire (« Le rond-point est adopté ! », le merci d'une quête finie) ou un
		# indice (il piétine : c'est l'aide prévue) : demandé, en somme ; compté à part
		var answer := q != null and chapter and (b.text == q.last_hint or _t - _hint_t < 10.0 or _t - _progress_t < 8.0
			or _progress_signature(q) != _progress_key)
		if not asked and answer:
			_answers += 1
		elif not asked:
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
	if chapter:
		_note_idle()
		var q := QuestEngine.current()
		var reached := str(q.current_step().get("id", "fin")) if q != null and not q.is_finished() else "fin"
		# les remarques en passant sont permises, rares (régisseur Attention : pas avant 4 min, pas plus d'une toutes les
		# 50 s) ; le seuil : une toutes les 3 minutes en moyenne
		var allowed := int(_t / 180.0)
		var ok := _longest_idle <= IDLE_LIMIT and _longest_rescue <= RESCUE_LIMIT and _unasked <= allowed \
			and _ui_defects == 0 and q != null and q.is_finished()
		Log.info("essai", ("RAPPORT_CHAPITRE %s · graine " + str(seed_value) + " · profil " + ("distrait (perdu %d fois, rattrapé %d, au plus tard %.0f s après un progrès, au plus %.0f)" % [
			_lost_count, _found_count, _longest_rescue, RESCUE_LIMIT] if distracted else "appliqué") + " · étape atteinte : %s · étapes du rond-point : %s · plus long temps sans progrès : %.0f s (%s) · bulles non demandées : %d (au plus %d ; plus %d en réponse à un progrès ou indices) · défauts d'interface : %d") %
			["OK" if ok else "ÉCHEC", reached, ", ".join(_chapter_steps), _longest_idle, _longest_idle_at, _unasked, allowed,
			_answers, _ui_defects])
	Log.info("essai", "RAPPORT_ESSAI fin (%s) à %.0f s · étapes : %s · bloqué %d fois · défauts d'interface : %d · bulles non demandées : %d · phrases répétées : %d" %
		[why, _t, ", ".join(_durations), _stuck_events, _ui_defects, _unasked, _repeats])
	get_tree().create_timer(2.0).timeout.connect(func() -> void: get_tree().quit())


# ---------------------------------------------------------------- tout le chapitre (ticket #286)
# Après le tuto, il fait comme un joueur qui regarde sa carte : il va vers la cible de mission la plus proche (celles
# du carnet : les quêtes des habitants découvertes d'abord, puis la mission), et, arrivé, il fait l'action principale
# de la liste. S'il n'y a rien à faire là, il prend un document de l'étape et réessaie, puis il essaie ailleurs.
# Ce qui le bloque est presque toujours ce qui bloquerait un joueur : le journal le dit (« rien à faire »).

const NEAR_GOAL := 2.2
const TRY_TIME := 8.0  ## près d'une cible sans rien pouvoir y faire : il essaie ailleurs
const RETRY_AFTER := 90.0  ## une cible essayée en vain : il y revient après ce temps
const IDLE_LIMIT := 120.0  ## seuil du document 11-le-chapitre.md : jamais plus de 2 min sans progrès
## (joueur distrait, ticket #373) le jeu doit le rattraper vite : le repère vient à 60 s sans progrès, il le voit
## dans les secondes qui suivent ; au-delà, le filet a manqué
const RESCUE_LIMIT := 75.0
const GIVE_UP_IDLE := 600.0  ## dix minutes sans rien : l'essai s'arrête (échec), inutile d'attendre la fin du temps
const NOT_THE_TASK: Array[String] = ["lancer", "viser", "lire", "poser", "se_lever", "s_asseoir", "prendre", "poste:photocopier",
	"poste:froisser"]  # (à la ramette, à côté de la table du conseil : il froissait en boucle, CI du 04/12, ticket #311)
var _gesture_cool := 0.0
const FETCH_LIMIT := 30.0  ## secondes pour atteindre une feuille à prendre (45 : trop près du seuil sans progrès, #311)
var _fetch_target: Prop
var _fetch_since := 0.0
var _unreachable := {}
const UNREACHABLE_FOR := 120.0  ## une feuille hors d'atteinte : il réessaie deux minutes plus tard (un habitant passait)


func _out_of_reach(o: Object) -> bool:
	return _unreachable.has(o) and _t - float(_unreachable[o]) < UNREACHABLE_FOR


var chapter := false
var _goal := Vector3.INF
var _goal_label := ""
var _near_since := -1.0
var _tried := {}  ## « x;z » -> moment où il a renoncé
var _progress_key := ""
var _progress_t := 0.0
var _answers := 0  ## bulles venues d'elles-mêmes mais en réponse à un progrès, ou un indice
var _longest_idle := 0.0
var _longest_idle_at := ""
var _rescued_t := -1.0  ## (distrait) quand le jeu l'a remis sur la voie pour la dernière fois
var _longest_rescue := 0.0  ## (distrait) le plus long temps entre un progrès et le rattrapage
var _chapter_steps: Array[String] = []
var _quest_step := -1
var _quest_step_t := 0.0
var _fetching := false
var _goal_action := ""  ## l'action qui fait la cible, quand on la connaît (un poste : « poste:quete:poste ») ; ""
## sinon (il choisit la plus probable, _main_action)
var _goal_kind := ""  ## le type de condition de l'objectif suivi (vote, remettre…)
var _presses_here := 0  ## appuis faits à la cible en cours, sans progrès
const MAX_PRESSES := 3


var _repick_t := -INF
## La règle d'abandon d'une cible (ticket #326, `Patience`) : ni rapproché ni progrès depuis ce temps, il essaie
## ailleurs. (Bien sous le seuil de deux minutes sans progrès : il lui reste le temps de faire autre chose.)
const GOAL_PATIENCE := 40.0
var _patience := Patience.new()


func _chapter(q: QuestEngine) -> void:
	if q.is_finished():
		_finish("chapitre fini")
		return
	_track_progress(q)
	if _t - _progress_t > GIVE_UP_IDLE:
		_finish("plus rien n'avance depuis %.0f s" % GIVE_UP_IDLE)
		return
	if distracted and _wander(q):
		return
	if q.donation() > 0 and _collect_donations():
		return
	var goals := _goals(q)
	if _goal == Vector3.INF or not goals.any(func(g: Array) -> bool: return (g[0] as Vector3).distance_to(_goal) < 0.8) \
			or _recently_tried(_goal):
		if _goal != Vector3.INF and _t - _repick_t > 30.0:  # (pourquoi il change de cible : le journal le dit, une fois)
			_repick_t = _t
			Log.info("essai", "Il quitte (%.1f ; %.1f) : %s" % [_goal.x, _goal.z, "déjà essayée" if _recently_tried(_goal)
				else "plus sur la carte (cibles : %s)" % str(goals.map(func(g: Array) -> String: return _key(g[0])))])
		_pick_goal(goals)
	if _goal == Vector3.INF:
		_walk(Vector3.INF)
		return
	if not _drive_phase() and _get_off():  # (la phase d'engin finie, il gardait le rouleau jusque dans la mairie, 04/12)
		return
	if _goal_kind == "chantier" and _goal_label != "" and not _side_titles.has(_goal_label) \
			and (_chantier_lay() or _chantier_drive()):
		return
	if _goal_kind == "vote" and _convince_council():  # (avant le vote : les conseillers qu'on peut convaincre)
		return
	if _goal_kind in ["vote", "poser"] and _holds_step_document(q):
		if _top_is_step_document():
			_lay_on_goal()  # (le projet sur la table du conseil : il se coinçait derrière les conseillers, essai du 03/12)
			return
		# le projet est dessous (la convocation montrée à Kévin restait sur la pile) : il pose ce qui le couvre, comme
		# un joueur ; sinon « Faire » parlait à Jean-Pierre assis à côté, 216 s sans progrès, joueur distrait, CI du 10/12
		if _do("poser"):
			Log.info("essai", "Il pose ce qui couvre le document de l'étape")
			return
	# le document de l'étape d'abord, s'il en faut un (il marchait vers le centre de la table du conseil sans le projet,
	# et sa patience l'y faisait insister deux fois 40 s : 158 s, joueur distrait, CI du 07/12)
	if not _side_titles.has(_goal_label) and not _arrived() and _needs_document(q) and not _holds_step_document(q) \
			and _fetch_step_document(q):
		return
	if not _arrived() and not _fetching:
		_near_since = -1.0
		var left := _route_left(_flat(_goal)) if _route_to.distance_to(_goal) < 0.6 else _flat(_goal)
		_patience.watch(_goal, left, _t)
		if _patience.exhausted(_t, _progress_t, GOAL_PATIENCE):
			Log.info("essai", "Plus rapproché de « %s » (%.1f ; %.1f) depuis %.0f s : il essaie ailleurs" % [_goal_label,
				_goal.x, _goal.z, GOAL_PATIENCE])
			_tried[_key(_goal)] = _t
			_note_side_fail()
			_goal = Vector3.INF
			_patience.reset()
			return
		# (seulement pour un objectif qui vise des gens : une boîte aux lettres à 35 cm d'une conseillère était prise
		# pour elle, et il lui parlait au lieu de glisser le projet, CI du 07/12)
		var who := _person_at(_goal) if _goal_kind in PERSON_GOALS and not _side_titles.has(_goal_label) else null
		if who != null:  # une personne : la même approche partout (une place libre d'où on la voit, tourné vers elle ;
			_approach(who.global_position, REACH_PERSON, true)  # assise à la table du conseil, la marche droite n'y
		else:  # arrivait pas : 415 s, joueur distrait, ticket #337)
			_walk(_goal)
		return
	if _near_since < 0.0:
		_near_since = _t
	var main := not _side_titles.has(_goal_label)  # (les documents de l'étape : pas pour une quête d'habitant ; il
	# portait le projet au mariage de Kévin et faisait tomber sa pile, essai du 04/12)
	if main and _needs_document(q) and not _holds_step_document(q) and _fetch_step_document(q):
		return  # (une boîte aux lettres, une remise : il faut d'abord la feuille en main)
	var a := _main_action()
	if a != null and _presses_here < MAX_PRESSES:
		_walk(Vector3.INF)
		if _press(a.key):
			_presses_here += 1
			Log.info("essai", "« %s » pour « %s »" % [a.label, _goal_label])
		return
	if main and _t - _near_since > TRY_TIME * 0.5 and not _holds_step_document(q) and _fetch_step_document(q):
		return
	_fetching = false
	if _t - _near_since > TRY_TIME:
		if not _recently_tried(_goal):
			Log.info("essai", "Rien à faire à « %s » (%.1f ; %.1f) à %.0f s ; la liste : %s" % [_goal_label, _goal.x, _goal.z, _t,
				", ".join(_list_labels())])
		_tried[_key(_goal)] = _t
		_note_side_fail()
		_goal = Vector3.INF
		return
	if _presses_here >= MAX_PRESSES and _t - _near_since > TRY_TIME * 0.5:  # il a appuyé, rien n'a bougé : ailleurs
		Log.info("essai", "Sans effet à « %s » (%.1f ; %.1f) après %d appuis ; la liste : %s" % [_goal_label, _goal.x, _goal.z,
			_presses_here, ", ".join(_list_labels())])
		_tried[_key(_goal)] = _t
		_note_side_fail()
		_goal = Vector3.INF
		return
	_walk(_goal)  # tout près : il se tourne vers la cible (l'action n'apparaît que face à elle)


## d'où l'on pose sur une table (la feuille tombe devant soi, ou sur la table un peu plus loin) : au plus près (la
## grille des chemins garde une marge autour des meubles)
const REACH_TABLE: Array[float] = [0.9, 1.1, 1.3, 1.5]
const REACH_PERSON: Array[float] = [0.8, 1.1, 1.4, 1.7, 2.0]  ## (on parle à 2,2 m : Hands.TALK_REACH)
const REACH_SHEET: Array[float] = [0.55, 0.75, 0.95, 1.15]  ## d'où l'on prend une feuille posée
var _approach_for := Vector3.INF
var _approach_at := Vector3.INF
var _approach_back := false
var _approach_since := 0.0
var _approach_avoid: Array[Vector3] = []  ## les places où il n'arrive pas (un habitant, une chaise) : il en prend une autre
const APPROACH_LIMIT := 12.0


## Poser le document sur la cible (une table) : il va à une place libre au bord, se tourne vers le centre, pose.
func _lay_on_goal() -> void:
	if not _approach(_goal, REACH_TABLE):
		return
	var a := _action("poser")
	if a != null and _press(a.key):
		Log.info("essai", "« %s » pour « %s »" % [a.label, _goal_label])


## S'approcher d'un point qu'on ne peut pas atteindre (sur une table, un bureau) : une place libre et atteignable à
## l'une de ces distances, puis face à lui. Vrai quand il y est, tourné vers lui. (On ne se tourne qu'en marchant :
## pousser contre un meuble ne fait pas pivoter ; il recule d'un pas et revient.)
## `person` : on lui parle, donc on le voit (pas de cloison entre les deux) ; une table, un engin : pas besoin.
func _approach(at: Vector3, radii: Array[float], person := false) -> bool:
	var stuck := _approach_for.distance_to(at) <= 0.3 and _t - _approach_since > APPROACH_LIMIT
	if stuck:
		_approach_avoid.append(_approach_at)
		Log.info("essai", "Il n'arrive pas en (%.1f ; %.1f) : il essaie une autre place (autour : %s)" % [_approach_at.x,
			_approach_at.z, _people_around()])
	if _approach_for.distance_to(at) > 0.3 or stuck:
		if _approach_for.distance_to(at) > 0.3:
			_approach_avoid.clear()
		_approach_for = at
		_approach_since = _t
		var here := Vector3(player.global_position.x, player.global_position.y, player.global_position.z)
		var d_here := _flat_between(here, at)
		# déjà à bonne distance : il reste là et se tourne, plutôt que chercher une place de l'autre côté du meuble
		# (il tournait autour de la table du conseil, à 30 cm de son bord, essai du 04/12)
		_approach_person = person
		if d_here >= radii[0] - 0.25 and d_here <= radii.back() and (not person or (_sees(here, at) and _first_in_line(here, at))) and not _approach_avoid.any(
				func(v: Vector3) -> bool: return _flat_between(v, here) < 0.3):
			_approach_at = here
		else:
			_approach_at = _reach_spot(at, radii)
		_approach_back = false
		Log.info("essai", "Il s'approche de (%.1f ; %.1f) par (%.1f ; %.1f)" % [at.x, at.z, _approach_at.x, _approach_at.z])
	# (sans place libre, la place est le point lui-même : « s'en écarter » n'avait plus de sens, il restait planté à
	# 20 cm de la dernière jardinière, mal tourné, 600 s, essai appliqué, CI du 10/12) : il recule d'où il vient
	var away := _approach_at - Vector3(at.x, _approach_at.y, at.z)
	if away.length() < 0.1:
		away = Vector3(player.global_position.x - at.x, 0.0, player.global_position.z - at.z)
	if away.length() < 0.05:
		away = Vector3(0.0, 0.0, 1.0)
	var back := _approach_at + away.normalized() * 0.7
	if _approach_back:
		if _flat(back) > 0.3:
			_walk(back)
			return false
		_approach_back = false
	if _flat(_approach_at) > 0.3:
		_walk(_approach_at)
		return false
	# (arrivé à 0,3 m d'une place à 2 m : jusqu'à 2,3 m, hors de portée de voix ; il restait planté devant Gérard et
	# Nadia, assis au fond de la table, sans « Parler » dans la liste, 123 s, essai distrait, PR #352) : le dernier pas
	if person and _flat(at) > Hands.TALK_REACH - 0.15:
		_walk(at)
		return false
	var to := at - player.global_position
	to.y = 0.0
	var facing := Vector3(sin(player.model.rotation.y), 0.0, cos(player.model.rotation.y))
	if facing.angle_to(to) > 0.45:
		_approach_back = true
		return false
	player.forced_input = Vector2.ZERO
	return true


## La place libre la plus proche du point (par distances croissantes), que le joueur peut atteindre, puis la plus
## proche de lui. (La grille élargit les meubles et les habitants de la demi-largeur d'un corps.)
func _reach_spot(at: Vector3, radii: Array[float]) -> Vector3:
	for r: float in radii:
		var best := Vector3.INF
		for k in 24:
			var c := at + Vector3(cos(k * TAU / 24.0), 0.0, sin(k * TAU / 24.0)) * r
			c.y = player.global_position.y
			if _approach_avoid.any(func(v: Vector3) -> bool: return _flat_between(v, c) < 0.3):
				continue
			if _nav != null:
				if not _nav.is_free(c) or (_approach_person and not (_sees(c, at) and _first_in_line(c, at))):
					continue  # (pas derrière une cloison, ni derrière un autre habitant)
				var route := _nav.path(player.global_position, c)
				if route.is_empty() or Vector2(route.back().x - c.x, route.back().z - c.z).length() > 0.4:
					continue  # (une case libre, mais enfermée : derrière le bureau du maire)
			if best == Vector3.INF or _flat(c) < _flat(best):
				best = c
		if best != Vector3.INF:
			return best
	var cell := _cell_spot(at, radii)
	if cell != Vector3.INF:
		return cell
	if not _approach_avoid.is_empty():  # toutes essayées : il en refait le tour (les conseillers ont pu bouger), jamais
		_approach_avoid.clear()  # le centre de la table, où l'on n'arrive pas (essai du chapitre : 600 s, ticket #286)
		Log.info("essai", "Plus de place libre autour de (%.1f ; %.1f) : il refait le tour" % [at.x, at.z])
		return _reach_spot(at, radii)
	return at


## Les 24 directions n'ont rien donné : toutes les cases libres de la grille entre le premier et le dernier rayon, de
## la plus proche du point à la plus loin (mêmes conditions). Autour d'une table pleine, la place libre est souvent
## entre deux directions : Gérard, assis entre Monique et le bord de la table, restait « sans place d'où lui parler »
## alors qu'un joueur s'y tenait (155 s sans progrès à l'étape des dons, essai distrait, PR #352).
func _cell_spot(at: Vector3, radii: Array[float]) -> Vector3:
	if _nav == null:
		return Vector3.INF
	var lo: float = radii[0] - 0.25
	var hi: float = radii.back()
	var cells: Array[Vector3] = []
	var n := int(ceil(hi / NavGrid.CELL))
	var c0 := _nav.cell_of(at)
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var c := _nav.center_of(c0 + Vector2i(dx, dz))
			c.y = player.global_position.y
			var d := _flat_between(c, at)
			if d >= lo and d <= hi:
				cells.append(c)
	cells.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _flat_between(a, at) < _flat_between(b, at))
	for c: Vector3 in cells:
		if _approach_avoid.any(func(v: Vector3) -> bool: return _flat_between(v, c) < 0.3):
			continue
		if not _nav.is_free(c) or (_approach_person and not (_sees(c, at) and _first_in_line(c, at))):
			continue
		var route := _nav.path(player.global_position, c)
		if route.is_empty() or Vector2(route.back().x - c.x, route.back().z - c.z).length() > 0.4:
			continue
		return c
	return Vector3.INF


var _approach_person := false


## D'ici, tourné vers `at`, c'est bien lui qu'on vise (Hands._npc_in_front) : aucun autre habitant devant, plus dans
## l'axe ou plus près à écart égal. (Nadia, au fond de la table, derrière un conseiller assis dans l'axe : il était à
## portée, mais « Parler » visait le conseiller ; 123 s sans progrès, essai distrait, PR #352.)
func _first_in_line(from: Vector3, at: Vector3) -> bool:
	var village := get_tree().get_first_node_in_group("village") as Village
	var to := Vector3(at.x - from.x, 0.0, at.z - from.z)
	if village == null or to.length() < 0.01:
		return true
	var fwd := to.normalized()
	var mine := Hands.front_score(1.0, to.length())
	for npc: PersonModel in village.all_npcs:
		var o := Vector3(npc.global_position.x - from.x, 0.0, npc.global_position.z - from.z)
		var d := o.length()
		if not npc.visible or _flat_between(npc.global_position, at) < 0.2 or d >= Hands.TALK_REACH or d < 0.01:
			continue
		var dot := fwd.dot(o / d)
		if dot > 0.5 and Hands.front_score(dot, d) <= mine + 0.02:
			return false
	return true


func _sees(from: Vector3, at: Vector3) -> bool:
	return Hands.sight_clear(player.get_world_3d().direct_space_state, from, at)


## Pour `NavGrid.path` : on arrive d'où l'on voit la cible (pas derrière un mur, ticket #326).
func _sees_from(at: Vector3) -> Callable:
	return func(p: Vector3) -> bool: return _sees(p, at)


## Un point du sol où il peut aller tout droit d'où il est, sans rien heurter (le départ d'un chemin).
func _reachable() -> Callable:
	return func(p: Vector3) -> bool:
		return not player.test_move(player.global_transform, Vector3(p.x - player.global_position.x, 0.0,
			p.z - player.global_position.z))


static func _flat_between(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


var _convince_since := {}  ## conseiller -> quand il a commencé à le convaincre
var _convince_given_up := {}
var _convince_for := ""
var _convince_sheet_since := 0.0
const CONVINCE_LIMIT := 40.0  ## un conseiller qu'on n'arrive pas à convaincre : on passe au vote (90 s : la moitié du
## seuil sans progrès, ticket #311 ; 60 : Gérard, assis dans le coin de la ramette, en coûtait encore autant, #321)
const SHEET_LIMIT := 30.0  ## pour atteindre la feuille qui le convaincra


## Avant le vote, comme un joueur qui a écouté les lubies : un conseiller qui ne votera pas pour et attend un document
## qu'on peut trouver (data/conseillers.json, « convaincre ») ; il va chercher le document et le lui montre.
## Faux s'il n'y a personne à convaincre.
func _convince_council() -> bool:
	var council := Council.current()
	var village := get_tree().get_first_node_in_group("village") as Village
	var props := Props.current()
	if council == null or village == null or props == null:
		return false
	for m: Dictionary in council.members:
		var c: Dictionary = m.get("convaincre", {})
		var id := str(m["id"])
		if c.is_empty() or council.intent(m) == "pour" or _convince_given_up.has(id) \
				or council._shown.has("%s:%s" % [id, c.get("document", "")]):
			continue
		var npc: Node3D = village.npcs.get(str(m["pnj"]), null)
		var doc := str(c.get("document", ""))
		var pile: Array = props.carried_by(player.peer_id)["pile"]
		var on_top := not pile.is_empty() and (pile.back() as Prop).doc_type == doc
		var sheet: Prop = null
		if not on_top:
			for p: Prop in props.all():
				if p.doc_type == doc and p.carrier == 0 and p.visible and not _out_of_reach(p) \
						and (sheet == null or _flat(p.global_position) < _flat(sheet.global_position)):
					sheet = p
		if npc == null or not npc.visible or (not on_top and sheet == null):
			continue
		if not _convince_since.has(id):
			_convince_since[id] = _t
			Log.info("essai", "Il va convaincre %s avec « %s »" % [m["nom"], doc])
		if _t - float(_convince_since[id]) > CONVINCE_LIMIT:
			Log.warn("essai", "%s : pas convaincu en %.0f s, il laisse tomber" % [m["nom"], CONVINCE_LIMIT])
			_convince_given_up[id] = true
			continue
		if on_top:
			if _go_and_do(npc, "donner"):
				Log.info("essai", "Il montre « %s » à %s" % [doc, m["nom"]])
			return true
		if id != _convince_for or on_top:  # (le chrono va par conseiller : deux feuilles à égale distance se passaient
			_convince_for = id  # le relais et le remettaient à zéro, CI du 04/12)
			_convince_sheet_since = _t
		elif _t - _convince_sheet_since > SHEET_LIMIT:  # (sur l'étagère des archives, coin de la ramette : il tournait
			# autour 90 s, ticket #311) : hors d'atteinte pour un moment, il en cherche une autre ou laisse tomber
			Log.warn("essai", "« %s » hors d'atteinte en %s : il en cherche une autre" % [sheet.display_name(), _v3(sheet.global_position)])
			_unreachable[sheet] = _t
			_convince_sheet_since = _t
			return true
		var a := _action("prendre")
		if a != null and a.target == sheet:
			_walk(Vector3.INF)
			_press(a.key)
		elif _approach(sheet.global_position, REACH_SHEET) and a != null:
			_press(a.key)  # (une autre feuille posée devant passe d'abord : il la prend aussi, comme un joueur)
		return true
	return false


const DONOR_PATIENCE := 25.0  ## un joueur n'insiste pas plus pour croiser un habitant (40 s : trois habitants hors
## d'atteinte faisaient deux minutes sans rien, CI du 04/12)
var _donor_since := {}  ## habitant -> quand il est allé lui parler (pour son don)
var _donor_target := ""


## L'étape des dons (financer) : comme le dit l'indice, il va parler aux habitants qui sont pour le projet et n'ont
## pas encore donné, le plus proche d'abord (DONOR_PATIENCE chacun au plus). Faux s'il n'y a plus personne à voir.
func _collect_donations() -> bool:
	var rel := Relations.current()
	var village := get_tree().get_first_node_in_group("village") as Village
	if rel == null or village == null:
		return false
	if _donor_target != "" and (rel.donors.has(_donor_target) or _t - float(_donor_since[_donor_target]) > DONOR_PATIENCE):
		if not rel.donors.has(_donor_target):
			Log.info("essai", "Pas de don de « %s » : il passe au suivant" % _donor_target)
		_donor_target = ""
	var best: PersonModel = null
	for npc: PersonModel in village.all_npcs:
		var id := str(npc.get_meta("habitant", ""))
		if id == "" or not npc.visible or rel.donors.has(id) or rel.stance(id) != "pour":
			continue
		# (un habitant essayé en vain : de nouveau après RETRY_AFTER ; essayé une seule fois, il ne restait que la cible
		# de la carte, une conseillère assise qu'il n'abordait pas, 415 s, joueur distrait, ticket #337)
		if (_donor_target != "" and id != _donor_target) or (_donor_target == "" and _donor_since.has(id)
				and _t - float(_donor_since[id]) < RETRY_AFTER):
			continue
		if best == null or _flat(npc.global_position) < _flat(best.global_position):
			best = npc
	if best == null:
		return false
	var who := str(best.get_meta("habitant"))
	if _donor_target == "":
		_donor_target = who
		_donor_since[who] = _t
		Log.info("essai", "Il va voir « %s », qui est pour le projet (les dons)" % who)
	_go_and_do(best, "parler")
	# aucune place d'où le viser (Gérard, assis derrière Monique : « Parler » la vise elle) : il n'insiste pas, comme un
	# joueur, et revient plus tard (RETRY_AFTER ; il s'acharnait 25 s à chaque tour, essai distrait, PR #352)
	if _flat_between(_approach_for, best.global_position) < 0.3 and _flat_between(_approach_at, best.global_position) < 0.05:
		Log.info("essai", "Pas de place d'où parler à « %s » : il passe au suivant" % who)
		_donor_since[who] = _t
		_donor_target = ""
		_approach_for = Vector3.INF
	return true


var _side_titles := {}  ## les titres des quêtes secondaires vues sur la carte
var _side_fails := {}
var _side_given_up := {}
const SIDE_TRIES := 3  ## une quête secondaire où il échoue trois fois : il la laisse (elle est facultative)


func _note_side_fail() -> void:
	if not _side_titles.has(_goal_label):
		return
	_side_fails[_goal_label] = int(_side_fails.get(_goal_label, 0)) + 1
	if int(_side_fails[_goal_label]) >= SIDE_TRIES:
		_side_given_up[_goal_label] = true
		Log.warn("essai", "« %s » : rien n'avance après %d essais, il laisse cette quête secondaire" % [_goal_label, SIDE_TRIES])


## Une phase du chantier où l'on pose des objets (cônes, bordures, jardinières) : il prend un objet livré, va à la
## marque libre la plus proche et le pose dessus (devant lui). Faux si la phase n'est pas de ce genre.
var _lay_item: Prop = null
var _lay_since := 0.0
var _lay_at := Vector3.ZERO


func _chantier_lay() -> bool:
	var ch := Chantier.current()
	var props := Props.current()
	if ch == null or props == null or ch.phase < 0 or ch.finished():
		return false
	var p := ch.current_phase()
	if str(p.get("action", "")) != "poser":
		return false
	if _get_off():
		return true
	var kind := str(p["objet"])
	var marks: Array = ch.spots(ch.phase)
	var pile: Array = props.carried_by(player.peer_id)["pile"]
	if not pile.is_empty() and (pile.back() as Prop).kind == kind:
		var best := Vector3.INF
		for i in marks.size():
			var m: Vector2 = marks[i]
			if not ch.done.has(i) and (best == Vector3.INF or _flat(Vector3(m.x, 0, m.y)) < _flat(best)):
				best = Vector3(m.x, 0, m.y)
		if best == Vector3.INF:
			return false
		if _approach(best, [0.45, 0.6, 0.75]):
			var a := _action("poser")
			if a != null and _press(a.key):
				Log.info("essai", "Il pose un objet « %s » sur la marque (%.1f ; %.1f)" % [kind, best.x, best.z])
		return true
	var free: Array[Prop] = []
	for o: Prop in props.all():
		if o.kind == kind and not o.is_carried() and o.visible and not _out_of_reach(o):
			free.append(o)
	# (les objets libres : `free_items`)
	var left := free_items(free.map(func(o: Prop) -> Vector2: return Vector2(o.global_position.x, o.global_position.z)),
		marks, ch.done, float(p.get("portee", 0.5)) + 0.1, bool(p.get("integre", false)))
	free.assign(left.map(func(k: int) -> Prop: return free[k]))
	var item: Prop = null
	for o: Prop in free:
		if item == null or _flat(o.global_position) < _flat(item.global_position):
			item = o
	if item == null:
		return false
	if item != _lay_item or _flat_between(item.global_position, _lay_at) > 2.0:
		_lay_item = item  # (un objet projeté puis remis à sa place : le délai repart, essai du 04/12)
		_lay_since = _t
	elif _t - _lay_since > FETCH_LIMIT:  # (posé trop haut, coincé) : il en prend un autre
		Log.warn("essai", "Objet « %s » en (%.1f ; %.1f) hors d'atteinte : il en prend un autre" % [kind, item.global_position.x, item.global_position.z])
		_unreachable[item] = _t
		_lay_item = null
		return true
	_lay_at = item.global_position
	var take := _action("prendre")
	if take != null and take.target == item:
		_walk(Vector3.INF)
		_press(take.key)
	elif _flat(item.global_position) > 1.6:
		_walk(item.global_position)
	elif _flat(item.global_position) < 1.3 and (take == null or take.target != item):
		# à portée, mais il vise autre chose (le poste de comptage à côté de la jardinière : « Prendre » n'était pas
		# dans la liste, essai du 09/12, #364) : comme un joueur, il se tourne vers l'objet et s'en approche
		_walk(item.global_position)
	elif _approach(item.global_position, REACH_SHEET) and take != null:
		_press(take.key)
	return true


## Les objets encore à poser (leurs indices dans `at`, pur). Sur une marque faite, un objet (le plus proche) y est
## posé : un cône du balisage. Les autres sont libres : à côté d'une marque pas encore faite, il le reprend (une bordure
## tombée à 55 cm l'y laissait plantée 288 s, essai du 04/12) ; une bordure en trop sur une marque déjà faite aussi
## (220 s sans en trouver d'autre, CI du 04/12, #311). Dans une phase « intégrée » (bordures, jardinières), l'objet
## posé devient le décor et disparaît : tout ce qui reste est libre (la dernière bordure, tombée près d'une marque
## scellée, passait pour posée : 167 s sans rien trouver, CI du 04/12).
static func free_items(at: Array, marks: Array, done: Array, reach: float, integrated: bool) -> Array[int]:
	var left: Array[int] = []
	left.assign(range(at.size()))
	if integrated:
		return left
	for i in marks.size():
		if done.has(i):
			var on := placed_on(left.map(func(k: int) -> Vector2: return at[k]), marks[i], reach)
			if on >= 0:
				left.remove_at(on)
	return left


## L'objet posé sur une marque : le plus proche, à portée ; -1 si aucun (pur).
static func placed_on(at: Array, mark: Vector2, reach: float) -> int:
	var best := -1
	for k in at.size():
		var d := (at[k] as Vector2).distance_to(mark)
		if d <= reach and (best < 0 or d < (at[best] as Vector2).distance_to(mark)):
			best = k
	return best


## Une phase d'engin (creuser à la pelleteuse, rouler l'enrobé) : il monte dans l'engin, puis s'arrête sur chaque
## marque le temps qu'il faut. Faux si la phase n'est pas de ce genre.
func _chantier_drive() -> bool:
	var ch := Chantier.current()
	var v := Vehicles.current()
	if ch == null or v == null or ch.phase < 0 or ch.finished():
		return false
	var p := ch.current_phase()
	if str(p.get("action", "")) != "engin":
		return false
	var vid := str(p.get("vehicule", ""))
	var mine := v.driven_by(player.peer_id)
	if mine != vid:
		if mine != "" and _get_off():
			return true
		if not v.state.has(vid):
			return false
		var a := _action_with("monter:" + vid)
		if a != null:
			_walk(Vector3.INF)
			if _press(a.key):
				Log.info("essai", "Il monte : %s" % a.label)
		else:
			_walk(v.state[vid]["position"])
		return true
	var marks: Array = ch.spots(ch.phase)
	var best := Vector3.INF
	for i in marks.size():
		var m: Vector2 = marks[i]
		if not ch.done.has(i) and (best == Vector3.INF or _flat(Vector3(m.x, 0, m.y)) < _flat(best)):
			best = Vector3(m.x, 0, m.y)
	if best == Vector3.INF:
		return false
	_walk(best)  # (à moins de 35 cm, il s'arrête : l'engin travaille)
	return true


## Il suit une phase d'engin du chantier (creuser, rouler) : il garde l'engin.
func _drive_phase() -> bool:
	var ch := Chantier.current()
	return ch != null and ch.phase >= 0 and not ch.finished() and str(ch.current_phase().get("action", "")) == "engin" \
			and _goal_kind == "chantier" and not _side_titles.has(_goal_label)


## Il descend de l'engin qu'il conduit (vrai tant qu'il est dessus).
func _get_off() -> bool:
	var v := Vehicles.current()
	if v == null or v.driven_by(player.peer_id) == "":
		return false
	var a := _action_with("descendre")
	_walk(Vector3.INF)
	if a != null:
		_press(a.key)
	return true


## La première action de la liste dont l'identifiant contient ce texte, ou null.
func _action_with(part: String) -> InteractionAction:
	var hands := player.get_node_or_null("Mains") as Hands
	if hands == null:
		return null
	for a in hands.actions:
		if a.enabled and a.id.contains(part):
			return a
	return null


## Arrivé : près de la cible, ou sur la case libre la plus proche d'elle (une table, un comptoir : on ne marche pas dessus).
const PERSON_GOALS := ["remettre", "soutien", "budget"]  ## les objectifs dont les cibles sont des habitants


## L'habitant qui se tient à cette cible (la carte montre sa place), ou null.
func _person_at(at: Vector3) -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return null
	for npc: PersonModel in village.all_npcs:
		if npc.is_visible_in_tree() and _flat_between(npc.global_position, at) < 0.8:
			return npc
	return null


func _arrived() -> bool:
	if _flat(_goal) <= NEAR_GOAL:
		return true
	if _nav == null:
		return false
	var stand := _nav.center_of(_nav.nearest_free(_goal))
	return _flat(stand) < 0.6 and _flat(_goal) < NEAR_GOAL * 2.0


## Les cibles de la carte : celles des quêtes des habitants découvertes, puis celles de la mission.
func _goals(q: QuestEngine) -> Array:
	var side: Array = []
	var sq := SideQuests.current() if not distracted else null  # (distrait : les quêtes des habitants sont au carnet)
	if sq != null:
		for qid: String in sq.targets:
			var entry: Dictionary = sq.targets[qid]
			if _side_given_up.has(str(entry.get("titre", qid))) or _side_step_has_load(sq, qid):
				continue
			for oid: String in (entry.get("cibles", {}) as Dictionary):
				for at: Vector3 in entry["cibles"][oid]:
					side.append([at, str(entry.get("titre", qid)), _spot_action(sq, qid, oid)])
					_side_titles[str(entry.get("titre", qid))] = true
	var main: Array = []
	for o: Dictionary in q.current_step().get("objectifs", []):  # dans l'ordre, comme l'épingle : le premier à faire
		var id := str(o.get("id", ""))
		if q.done.has(id) or (q.targets.get(id, []) as Array).is_empty():
			continue
		for at: Vector3 in q.targets[id]:
			main.append([at, str(o.get("texte", id))])
		_goal_kind = str((o.get("condition", {}) as Dictionary).get("type", ""))
		break
	return side + main if not side.is_empty() else main


## L'action d'un objectif qu'un poste accomplit (son évènement) : « poste:quete:poste » ; "" si ce n'est pas un poste.
## Le joueur virtuel appuie sur celle-là, pas sur la première venue (aux moments du conseil, il imprimait le plan de
## situation en boucle jusqu'à faire tomber sa pile, CI du 04/12, ticket #295).
static func _spot_action(sq: SideQuests, qid: String, oid: String) -> String:
	var steps: Array = (sq.defs.get(qid, {}) as Dictionary).get("etapes", [])
	var i := int((sq.states.get(qid, {}) as Dictionary).get("etape", 0))
	if i < 0 or i >= steps.size():
		return ""
	var step: Dictionary = steps[i]
	var event := ""
	for o: Dictionary in step.get("objectifs", []):
		if str(o.get("id", "")) == oid and str((o.get("condition", {}) as Dictionary).get("type", "")) == "evenement":
			event = str(o["condition"].get("nom", ""))
	if event == "":
		return ""
	for spot: Dictionary in step.get("postes", []):
		if str(spot.get("evenement", "")) == event and not spot.get("a_deux", false):
			return "poste:%s:%s" % [qid, spot.get("id", "")]
	return ""


## L'étape en cours de cette quête d'habitant fait porter une charge (un piano, un tronc) : seul, on la traîne à
## 28 % de la vitesse ; il ne s'y lance pas (il traînait le piano dans le village 600 s, CI du 04/12, ticket #311).
static func _side_step_has_load(sq: SideQuests, qid: String) -> bool:
	var steps: Array = (sq.defs.get(qid, {}) as Dictionary).get("etapes", [])
	var i := int((sq.states.get(qid, {}) as Dictionary).get("etape", 0))
	return i >= 0 and i < steps.size() and not ((steps[i] as Dictionary).get("charges", []) as Array).is_empty()


## Une cible essayée sans succès il y a moins de RETRY_AFTER : il n'y revient pas encore. (Le même test partout : une
## cible essayée il y a longtemps était choisie, puis aussitôt quittée comme « essayée », à chaque décision : 464 s
## sans rien faire, essai du chapitre du 03/12.)
func _recently_tried(at: Vector3) -> bool:
	return _tried.has(_key(at)) and _t - float(_tried[_key(at)]) < RETRY_AFTER


func _pick_goal(goals: Array) -> void:
	var before := _goal
	var before_label := _goal_label
	var near_before := _near_since
	var presses_before := _presses_here
	_goal = Vector3.INF
	_goal_action = ""
	_near_since = -1.0
	_presses_here = 0
	_best_dist = INF
	for pass_ in 2:
		for g: Array in goals:
			var at: Vector3 = g[0]
			if _recently_tried(at):
				continue
			if _goal == Vector3.INF or _flat(at) < _flat(_goal):
				_goal = at
				_goal_label = str(g[1])
				_goal_action = str(g[2]) if g.size() > 2 else ""
		if _goal != Vector3.INF:
			break
		_tried.clear()  # tout a été essayé : il recommence (le monde a pu changer)
	if _goal != Vector3.INF and before != Vector3.INF and _goal_label == before_label \
			and _flat_between(_goal, before) < 1.5 and not _recently_tried(before):
		_near_since = near_before  # la même cible qui a bougé (un habitant qui fait un pas) : on garde le compte des
		_presses_here = presses_before  # appuis (il reparlait sans fin au même conseiller, essai du 03/12)
		return
	if _goal != Vector3.INF:
		_patience.reset()
		Log.info("essai", "Il va vers « %s » (%.1f ; %.1f)" % [_goal_label, _goal.x, _goal.z])


## L'action principale de la liste (la plus prioritaire), sauf ce qui n'avance jamais une mission.
func _main_action() -> InteractionAction:
	var hands := player.get_node_or_null("Mains") as Hands
	if hands == null:
		return null
	if _goal_action != "":  # la cible dit quelle action la fait : celle-là ou rien (il se tourne, s'approche)
		for a in hands.actions:
			if a.id == _goal_action and a.enabled:
				return a
		return null
	var best: InteractionAction = null
	for a in hands.actions:
		var ride := a.id.contains("monter:") or a.id.contains("descendre")  # (un vélo garé là n'est pas la mission)
		var lay := a.id == "poser" and _goal_kind in ["vote", "poser"] and not _side_titles.has(_goal_label)  # (le projet
		# sur la table du conseil ; pas pour une quête d'habitant : il posait le projet chez Bernard, essai du 04/12)
		if not a.enabled or (NOT_THE_TASK.has(a.id) and not lay) or ride:
			continue
		if a.id.begins_with("poste:lacher"):
			continue  # (il lâchait la charge à deux pas de sa destination, puis la reprenait : ticket #311)
		if a.id.begins_with("poste:saisir") and not _side_titles.has(_goal_label):
			continue  # (une charge n'est que pour sa quête : il saisissait le piano pour convoquer le conseil, ticket #311)
		if a.id == "glisser" and not _top_is_step_document():  # (il postait le projet au lieu de la convocation)
			continue
		if a.id == "donner" and not _side_titles.has(_goal_label) and not _top_is_main_document():
			continue  # (il tendait une chemise orange à tout le village au lieu du projet : 137 s, essai du 03/12 ; et
			# à l'étape « soutien », qui n'attend aucun document, au lieu de parler : 131 s, CI du 04/12)
		if a.id == "donner" and _side_titles.has(_goal_label) and _top_is_main_document():
			continue  # (il donnait la convocation à Kévin pour la fête du village, essai du 04/12)
		if best == null or _score(a) > _score(best):
			best = a
	return best


## Une action qui vise ce qui est à l'endroit de la cible (l'habitant épinglé) passe avant les autres.
func _score(a: InteractionAction) -> float:
	var aimed := a.target != null and is_instance_valid(a.target) and Vector2(a.target.global_position.x - _goal.x,
		a.target.global_position.z - _goal.z).length() < 1.2
	var talk := a.id.begins_with("parler") and _other_action_on(a)  # (devant Gérard : « Montrer le registre » avant
	# (le document de l'étape en main : le glisser ou le donner avant tout ; à la boîte de la convocation, il parlait à
	# la conseillère qui se tient à côté, essai du 04/12)
	var deliver := a.id in ["glisser", "donner"] and not _side_titles.has(_goal_label) and _top_is_main_document()
	return a.priority + (1000.0 if aimed else 0.0) + (2000.0 if deliver else 0.0) - (50.0 if talk else 0.0)  # « Parler » ;
	# pas « Imprimer » à côté)


## Une autre action de la liste vise-t-elle la même chose (la même personne) ?
func _other_action_on(a: InteractionAction) -> bool:
	var hands := player.get_node_or_null("Mains") as Hands
	if hands == null or a.target == null:
		return false
	return hands.actions.any(func(o: InteractionAction) -> bool:
		return o != a and o.enabled and o.target == a.target and not NOT_THE_TASK.has(o.id))


func _list_labels() -> Array[String]:
	var out: Array[String] = []
	var hands := player.get_node_or_null("Mains") as Hands
	if hands != null:
		for a in hands.actions:
			out.append(a.label)
	if out.is_empty():
		out.append("vide")
	return out


## La cible en cours demande-t-elle un document en main (boîtes aux lettres, remise) ?
func _needs_document(q: QuestEngine) -> bool:
	for o: Dictionary in q.current_step().get("objectifs", []):
		if q.done.has(str(o.get("id", ""))) or not q.targets.has(str(o.get("id", ""))):
			continue
		var c: Dictionary = o.get("condition", {})
		var kind := str(c.get("type", ""))
		if kind in ["remettre", "vote", "poser"] or (kind == "evenement" and str(c.get("nom", "")).ends_with("_distribue")):
			for at: Vector3 in q.targets[str(o.get("id", ""))]:
				if at.distance_to(_goal) < 0.8:
					return true
	return false


## Les documents que l'étape pose quelque part (projet, convocation…), et celui des remises.
func _step_documents(q: QuestEngine) -> Array[String]:
	var out: Array[String] = []
	var laid: Array[String] = []
	for a: Dictionary in q.current_step().get("au_debut", []):
		if str(a.get("type", "")) == "poser_documents":
			laid.append(str(a.get("document", "")))
	var objectives: Array = q.current_step().get("objectifs", [])
	if laid.size() > 1 and laid.size() == objectives.size():  # un document par objectif, dans l'ordre (le conseil :
		for i in objectives.size():  # la convocation, puis le projet) : celui de l'objectif à faire
			if not q.done.has(str((objectives[i] as Dictionary).get("id", ""))):
				out.append(laid[i])
				break
	else:
		out = laid
	for o: Dictionary in objectives:
		var doc := str((o.get("condition", {}) as Dictionary).get("document", ""))
		if doc != "" and not out.has(doc):
			out.append(doc)
	return out


## Le document du dessus de la pile est-il l'un de ceux que l'étape demande ? (Sans demande précise : oui.)
func _top_is_step_document() -> bool:
	var props := Props.current()
	var q := QuestEngine.current()
	if props == null or q == null:
		return true
	var docs := _step_documents(q)
	var pile: Array = props.carried_by(player.peer_id)["pile"]
	if docs.is_empty() or pile.is_empty():
		return true
	return docs.has((pile[pile.size() - 1] as Prop).doc_type)


## Le document du dessus de la pile est-il l'un de ceux que l'étape demande nommément ? (Sans demande : non.)
func _top_is_main_document() -> bool:
	var props := Props.current()
	var q := QuestEngine.current()
	if props == null or q == null:
		return false
	var docs := _step_documents(q)
	var pile: Array = props.carried_by(player.peer_id)["pile"]
	return not docs.is_empty() and not pile.is_empty() and docs.has((pile[pile.size() - 1] as Prop).doc_type)


func _holds_step_document(q: QuestEngine) -> bool:
	var props := Props.current()
	if props == null:
		return false
	var docs := _step_documents(q)
	for p: Prop in props.carried_by(player.peer_id)["pile"]:
		if docs.has(p.doc_type):
			return true
	return false


func _v3(v: Vector3) -> String:
	return "(%.1f ; %.1f ; %.1f)" % [v.x, v.y, v.z]


func _fetch_step_document(q: QuestEngine) -> bool:
	var props := Props.current()
	var docs := _step_documents(q)
	if props == null or docs.is_empty():
		return false
	var best: Prop = null
	for p: Prop in props.all():
		if _out_of_reach(p) or not p.visible or not p.is_inside_tree():
			continue
		if docs.has(p.doc_type) and p.carrier == 0 and (best == null or _flat(p.global_position) < _flat(best.global_position)):
			best = p
	if best == null:
		return false
	if not _fetching or best != _fetch_target:
		Log.info("essai", "Il va chercher « %s » pour « %s », en %s" % [best.display_name(), _goal_label, _v3(best.global_position)])
		_fetch_target = best
		if not _fetching:  # (passer d'une feuille à sa jumelle, à peine plus proche, ne relance pas le délai : deux chemises
			_fetch_since = _t  # vertes derrière le comptoir, il allait de l'une à l'autre 150 s, CI du 10/12)
	_fetching = true
	if _t - _fetch_since > FETCH_LIMIT:  # hors d'atteinte (dans une boîte, derrière un mur) : il cherche ailleurs
		Log.warn("essai", "« %s » hors d'atteinte après %.0f s, en %s (lui en %s) : il abandonne cette feuille ; la liste : %s" % [best.display_name(), FETCH_LIMIT, _v3(best.global_position), _v3(player.global_position), ", ".join(_list_labels())])
		_unreachable[best] = _t
		_fetching = false
		return false
	var a := _action("prendre")
	if a != null and a.target == best:
		_walk(Vector3.INF)
		if _press(a.key):
			_fetching = false
			_near_since = -1.0
		return true
	if a != null and a.target is Prop and covers((a.target as Prop).global_position, best.global_position, player.global_position):
		# Une autre feuille par-dessus (dans un coin, CI du 08/12 : 600 s devant le projet sous la chemise bleue) : il la
		# prend, comme un joueur, et la feuille voulue devient la plus proche.
		Log.info("essai", "Il prend « %s », qui couvre « %s »" % [(a.target as Prop).display_name(), best.display_name()])
		_walk(Vector3.INF)
		_press(a.key)
		return true
	if _flat(best.global_position) < 2.5 and best.global_position.y > 0.5:
		_approach(best.global_position, REACH_SHEET)  # sur un comptoir : une place libre au bord, face à elle (03/12)
		return true
	_walk(best.global_position)
	return true


## Le progrès : l'étape, les objectifs faits, les compteurs, les quêtes des habitants. Le plus long temps sans rien de
## nouveau est le chiffre du rapport.
func _track_progress(q: QuestEngine) -> void:
	if q.step_index != _quest_step:
		if _quest_step >= 0:
			_chapter_steps.append("%s %.0f s" % [str(q.quest["etapes"][_quest_step].get("id", "")), _t - _quest_step_t])
			Log.info("essai", "Étape du rond-point « %s » faite à %.0f s" % [str(q.quest["etapes"][_quest_step].get("id", "")), _t])
		_quest_step = q.step_index
		_quest_step_t = _t
		_tried.clear()
	var key := _progress_signature(q)
	if key != _progress_key:
		if _progress_key != "":
			_note_idle()
		_progress_key = key
		_progress_t = _t
		_presses_here = 0
		_near_since = _t


## Ce qui change quand la partie avance : l'étape, les objectifs, les quêtes des habitants, le budget, l'avis des
## habitants sur le projet, un sujet de conversation nouveau, une promesse.
func _progress_signature(q: QuestEngine) -> String:
	var key := "%d|%s|%s|%s" % [q.step_index, str(q.done), str(q.progress), str(q._counts)]
	var sq := SideQuests.current()
	if sq != null:
		key += "|" + str(sq.states)
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		key += "|%d" % state.budget  # un don, une recette : c'est un progrès
	var rel := Relations.current()
	if rel != null:  # un habitant qui change d'avis (contre, hésite, pour) : ça se voit, c'est un progrès (essai du 04/12)
		for h: Dictionary in Residents.all():
			key += "|" + rel.stance(str(h.get("id", "")))
	var conv := Conversations.current()
	if conv != null:  # un sujet nouveau (un habitant dit ce qu'il veut, une quête se découvre) : on apprend quelque chose
		var n := 0
		for k: String in conv.seen:
			n += (conv.seen[k] as Dictionary).size()
		key += "|%d|%d" % [n, conv.promises.size()]
	return key


## Le temps sans progrès qui compte pour le seuil : depuis le dernier progrès, ou, pour le joueur distrait, depuis que
## le jeu l'a rattrapé (sa promenade voulue avant, c'est le rattrapage qui la mesure : RESCUE_LIMIT ; ticket #373).
func _idle_since() -> float:
	return maxf(_progress_t, _rescued_t)


## Un temps qui ne compte pas comme temps mort (une cinématique, un geste) : le dernier progrès et le dernier rattrapage
## avancent d'autant (sinon le rattrapage, plus récent, l'emportait : CI du 10/12, le vote et ses 72 s de cinématiques
## comptés comme 135 s sans progrès).
func _pause_idle(delta: float) -> void:
	_progress_t += delta
	_rescued_t += delta


func _note_idle() -> void:
	var idle := _t - _idle_since()
	if idle > _longest_idle:
		_longest_idle = idle
		var q := QuestEngine.current()
		_longest_idle_at = "étape « %s », jusqu'à %.0f s ; dont %.0f s sans chemin pour le joueur virtuel" % [
			str(q.current_step().get("id", "")) if q != null and not q.is_finished() else "fin", _t, _no_path_t]
	_no_path_t = 0.0


## (le rapport dit qui est en tort, ticket #337) le temps où le joueur virtuel n'avait aucun chemin vers sa cible,
## depuis le dernier progrès : ce temps-là vient de lui, pas forcément du jeu
var _no_path_t := 0.0


func _key(at: Vector3) -> String:
	return "%.1f;%.1f" % [at.x, at.z]


# ---------------------------------------------------------------- le joueur distrait (ticket #337)
# Le profil « distrait » (--essai-profil=distrait) : le joueur qui ne lit rien. Il quitte chaque conversation la
# première fois (Échap) et n'écoute la suite qu'au deuxième passage ; il n'ouvre jamais le carnet (à l'étape du carnet,
# il passe la fin du tuto) et ne voit donc pas les quêtes des habitants ; après un progrès, il part parfois dans la
# mauvaise direction et oublie ce qu'il faisait, jusqu'à ce que le jeu le rattrape : un repère apparaît sur la cible
# (60 s), puis l'indice de la secrétaire générale (120 s) (docs/systemes/03-interface.md, rattrapage). L'essai
# vérifie que ces filets suffisent : jamais plus de deux minutes sans progrès.

var distracted := false
var seed_value := 1  ## la graine de la partie (--graine) : le hasard du joueur distrait en vient, séparé de celui du jeu
const LOST_CHANCE := 0.4  ## après un progrès : il part ailleurs (2 fois sur 5)
const LOST_REACH: Array[float] = [14.0, 22.0]  ## à quelle distance il part se promener
var _rng := RandomNumberGenerator.new()
var _rng_ready := false
var _skipping_tuto := false
var _lost := false
var _lost_to := Vector3.INF
var _lost_since := 0.0
var _lost_count := 0
var _found_count := 0
var _seen_progress := -1.0
var _skipped_talk := {}  ## à qui il a déjà fermé la conversation au nez (la deuxième fois, il écoute)


## En conversation : la première fois avec quelqu'un, il part sans lire (Échap). Vrai s'il a fait quelque chose.
## Un habitant qui hésite dit son souci et propose trois arguments (ticket #383) : il choisit celui qui y répond, comme
## un joueur qui a écouté (sinon, la première réponse).
func _pick_argument(focus: DialogueFocus) -> void:
	var conv := Conversations.current()
	var who := focus.speaker
	if conv == null or who == null or not focus.choices_ready() or not conv.topics.has("commun_convaincre"):
		return
	var right := str(Residents.by_id(str(who.get_meta("habitant", ""))).get("argument", ""))
	if right == "":
		return
	for c: Dictionary in conv.topics["commun_convaincre"].get("choix", []):
		if str(c.get("argument", "")) == right:
			var k := focus.choices.find(str(c["texte"]))
			if k >= 0 and focus.selected != k:
				focus.selected = k
				Log.info("essai", "Il avance l'argument qui répond au souci de %s" % str(who.get_meta("habitant", "")))
			return


func _skip_talk(focus: DialogueFocus) -> bool:
	var who := focus.speaker
	if who == null or _skipped_talk.has(who) or focus.choices_ready():
		return false
	if _t - _last_press < PRESS_GAP:
		return true
	_last_press = _t
	_skipped_talk[who] = true
	_send("ui_cancel", true, true)
	Log.info("essai", "Il quitte la conversation sans lire à %.0f s" % _t)
	return true


## Vrai tant qu'il se promène ailleurs (il ne fait rien d'autre).
func _wander(q: QuestEngine) -> bool:
	if not _rng_ready:
		_rng_ready = true
		_rng.seed = seed_value  # (son hasard à lui, tiré de --graine : les mêmes écarts d'un passage à l'autre)
	if _progress_t != _seen_progress:
		var first := _seen_progress < 0.0
		_seen_progress = _progress_t
		if not first and not _lost and _rng.randf() < LOST_CHANCE:
			_lost = true
			_lost_count += 1
			_lost_since = _t
			_lost_to = _stray_point()
			_fetching = false  # (il oublie aussi la feuille qu'il allait chercher : le délai repart à son retour)
			Log.info("essai", "Distrait à %.0f s : il part vers (%.1f ; %.1f) et oublie ce qu'il faisait" % [_t, _lost_to.x,
				_lost_to.z])
	if not _lost:
		return false
	if q.beacon != Vector3.INF:  # le repère sur la cible : il le voit, il y va (il s'efface au premier progrès)
		_found("le repère de la cible")
		return false
	if _flat(_lost_to) < 1.5 or _t - _lost_since > 30.0:  # arrivé (ou coincé) : il repart ailleurs, au hasard
		_lost_to = _stray_point()
		_lost_since = _t
	_walk(_lost_to)
	return true


func _found(why: String) -> void:
	_lost = false  # (le temps perdu avant compte pour le rattrapage, pas pour le seuil sans progrès)
	_found_count += 1
	_goal = Vector3.INF
	var lost_for := _t - _idle_since()
	_longest_rescue = maxf(_longest_rescue, lost_for)
	_rescued_t = _t
	Log.info("essai", "Rattrapé à %.0f s (%.0f s sans progrès) : %s" % [_t, lost_for, why])


## Un point libre et atteignable, à 14–22 m d'ici, dans une direction au hasard.
func _stray_point() -> Vector3:
	var here := player.global_position
	for i in 24:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(LOST_REACH[0], LOST_REACH[1])
		var c := here + Vector3(cos(a), 0.0, sin(a)) * r
		c.y = here.y
		if _nav == null:
			return c
		if not _nav.is_free(c):
			continue
		var route := _nav.path(here, c)
		if not route.is_empty() and Vector2(route.back().x - c.x, route.back().z - c.z).length() < 0.6:
			return c
	return here
