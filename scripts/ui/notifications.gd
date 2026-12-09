class_name Notifications
extends CanvasLayer
## Les notifications (ticket #253, docs/systemes/03-interface.md) : une étiquette en haut au centre, une à la fois,
## quelques secondes, les suivantes attendent leur tour. Jamais en bas (la zone des actions). Elle arrive en glissant
## un peu vers le bas et en apparaissant, repart de même ; elle reste toujours dans l'écran.
##
##   Notifications.push("Nouvelle quête dans le carnet (J) : Le chat de Mme Clocher")
## Une vue pleine (la feuille d'un document, le bilan : groupe FULL_VIEWS) passe avant : la notification affichée se
## range et revient après, celles qui attendent patientent (jamais l'une sur l'autre, docs/systemes/03-interface.md).
##
##   Notifications.push("Vos moments\n★ Ouvrir la séance\n★ Le procès-verbal")   (plusieurs lignes : la première
##                                                                              en gras, les autres dessous, ticket #295)

const TOP := 22.0  ## distance au haut de l'écran
const MAX_WIDTH := 560.0
const PAD := Vector2(16, 9)
const BAND := 4.0  ## (pixels) la marge de plus à gauche : le scotch du coin
const FONT_SIZE := 16
const SLIDE := 10.0  ## glissement à l'apparition (pixels), vers le bas
const DEFAULT_TIME := 3.0
const PAPER := Color("fbf8f0")
const FULL_VIEWS := "vues_pleines"  ## les vues qui occupent le haut de l'écran (DocumentView, ReportView)
const RETURN_TIME := 2.5  ## une notification interrompue revient au moins ce temps-là
const INK := Color("2a2118")

var queue: Array[Dictionary] = []  ## [{text, seconds}] en attente
var current := ""  ## le texte affiché ("" : rien)
var _left := 0.0
var _tag: Control
var _lines: Array[TextLine] = []
const LINE_GAP := 3.0
const SIDE_GAP := 16.0  ## écart avec la ligne d'objectif, en haut à gauche (ticket #363)
const SHIFT_SPEED := 12.0  ## vitesse à laquelle la notification glisse de côté (pas de saut)
var _shift := 0.0  ## décalage vers la droite (pixels) pour laisser la place à la ligne d'objectif
## Sous la ligne d'objectif (pixels depuis le haut) quand elle n'a pas la place entre la ligne et la fiche cartonnée,
## en haut à droite (essai « distrait », CI du 09/12 : « FicheCartonnee / Notification (7.9 px) »).
var _top := TOP
var _tween: Tween


func _init() -> void:
	name = "Notifications"
	layer = 12  # au-dessus de l'interface et du tuto ; sous le carnet et l'écran de dialogue
	process_priority = 100  # après l'interface : elle voit la ligne d'objectif et la fiche de cette image-ci
	_tag = Control.new()
	_tag.name = "Notification"
	_tag.anchor_left = 0.5
	_tag.anchor_right = 0.5
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.modulate.a = 0.0
	_tag.visible = false
	_tag.draw.connect(_draw_tag)
	add_child(_tag)


func _ready() -> void:
	add_to_group("notifications")


## Ajoute une notification (sur cet ordinateur) ; la même qui attend déjà n'est pas répétée.
static func push(text: String, seconds := DEFAULT_TIME) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var n := tree.get_first_node_in_group("notifications") as Notifications if tree != null else null
	if n != null:
		n.add(text, seconds)
		Audio.play("notification")
	else:
		Log.info("interface", "Notification (sans affichage) : " + text)


func add(text: String, seconds := DEFAULT_TIME) -> void:
	if text == current or queue.any(func(q: Dictionary) -> bool: return q["text"] == text):
		return
	Log.info("interface", "Notification : " + text)
	queue.append({"text": text, "seconds": seconds})
	if current == "" and not blocked():
		_next()


## Une vue pleine est-elle ouverte (la feuille d'un document, le bilan) ?
func blocked() -> bool:
	if not is_inside_tree():
		return false
	for v in get_tree().get_nodes_in_group(FULL_VIEWS):
		if v is CanvasItem and (v as CanvasItem).is_visible_in_tree():
			return true
		if v.has_method("holds_top") and bool(v.call("holds_top")):
			return true  # une vue qui a la place même avant d'entrer
	return false


## Une notification est-elle à l'écran (entrée, affichée ou en train de sortir) ?
func showing() -> bool:
	return _tag.visible and _tag.modulate.a > 0.0


## Le décalage voulu vers la droite : la notification, centrée, ne passe jamais sur la ligne d'objectif (pur).
## `right_limit` : le bord gauche de la colonne de droite (la fiche cartonnée) ; elle ne va pas plus loin.
static func shift_for(screen_width: float, width: float, strip_right: float, right_limit := INF) -> float:
	var left := screen_width / 2.0 - width / 2.0
	var limit := minf(screen_width, right_limit) - SIDE_GAP
	var shift := 0.0
	if strip_right > 0.0:
		shift = maxf(strip_right + SIDE_GAP - left, 0.0)
	return minf(shift, maxf(limit - (left + width), -left))  # (sans sortir de l'écran ni passer sur la fiche)


## A-t-elle la place entre la ligne d'objectif et la colonne de droite ? Sinon, elle passe sous la ligne (pur).
static func fits_beside(screen_width: float, width: float, strip_right: float, right_limit := INF) -> bool:
	if strip_right <= 0.0:
		return true
	return strip_right + SIDE_GAP + width <= minf(screen_width, right_limit) - SIDE_GAP


func _avoid_strip(delta: float, snap := false) -> void:
	var strip := get_tree().get_first_node_in_group(ObjectiveStrip.GROUP) as ObjectiveStrip if is_inside_tree() else null
	var reserved := strip.reserved_right() if strip != null and strip.is_inside_tree() else 0.0
	var drawn := strip.get_global_rect().end.x if strip != null and strip.is_visible_in_tree() \
		and strip.modulate.a > 0.0 else 0.0
	var screen := get_viewport().get_visible_rect().size.x
	var limit := _right_limit()
	var below := not fits_beside(screen, _tag.size.x, maxf(reserved, drawn), limit)
	var top := strip.get_global_rect().end.y + SIDE_GAP if below and strip != null else TOP
	if not is_equal_approx(top, _top):
		# la place change sous elle (la fiche cartonnée arrive à droite, la ligne d'objectif s'élargit) : elle passe
		# tout de suite à la bonne place, dans la même image. Elle sortait puis revenait, et pendant sa sortie elle
		# restait sur la ligne d'objectif (essai du chapitre, PR #379 : 15 px sur la ligne, la fiche venant d'arriver).
		_top = top
		snap = true
		if _tween == null or not _tween.is_running():
			_set_top(_top, _tag.size.y)
	if _top > TOP:  # sous la ligne : rien à éviter à gauche
		reserved = 0.0
		drawn = 0.0
	_shift = next_shift(_shift, screen, _tag.size.x, reserved, drawn,
		1.0 if snap or not _tag.visible else minf(delta * SHIFT_SPEED, 1.0), limit)
	_tag.offset_left = -_tag.size.x / 2.0 + _shift
	_tag.offset_right = _tag.size.x / 2.0 + _shift


## Le décalage de la prochaine image (pur) : la notification glisse vers la place que la ligne d'objectif réserve
## (`reserved`, sa position finale) ; elle ne reste jamais sur ce que la ligne dessine déjà (`drawn`), même quand
## la ligne s'élargit sous elle (alors elle se pousse d'un coup plutôt que de passer dessus).
static func next_shift(shift: float, screen_width: float, width: float, reserved: float, drawn: float,
		k: float, right_limit := INF) -> float:
	var s := lerpf(shift, shift_for(screen_width, width, reserved, right_limit), k)
	return maxf(s, shift_for(screen_width, width, drawn, right_limit))


## Le bord gauche de la colonne de droite (la fiche cartonnée, quand elle est à l'écran), INF sinon.
func _right_limit() -> float:
	if not is_inside_tree():
		return INF
	var limit := INF
	for c in get_tree().get_nodes_in_group(GaugeCard.GROUP):
		if c is Control and (c as Control).is_visible_in_tree() and (c as Control).modulate.a > 0.0:
			limit = minf(limit, (c as Control).get_global_rect().position.x)
	return limit


## Le rectangle de la notification à l'écran.
func screen_rect() -> Rect2:
	return _tag.get_global_rect()


func _process(delta: float) -> void:
	_avoid_strip(delta)
	if current == "":
		if not queue.is_empty() and not blocked():
			_next()
		return
	if blocked() and not is_inf(_left):  # une vue pleine arrive : on se range, et l'on reviendra après elle
		queue.push_front({"text": current, "seconds": maxf(_left, RETURN_TIME)})
		_leave()
		return
	_left -= delta
	if _left <= 0.0:
		_leave()


func _next() -> void:
	if queue.is_empty() or blocked():
		current = ""
		_tag.visible = false
		return
	var q: Dictionary = queue.pop_front()
	current = q["text"]
	_left = float(q["seconds"])
	_lines.clear()
	var inner := 0.0
	var h := PAD.y * 2.0
	var parts := current.split("\n")
	for i in parts.size():
		var line := TextLine.new()
		line.add_string(parts[i], Fonts.text_bold() if i == 0 else Fonts.text(), FONT_SIZE if i == 0 else FONT_SIZE - 1)
		line.width = MAX_WIDTH - PAD.x * 2.0 - BAND
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		inner = maxf(inner, minf(line.get_size().x, line.width))
		h += line.get_size().y + (LINE_GAP if i > 0 else 0.0)
		_lines.append(line)
	var w := inner + PAD.x * 2.0 + BAND
	_tag.size = Vector2(w, h)
	_avoid_strip(0.0, true)  # (à côté de la ligne d'objectif dès sa première image)
	_tag.visible = true
	_tag.queue_redraw()
	_move(true)


func _leave() -> void:
	_left = INF
	_move(false)


## Entrée (glisse vers le bas et apparaît) ou sortie (remonte et s'efface), puis la suivante : mêmes durées et mêmes
## courbes que toute l'interface (UiMotion, ticket #252).
func _move(appear: bool) -> void:
	if _tween != null:
		_tween.kill()
	var h := _tag.size.y
	var duration := UiMotion.ENTER_TIME if appear else UiMotion.LEAVE_TIME
	var step := func(t: float) -> void:
		var m: Dictionary = UiMotion.enter_at(t, Vector2(0, -SLIDE)) if appear else UiMotion.leave_at(t, Vector2(0, -SLIDE))
		_tag.modulate.a = float(m["alpha"])
		_set_top(_top + (m["offset"] as Vector2).y, h)
	step.call(0.0)
	_tween = create_tween()
	_tween.tween_method(step, 0.0, duration, duration)
	if not appear:
		_tween.tween_callback(_next)


func _set_top(top: float, h: float) -> void:
	_tag.offset_top = top
	_tag.offset_bottom = top + h


func _draw_tag() -> void:
	if _lines.is_empty():
		return
	var r := Rect2(Vector2.ZERO, _tag.size)
	PaperSlip.draw_slip(_tag, r, 1.0, true, PAPER)  # un billet scotché, pas un cadre à liseré (charte 3.10)
	var y := PAD.y
	for i in _lines.size():
		_lines[i].draw(_tag.get_canvas_item(), Vector2(BAND + PAD.x, y), INK if i == 0 else Color(INK, 0.85))
		y += _lines[i].get_size().y + LINE_GAP
