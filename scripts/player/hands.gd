class_name Hands
extends Node
## Les mains d'un joueur (tickets #27, #28, #29) : prendre (touche d'action), poser (touche « poser »), lancer (maintenir
## la touche « lancer » pour viser, relâcher pour lancer), et ce qui va avec :
## posture des bras selon ce qu'on porte (chez tout le monde), étiquette d'action et indicateur « Dans les bras »
## (seulement pour le joueur de cet ordinateur).
## Les décisions (qui porte quoi) sont prises par l'hôte : voir Props.pick / Props.drop.
## La pile vacille (ticket #29) : le joueur local calcule son inclinaison (StackMath) et l'envoie aux autres ;
## si elle tombe, il demande à l'hôte de la faire tomber (Props.topple).

const PANIC_TIME := 1.2  ## secondes de panique quand la pile tombe
const GIVE_REACH := 1.8  ## distance pour remettre un document à un PNJ (par-dessus un comptoir)

var player: Player
var target: Prop  ## objet que le joueur local prendrait en appuyant sur la touche d'action
var talk_to := -1  ## PNJ à qui le joueur local parlerait (ticket #206), ou -1
const MAILBOX_REACH := 1.3  ## distance (à plat) à une boîte aux lettres pour y glisser un document (ticket #234)
var post_to := -1  ## boîte aux lettres (Village.house_mailboxes) où glisser le document du dessus, ou -1
var give_to := -1  ## PNJ (Village.all_npcs) à qui le joueur local remettrait son document (ticket #61), ou -1
var aiming := false  ## touche « lancer » maintenue : on charge et on vise
var charge := 0.0  ## durée d'appui (secondes)
var forced_power := -1.0  ## captures et tests : visée figée à cette force (0 à 1), sans touche
var preview: AimPreview
var game := {}  ## mini-jeu en cours sur le document ouvert (ticket #60), {} sinon
var keep_document_open := false  ## captures : la feuille reste ouverte
var forced_tilt := Vector2.ZERO  ## captures : pile penchée de cet angle (radians, x et z du monde), sans calcul
var _stack_state := {}
var _last_velocity := Vector3.ZERO
var _topple_cooldown := 0.0
var _panic_time := 0.0
var _expression_before := ""
var _label := ""  ## texte de l'étiquette affichée par ces mains (pour ne cacher que la nôtre)
var _readable := false
var _colors: Array = []


func _init() -> void:
	name = "Mains"


func _ready() -> void:
	player = get_parent() as Player
	preview = AimPreview.new()
	add_child(preview)


func _physics_process(delta: float) -> void:
	var props := Props.current()
	if props == null or player == null or player.model == null:
		return
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	player.model.hold = (2 if not stack.is_empty() else 0) + (1 if held["outil"] != null else 0)
	if not player.is_local():
		return
	_update_stack(props, stack.size(), delta)
	_update_document_view(stack)
	_update_game(props, delta)
	var colors := []
	for p in stack:
		colors.append(PropModels.family_color(p.family))
	var readable := not stack.is_empty() and (stack.back() as Prop).is_document()  # ticket #204 : « [V] lire »
	if colors != _colors or readable != _readable:
		_colors = colors
		_readable = readable
		Interface.set_arms(colors, readable)
	if player.is_down():  # au sol : on ne prend, ne pose et ne lance rien (ticket #30)
		aiming = false
		preview.hide_arc()
		target = null
		_show("", "")
		return
	_update_aim(props, held, delta)
	target = props.best_target(player)
	var top: Prop = stack.back() if not stack.is_empty() else held["outil"]
	var seated := props.chair_of(player.peer_id) != null
	var front := _npc_in_front() if not seated else -1
	post_to = _mailbox_near(stack) if not seated else -1
	give_to = front if post_to < 0 and not stack.is_empty() and stack.back().is_document() else -1
	talk_to = front if give_to < 0 and target == null and Conversations.current() != null \
		and Conversations.can_talk(_village_npc(front)) else -1
	if seated and not aiming:
		_show("Se lever", "interact")
	elif target != null and target.kind == "chaise" and not aiming:
		_show("S'asseoir", "interact")
	elif (aiming or forced_power >= 0.0) and top != null:
		_show("Lancer " + top.display_name(), "throw")
	elif post_to >= 0 and not aiming:  # ticket #234 : glisser le projet dans la boîte aux lettres d'une maison
		_show("Glisser dans la boîte aux lettres", "interact")
	elif not _station().is_empty() and not aiming:  # le bureau de vote (ticket #79)
		_show(str(_station()["texte"]), "interact")
	elif give_to >= 0 and not aiming:
		_show("Donner " + top.display_name() + " à " + _npc_name(give_to), "interact")
	elif talk_to >= 0 and not aiming:
		_show(Conversations.talk_label(_village_npc(talk_to)), "interact")
	elif target != null:
		_show("Prendre " + target.display_name(), "interact")
	elif top != null and top.kind == "tampon":  # seul en main, le tampon : on peut tamponner (le reste se pose avec F)
		_show("Tamponner", "use")
	elif top != null:
		_show("Poser " + top.display_name(), "drop")
	else:
		_show("", "")


func _show(text: String, action: String) -> void:
	if text == _label:
		return
	if text == "":
		Interface.hide_action()
	else:
		Interface.show_action(text, action)
	_label = text


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.is_local() or player.is_down():
		return
	var props := Props.current()
	if props == null:
		return
	if in_game():
		_game_input(event, props)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("use") and Interface.shown_document() != null and start_game(props):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("examine"):
		toggle_document(props)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("use") and _holds_stamp(props):
		stamp_now()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("throw") and _top(props) != null:
		aiming = true
		charge = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released("throw") and aiming:
		throw_now(ThrowMath.power(charge))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and props.chair_of(player.peer_id) != null:
		props.request_stand()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and post_to >= 0:
		props.request_post(post_to)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and not _station().is_empty():
		var st := _station()
		(st["noeud"] as Node).call("request", str(st["action"]))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and give_to >= 0 and QuestEngine.current() != null:
		QuestEngine.current().request_give(_top(props).prop_id, give_to)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and talk_to >= 0:
		Conversations.current().request_talk(talk_to)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and target != null and target.kind == "chaise":
		props.request_sit(target.prop_id)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and target != null:
		props.request_pick(target.prop_id)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("drop"):
		props.request_drop()
		get_viewport().set_input_as_handled()


## Ce que le joueur peut faire à un poste du décor (bureau de vote #79, ramette #38) : {texte, action, noeud} ou {}.
func _station() -> Dictionary:
	if player == null:
		return {}
	for n in get_tree().get_nodes_in_group("station"):
		var p: Dictionary = n.call("prompt_for", player)
		if not p.is_empty():
			p["noeud"] = n
			return p
	return {}


# ---------------------------------------------------------------- remettre un document (ticket #61)

func _village_npc(i: int) -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village
	return village.all_npcs[i] if village != null and i >= 0 and i < village.all_npcs.size() else null


## Le PNJ le plus proche devant le joueur (indice dans Village.all_npcs), ou -1.
## La boîte aux lettres d'une maison à portée, si l'on tient en haut de la pile un document à distribuer : son indice.
func _mailbox_near(stack: Array[Prop]) -> int:
	if stack.is_empty() or not (stack.back() as Prop).doc_type in Mail.DISTRIBUTED:
		return -1
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return -1
	for i in village.house_mailboxes.size():
		var at: Vector3 = village.house_mailboxes[i]
		if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() < MAILBOX_REACH:
			return i
	return -1


## Le nom (court) d'un PNJ : « Kévin Dumoulin », ou « cet habitant ».
func _npc_name(i: int) -> String:
	var village := get_tree().get_first_node_in_group("village") as Village
	var role := village.role_of(i) if village != null else ""
	var header := Dialogue.header_of(role) if role != "" else ""
	return header.get_slice(" · ", 0) if header != "" else "cet habitant"


func _npc_in_front() -> int:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return -1
	var fwd := player.forward()
	var best := -1
	var best_d := GIVE_REACH
	for i in village.all_npcs.size():
		var to := village.all_npcs[i].global_position - player.global_position
		to.y = 0.0
		var d := to.length()
		if d < best_d and d > 0.01 and fwd.dot(to / d) > 0.5:  # un PNJ qui a un rôle, ou un habitant (ticket #78)
			best = i
			best_d = d
	return best


# ---------------------------------------------------------------- lancer (ticket #28)

## Ce qui partirait en premier : l'objet du dessus de la pile, sinon l'outil.
func _top(props: Props) -> Prop:
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	return stack.back() if not stack.is_empty() else held["outil"]


## Point de départ et vitesse du lancer, avec l'aide à la visée vers un coéquipier.
func aim(props: Props, force: float) -> Dictionary:
	var top := _top(props)
	if top == null:
		return {}
	var at := player.carry_transform(top.kind, top.carry_index)
	var from := at.origin + player.forward() * Props.THROW_AHEAD + Vector3.UP * 0.05
	var mates := []
	for node in get_tree().get_nodes_in_group("player"):
		if node != player:
			mates.append((node as Node3D).global_position)
	var dir := ThrowMath.assist(player.forward(), player.global_position, mates)
	return {"from": from, "vel": ThrowMath.velocity(dir, force)}


func _update_aim(props: Props, held: Dictionary, delta: float) -> void:
	var has_something: bool = held["outil"] != null or not (held["pile"] as Array).is_empty()
	if aiming:
		charge += delta
	var force := forced_power if forced_power >= 0.0 else ThrowMath.power(charge)
	if (aiming or forced_power >= 0.0) and has_something:
		var a := aim(props, force)
		preview.show_arc(a["from"], a["vel"])
	else:
		aiming = aiming and has_something
		preview.hide_arc()


## Lance l'objet du dessus avec cette force (0 à 1) : la demande part chez l'hôte.
func throw_now(force: float) -> void:
	aiming = false
	preview.hide_arc()
	var props := Props.current()
	if props == null:
		return
	var a := aim(props, force)
	if not a.is_empty():
		props.request_throw(a["vel"], a["from"])


# ---------------------------------------------------------------- la pile qui vacille (ticket #29)

func _update_stack(props: Props, count: int, delta: float) -> void:
	var v := Vector3(player.velocity.x, 0, player.velocity.z)
	var accel := (v - _last_velocity) / maxf(delta, 0.0001)
	_last_velocity = v
	_topple_cooldown = maxf(_topple_cooldown - delta, 0.0)
	_update_panic(delta)
	if forced_tilt != Vector2.ZERO:
		player.stack_tilt = forced_tilt if count > 0 else Vector2.ZERO
		player.net_tilt = player.stack_tilt
		return
	var falls := StackMath.step(_stack_state, Vector2(accel.x, accel.z), count, delta)
	player.stack_tilt = _stack_state["tilt"]
	player.net_tilt = player.stack_tilt
	if falls and _topple_cooldown <= 0.0:
		topple_now(props)


## La pile tombe : on prévient l'hôte, et le personnage panique un instant.
func topple_now(props: Props) -> void:
	var lean := player.stack_tilt
	props.request_topple(lean)
	_stack_state = {}
	player.stack_tilt = Vector2.ZERO
	player.net_tilt = Vector2.ZERO
	_topple_cooldown = 0.5
	if _panic_time <= 0.0:
		_expression_before = player.model.expression
	_panic_time = PANIC_TIME
	player.set_expression("panique")
	Log.info("objets", "La pile du joueur %d tombe" % player.peer_id)


func _update_panic(delta: float) -> void:
	if _panic_time <= 0.0:
		return
	_panic_time -= delta
	if _panic_time <= 0.0 and player.model.expression == "panique":
		player.set_expression(_expression_before)


# ---------------------------------------------------------------- tamponner (ticket #31)

func _holds_stamp(props: Props) -> bool:
	var tool: Prop = props.carried_by(player.peer_id)["outil"]
	return tool != null and tool.kind == "tampon"


## Tamponne ce qui est devant soi (ou `target`, déjà visé : tests).
func stamp_now(target := {}) -> void:
	var stamps := Stamps.current()
	if stamps == null:
		return
	var t: Dictionary = target if not target.is_empty() else stamps.aim(player)
	if t.is_empty():
		player.model.stamp_gesture()  # dans le vide : le geste quand même
		return
	stamps.request_stamp(t)


# ---------------------------------------------------------------- regarder un document de près (ticket #59)

## Ouvre (ou range) la vue rapprochée du document du dessus de la pile.
func toggle_document(props: Props) -> void:
	if Interface.shown_document() != null:
		Interface.show_document(null)
		return
	var stack: Array[Prop] = props.carried_by(player.peer_id)["pile"]
	for i in range(stack.size() - 1, -1, -1):
		if stack[i].is_document():
			Interface.show_document(stack[i])
			return


## La feuille se range quand on bouge ou qu'on ne tient plus le document (le jeu ne s'arrête jamais).
func _update_document_view(stack: Array[Prop]) -> void:
	var shown := Interface.shown_document()
	if shown == null or keep_document_open or in_game():
		return
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.6
	if moving or not stack.has(shown) or player.is_down():
		Interface.show_document(null)


# ---------------------------------------------------------------- mini-jeux des documents (ticket #60)

const SIGNERS := ["J. Bouchon", "C. Dupli", "S. Ganté", "R. Pelle"]  ## signature selon la place (en attendant le lobby, P7)


func in_game() -> bool:
	return not game.is_empty()


## Commence le mini-jeu qui va avec l'outil tenu, sur le document ouvert. Renvoie false s'il n'y a rien à faire.
func start_game(props: Props) -> bool:
	var doc := Interface.shown_document()
	var tool: Prop = props.carried_by(player.peer_id)["outil"]
	if doc == null or tool == null:
		return false
	var t := Documents.get_type(doc.doc_type)
	if tool.kind == "tampon":
		var box := Documents.stamp_box(doc.doc_type, doc.boxes, tool.stamp_kind)
		if box == "":
			return false
		game = {"kind": "tampon", "doc": doc, "box": box, "t": 0.0, "text": _stamp_text(tool)}
	elif tool.kind == "stylo":
		for c: Dictionary in t.get("cases", []):
			var empty: bool = (doc.boxes.get(c["id"], {}) as Dictionary).get("etat", "vide") == "vide"
			if empty and c["type"] == "signature":
				game = {"kind": "signature", "doc": doc, "box": c["id"], "t": 0.0, "hold": 0.0, "holding": true}
				break
			if empty and c["type"] == "champ" and c.has("propositions"):
				game = {"kind": "champ", "doc": doc, "box": c["id"], "t": 0.0, "choice": 0, "case": c}
				break
			if empty and c["type"] == "date":  # la date du jour, écrite d'un trait (ticket #65)
				game = {"kind": "date", "doc": doc, "box": c["id"]}
				_finish(props, "ok", today())
				return true
	if in_game():
		_share_game()
	return in_game()


## La date du jour de la partie, comme on l'écrit sur un formulaire : « 14/03/2026 ».
## Le nom signé : le prénom choisi au lobby (ticket #90), sinon un nom selon la place.
func _signer() -> String:
	var roster := Roster.current()
	var fallback: String = SIGNERS[player.slot % SIGNERS.size()]
	return roster.signature_for(player.peer_id, fallback) if roster != null else fallback


func today() -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	var d := (state.date if state != null else "2026-03-14").split("-")
	return "%s/%s/%s" % [d[2], d[1], d[0]]


func _stamp_text(tool: Prop) -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	return StampMark.text_for(tool.stamp_kind, state.date if state != null else "2026-03-14")


func _game_input(event: InputEvent, props: Props) -> void:
	match game["kind"]:
		"signature":
			if event.is_action_released("use"):
				_finish(props, DocGames.signature_result(float(game["hold"])), _signer())
		"tampon":
			if event.is_action_pressed("use"):
				_resolve_stamp(props)
		"champ":
			var options: Array = (game["case"] as Dictionary)["propositions"]
			if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
				game["choice"] = (int(game["choice"]) + options.size() - 1) % options.size()
				_share_game()
			elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
				game["choice"] = (int(game["choice"]) + 1) % options.size()
				_share_game()
			elif event.is_action_pressed("use"):
				var choice: String = options[int(game["choice"])]
				_finish(props, DocGames.field_result(game["case"], choice), choice)
	if event.is_action_pressed("examine"):  # on range la feuille : le mini-jeu s'arrête, la case reste vide
		game = {}
		_share_game()
		Interface.show_document(null)


func _update_game(props: Props, delta: float) -> void:
	if not in_game():
		return
	game["t"] = float(game["t"]) + delta
	if game["kind"] == "signature":
		game["hold"] = float(game["hold"]) + delta
		if float(game["hold"]) > DocGames.SIGN_MAX + 1.5:  # on n'a jamais relâché : gribouillis
			_finish(props, "travers", _signer())
	elif game["kind"] == "tampon" and float(game["t"]) >= DocGames.STAMP_TIMEOUT:
		_resolve_stamp(props)  # le tampon s'abat tout seul
	_share_game()


func _resolve_stamp(props: Props) -> void:
	var span := Interface.document_box_range(game["box"])
	var result := DocGames.stamp_result(DocGames.stamp_cursor(float(game["t"])), span.x, span.y)
	player.model.stamp_gesture()
	if result == "hors":
		Log.info("documents", "Coup de tampon à côté de la case")
		game = {}
		_share_game()
		return
	_finish(props, result, game["text"])


func _finish(props: Props, state: String, value: String) -> void:
	var doc: Prop = game["doc"]
	props.request_fill(doc.prop_id, game["box"], state, value)
	game = {}
	_share_game()


## La feuille affiche le mini-jeu en cours (curseur, plume, propositions).
func _share_game() -> void:
	Interface.set_document_game(game)
