class_name ObjectiveStrip
extends Control
## La ligne d'objectif (docs/systemes/17-clarte.md, partie 1, ticket #363) : en haut à gauche, sur une bande de papier,
## l'étape en cours de la mission et ce qu'il reste à faire, avec les compteurs, tant que l'étape dure. Une fois la
## carte d'étape fermée, on ne se demande plus jamais quoi faire.
##
##   FAIRE CONNAÎTRE LE PROJET
##   ▸ Glisser le projet dans les boîtes aux lettres   1/3
##   ▸ Donner le projet en main propre                  0/2
##
## Un compteur qui avance rebondit (avec un petit son) ; un objectif fait est rayé et coché. L'étape finie : la bande
## se tamponne « FAIT » et s'en va ; la suivante revient une fois sa carte d'étape lue. Elle se range pendant une
## conversation, une cinématique, la feuille ou le carnet ouverts (Interface.wants « objectif »). Remplace la ligne du
## moment (MissionNote) et ses rappels.
##
##   ObjectiveStrip.lines(etape, avancement, faits)   ce qu'elle affiche (pur : les tests le lisent)

const LEFT := 22.0
const TOP := 22.0
const MAX_WIDTH := 430.0
const MIN_WIDTH := 260.0
const PAD := Vector2(16, 12)
const PAPER := Color("f3ead6")
const PAPER_EDGE := Color("dccdac")
const INK := Color("2b2a26")
const MUTED := Color("6d5f4d")
const BLUE_INK := Color("1d4fa0")
const STAMP := Color("b9412c")
const DONE := Color("3f8a4f")
const LINE_SIZE := 16
const TITLE_SIZE := 12
const BUMP := 0.35  ## (s) le rebond d'un compteur qui avance
const STRIKE := 0.3  ## (s) le trait qui raye un objectif fait
const FINISH := 1.2  ## (s) l'étape finie : le tampon « FAIT », puis elle s'en va
const ENTER := 0.25
const LEAVE := 0.2

var wanted := false  ## Interface : elle a sa place maintenant
var title := ""
const GROUP := "ligne_objectif"  ## (les notifications se placent à côté, jamais dessus)
var rows: Array = []  ## [{texte, compte, fait}]
var _step_key := ""  ## l'étape affichée (« quête:étape »)
var _bumps := {}  ## ligne -> secondes depuis le dernier rebond
var _strikes := {}  ## ligne -> secondes depuis qu'elle est faite
var _finish_t := -1.0  ## depuis le tampon « FAIT » (-1 : pas finie)
var _show := 0.0  ## 0 : rangée, 1 : là (fondu et glissement)
var _here := false  ## elle veut être là (même si elle attend encore que la place se libère)
var _paras := {}  ## texte -> TextParagraph (mis en cache)


func _init() -> void:
	name = "LigneObjectif"
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(LEFT, TOP)
	visible = false


## Ce qu'affiche la bande pour une étape (pur) : [{texte, compte, fait}].
static func lines(step: Dictionary, progress: Dictionary, done: Array) -> Array:
	var out := []
	for o: Dictionary in step.get("objectifs", []):
		out.append({"id": str(o["id"]), "texte": str(o["texte"]), "compte": StepCard.count_text(o, progress),
			"fait": done.has(o["id"])})
	return out


## La quête principale : son étape, ses objectifs ; la bande suit (rebonds, traits, tampon de fin).
func _read() -> void:
	var quests := QuestEngine.current()
	if quests == null or quests.quest.is_empty():
		return
	var key := "%s:%d" % [quests.quest_id, quests.step_index]
	if key != _step_key:
		if _step_key != "" and _finish_t < 0.0 and _show > 0.0:
			_finish_t = 0.0  # l'étape d'avant est finie : le tampon, puis la bande s'en va (la suivante après sa carte)
			Audio.play("tamponner")
		if _finish_t >= 0.0 and _finish_t < FINISH:
			return  # (on garde l'ancienne le temps du tampon)
		_step_key = key
		_finish_t = -1.0
		_bumps = {}
		_strikes = {}
		rows = []
		title = ""
		if quests.is_finished():
			return
		title = str(quests.current_step().get("titre", "")).to_upper()
		rows = lines(quests.current_step(), quests.progress, quests.done)
		_resize()
		return
	if quests.is_finished():
		return
	var fresh := lines(quests.current_step(), quests.progress, quests.done)
	for i in mini(fresh.size(), rows.size()):
		var was: Dictionary = rows[i]
		var now: Dictionary = fresh[i]
		if str(now["compte"]) != str(was["compte"]) and _ahead(str(now["compte"]), str(was["compte"])):
			_bumps[i] = 0.0
			Audio.play("coche")
		if bool(now["fait"]) and not bool(was["fait"]):
			_strikes[i] = 0.0
	if str(fresh) != str(rows):
		rows = fresh
		_resize()


## Le compteur a-t-il avancé ? (« 2/3 » après « 1/3 » ; un texte qui change sans nombre compte aussi.)
static func _ahead(now: String, before: String) -> bool:
	var a := now.get_slice("/", 0).strip_edges()
	var b := before.get_slice("/", 0).strip_edges()
	return not (a.is_valid_int() and b.is_valid_int()) or int(a) > int(b)


func _process(delta: float) -> void:
	_read()
	for k: int in _bumps.keys():
		_bumps[k] = float(_bumps[k]) + delta
	for k: int in _strikes.keys():
		_strikes[k] = float(_strikes[k]) + delta
	if _finish_t >= 0.0:
		_finish_t += delta
	var here := (wanted or (_finish_t >= 0.0 and _finish_t < FINISH)) and not rows.is_empty()
	if _finish_t >= FINISH * 0.75:
		here = false  # le tampon tombé, elle s'en va
	_here = here
	if here and _show <= 0.0 and not may_enter(reserved_right(), _note_rect()):
		here = false  # une notification occupe encore sa place : elle attend qu'elle ait glissé de côté
	_show = move_toward(_show, 1.0 if here else 0.0, delta / (ENTER if here else LEAVE))
	visible = _show > 0.0
	var k := UiMotion.ease_out(_show)
	modulate.a = k
	position = Vector2(LEFT - (1.0 - k) * 14.0, TOP)
	if visible:
		queue_redraw()


## Le bord droit de la place qu'elle prend ou va prendre, à sa position finale (0 : elle ne veut pas être là).
## Les notifications s'écartent de ce bord-là, avant même qu'elle commence d'entrer.
func reserved_right() -> float:
	return LEFT + size.x if (_here or _show > 0.0) and not rows.is_empty() else 0.0


## Peut-elle commencer d'entrer ? Pas tant qu'une notification passe sur sa place (pur ; rect vide : aucune).
static func may_enter(right: float, note: Rect2) -> bool:
	return note.size.x <= 0.0 or note.position.x >= right + Notifications.SIDE_GAP - 0.5


func _note_rect() -> Rect2:
	var n := get_tree().get_first_node_in_group("notifications") as Notifications if is_inside_tree() else null
	return n.screen_rect() if n != null and n.showing() else Rect2()


func _para(text: String, font: Font, font_size: int, width: float) -> TextParagraph:
	var key := "%s|%d|%d" % [text, font_size, int(width)]
	if not _paras.has(key):
		var p := TextParagraph.new()
		p.width = width
		p.add_string(text, font, font_size)
		_paras[key] = p
		if _paras.size() > 64:
			_paras.clear()
			_paras[key] = p
	return _paras[key]


## La taille de la bande (selon ses lignes) : la plus longue ligne, entre MIN_WIDTH et MAX_WIDTH.
func _resize() -> void:
	var widest := Fonts.mono_bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	for r: Dictionary in rows:
		var w := Fonts.typewriter().get_string_size(str(r["texte"]), HORIZONTAL_ALIGNMENT_LEFT, -1, LINE_SIZE).x
		w += 22.0 + _count_width(str(r["compte"])) + 14.0
		widest = maxf(widest, w)
	var width := clampf(widest + 2.0 * PAD.x, MIN_WIDTH, MAX_WIDTH)
	var h := PAD.y + TITLE_SIZE + 10.0
	for r: Dictionary in rows:
		h += _para(str(r["texte"]), Fonts.typewriter(), LINE_SIZE, _text_width(width, str(r["compte"]))).get_size().y + 4.0
	size = Vector2(width, h + PAD.y - 2.0)


func _count_width(count: String) -> float:
	return Fonts.mono_bold().get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x if count != "" else 0.0


func _text_width(width: float, count: String) -> float:
	return width - 2.0 * PAD.x - 22.0 - (_count_width(count) + 12.0 if count != "" else 0.0)


func _draw() -> void:
	if rows.is_empty():
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.18))  # l'ombre
	draw_rect(r, PAPER)
	draw_rect(r, PAPER_EDGE, false, 1.5)
	draw_rect(Rect2(Vector2.ZERO, Vector2(5, size.y)), STAMP)  # le liseré de la mission, à gauche
	var x := PAD.x
	var y := PAD.y
	draw_string(Fonts.mono_bold(), Vector2(x, y + TITLE_SIZE), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 2.0 * PAD.x,
		TITLE_SIZE, Color(MUTED))
	y += TITLE_SIZE + 10.0
	for i in rows.size():
		var row: Dictionary = rows[i]
		var done := bool(row["fait"])
		var count := str(row["compte"])
		var p := _para(str(row["texte"]), Fonts.typewriter(), LINE_SIZE, _text_width(size.x, count))
		var ink := Color(INK, 0.5) if done else INK
		draw_string(Fonts.text_bold(), Vector2(x, y + LINE_SIZE), "✓" if done else "▸", HORIZONTAL_ALIGNMENT_LEFT, -1,
			LINE_SIZE, DONE if done else STAMP)
		p.draw(get_canvas_item(), Vector2(x + 22.0, y), ink)
		if done:  # le trait qui raye, tiré de gauche à droite
			var k := clampf(float(_strikes.get(i, STRIKE)) / STRIKE, 0.0, 1.0)
			var mid := y + p.get_line_size(0).y * 0.55
			draw_line(Vector2(x + 20.0, mid), Vector2(x + 22.0 + p.get_size().x * k, mid), Color(INK, 0.7), 2.0)
		if count != "":
			var bump := float(_bumps.get(i, BUMP))
			var s := 1.0 + 0.45 * sin(PI * UiMotion.ease_out(clampf(bump / BUMP, 0.0, 1.0)))
			var cw := _count_width(count)
			var at := Vector2(size.x - PAD.x - cw, y + LINE_SIZE)
			draw_set_transform(at + Vector2(cw / 2.0, -6.0), 0.0, Vector2.ONE * s)
			draw_string(Fonts.mono_bold(), Vector2(-cw / 2.0, 6.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
				Color(DONE if done else BLUE_INK))
			draw_set_transform(Vector2.ZERO)
		y += p.get_size().y + 4.0
	if _finish_t >= 0.0:  # le tampon « FAIT », en travers de la bande
		var k := clampf(_finish_t / 0.18, 0.0, 1.0)
		var s := lerpf(1.7, 1.0, UiMotion.ease_out(k))
		draw_set_transform(size / 2.0 + Vector2(40, 0), deg_to_rad(-9.0), Vector2.ONE * s)
		var w := Fonts.mono_bold().get_string_size("FAIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_rect(Rect2(Vector2(-w / 2.0 - 12.0, -24.0), Vector2(w + 24.0, 36.0)), Color(DONE, 0.9 * k), false, 3.0)
		draw_string(Fonts.mono_bold(), Vector2(-w / 2.0, 5.0), "FAIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(DONE, 0.9 * k))
		draw_set_transform(Vector2.ZERO)
