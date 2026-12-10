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
const GIVE_REACH := 2.2  ## distance pour remettre un document à un PNJ : celle de la voix (un seul verbe par habitant, #402)
## distance pour parler à un habitant : par-dessus la table du conseil, Gérard et Nadia (au fond) sont à 1,9 m de la
## place libre la plus proche ; à 1,8 m, personne ne pouvait leur parler (essai du chapitre, 04/12)
const TALK_REACH := 2.2
const SIGHT_HEIGHT := Proportions.CHARACTER_HEIGHT - 0.1  ## hauteur du regard : au-dessus des tables, comptoirs et bureaux ; sous les murs

var player: Player
var target: Prop  ## objet que le joueur local prendrait en appuyant sur la touche d'action
var talk_to := -1  ## PNJ à qui le joueur local parlerait (ticket #206), ou -1
const MAILBOX_REACH := 1.3  ## distance (à plat) à une boîte aux lettres pour y glisser un document (ticket #234)
var post_to := -1  ## boîte aux lettres (Village.house_mailboxes) où glisser le document du dessus, ou -1
var give_to := -1  ## PNJ (Village.all_npcs) à qui le joueur local remettrait son document (ticket #61), ou -1
var aiming := false  ## touche « lancer » maintenue : on charge et on vise
var charge := 0.0  ## (ancien) durée d'appui
var throw_power := 0.5  ## la force du lancer en cours de visée, 0 à 1 : molette pour doser (ticket #275)
const POWER_STEP := 0.08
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
var actions: Array[InteractionAction] = []  ## ce que le joueur local peut faire maintenant (ticket #258)
var marker: TargetMarker  ## la cible de l'action principale, dans le monde (joueur local)
var _rows: Array[Dictionary] = []
var _front := -1  ## l'habitant regardé (hystérésis)
var focused: Node3D = null  ## la cible dont on montre les actions (une seule à la fois, ticket #364)
var _station_anchors := {}  ## clé (poste et action, boîte aux lettres) -> point d'ancrage (Node3D) d'une pastille
var _wanted_key := ""  ## l'action voulue de l'image d'avant (hystérésis, ticket #382)
var _mission: Array[Vector3] = []
var _mission_at := -100000
var _last_done := ""  ## la dernière action faite, et quand (la suite logique)
var _last_done_at := 0
var read_types := {}  ## les genres de feuilles déjà lus dans la partie (lire tout seul, ticket #402)
var _to_read: Prop = null  ## la feuille qui va se lever d'elle-même dès qu'on s'arrête
var _to_read_t := 0.0
const TAUGHT := {"viser": "lancer"}  ## le verbe d'une action, tel que le crescendo le présente (data/presentations.json)
const STILL_SPEED := 0.9  ## (m/s) sous un pas lent, on « s'arrête » : l'étiquette peut s'ouvrir (ticket #403)
var _still := 0.0  ## depuis combien de temps on est (presque) arrêté
const AUTO_READ_WAIT := 3.0  ## (s) on ne s'arrête pas dans ce délai : elle reste dans les bras
var _given := {}  ## « feuille@habitant » déjà remises par ce joueur : devant lui, Faire redevient Parler
const SUITE_TIME := 8.0  ## (s) la suite logique d'une action reste voulue ce temps-là
const SUITES := {}  ## ce qu'on fait d'habitude juste après (lire une feuille prise : elle s'ouvre d'elle-même, #402)


func _init() -> void:
	name = "Mains"


func _ready() -> void:
	player = get_parent() as Player
	preview = AimPreview.new()
	add_child(preview)
	if player != null and player.is_local():
		marker = TargetMarker.new()
		add_child(marker)


func _physics_process(delta: float) -> void:
	var props := Props.current()
	if props == null or player == null or player.model == null:
		return
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	player.model.hold = (2 if not stack.is_empty() else 0) + (1 if held["outil"] != null else 0)
	player.model.carry = stack.size()  # plus la pile est haute, plus on se cambre et titube (ticket #296)
	if not player.is_local():
		return
	_update_stack(props, stack.size(), delta)
	_update_document_view(stack)
	_auto_read(stack, delta)
	var v := player.move_velocity()
	_still = _still + delta if v.length() < STILL_SPEED else 0.0  # l'étiquette attend qu'on s'arrête (ticket #403)
	_update_game(props, delta)
	if player.is_down():  # au sol : on ne prend, ne pose et ne lance rien (ticket #30)
		aiming = false
		preview.hide_arc()
		target = null
		_publish([], null, "")
		return
	if in_game():  # mini-jeu sur la feuille : la liste dit quoi faire
		_publish(_game_actions(), null, "")
		return
	_update_aim(props, held, delta)
	_refresh_actions(props, held)


# ---------------------------------------------------------------- la liste des actions (ticket #258)

## Le verbe de « Faire » (docs/systemes/19-trois-touches.md, ticket #402) : la chose devant décide du verbe, ce qu'on
## tient le précise (pur). `front` : "habitant", "feuille" (une feuille posée), "objet", "chaise", "boite", "poste" ou ""
## (rien devant) ; `held` : "feuille" (une feuille sur le dessus de la pile), "objet", "tampon", "stylo" ou "" ;
## `wants` : l'habitant attend la feuille qu'on tient (QuestEngine.wants). Rend "" s'il n'y a rien à faire.
static func verb_for(front: String, held: String, wants := false) -> String:
	match front:
		"habitant":
			return "donner" if held == "feuille" and wants else "parler"
		"feuille":
			return "tamponner" if held == "tampon" else "prendre"
		"objet":
			return "prendre"
		"chaise":
			return "s_asseoir"
		"boite":
			return "glisser" if held == "feuille" else ""
		"poste":
			return "poste"
		"":
			match held:
				"feuille":
					return "lire"
				"tampon":
					return "tamponner"
	return ""


## Ce qu'on tient, pour `verb_for` : la feuille du dessus de la pile, sinon un objet, sinon l'outil.
static func held_kind(stack: Array[Prop], tool: Prop) -> String:
	if not stack.is_empty():
		return "feuille" if stack.back().is_document() else "objet"
	if tool == null:
		return ""
	return tool.kind if tool.kind in ["tampon", "stylo"] else "objet"


## Ce que le joueur peut faire ici, maintenant : toutes les actions candidates, une par cible sur Faire (`verb_for`),
## Poser et Lancer sur ce qu'on porte ; puis `Interactions.per_key` garde une action par touche.
## Priorités (départage à note d'intention égale) : se lever, descendre d'un véhicule 100 · glisser 90 · postes 80 ·
## donner 70 · prendre 65 · parler 60 · s'asseoir 50 · sur ce qu'on tient : remplir 45, ranger 40, tamponner 15, lire 10.
func _refresh_actions(props: Props, held: Dictionary) -> void:
	var stack: Array[Prop] = held["pile"]
	var top: Prop = stack.back() if not stack.is_empty() else held["outil"]
	var holding := held_kind(stack, held["outil"])
	var seated := props.chair_of(player.peer_id) != null
	var c: Array[InteractionAction] = []
	if aiming or forced_power >= 0.0:
		if top != null:
			var t := InteractionAction.make("lancer", "Lancer : relâcher · molette : force · clic droit : annuler", "throw", 100, "souffle", Callable())
			c.append(t)
		_publish(c, null, "")
		return
	_pick_target(props)
	var front := _npc_in_front() if not seated else -1
	post_to = _mailbox_near(stack) if not seated else -1
	var near_enough: bool = front >= 0 and Vector2(_village_npc(front).global_position.x - player.global_position.x,
		_village_npc(front).global_position.z - player.global_position.z).length() < GIVE_REACH  # (on parle de plus loin)
	var wants := front >= 0 and holding == "feuille" and _wants(stack.back(), front)
	give_to = front if near_enough and verb_for("habitant", holding, wants) == "donner" else -1
	talk_to = front if give_to < 0 and Conversations.current() != null and Conversations.can_talk(_village_npc(front)) else -1
	if seated:
		c.append(InteractionAction.make("se_lever", "Se lever", "interact", 100, "pop", func() -> void: props.request_stand()))
	if post_to >= 0:
		var slide := InteractionAction.make("glisser", "Glisser %s dans la boîte aux lettres" % top.display_name(), "interact", 90,
			"papier", func() -> void: props.request_post(post_to))
		var village := get_tree().get_first_node_in_group("village") as Village
		if village != null and post_to < village.house_mailboxes.size():
			slide.anchor = _point_anchor("boite:%d" % post_to, village.house_mailboxes[post_to])  # sur la boîte (#364)
		c.append(slide)
	var stations := _stations()
	for i in stations.size():
		var st: Dictionary = stations[i]
		var node: Node = st["noeud"]
		var what := str(st["action"])
		# descendre d'un véhicule passe avant tout, comme se lever : sinon l'imprimante de la mairie prenait la touche
		# et on restait coincé au volant du rouleau (essai du chapitre, 04/12)
		var prio := 100 if what.begins_with("descendre") else 80 - i
		var post := InteractionAction.make("poste:" + what, str(st["texte"]), "interact", prio, "pop",
			func() -> void: node.call("request", what))
		post.anchor = _station_anchor(node, st) if not what.begins_with("descendre") else null  # (on est dedans : à côté de soi)
		post.radius = float(st.get("taille", 0.0)) if post.anchor != null else 0.0
		c.append(post)
	if give_to >= 0 and QuestEngine.current() != null:
		var doc_id := top.prop_id
		var to := give_to
		var give := InteractionAction.make("donner", "Donner %s à %s" % [top.display_name(), _npc_name(give_to)], "interact", 70, "coeurs",
			func() -> void:
				_given[_given_key(doc_id, to)] = true
				QuestEngine.current().request_give(doc_id, to))
		give.target = _village_npc(give_to)
		c.append(give)
	if talk_to >= 0:
		var who := talk_to
		var talk := InteractionAction.make("parler", Conversations.talk_label(_village_npc(talk_to)), "interact", 60, "bulle",
			func() -> void: Conversations.current().request_talk(who))
		talk.target = _village_npc(talk_to)
		c.append(talk)
	if target != null and not seated:
		var id := target.prop_id
		var verb := verb_for("chaise" if target.kind == "chaise" else ("feuille" if target.is_document() else "objet"), holding)
		if verb == "s_asseoir":
			var sit := InteractionAction.make("s_asseoir", "S'asseoir", "interact", 50, "pop", func() -> void: props.request_sit(id))
			sit.anchor = target  # (la pastille sur la chaise ; la cible de l'action reste celle d'avant)
			c.append(sit)
		elif verb == "tamponner":  # un tampon en main devant une feuille posée : on la tamponne (« il tamponne tout »)
			var sheet := target
			var stamp := InteractionAction.make("tamponner", "Tamponner " + target.display_name(), "interact", 65, "encre",
				func() -> void: _stamp_prop(sheet))
			stamp.target = target
			c.append(stamp)
		else:
			var take := InteractionAction.make("prendre", "Prendre " + target.display_name(), "interact", 65, "pop",
				func() -> void: props.request_pick(id))
			take.target = target
			c.append(take)
	if Interface.shown_document() != null:  # la feuille ouverte : Faire la remplit avec l'outil tenu, la range sinon
		var fill := _game_label(props)
		if fill != "":
			c.append(InteractionAction.make("remplir", fill, "interact", 45, "encre", func() -> void: start_game(props)))
		else:
			c.append(InteractionAction.make("ranger", "Ranger la feuille", "interact", 40, "papier", func() -> void: toggle_document(props)))
	else:
		match verb_for("", holding):  # rien devant : se servir de ce qu'on tient
			"lire":
				c.append(InteractionAction.make("lire", "Lire la feuille", "interact", 10, "papier",
					func() -> void: toggle_document(props)))
			"tamponner":
				c.append(InteractionAction.make("tamponner", "Tamponner", "interact", 15, "encre", func() -> void: stamp_now()))
	if top != null and not seated:
		c.append(InteractionAction.make("poser", "Poser", "drop", 20, "poussiere", func() -> void: props.request_drop()))
		var throw := InteractionAction.make("viser", "Lancer", "throw", 20, "souffle", func() -> void:
			aiming = true
			throw_power = 0.5)  # on part d'une force moyenne, la molette dose (ticket #275)
		throw.hold = true
		c.append(throw)
	_publish(c, null, "")


## L'habitant `npc` attend-il la feuille `doc` ? (La mission ou une quête la lui destine, ou c'est un conseiller qu'elle
## peut convaincre ; pas s'il l'a déjà reçue de nous : on lui parle alors.)
func _wants(doc: Prop, npc: int) -> bool:
	if _given.has(_given_key(doc.prop_id, npc)) or _given.has(_given_key(doc.doc_type, npc)):
		return false
	var q := QuestEngine.current()
	return q != null and q.wants(doc, npc)


static func _given_key(what: String, npc: int) -> String:
	return "%s@%d" % [what, npc]


## Tamponne une feuille posée devant soi (Stamps.request_stamp, comme le tampon dans le vide).
func _stamp_prop(sheet: Prop) -> void:
	var stamps := Stamps.current()
	if stamps == null or not is_instance_valid(sheet):
		return
	stamps.request_stamp(stamps.describe_hit(sheet, sheet.global_position + Vector3.UP * 0.01, Vector3.UP))


## Les actions d'un mini-jeu de document en cours (ticket #60) : ce qu'il faut faire, et comment ranger la feuille.
func _game_actions() -> Array[InteractionAction]:
	var c: Array[InteractionAction] = []
	match str(game.get("kind", "")):
		"signature":
			c.append(InteractionAction.make("signer", "Signer (relâcher)", "interact", 50, "encre", Callable()))
		"tampon":
			c.append(InteractionAction.make("abattre", "Tamponner", "interact", 50, "encre", Callable()))
		"champ":
			c.append(InteractionAction.make("choisir", "Écrire", "interact", 50, "papier", Callable()))
	c.append(InteractionAction.make("ranger", "Ranger la feuille", "skip_cutscene", 40, "papier", Callable()))
	return c


func _publish(candidates: Array[InteractionAction], _marked: Node3D, _marked_name: String) -> void:
	# une action par touche (ticket #402, docs/systemes/19-trois-touches.md) ; la voulue a sa pastille dans le monde
	if focused != null and not is_instance_valid(focused):
		focused = null  # (la cible a disparu : un document glissé, une feuille froissée, un habitant parti)
	var ctx := {"from": player.global_position if player != null else Vector3.ZERO,
		"forward": player.forward() if player != null else Vector3.FORWARD, "mission": _mission_points(),
		"suite": _suite()}
	var f := Interactions.intent(candidates, ctx, _wanted_key)
	var order: Array[InteractionAction] = []
	order.assign(f["ordre"])
	var wanted: InteractionAction = f["voulue"]
	_wanted_key = str(f["cle"])
	focused = f["cible"]
	# (le chevron : la cible de la pastille, sinon celle de la première ligne ; aucun sinon)
	var shown := Interactions.per_key(order, wanted, ctx)
	actions.assign(shown["actions"])
	wanted = shown["voulue"]
	# une étiquette au plus, et seulement à l'arrêt (ticket #403) ; Poser et Lancer à côté de soi tant qu'on apprend
	ctx["still"] = _still
	ctx["appris"] = KeyPills.learned_verbs()
	var e: InteractionAction = null
	for a in actions:
		if a.key == "interact":
			e = a
	var label := Interactions.label_for(e, ctx)
	var rows := Interactions.to_rows(actions, label)
	for r in rows:
		var verb := Interactions.verb_of(str(r["id"]))
		r["sans_touche"] = KeyPills.learned(verb)  # la touche, les trois premières fois seulement
		if str(r["touche"]) != "interact" and _still >= Interactions.LABEL_STILL and not KeyPills.learned(verb) \
				and Presentations.shown(TAUGHT.get(verb, verb)):
			r["voulue"] = true  # (Poser, Lancer : seulement une fois présentés par un personnage, ticket #404)
	if rows != _rows:
		_rows = rows
		Interface.set_actions(rows, player)
	if marker != null:  # (le nom est sur la pastille : le marqueur ne garde que son chevron, ticket #335)
		marker.show_target(focused if not actions.is_empty() else null, "")


## Les points de la mission et des quêtes en cours (QuestEngine.targets, SideQuests.targets) : ce qu'on y fait est
## « voulu ». Relus deux fois par seconde.
func _mission_points() -> Array[Vector3]:
	var now := Time.get_ticks_msec()
	if now - _mission_at < 500:
		return _mission
	_mission_at = now
	_mission = []
	var q := QuestEngine.current()
	if q != null and not q.quest.is_empty() and not q.is_finished():
		for o: Dictionary in q.current_step().get("objectifs", []):
			var id := str(o.get("id", ""))
			if not q.done.has(id) and q.targets.has(id):
				for at: Vector3 in q.targets[id]:
					_mission.append(at)
	for spot: Dictionary in MapPoints.side_spots():
		_mission.append(spot["monde"])
	return _mission


## L'action attendue après celle qu'on vient de faire (la suite logique). Ce qu'on fait avec ce qu'on tient (lire,
## tamponner) n'est plus « voulu » : c'est Faire sans rien devant (ticket #402).
func _suite() -> String:
	if _last_done != "" and Time.get_ticks_msec() - _last_done_at < SUITE_TIME * 1000.0 and SUITES.has(_last_done):
		return str(SUITES[_last_done])
	return ""


## L'objet à prendre, avec hystérésis : on garde la cible tant qu'une autre n'est pas nettement plus proche.
func _pick_target(props: Props) -> void:
	var best := props.best_target(player)
	if target != null and is_instance_valid(target) and best != target and not target.is_carried():
		var point := player.global_position + player.forward() * Props.PICK_AHEAD
		var d_prev := Vector2(target.global_position.x - point.x, target.global_position.z - point.z).length()
		var d_best := Vector2(best.global_position.x - point.x, best.global_position.z - point.z).length() if best != null else -1.0
		if d_prev < Props.PICK_REACH and Interactions.keep_target(d_prev, d_best):
			return
	target = best


## Le libellé du mini-jeu qu'on peut commencer sur la feuille ouverte avec l'outil tenu, ou "" (même règle que
## start_game, sans rien commencer).
func _game_label(props: Props) -> String:
	var doc := Interface.shown_document()
	var tool: Prop = props.carried_by(player.peer_id)["outil"]
	if doc == null or tool == null:
		return ""
	if tool.kind == "tampon":
		return "Tamponner la feuille" if Documents.stamp_box(doc.doc_type, doc.boxes, tool.stamp_kind) != "" else ""
	if tool.kind == "stylo":
		for cs: Dictionary in Documents.get_type(doc.doc_type).get("cases", []):
			var empty: bool = (doc.boxes.get(cs["id"], {}) as Dictionary).get("etat", "vide") == "vide"
			if empty and cs["type"] in ["signature", "champ", "date"]:
				return "Remplir la feuille au stylo"
	return ""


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
	if aiming and _aim_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("throw") and aiming:
		throw_now(throw_power)
		get_viewport().set_input_as_handled()
		return
	var focus := DialogueFocus.current()
	if focus != null and Time.get_ticks_msec() - focus.closed_at < DialogueFocus.REOPEN_DELAY:
		return  # on vient de fermer une conversation : cet appui ne relance rien (ticket #277)
	if event.is_pressed() and not event.is_echo():
		_refresh_actions(props, props.carried_by(player.peer_id))  # la liste de cet instant (pas celle de l'image d'avant)
	var a := Interactions.for_event(actions, event)
	if a != null and a.run.is_valid():
		Log.info("actions", "%s (joueur %d)" % [a.describe(), player.peer_id])
		KeyPills.note_use(a.id)  # ce que le joueur sait faire (le dos de l'ordre de mission, ticket #364)
		_last_done = a.id  # la suite logique (ticket #382)
		_last_done_at = Time.get_ticks_msec()
		a.run.call()
		get_viewport().set_input_as_handled()


## Pendant la visée : la molette dose la force, clic droit ou Échap annule (on se ravise). Vrai si l'évènement est pris.
func _aim_input(event: InputEvent) -> bool:
	var b := event as InputEventMouseButton
	if b != null and b.pressed:
		match b.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				throw_power = clampf(throw_power + POWER_STEP, 0.1, 1.0)
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				throw_power = clampf(throw_power - POWER_STEP, 0.1, 1.0)
				return true
			MOUSE_BUTTON_RIGHT:
				cancel_aim()
				return true
	if event.is_action_pressed("ui_cancel"):
		cancel_aim()
		return true
	return false


func cancel_aim() -> void:
	aiming = false
	preview.hide_arc()
	Log.info("objets", "Lancer annulé")


## Ce que le joueur peut faire aux postes du décor (bureau de vote #79, ramette #38, véhicules, charges…) :
## [{texte, action, noeud}], du plus proche au plus lointain des postes qui répondent.
func _stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if player == null:
		return out
	for n in get_tree().get_nodes_in_group("station"):
		var p: Dictionary = n.call("prompt_for", player)
		if not p.is_empty():
			p["noeud"] = n
			out.append(p)
	return out


## Où se pose la pastille d'un poste : sur la chose elle-même (« ancre »), à l'endroit qu'il donne (« position »), ou à
## côté du joueur. Jamais au nœud gestionnaire, qui est à l'origine du monde (la pastille du vélo dans un coin, #364).
func _station_anchor(node: Node, st: Dictionary) -> Node3D:
	var a: Variant = st.get("ancre", null)
	if a is Node3D and is_instance_valid(a):
		return a
	if not st.has("position"):
		return null
	return _point_anchor("%d:%s" % [node.get_instance_id(), str(st["action"])], st["position"])


## Un point d'ancrage pour une pastille (un par clé, gardé : la pile de pastilles ne saute pas d'une image à l'autre).
func _point_anchor(key: String, at: Vector3) -> Node3D:
	var anchor: Node3D = _station_anchors.get(key, null)
	if anchor == null or not is_instance_valid(anchor):
		anchor = Node3D.new()
		anchor.name = "AncrePoste"
		anchor.top_level = true
		add_child(anchor)
		_station_anchors[key] = anchor
	anchor.global_position = at
	return anchor


## Le premier poste qui répond (compatibilité : captures et tests), ou {}.
func _station() -> Dictionary:
	var all := _stations()
	return all[0] if not all.is_empty() else {}


# ---------------------------------------------------------------- remettre un document (ticket #61)

func _village_npc(i: int) -> PersonModel:
	var village := get_tree().get_first_node_in_group("village") as Village
	return village.all_npcs[i] if village != null and i >= 0 and i < village.all_npcs.size() else null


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
	var short := Conversations.short_name(_village_npc(i))
	if short != "":
		return short
	var village := get_tree().get_first_node_in_group("village") as Village
	var role := village.role_of(i) if village != null else ""
	var header := Dialogue.header_of(role) if role != "" else ""
	return header.get_slice(" · ", 0) if header != "" else "cet habitant"


## L'habitant que le joueur regarde, à portée de voix : parmi ceux qui sont devant lui (et pas derrière un mur), celui
## qui est le plus dans l'axe de son regard, la distance départageant les autres. (Le plus proche gagnait : à la table
## du conseil, Monique cachait Gérard, assis juste derrière.)
func _npc_in_front() -> int:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return -1
	var at: Array[Vector3] = []
	for n: Node3D in village.all_npcs:
		at.append(n.global_position)
	var me := player
	var seen := func(p: Vector3) -> bool: return in_sight(me, p)
	var best := pick_npc(player.global_position, player.forward(), at, seen)
	var prev_s := -1.0  # celui qu'on regardait : gardé un peu plus largement (hystérésis, ticket #258)
	if _front >= 0 and _front < at.size() and best != _front:
		prev_s = _npc_score(player.global_position, player.forward(), at[_front], seen)
	var best_s := _npc_score(player.global_position, player.forward(), at[best], seen) if best >= 0 else -1.0
	if best != _front and Interactions.keep_target(prev_s, best_s):
		return _front
	_front = best
	return best


## L'habitant qu'on vise de là, en regardant vers `fwd` (-1 : personne) : le mieux placé dans le regard
## (`front_score`), à portée de voix, sans mur entre les deux. Le test d'expérience s'en sert pour chercher, pour chaque
## habitant posté, une place d'où c'est lui qu'on vise (ticket #353).
static func pick_npc(from: Vector3, fwd: Vector3, at: Array[Vector3], seen: Callable) -> int:
	var best := -1
	var best_s := INF
	for i in at.size():
		var s := _npc_score(from, fwd, at[i], seen, 0.5)
		if s >= 0.0 and s < best_s:
			best = i
			best_s = s
	return best


## Le score d'un habitant pour ce regard, ou -1 s'il est hors de portée, de côté (cosinus sous `min_dot`) ou caché.
static func _npc_score(from: Vector3, fwd: Vector3, at: Vector3, seen: Callable, min_dot := 0.3) -> float:
	var to := at - from
	to.y = 0.0
	var d := to.length()
	if d >= TALK_REACH or d < 0.01:
		return -1.0
	var dot := fwd.dot(to / d)
	if dot <= min_dot or not seen.call(at):
		return -1.0
	return front_score(dot, d)


## Le score d'un habitant devant soi (plus petit : mieux) : l'écart à l'axe du regard d'abord, la distance ensuite.
static func front_score(dot: float, distance: float) -> float:
	return (1.0 - dot) + 0.05 * distance


## Rien de haut (un mur, une cloison) entre le joueur et ce point, à hauteur de regard : les habitants, les objets et
## les meubles bas (tables, comptoirs) ne cachent personne. (On parlait à Nadia à travers la cloison du conseil.)
static func in_sight(from: Node3D, at: Vector3) -> bool:
	return sight_clear(from.get_world_3d().direct_space_state, from.global_position, at)


## (la même chose entre deux points quelconques : le joueur virtuel choisit d'où parler)
static func sight_clear(space: PhysicsDirectSpaceState3D, from: Vector3, at: Vector3) -> bool:
	var a := Vector3(from.x, SIGHT_HEIGHT, from.z)
	var b := Vector3(at.x, SIGHT_HEIGHT, at.z)
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collide_with_areas = false
	var skip: Array[RID] = []
	for _k in 8:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		var c := hit["collider"] as Object
		if c is StaticBody3D and not c is AnimatableBody3D and not (c as Node).is_in_group("obstacle_pnj"):
			return false
		skip.append(hit["rid"] as RID)
	return true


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
	var force := forced_power if forced_power >= 0.0 else throw_power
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


## Lire tout seul (docs/systemes/19-trois-touches.md, ticket #402) : la première feuille d'un genre nouveau qu'on
## prend se lève d'elle-même devant les yeux, dès qu'on est arrêté (pas en conversation) ; marcher la range. Ensuite,
## la relire est « Faire » sans rien devant.
func _auto_read(stack: Array[Prop], delta: float) -> void:
	var top: Prop = stack.back() if not stack.is_empty() else null
	if top != null and top.is_document() and not read_types.has(top.doc_type):
		read_types[top.doc_type] = true
		_to_read = top
		_to_read_t = 0.0
	if _to_read == null:
		return
	_to_read_t += delta
	if not is_instance_valid(_to_read) or not stack.has(_to_read) or _to_read_t > AUTO_READ_WAIT:
		_to_read = null
		return
	var focus := DialogueFocus.current()
	var still := Vector2(player.velocity.x, player.velocity.z).length() < 0.6
	if still and Interface.shown_document() == null and not in_game() and (focus == null or not focus.is_open()):
		Log.info("documents", "Première %s : elle se lève d'elle-même" % _to_read.display_name())
		Interface.show_document(_to_read)
		_to_read = null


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
			if event.is_action_released("interact"):
				_finish(props, DocGames.signature_result(float(game["hold"])), _signer())
		"tampon":
			if event.is_action_pressed("interact"):
				_resolve_stamp(props)
		"champ":
			var options: Array = (game["case"] as Dictionary)["propositions"]
			if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
				game["choice"] = (int(game["choice"]) + options.size() - 1) % options.size()
				_share_game()
			elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
				game["choice"] = (int(game["choice"]) + 1) % options.size()
				_share_game()
			elif event.is_action_pressed("interact"):
				var choice: String = options[int(game["choice"])]
				_finish(props, DocGames.field_result(game["case"], choice), choice)
	if event.is_action_pressed("skip_cutscene") or event.is_action_pressed("drop"):  # on range la feuille : le mini-jeu
		# s'arrête, la case reste vide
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
