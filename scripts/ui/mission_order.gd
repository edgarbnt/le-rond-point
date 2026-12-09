class_name MissionOrder
extends Control
## L'ordre de mission (ticket #334, docs/systemes/03-interface.md, « Version 2 ») : le papier que le joueur garde en
## poche. Touche « mission » maintenue (A en AZERTY) : la feuille monte devant la caméra, lisible d'un coup d'œil ;
## relâchée, elle redescend. On peut marcher pendant ce temps.
##
## Ce qu'elle porte : en tête la mairie, le nom du joueur et ses rôles, la date et l'heure ; la mission du jour (les
## objectifs de l'étape, rayés d'un coup de tampon quand c'est fait) ; ses moments (une ligne étoilée par rôle, «
## facultatif ») ; au dos, son défi secret. Le contenu se calcule à part (`content`, pur) : les tests le lisent.
##
##   order.held = Input.is_action_pressed("mission")   (Interface s'en charge)

const WIDTH := 470.0
const PAD := Vector2(30, 26)
const PAPER := Color("f3ead6")
const PAPER_EDGE := Color("e2d5b8")
const INK := Color("2b2a26")
const BLUE_INK := Color("1d4fa0")
const STAMP := Color("b9412c")
const STAR := Color("e07a2c")
const PINK := Color("b8476a")
const VEIL := Color(0.08, 0.07, 0.06, 0.32)
const TILT := -1.4  ## degrés : la feuille est tenue un peu de travers
const LINE_SIZE := 17
const NOTE_SIZE := 21
const STAMP_TIME := 0.35  ## le coup de tampon sur une ligne faite
const RISE := 26.0  ## pixels : la feuille monte en arrivant
const HEARD_SHOWN := 3  ## « On m'a dit » : les trois phrases utiles les plus récentes (le carnet les garde toutes)

var held := false  ## la touche est maintenue (et rien ne s'y oppose)
var data := {}  ## le dernier contenu (voir `content`)
var _time := 0.0
var _show := 0.0  ## 0 rangée, 1 en main
var _done_at := {}  ## texte d'une ligne -> moment où elle a été faite (pour le coup de tampon)
var _height := 420.0


func _init() -> void:
	name = "OrdreDeMission"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'elle soit rangée
	UiAudit.mark(self, UiAudit.VEIL)  # l'écran s'assombrit un peu derrière ; la feuille par-dessus
	UiAudit.set_shapes(self, func() -> Array:
		return [UiAudit.bounds(UiAudit.quad(_sheet_transform(), Rect2(Vector2.ZERO, Vector2(WIDTH, _height))))] \
			if _show > 0.05 else [])


## Le contenu de l'ordre de mission (pur) :
## - `objectives` : ceux de l'étape en cours, [{texte, fait}] (QuestEngine.objectives)
## - `moments` : les siens, [{texte, fait}]
## - `who` : {prenom, roles: [rôle…]} ; `when` : {jour, heure, guichet} ; `secret` : {texte, fait} ou {}
## - `heard` : ce qu'on m'a dit (les phrases utiles des répliques, QuestEngine.memo) ; les trois plus récentes
static func content(objectives: Array, moments: Array, who: Dictionary, when: Dictionary, secret: Dictionary,
		heard: Array = [], known: Array = []) -> Dictionary:
	var roles: Array = who.get("roles", [])
	var names := []
	for r: String in roles:
		names.append(SideQuests.ROLE_NAMES.get(r, r))
	var title := ""
	if names.size() >= 4:
		title = "toute l'équipe municipale"
	elif names.size() > 1:
		title = ", ".join(names.slice(0, names.size() - 1)) + " et " + str(names.back())
	elif names.size() == 1:
		title = str(names[0])
	var to := str(who.get("prenom", ""))
	to = (to + ", " + title) if to != "" and title != "" else (to + title)
	return {
		"a": to,
		"date": str(when.get("jour", "")),
		"heure": str(when.get("heure", "")),
		"guichet": str(when.get("guichet", "")),
		"mission": objectives.map(func(o: Dictionary) -> Dictionary: return {"texte": str(o["texte"]), "fait": bool(o["fait"])}),
		"moments": moments.map(func(o: Dictionary) -> Dictionary: return {"texte": str(o["texte"]), "fait": bool(o["fait"])}),
		"defi": secret.duplicate(),
		"sait": known.duplicate(),
		"entendu": heard.slice(maxi(heard.size() - HEARD_SHOWN, 0)).map(func(t: Variant) -> String: return str(t)),
	}


## Rien n'est écrit dessus (pas encore de mission : la touche ne fait rien).
func is_blank() -> bool:
	return (data.get("mission", []) as Array).is_empty() and (data.get("moments", []) as Array).is_empty()


## Les lignes qui viennent d'être faites gardent le moment de leur coup de tampon.
func set_content(d: Dictionary) -> void:
	for key: String in ["mission", "moments"]:
		for o: Dictionary in d.get(key, []):
			if bool(o["fait"]) and not _done_at.has(o["texte"]):
				_done_at[o["texte"]] = _time if visible else -10.0
	data = d
	queue_redraw()


func is_up() -> bool:
	return _show > 0.5


## La feuille à l'écran (repère de l'écran), pour le tuto qui la montre.
func sheet_rect() -> Rect2:
	return UiAudit.bounds(UiAudit.quad(get_global_transform() * _sheet_transform(), Rect2(Vector2.ZERO, Vector2(WIDTH, _height))))


func _process(delta: float) -> void:
	_time += delta
	var target := 1.0 if held and not is_blank() else 0.0
	if not is_equal_approx(_show, target):
		var speed := 1.0 / UiMotion.ENTER_TIME if target > _show else 1.0 / UiMotion.LEAVE_TIME
		_show = move_toward(_show, target, delta * speed)
		if target > 0.0 and not visible:
			Audio.play("papier")
		visible = _show > 0.0
	queue_redraw()


## Où est la feuille : centrée, de travers, elle monte en arrivant (et redescend en partant).
func _sheet_transform() -> Transform2D:
	var screen := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var k := UiMotion.ease_out_back(_show) if held else UiMotion.ease_out(_show)
	var at := Vector2((screen.x - WIDTH) / 2.0, (screen.y - _height) / 2.0 + (1.0 - k) * (RISE + screen.y * 0.25))
	return Transform2D(deg_to_rad(TILT) * k, at + Vector2(WIDTH, _height) / 2.0) * Transform2D(0.0, -Vector2(WIDTH, _height) / 2.0)


func _draw() -> void:
	if _show <= 0.0:
		return
	var a := clampf(_show * 1.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(VEIL, VEIL.a * _show))
	draw_set_transform_matrix(_sheet_transform())
	var h := _layout(false, a)
	if not is_equal_approx(h, _height):
		_height = h
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Dessine la feuille (ou mesure seulement sa hauteur) ; renvoie sa hauteur.
func _layout(measure: bool, a: float) -> float:
	var w := WIDTH
	if not measure:
		for i in 5:  # ombre douce, plus marquée en bas
			draw_rect(Rect2(Vector2(-i + 3, i * 0.9 + 5), Vector2(w + i * 2 - 6, _height + i)), Color(0, 0, 0, 0.05 * a))
		draw_rect(Rect2(Vector2.ZERO, Vector2(w, _height)), Color(PAPER, a))
		draw_rect(Rect2(Vector2.ZERO, Vector2(w, _height)), Color(PAPER_EDGE, a), false, 1.5)
	var x := PAD.x
	var y := PAD.y
	_text(Fonts.mono_bold(), "MAIRIE DE BOURG-LES-DOSSIERS", Vector2(x, y + 10), 12, Color(INK, 0.7 * a), measure)
	_text(Fonts.mono_bold(), str(data.get("date", "")).to_upper(), Vector2(x, y + 10), 12, Color(INK, 0.7 * a), measure, true)
	y += 40.0
	_text(Fonts.typewriter(), "ORDRE DE MISSION", Vector2(x, y), 27, Color(INK, a), measure)
	y += 26.0
	var to := str(data.get("a", ""))
	if to != "":
		_text(Fonts.typewriter(), "À l'attention de : " + to, Vector2(x, y), 15, Color(INK, a), measure)
		y += 21.0
	var when := str(data.get("heure", ""))
	if str(data.get("guichet", "")) != "":
		when += " · " + str(data["guichet"]).to_lower()
	_text(Fonts.typewriter(), when, Vector2(x, y), 15, Color(INK, 0.75 * a), measure)
	y += 16.0
	if not measure:
		draw_line(Vector2(x, y), Vector2(w - x, y), Color(INK, 0.35 * a), 1.0)
	y += 26.0
	_text(Fonts.mono_bold(), "AUJOURD'HUI", Vector2(x, y), 13, Color(INK, 0.8 * a), measure)
	y += 8.0
	for o: Dictionary in data.get("mission", []):
		y = _line(o, x, y, "□", INK, measure, a)
	var moments: Array = data.get("moments", [])
	if not moments.is_empty():
		y += 18.0
		_text(Fonts.mono_bold(), "VOS MOMENTS", Vector2(x, y), 13, Color(INK, 0.8 * a), measure)
		_text(Fonts.hand(), "facultatif, mais très apprécié", Vector2(x + 112, y + 1), 19, Color(BLUE_INK, a), measure)
		y += 8.0
		for o: Dictionary in moments:
			y = _line(o, x, y, "★", STAR, measure, a)
	var heard: Array = data.get("entendu", [])
	if not heard.is_empty():  # rien ne se perd : la phrase utile d'un dialogue passé trop vite (ticket #336)
		y += 18.0
		_text(Fonts.mono_bold(), "ON M'A DIT", Vector2(x, y), 13, Color(INK, 0.8 * a), measure)
		y += 8.0
		for t: String in heard:
			y = _line({"texte": t, "fait": false}, x, y, "»", BLUE_INK, measure, a)
	var known: Array = data.get("sait", [])
	if not known.is_empty():  # les gestes appris n'ont plus de pastille : ils restent écrits ici (ticket #364)
		y += 18.0
		_text(Fonts.mono_bold(), "CE QUE JE SAIS FAIRE", Vector2(x, y), 13, Color(INK, 0.8 * a), measure)
		y += 8.0
		for k: Dictionary in known:
			y = _line({"texte": "[%s] %s" % [k["touche"], k["texte"]], "fait": false}, x, y, "·", INK, measure, a)
	var secret: Dictionary = data.get("defi", {})
	if str(secret.get("texte", "")) != "":
		y += 22.0
		if not measure:
			var dx := x
			while dx < w - x:  # le pli : le dos de la feuille, replié
				draw_line(Vector2(dx, y), Vector2(minf(dx + 6.0, w - x), y), Color(INK, 0.3 * a), 1.0)
				dx += 11.0
		y += 22.0
		_text(Fonts.mono_bold(), "AU DOS · VOTRE DÉFI SECRET", Vector2(x, y), 12, Color(PINK, a), measure)
		y += 4.0
		var p := _para(Fonts.hand(), str(secret["texte"]), NOTE_SIZE, w - 2.0 * x)
		if not measure:
			_draw_para(p, Vector2(x, y), Color(INK, (0.55 if secret.get("fait", false) else 1.0) * a), secret.get("fait", false))
		y += p.get_size().y
	y += 34.0
	if not measure:  # le tampon de la mairie et où trouver la suite
		_stamp(Vector2(w - 92, y - 14), "MAIRIE", a)
		_text(Fonts.mono_bold(), "[TAB] LA CARTE ET LE CARNET", Vector2(x, y), 12, Color(INK, 0.55 * a), false)
	return y + PAD.y


## Une ligne de la mission : sa case, son texte ; faite, rayée d'un coup de tampon « FAIT ».
func _line(o: Dictionary, x: float, y: float, mark: String, mark_color: Color, measure: bool, a: float) -> float:
	var p := _para(Fonts.typewriter(), str(o["texte"]), LINE_SIZE, WIDTH - 2.0 * x - 30.0)
	var top := y + 8.0
	var done := bool(o["fait"])
	if not measure:
		_text(Fonts.text_bold(), mark, Vector2(x, top + 17), 18, Color(mark_color, a), false)
		_draw_para(p, Vector2(x + 26, top), Color(INK, (0.55 if done else 1.0) * a), done)
		if done:
			var t := _time - float(_done_at.get(o["texte"], -10.0))
			var k := clampf(t / STAMP_TIME, 0.0, 1.0)
			var s := lerpf(1.6, 1.0, UiMotion.ease_out(k))  # le tampon s'abat
			draw_set_transform_matrix(_sheet_transform() * Transform2D(-0.18, Vector2(s, s), 0.0, Vector2(WIDTH - x - 34, top + 12)))
			_stamp_box(Vector2(-24, -11), "FAIT", a * k)
			draw_set_transform_matrix(_sheet_transform())
	return top + p.get_size().y


func _para(font: Font, text: String, font_size: int, width: float) -> TextParagraph:
	var p := TextParagraph.new()
	p.add_string(text, font, font_size)
	p.width = width
	return p


func _draw_para(p: TextParagraph, at: Vector2, color: Color, struck: bool) -> void:
	var y := at.y
	for i in p.get_line_count():
		p.draw_line(get_canvas_item(), Vector2(at.x, y), i, color)
		var ls := p.get_line_size(i)
		if struck:
			draw_line(Vector2(at.x - 2, y + ls.y * 0.55), Vector2(at.x + ls.x + 2, y + ls.y * 0.55), color, 1.6)
		y += ls.y


func _text(font: Font, text: String, at: Vector2, font_size: int, color: Color, measure: bool, right := false) -> void:
	if measure or text == "":
		return
	var x := at.x
	if right:
		x = WIDTH - PAD.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Le tampon rond de la mairie, en bas de la feuille.
func _stamp(at: Vector2, text: String, a: float) -> void:
	draw_arc(at, 34.0, 0.0, TAU, 40, Color(STAMP, 0.75 * a), 2.5)
	draw_arc(at, 28.0, 0.0, TAU, 40, Color(STAMP, 0.6 * a), 1.2)
	var tw := Fonts.mono_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(Fonts.mono_bold(), at + Vector2(-tw / 2.0, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(STAMP, 0.8 * a))


## Le petit tampon rectangulaire « FAIT ».
func _stamp_box(at: Vector2, text: String, a: float) -> void:
	draw_rect(Rect2(at, Vector2(50, 22)), Color(STAMP, 0.85 * a), false, 2.0)
	draw_string(Fonts.mono_bold(), at + Vector2(7, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(STAMP, 0.9 * a))
