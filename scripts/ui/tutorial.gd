class_name Tutorial
extends CanvasLayer
## Le tutoriel (ticket #217), nœud « Tutoriel » : la première fois, un guide pas à pas (data/tutoriel.json) présente
## l'interface et fait faire la première étape du rond-point. Local à chaque joueur. Une carte (papeterie) dit quoi
## faire ; une flèche montre l'élément de l'interface ou l'endroit du village ; l'étape passe quand c'est fait.
## Échap : passer le tutoriel. Fait (ou passé) : il ne revient plus (user://reglages.cfg).

const DATA_PATH := "res://data/tutoriel.json"
const CARD := Vector2(470, 172)
const PAPER := Color("fff4b8")
const INK := Color("2a2118")
const RED := Color("c8372d")
const VEIL := Color(0.02, 0.02, 0.05, 0.86)  ## le voile sombre autour de ce qu'on montre (ticket #236)
const MARK_HEIGHT := 1.6  ## le repère flotte au-dessus de l'endroit

var steps: Array = []
var index := -1  ## -1 : pas commencé ; = steps.size() : fini
var _card: Control
var _marker: Label3D
var _start_pos := Vector3.INF
var _bob := 0.0
var _talked := false  ## l'étape « parler_secretaire » : la conversation a commencé
var _step_time := 0.0  ## depuis quand l'étape est affichée : la carte de chaque étape arrive (UiMotion, ticket #252)


func _init() -> void:
	name = "Tutoriel"
	layer = 13
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	steps = d.get("etapes", []) if d is Dictionary else []


func _ready() -> void:
	add_to_group("tutoriel")
	_card = Control.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw)
	UiAudit.set_shapes(_card, func() -> Array: return [card_rect()] if active() else [])  # (ticket #253)
	add_child(_card)
	visible = false


static func current() -> Tutorial:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("tutoriel") as Tutorial if tree != null else null


## Déjà fait (ou passé) sur cet ordinateur ?
static func already_done() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	return bool(cfg.get_value("tutoriel", "fait", false))


func start(force := false) -> void:
	if index >= 0 or steps.is_empty() or (already_done() and not force):
		return
	visible = true
	UiMotion.fade_in(_card)  # le voile et la carte arrivent en fondu (ticket #252)
	_go(0)
	Log.info("tutoriel", "Le tutoriel commence")


func active() -> bool:
	return index >= 0 and index < steps.size()


func step() -> Dictionary:
	return steps[index] if active() else {}


func _go(i: int) -> void:
	index = i
	_start_pos = Vector3.INF
	_step_time = 0.0
	if not active():
		finish()
		return
	Log.info("tutoriel", "Étape : %s" % step().get("id", ""))
	if str(step().get("ui", "")) != "":
		Interface.unlock(str(step()["ui"]))  # l'élément arrive à l'écran quand on l'explique (ticket #260)
	if str(step().get("ui", "")) == "carnet":  # le carnet montre le budget et la popularité (ticket #261)
		Interface.unlock("fiche")
	if str(step().get("ui", "")) == "objectif":  # la mission : sa carte d'étape, sa ligne, l'ordre de mission (#363)
		Interface.unlock("mission")
	_card.queue_redraw()


## Fin (ou passé) : retenu, le guide disparaît.
func finish() -> void:
	index = steps.size()
	UiMotion.fade_out(_card)  # le guide s'efface (son dernier dessin reste le temps du fondu)
	if _marker != null:
		_marker.queue_free()
		_marker = null
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	cfg.set_value("tutoriel", "fait", true)
	cfg.save(Controls.SETTINGS)
	Interface.unlock_all()  # tuto fini ou passé : toute l'interface (ticket #260)
	var pin := Destination.current()
	if pin != null:  # la suite de la mission, épinglée d'office (ticket #274)
		pin.clear()
		pin.pin_nearest()
	Log.info("tutoriel", "Tutoriel fini")


const SKIP_HOLD := 1.0  ## maintenir Échap ce temps pour passer le tuto (un simple appui libère la souris, ticket #275)
var _skip_hold := 0.0


## « Suite » (E) : pris ici, avant le jeu, pour qu'E ne fasse pas en plus l'action devant soi (trouvé par le joueur
## virtuel, ticket #269 : il donnait son projet à la secrétaire en voulant continuer le tuto).
func _input(event: InputEvent) -> void:
	if active() and not StepCard.blocks() and str(step().get("fin", "")) == "suite" and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		_go(index + 1)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- ce qui fait passer à la suite

func _process(delta: float) -> void:
	if not active():
		return
	_skip_hold = _skip_hold + delta if Input.is_action_pressed("ui_cancel") else 0.0
	if _skip_hold >= SKIP_HOLD:
		finish()
		return
	_bob += delta
	_step_time += delta
	var me := _me()
	if me == null:
		return
	if done_now(str(step().get("fin", "")), me):
		_go(index + 1)
		return
	_update_marker(me)
	_card.queue_redraw()


## L'étape est-elle faite ? (selon « fin »)
func done_now(kind: String, me: Player) -> bool:
	var quests := QuestEngine.current()
	match kind:
		"bouger":
			if _start_pos == Vector3.INF:
				_start_pos = me.global_position
			return me.global_position.distance_to(_start_pos) > 2.5
		"prendre_projet":
			var props := Props.current()
			if props == null:
				return false
			for p: Prop in props.carried_by(me.peer_id)["pile"]:
				if p.doc_type == "projet_rond_point":
					return true
			return false
		"lire":
			return Interface.shown_document() != null
		"boite":
			return quests != null and (quests.done.has("boites") or str(quests.progress.get("boites", "0/")).begins_with("0/") == false)
		"parler":
			return DialogueFocus.current() != null and DialogueFocus.current().is_open()
		"parler_secretaire":  # la mission vient de Brigitte (ticket #261) : fait quand on a fini de lui parler
			var f := DialogueFocus.current()
			var talking := f != null and f.is_open() and is_instance_valid(f.speaker) \
				and str(f.speaker.get_meta("habitant", "")) == "brigitte"
			if talking:
				_talked = true
			return _talked and not (f != null and f.is_open())
		"remettre":
			return quests != null and (quests.done.has("en_parler") or str(quests.progress.get("en_parler", "0/")).begins_with("0/") == false)
		"carnet":
			var ui := get_tree().get_first_node_in_group("interface") as Interface
			return ui != null and ui.notebook != null and ui.notebook.visible
		"mission":  # l'ordre de mission relu (touche maintenue jusqu'à ce que la feuille soit en main, ticket #334)
			var ui := get_tree().get_first_node_in_group("interface") as Interface
			return ui != null and ui.mission_order.is_up()
	return false


func _me() -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null


# ---------------------------------------------------------------- le repère dans le village

func _update_marker(me: Player) -> void:
	var target := _world_target(str(step().get("monde", "")), me)
	var pin := Destination.current()
	if pin != null:  # le même repère que la destination de la carte (tickets #274, #368) : un seul code visuel à apprendre
		if target == Vector3.INF:
			if pin.has_pin() and pin.kind == Destination.TUTO:
				pin.clear()
		else:
			pin.pin(target, str(step().get("titre", "")), Destination.TUTO)
		if _marker != null:
			_marker.visible = false
		return
	if target == Vector3.INF:
		if _marker != null:
			_marker.visible = false
		return
	if _marker == null:
		_marker = Label3D.new()
		_marker.text = "▼"
		_marker.font_size = 140
		_marker.modulate = RED
		_marker.outline_size = 18
		_marker.outline_modulate = Color.WHITE
		_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_marker.no_depth_test = true
		get_tree().current_scene.add_child(_marker)
	_marker.visible = true
	_marker.global_position = target + Vector3(0, MARK_HEIGHT + 0.15 * sin(_bob * 4.0), 0)


func _world_target(kind: String, me: Player) -> Vector3:
	var village := get_tree().get_first_node_in_group("village") as Village
	match kind:
		"banc":
			var props := Props.current()
			if props != null:  # la feuille du projet posée la plus proche
				var best := Vector3.INF
				for p: Prop in props.all():
					if p.doc_type == "projet_rond_point" and p.carrier == 0 and \
							(best == Vector3.INF or p.global_position.distance_to(me.global_position) < best.distance_to(me.global_position)):
						best = p.global_position
				if best != Vector3.INF:
					return best - Vector3(0, 0.5, 0)
			return Vector3(-1.7, 0.0, 0.62)
		"boite":
			if village == null:
				return Vector3.INF
			var best := Vector3.INF
			for mb: Vector3 in village.house_mailboxes:
				if best == Vector3.INF or mb.distance_to(me.global_position) < best.distance_to(me.global_position):
					best = mb
			return best - Vector3(0, 0.6, 0) if best != Vector3.INF else Vector3.INF
		"secretaire":
			if village != null:
				for npc: PersonModel in village.all_npcs:
					if str(npc.get_meta("habitant", "")) == "brigitte":
						return npc.global_position + Vector3(0, 0.4, 0)
			return Vector3.INF
		"habitant":
			if village == null:
				return Vector3.INF
			var best: Node3D = null
			for npc: PersonModel in village.all_npcs:
				if Conversations.can_talk(npc) and (best == null or npc.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
					best = npc
			return best.global_position + Vector3(0, 0.4, 0) if best != null else Vector3.INF
	return Vector3.INF


# ---------------------------------------------------------------- la carte et la flèche vers l'interface

func _ui_rect(kind: String) -> Rect2:
	var ui := get_tree().get_first_node_in_group("interface") as Interface
	if ui == null:
		return Rect2()
	match kind:
		"mission":  # la feuille tenue en main (rien tant que la touche n'est pas maintenue)
			return ui.mission_order.sheet_rect() if ui.mission_order.is_up() else Rect2()
		"objectif":  # la ligne d'objectif ; la feuille quand on la relit (ticket #363)
			if ui.mission_order.is_up():
				return ui.mission_order.sheet_rect()
			return ui.objective_strip.get_global_rect() if ui.objective_strip.visible else Rect2()
		"fiche":
			return ui.gauge_card.get_global_rect() if ui.gauge_card.visible else Rect2()
	return Rect2()


## Le voile (pur) : quatre rectangles qui couvrent l'écran sauf le trou.
static func veil(screen: Rect2, hole: Rect2) -> Array[Rect2]:
	var h := hole.intersection(screen)
	return [Rect2(screen.position, Vector2(screen.size.x, h.position.y - screen.position.y)),
		Rect2(Vector2(screen.position.x, h.end.y), Vector2(screen.size.x, screen.end.y - h.end.y)),
		Rect2(Vector2(screen.position.x, h.position.y), Vector2(h.position.x - screen.position.x, h.size.y)),
		Rect2(Vector2(h.end.x, h.position.y), Vector2(screen.end.x - h.end.x, h.size.y))]


## La carte du mode d'emploi, en bas à gauche : le milieu de la scène reste visible.
func card_rect() -> Rect2:
	return Rect2(Vector2(24.0, _card.get_viewport_rect().size.y - CARD.y - 120.0), CARD)


func _draw() -> void:
	if not active() or StepCard.blocks():
		return  # (la carte d'étape se lit seule : le guide attend derrière)
	var s := step()
	var screen := _card.get_viewport_rect().size
	var r := card_rect()
	var target := _ui_rect(str(s.get("ui", "")))
	UiAudit.mark(_card, UiAudit.VEIL if target.size != Vector2.ZERO else UiAudit.ELEMENT)  # voile : le reste est dessous
	if target.size != Vector2.ZERO:  # ticket #236 : tout l'écran s'assombrit, sauf l'élément montré (et la carte)
		for v: Rect2 in veil(Rect2(Vector2.ZERO, screen), target.grow(8)):
			_card.draw_rect(v, VEIL)
	# la carte de l'étape arrive comme toute l'interface : elle monte un peu, grandit à peine, en fondu (ticket #252)
	var m := UiMotion.enter_at(_step_time, Vector2(0, 18))
	var a := float(m["alpha"])
	var k := float(m["scale"])
	_card.draw_set_transform(r.get_center() + (m["offset"] as Vector2) - r.get_center() * k, 0.0, Vector2(k, k))
	_card.draw_rect(Rect2(r.position + Vector2(4, 6), r.size), Color(0, 0, 0, 0.25 * a))
	_card.draw_rect(r, Color(PAPER, a))
	_card.draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color(RED, a))
	var x := r.position.x + 18.0
	var w := CARD.x - 36.0
	_card.draw_string(Fonts.mono_bold(), Vector2(x, r.position.y + 28), "MODE D'EMPLOI · %d/%d" % [index + 1, steps.size()],
		HORIZONTAL_ALIGNMENT_LEFT, w, 12, Color(RED, a))
	_card.draw_string(Fonts.hand(), Vector2(x, r.position.y + 60), str(s.get("titre", "")), HORIZONTAL_ALIGNMENT_LEFT, w, 28,
		Color(INK, a))
	_card.draw_multiline_string(Fonts.text(), Vector2(x, r.position.y + 86), str(s.get("texte", "")), HORIZONTAL_ALIGNMENT_LEFT,
		w, 15, -1, Color(INK, a))
	var foot := "[Entrée] ou [E] : suite" if str(s.get("fin", "")) == "suite" else "À vous !"
	_card.draw_string(Fonts.mono(), Vector2(x, r.end.y - 12), foot + "   ·   maintenir [Échap] : passer le tuto", HORIZONTAL_ALIGNMENT_LEFT,
		w, 12, Color(INK, 0.6 * a))
	_card.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if target.size != Vector2.ZERO:  # la flèche, de la carte vers l'élément désigné
		var to := target.get_center()
		var from := Vector2(clampf(to.x, r.position.x + 20, r.end.x - 20), r.position.y if to.y < r.position.y else r.end.y)
		var tip := to + (from - to).normalized() * (minf(target.size.x, target.size.y) * 0.5 + 10.0)
		var pulse := 3.0 + 1.5 * sin(_bob * 5.0)
		_card.draw_line(from, tip, RED, pulse, true)
		var dir := (tip - from).normalized()
		_card.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 18 + dir.orthogonal() * 10, tip - dir * 18 - dir.orthogonal() * 10]), RED)
		_card.draw_rect(target.grow(6), RED, false, 3.0)
