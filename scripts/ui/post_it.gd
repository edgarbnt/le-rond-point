class_name PostIt
extends Control
## Post-it du pense-bête, en haut à droite (planche de DA, section 3) : « Aujourd'hui » et 3 objectifs au plus,
## écrits à la main (Caveat). Cocher un objectif coche la case et barre le texte (animé), puis l'objectif
## laisse sa place au suivant. Les objectifs viennent de la quête en cours (`follow`, ticket #64).

const WIDTH := 256.0
const PAD := Vector2(17, 15)
const MAX_VISIBLE := 3
const STRIKE_TIME := 0.6  ## durée du trait qui barre le texte
const LINGER_TIME := 2.5  ## un objectif fait reste visible (barré) ce temps-là avant de laisser sa place
const PAPER := Color("fbe67a")
const INK := Color("2a2118")
const TITLE_SIZE := 26
const ITEM_SIZE := 22
const BOX := 18.0

const HINT_H := 20.0  ## la ligne « [Tab] la carte et le carnet », en bas du papier
var title := "Aujourd'hui"
## Chaque objectif : {"text": String, "done": bool, "done_at": float (secondes, -1 si pas fait)}
var objectives: Array[Dictionary] = []
var _time := 0.0
var _height := 120.0
var _quests: QuestEngine
var _step_seen := -2


func _init() -> void:
	name = "PostIt"
	size = Vector2(WIDTH, _height)
	# 2,5 % du bord droit, 3 % du haut
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -32.0 - WIDTH
	offset_right = -32.0
	offset_top = 22.0
	offset_bottom = 22.0 + _height
	pivot_offset = Vector2(WIDTH / 2.0, 0)
	rotation = deg_to_rad(1.8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Objectifs visibles : dans l'ordre, ceux qui ne sont pas faits, plus ceux faits il y a moins de LINGER_TIME
## (pour voir la case se cocher), et au plus MAX_VISIBLE. Renvoie leurs indices dans `items`.
static func visible_indices(items: Array[Dictionary], now: float) -> Array[int]:
	var out: Array[int] = []
	for i in items.size():
		var it := items[i]
		if not it["done"] or now - float(it["done_at"]) < LINGER_TIME:
			out.append(i)
		if out.size() == MAX_VISIBLE:
			break
	return out


## Suit la quête en cours (ticket #64) : les objectifs de l'étape, cochés quand ils sont faits ; à l'étape suivante,
## ce qui restait est coché et les nouveaux objectifs arrivent.
func follow(quests: QuestEngine) -> void:
	_quests = quests
	_step_seen = -2


func _sync_quest() -> void:
	if _quests == null or not is_instance_valid(_quests):
		return
	if _quests.step_index != _step_seen:
		for it in objectives:  # l'étape est finie : tout ce qui restait est fait
			if not it["done"]:
				it["done"] = true
				it["done_at"] = _time
		_step_seen = _quests.step_index
		for o: Dictionary in _quests.objectives():
			objectives.append({"text": o["texte"], "done": false, "done_at": -1.0, "id": o["id"], "step": _step_seen,
				"added_at": _time})
		_relayout()
		UiMotion.pulse(self, 1.04)  # du nouveau sur le pense-bête : il se gonfle un instant (ticket #252)
	for o: Dictionary in _quests.objectives():
		for it in objectives:  # l'avancement (« 3/7 ») change le texte
			if it.get("id", "") == o["id"] and it.get("step", -1) == _step_seen and it["text"] != o["texte"] and not it["done"]:
				it["text"] = o["texte"]
		if not o["fait"]:
			continue
		for i in objectives.size():
			if objectives[i].get("id", "") == o["id"] and objectives[i].get("step", -1) == _step_seen and not objectives[i]["done"]:
				check(i)
	# les objectifs faits depuis longtemps sont retirés
	objectives = objectives.filter(func(it: Dictionary) -> bool:
		return not it["done"] or _time - float(it["done_at"]) < LINGER_TIME + 1.0)


## Rien à faire en ce moment (l'interface le cache, ticket #260).
func lines_empty() -> bool:
	return objectives.is_empty()


func set_objectives(texts: Array[String]) -> void:
	objectives.clear()
	for t in texts:
		objectives.append({"text": t, "done": false, "done_at": -1.0, "added_at": _time})
	_relayout()


## Coche un objectif (par son texte ou son numéro). Renvoie false s'il n'existe pas ou s'il est déjà fait.
func check(which: Variant) -> bool:
	for i in objectives.size():
		var it := objectives[i]
		if (which is int and i == which) or (which is String and it["text"] == which):
			if it["done"]:
				return false
			it["done"] = true
			it["done_at"] = _time
			Audio.play("coche")  # le trait de crayon (#281)
			Log.info("interface", "Objectif fait : " + str(it["text"]))
			return true
	Log.warn("interface", "Objectif inconnu : %s" % [which])
	return false


## Coche le premier objectif pas encore fait (débogage, touche F7).
func check_next() -> void:
	for i in objectives.size():
		if not objectives[i]["done"]:
			check(i)
			return


## Avancée du trait qui barre l'objectif `i` : 0 (pas commencé) à 1 (barré).
func strike_progress(i: int) -> float:
	var it := objectives[i]
	if not it["done"]:
		return 0.0
	return clampf((_time - float(it["done_at"])) / STRIKE_TIME, 0.0, 1.0)


## Pour les tests : fait avancer le temps du post-it.
func advance(seconds: float) -> void:
	_time += seconds
	_relayout()


func _process(delta: float) -> void:
	_time += delta
	_sync_quest()
	_relayout(delta)


func _paragraph(text: String) -> TextParagraph:
	var p := TextParagraph.new()
	p.add_string(text, Fonts.hand(), ITEM_SIZE)
	p.width = WIDTH - PAD.x * 2.0 - BOX - 10.0
	return p


## La hauteur suit les objectifs ; en jeu (`delta` > 0), elle y va en glissant au lieu de sauter (ticket #252).
func _relayout(delta := 0.0) -> void:
	var h := PAD.y + 34.0
	for i in visible_indices(objectives, _time):
		h += maxf(_paragraph(objectives[i]["text"]).get_size().y, BOX) + 6.0
	h += PAD.y + HINT_H
	if not is_equal_approx(h, _height):
		_height = h if delta <= 0.0 or absf(h - _height) < 0.5 else lerpf(_height, h, 1.0 - exp(-14.0 * delta))
		offset_bottom = offset_top + _height
		size.y = _height
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(WIDTH, _height))
	for i in 5:  # ombre portée douce, plus marquée en bas (le papier se décolle)
		draw_rect(Rect2(r.position + Vector2(-i + 2, i * 0.8 + 3), r.size + Vector2(i * 2 - 4, i)), Color(0, 0, 0, 0.045))
	draw_rect(r, PAPER)
	draw_rect(Rect2(0, 0, WIDTH, 22), Color(1, 1, 1, 0.12))  # bande collante
	draw_string(Fonts.hand(), Vector2(PAD.x, PAD.y + 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, INK)
	# où trouver la suite : le carnet et sa carte (retour de l'auteur, 03/12 : on ne savait pas comment l'ouvrir)
	draw_string(Fonts.mono_bold(), Vector2(PAD.x, _height - PAD.y + 2.0), "[TAB] LA CARTE ET LE CARNET",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, 0.55))
	var y := PAD.y + 34.0
	for i in visible_indices(objectives, _time):
		var it := objectives[i]
		var para := _paragraph(it["text"])
		var fade := 1.0
		var arrive: Dictionary = UiMotion.enter_at(_time - float(it.get("added_at", -10.0)), Vector2(-18, 0))
		if it["done"]:  # l'objectif fait pâlit puis s'efface
			fade = clampf((LINGER_TIME - (_time - float(it["done_at"]))) / 0.5, 0.0, 1.0)
		else:  # un objectif qui arrive glisse en place en fondu (ticket #252)
			fade = float(arrive["alpha"])
		var slide: Vector2 = arrive["offset"]
		if y + maxf(para.get_size().y, BOX) > _height - PAD.y - HINT_H + 4.0:
			break  # (le papier grandit encore : la ligne attend sa place)
		var ink := Color(INK, (0.6 if it["done"] else 1.0) * fade)
		var box := Rect2(PAD.x + slide.x, y + 5.0, BOX, BOX)
		draw_rect(box, Color(INK, fade), false, 2.0)
		var k := strike_progress(i)
		if k > 0.0:  # coche dessinée en deux traits
			var a := box.position + Vector2(3, 9)
			var b := box.position + Vector2(7.5, 14)
			var c := box.position + Vector2(15.5, 3)
			draw_line(a, a.lerp(b, minf(k * 2.0, 1.0)), Color(INK, fade), 2.5)
			if k > 0.5:
				draw_line(b, b.lerp(c, (k - 0.5) * 2.0), Color(INK, fade), 2.5)
		var tx := PAD.x + BOX + 10.0 + slide.x
		var ly := y
		for line in para.get_line_count():
			para.draw_line(get_canvas_item(), Vector2(tx, ly), line, ink)
			var lsize := para.get_line_size(line)
			if k > 0.0:  # le trait avance ligne après ligne
				var lines := float(para.get_line_count())
				var part := clampf(k * lines - line, 0.0, 1.0)
				var sy := ly + lsize.y * 0.55
				draw_line(Vector2(tx - 2, sy), Vector2(tx - 2 + (lsize.x + 4) * part, sy), ink, 2.0)
			ly += lsize.y
		y += maxf(para.get_size().y, BOX) + 6.0
