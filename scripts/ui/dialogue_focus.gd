class_name DialogueFocus
extends CanvasLayer
## La conversation (tickets #193, #206, #259 ; dans le monde depuis #349, décision de l'auteur du 08/12) : on parle à
## un habitant sans quitter le jeu. Rien ne couvre l'écran : les deux personnages se tournent face à face (l'habitant
## s'arrête, `Schedules.hold`), la caméra vivante se met de biais pour cadrer les deux visages (#347), l'habitant parle
## dans sa propre bulle, au-dessus de sa tête (qui porte le rappel « [E] ou clic : continuer »), et les réponses arrivent en bulles du joueur, à côté de sa tête, sans
## jamais chevaucher la sienne. On choisit aux flèches (ou en survolant à la souris), on répond avec E ou un clic ;
## Échap : partir. Le texte continue de s'écrire ; E ou un clic l'affiche d'un coup, puis passe à la réplique suivante.
## Local : l'autre joueur ne voit rien de tout ça. (Nœud « DialogueEnGrand », groupe « dialogue_en_grand » : ses
## anciens noms, que le reste du jeu connaît.)

signal closed

var closed_at := -100000  ## (ms) fermeture : un appui juste après ne relance pas une conversation (ticket #277)
var opened_at := -100000  ## (ms) ouverture : un dialogue fermé presque aussitôt a été passé (le rattrapage, #336)
const REOPEN_DELAY := 600

const INK := Color("2a2118")
const CARD := Color("fffdf6")
const CARD_HOVER := Color("fff1b8")
const CARD_STAGGER := 0.06  ## les réponses arrivent l'une après l'autre (secondes entre deux)
const REPLY_W := 360.0  ## (pixels, base 1280 × 720) une bulle de réponse du joueur, au plus
const REPLY_PAD := Vector2(16, 10)
const REPLY_TEXT := 16
const REPLY_GAP := 8.0
const REPLY_FROM_HEAD := 46.0  ## l'écart entre la tête du joueur et ses bulles
const MARGIN := 12.0
const HOVER_SPEED := 10.0  ## la bulle survolée s'avance et s'éclaire en un dixième de seconde
const HOVER_PUSH := 8.0  ## (pixels) elle s'avance vers l'habitant
## le clic : la bulle s'enfonce, rebondit, puis part vers le joueur en s'effaçant ; les autres s'effacent tout de suite
const PRESS_IN := 0.07
const PRESS_OUT := 0.13
const PICK_LEAVE := 0.22
const GONE_TIME := 0.45

var speaker: Node3D
## Les réponses proposées (ticket #206) : textes, coûts affichés (« −2 000 € » ou ""), et à qui dire le choix.
var choices: Array = []
var costs: Array = []
var selected := 0
var _on_choose: Callable
var _cards: Control
var _card_rects: Array[Rect2] = []
var _hover: Array[float] = []  ## (0 à 1) l'avancée de chaque réponse survolée
var _open := false  ## ouvert (les réponses peuvent encore s'effacer après la fermeture, ticket #252)
var _cards_time := 0.0  ## depuis quand les réponses sont affichées (elles arrivent en cascade)
var _gone: Array = []  ## les réponses qu'on vient de quitter : elles s'effacent (la choisie en dernier)
var _gone_costs: Array = []
var _gone_rects: Array[Rect2] = []
var _gone_pick := -1
var _gone_time := 0.0
var _reply_side := 1.0  ## les bulles du joueur : à droite (1) ou à gauche (-1) de sa tête, choisi à leur arrivée


func _init() -> void:
	name = "DialogueEnGrand"
	layer = 30


static func current() -> DialogueFocus:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("dialogue_en_grand") as DialogueFocus if tree != null else null


func _ready() -> void:
	add_to_group("dialogue_en_grand")
	add_to_group(InputMode.GROUP_MODAL)  # (ouvert : is_open) le curseur et les clics pour lui (ticket #275)
	_cards = Control.new()  # les réponses du joueur
	_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.draw.connect(_draw_cards)
	UiAudit.set_shapes(_cards, func() -> Array: return _card_rects.duplicate())  # les réponses
	add_child(_cards)
	visible = false


## La bulle où parle l'habitant : la sienne, au-dessus de sa tête.
func talk_bubble() -> SpeechBubble:
	var d := Dialogue.current()
	return d.bubble_of(speaker) if d != null and is_instance_valid(speaker) else null


## (secondes) combien de temps la dernière conversation est restée ouverte (le rattrapage : passée trop vite ?).
func open_time() -> float:
	return (closed_at - opened_at) / 1000.0


func is_open() -> bool:
	return _open and is_instance_valid(speaker)


## Le joueur de cet ordinateur (null : aucun, par exemple dans un test).
func local_player() -> Player:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			return p
	return null


## La conversation commence avec ce personnage (sa bulle continue de vivre au-dessus de sa tête).
func open(who: Node3D, source: SpeechBubble) -> void:
	_start(who)
	Log.info("dialogues", "Conversation : %s" % source.header)


func _start(who: Node3D) -> void:
	if not _open:
		opened_at = Time.get_ticks_msec()
	if is_instance_valid(speaker) and speaker != who:
		Schedules.release(speaker)
	speaker = who
	var me := local_player()
	if me != null:
		Schedules.hold(who, me)  # face à face : il s'arrête et se tourne vers le joueur (qui se tourne vers lui)
	_show()


## Elle arrive (ticket #252) : les réponses arrivent comme toute l'interface (UiMotion).
func _show() -> void:
	if _open:
		return
	_open = true
	Audio.play("ui_entree")
	visible = true
	_gone = []
	UiMotion.enter(_cards)


## Elle finit : les réponses s'effacent, puis l'écran se cache (s'il n'a pas été rouvert entre-temps).
func _hide() -> void:
	_open = false
	if not is_inside_tree():
		visible = false
		return
	get_tree().create_timer(GONE_TIME + 0.02).timeout.connect(func() -> void:
		if not _open:
			visible = false)


## Ouvre la conversation avec des réponses à choisir (ticket #206) ; `on_choose(k)` reçoit l'indice (-1 : on part).
func open_choices(who: Node3D, labels: Array, cost_labels: Array, on_choose: Callable) -> void:
	if not _open or speaker != who:
		_start(who)
	choices = labels
	costs = cost_labels
	selected = 0
	_hover.clear()
	_hover.resize(labels.size())
	_hover.fill(0.0)
	_cards_time = 0.0
	_on_choose = on_choose
	_cards.queue_redraw()


func has_choices() -> bool:
	return _open and not choices.is_empty()


## Les réponses s'affichent quand l'habitant a fini de parler (sa dernière réplique, tapée jusqu'au bout : sa bulle
## grandit pendant la frappe, et les réponses posées à côté la chevauchaient, essai du chapitre du 09/12), et une fois
## parti le carton d'ellipse (le matin, juste après « Rentrer dormir » : il s'efface quand on engage la conversation,
## ticket #319).
func choices_ready() -> bool:
	var d := Dialogue.current()
	var tb := talk_bubble()
	return not choices.is_empty() and (d == null or not is_instance_valid(speaker) or d.queued(speaker) == 0) \
		and not EllipseCard.on_screen() and not (tb != null and tb.is_typing())


## Répondre (k = -1 : partir sans répondre).
func pick(k: int) -> void:
	if choices.is_empty():
		return
	if choices_ready():  # les réponses s'effacent au lieu de disparaître d'un coup ; la choisie s'enfonce et part
		_gone = choices.duplicate()
		_gone_costs = costs.duplicate()
		_gone_rects = _card_rects.duplicate()
		_gone_pick = k
		_gone_time = 0.0
		if k >= 0:
			Audio.play("ui_action")
	choices = []
	_card_rects.clear()
	_cards.queue_redraw()
	if _on_choose.is_valid():
		_on_choose.call(k)
	if k < 0:
		close()


## Le temps saute (l'ellipse de fin de journée) : on prend congé poliment, comme la carte « Au revoir » (toujours la
## dernière, `Conversations._show_choices`), sans vexer. (L'ellipse arrivait par-dessus les réponses : chevauchement,
## essai distrait de la PR #354.)
func leave_politely() -> void:
	if not _open:
		return
	if not choices.is_empty():
		pick(choices.size() - 1)
	else:
		close()


func close() -> void:
	if not _open:
		return
	if not choices.is_empty():  # fermé avant de répondre : on est parti
		pick(-1)
		return
	_hide()
	Audio.play("ui_sortie")
	if is_instance_valid(speaker):
		var tb := talk_bubble()
		if tb != null:
			tb.prompt = ""
		Schedules.release(speaker)  # il reprend sa journée
		if Dialogue.current() != null:
			Dialogue.current().hush_local(speaker)  # il ne continue pas de parler dans notre dos (ticket #276)
	closed_at = Time.get_ticks_msec()
	speaker = null
	closed.emit()


func _process(delta: float) -> void:
	if not _gone.is_empty():
		_gone_time += delta
		if _gone_time > GONE_TIME:
			_gone = []
		_cards.queue_redraw()
	if not _open:
		return
	if not is_instance_valid(speaker):
		close()
		return
	if choices_ready() and _cards_time == 0.0:
		_reply_side = _pick_side()  # (à leur arrivée, la bulle de l'habitant est à sa place)
	var waited := _cards_time
	_cards_time = _cards_time + delta if choices_ready() else 0.0
	_bored(waited, _cards_time)
	for i in _hover.size():
		_hover[i] = move_toward(_hover[i], 1.0 if i == selected else 0.0, delta * HOVER_SPEED)
	if not choices.is_empty():
		_cards.queue_redraw()  # la bulle de l'habitant grandit pendant la frappe, la tête bouge : les réponses suivent
	_update_prompt()


## On le fait attendre sans répondre : il s'ennuie (ticket #297), au bout de quelques secondes puis de temps en temps.
func _bored(before: float, now: float) -> void:
	var first := float(FaceReactions.data().get("attente_apres", 6.0))
	var every := float(FaceReactions.data().get("attente_toutes", 9.0))
	if now < first or not speaker is PersonModel:
		return
	if before < first or floorf((now - first) / every) > floorf((before - first) / every):
		(speaker as PersonModel).face_react("attente")


## Le rappel de ce qu'on peut faire (« [E] ou clic : continuer », ticket #277) : dans la bulle de l'habitant, en bas
## (elle lui garde sa ligne pendant toute la conversation : il ne sort jamais de l'écran ni ne chevauche rien).
func _update_prompt() -> void:
	var tb := talk_bubble()
	if tb == null:
		return
	tb.prompt_room = true
	if choices_ready():
		tb.prompt = ""  # (les réponses ont leur propre ligne de touches)
		return
	var d := Dialogue.current()
	var more := tb.is_typing() or (d != null and d.queued(speaker) > 0)
	tb.prompt = "[E] ou clic : continuer ▸" if more or not choices.is_empty() else "[E] ou clic : fermer ▸"


## Les flèches (ou Z/S) choisissent, la souris survole ; E, Entrée ou un clic répond ; Échap part. Avant les réponses :
## E ou un clic affiche le texte d'un coup, puis passe à la réplique suivante.
func _input(event: InputEvent) -> void:
	if not _open:
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if choices_ready() and _choice_input(event, click):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		close()  # (avec des réponses en attente : on part sans répondre)
	elif click or event.is_action_pressed("interact"):
		press()
	else:
		return
	get_viewport().set_input_as_handled()


func _choice_input(event: InputEvent, click: bool) -> bool:
	if event is InputEventMouseMotion:
		var hover := _card_at((event as InputEventMouseMotion).position)
		if hover >= 0:
			selected = hover
		return false
	if click:
		var k := _card_at((event as InputEventMouseButton).position)
		if k >= 0:
			selected = k
			pick(k)
		elif talk_bubble() != null and talk_bubble().is_typing():
			press()
		return true
	if event.is_action_pressed("move_forward") or event.is_action_pressed("ui_up"):
		selected = posmod(selected - 1, choices.size())
		return true
	if event.is_action_pressed("move_back") or event.is_action_pressed("ui_down"):
		selected = posmod(selected + 1, choices.size())
		return true
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if talk_bubble() != null and talk_bubble().is_typing():
			press()
		else:
			pick(selected)
		return true
	if event.is_action_pressed("ui_cancel"):
		pick(-1)
		return true
	return false


func _card_at(pos: Vector2) -> int:
	var local: Vector2 = _cards.get_global_transform_with_canvas().affine_inverse() * pos
	for i in _card_rects.size():
		if _card_rects[i].has_point(local):
			return i
	return -1


func press() -> void:
	var d := Dialogue.current()
	var tb := talk_bubble()
	if tb != null and tb.is_typing():
		tb.finish()
	elif d != null and is_instance_valid(speaker) and d.queued(speaker) > 0:
		d.skip(speaker)  # la réplique suivante
	elif choices.is_empty():
		close()


## --- Les réponses du joueur ---

## Où est la tête du joueur de cet ordinateur, à l'écran (sans joueur : le milieu de l'écran).
func _player_head() -> Vector2:
	var screen := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_3d()
	var me := local_player()
	if me != null and cam != null:
		var head := me.global_position + Vector3(0, PersonModel.HEIGHT * 0.85, 0)
		if not cam.is_position_behind(head):
			return cam.unproject_position(head)
	return screen / 2.0


## Le côté des bulles du joueur : à l'opposé de la bulle de l'habitant (ou, sans elle, du côté où il y a la place).
func _pick_side() -> float:
	var head := _player_head()
	var tb := talk_bubble()
	if tb != null and tb.visible:
		return 1.0 if tb.position.x + tb.size.x / 2.0 < head.x else -1.0
	return 1.0 if head.x < get_viewport().get_visible_rect().size.x / 2.0 else -1.0


## Le placement des réponses (pur, testé) : une pile à côté de la tête du joueur, du côté `side`, dans l'écran, sans
## chevaucher `avoid` (la bulle de l'habitant) : sinon de l'autre côté, sinon sous elle, sinon au-dessus. Alignées du
## côté de la tête. `sizes` : la taille de chaque bulle. Renvoie leurs rectangles.
static func reply_layout(sizes: Array, head: Vector2, side: float, avoid: Rect2, screen: Vector2) -> Array[Rect2]:
	var w := 0.0
	var h := 0.0
	for z: Vector2 in sizes:
		w = maxf(w, z.x)
		h += z.y
	h += REPLY_GAP * maxf(sizes.size() - 1, 0)
	var bottom := screen.y - MARGIN - 26.0  # (la ligne des touches, dessous)
	var tries: Array[Vector2] = []
	for sd: float in [side, -side]:
		var x := head.x + REPLY_FROM_HEAD if sd > 0.0 else head.x - REPLY_FROM_HEAD - w
		tries.append(Vector2(x, head.y - h * 0.6))
	if avoid.has_area():
		tries.append(Vector2(avoid.get_center().x - w / 2.0, avoid.end.y + 16.0))
		tries.append(Vector2(avoid.get_center().x - w / 2.0, avoid.position.y - h - 16.0))
	var best := Rect2()
	for t: Vector2 in tries:
		var r := Rect2(Vector2(clampf(t.x, MARGIN, screen.x - w - MARGIN), clampf(t.y, MARGIN, bottom - h)), Vector2(w, h))
		if best == Rect2():
			best = r
		if not avoid.has_area() or not r.grow(6.0 + HOVER_PUSH).intersects(avoid):
			best = r
			break
	var right := best.get_center().x >= head.x  # le côté où la pile a trouvé sa place
	var out: Array[Rect2] = []
	var y := best.position.y
	for z: Vector2 in sizes:
		out.append(Rect2(Vector2(best.position.x if right else best.end.x - z.x, y), z))
		y += z.y + REPLY_GAP
	return out


## La taille d'une bulle de réponse pour ce texte (et son coût, à droite).
static func reply_size(text: String, cost: String) -> Vector2:
	var extra := REPLY_PAD.x * 2.0 + (70.0 if cost != "" else 0.0)
	var line := Fonts.typewriter().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, REPLY_W - extra, REPLY_TEXT)
	return Vector2(minf(REPLY_W, line.x + extra + 2.0), line.y + REPLY_PAD.y * 2.0)


## Le rectangle de la bulle de l'habitant (pour l'éviter), vide si elle n'est pas là.
func _talk_rect() -> Rect2:
	var tb := talk_bubble()
	return Rect2(tb.position, tb.size) if tb != null and tb.visible else Rect2()


func _draw_cards() -> void:
	var head := _player_head()
	if choices_ready():
		var sizes := []
		for i in choices.size():
			sizes.append(reply_size(str(choices[i]), str(costs[i]) if i < costs.size() else ""))
		_card_rects = reply_layout(sizes, head, _reply_side, _talk_rect(), get_viewport().get_visible_rect().size)
		_draw_replies(choices, costs, _card_rects, head, true)
	else:
		_card_rects.clear()
		if not _gone.is_empty():
			_draw_replies(_gone, _gone_costs, _gone_rects, head, false)


## Les réponses : des bulles du joueur, la pointe de la première vers sa tête. Elles arrivent en cascade ; la survolée
## s'avance et s'éclaire ; au clic, la choisie s'enfonce, rebondit, puis part vers le joueur en s'effaçant, les autres
## s'effacent tout de suite (UiMotion).
func _draw_replies(list: Array, cost_list: Array, rects: Array[Rect2], head: Vector2, arriving: bool) -> void:
	if rects.size() < list.size():
		return
	var font := Fonts.typewriter()
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(13)
	var a := 1.0
	for i in list.size():
		var r: Rect2 = rects[i]
		var right := r.get_center().x >= head.x
		var out := Vector2(1.0 if right else -1.0, 0.0)  # (vers l'extérieur, loin du joueur : vers l'habitant)
		var hov := _hover[i] if arriving and i < _hover.size() else (1.0 if i == _gone_pick else 0.0)
		var k := 1.0 + 0.03 * hov
		var offset := out * HOVER_PUSH * hov
		if arriving:
			var m := UiMotion.enter_at(_cards_time - i * CARD_STAGGER, Vector2(-10.0 * out.x, 6))
			a = float(m["alpha"])
			k *= float(m["scale"])
			offset += m["offset"] as Vector2
		elif i == _gone_pick:  # la choisie : elle s'enfonce, rebondit, puis part vers le joueur
			var t := _gone_time
			if t < PRESS_IN:
				k *= lerpf(1.0, 0.93, t / PRESS_IN)
			elif t < PRESS_IN + PRESS_OUT:
				k *= lerpf(0.93, 1.05, UiMotion.ease_out_back((t - PRESS_IN) / PRESS_OUT))
			else:
				var e := UiMotion.ease_in(clampf((t - PRESS_IN - PRESS_OUT) / PICK_LEAVE, 0.0, 1.0))
				k *= lerpf(1.05, 0.8, e)
				a = 1.0 - e
				offset += (head - r.get_center()) * 0.35 * e
		else:
			var m := UiMotion.leave_at(_gone_time, Vector2(0, 8))
			a = float(m["alpha"])
			k *= float(m["scale"])
			offset += m["offset"] as Vector2
		if a <= 0.0:
			continue
		_cards.draw_set_transform(r.get_center() * (1.0 - k) + offset, 0.0, Vector2(k, k))
		var fill := Color(CARD.lerp(CARD_HOVER, hov), a)
		box.bg_color = Color(0, 0, 0, (0.25 + 0.15 * hov) * a)
		_cards.draw_style_box(box, Rect2(r.position + Vector2(3, 4 + 2.0 * hov), r.size))
		box.bg_color = fill
		box.border_color = Color(INK, a * hov)
		box.set_border_width_all(2)
		_cards.draw_style_box(box, r)
		box.set_border_width_all(0)
		if i == 0:  # la pointe de la première bulle, vers la tête du joueur
			var edge := r.position.x if right else r.end.x
			var ty := clampf(head.y, r.position.y + 10.0, r.end.y - 10.0)
			_cards.draw_colored_polygon(PackedVector2Array([Vector2(edge, ty - 8), Vector2(edge, ty + 8),
				Vector2(edge - 14.0 * out.x, ty + 2)]), fill)
		var cost := str(cost_list[i]) if i < cost_list.size() else ""
		_cards.draw_multiline_string(font, r.position + Vector2(REPLY_PAD.x, REPLY_PAD.y + REPLY_TEXT), str(list[i]),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - REPLY_PAD.x * 2.0 - (70.0 if cost != "" else 0.0), REPLY_TEXT, -1,
			Color(INK, a))
		if cost != "":
			_cards.draw_string(Fonts.mono_bold(), r.position + Vector2(r.size.x - 12, 26), cost, HORIZONTAL_ALIGNMENT_RIGHT,
				-1, 14, Color(Palette.RED if cost.begins_with("-") else Color("3f8a4f"), a))
	_cards.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if arriving and not rects.is_empty():
		var hint := "[↑↓] choisir  ·  [E] ou clic : répondre  ·  [Échap] partir"
		var last: Rect2 = rects[list.size() - 1]
		var hw := Fonts.mono().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var right := last.get_center().x >= head.x  # (alignée sur le bord de la pile, loin du joueur)
		var screen := get_viewport().get_visible_rect().size
		var at := Vector2(clampf(last.position.x if right else last.end.x - hw, MARGIN, screen.x - hw - MARGIN),
			last.end.y + 20)
		_cards.draw_string_outline(Fonts.mono(), at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(0, 0, 0, 0.7 * a))
		_cards.draw_string(Fonts.mono(), at, hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Color.WHITE, a))
