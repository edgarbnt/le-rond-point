class_name TitleCard
extends Control
## Les cartons des cinématiques (ticket #262, docs/systemes/08-mise-en-scene.md ; référence : les cartons de GTA VI),
## en lettrage condensé (Barlow, scripts/core/fonts.gd) :
##   « lieu »     en bas à gauche, sur l'image : le lieu en grand, la date dessous, un filet jaune qui s'allonge ;
##   « titre »    le logo giratoire et « LE ROND-POINT » (sur le voile couleur papier du lecteur) ;
##   « ellipse »  sur le noir : « Six semaines plus tard… » dont les lettres se resserrent, une phrase, puis le nom des
##                joueurs comme un générique, un par un.
## Le fond (noir, papier) est le voile du lecteur ; le carton ne dessine que ses textes. Le lecteur pilote son temps
## (`set_time`) : une capture au même instant donne toujours la même image.

const LIEU_SIZE := 54
const LIEU_SUB_SIZE := 19
const ELLIPSE_SIZE := 66
const ELLIPSE_SUB_SIZE := 21
const NAME_SIZE := 34
const ROLE_SIZE := 15
const PAPER := Color("fbf8f0")
const YELLOW := Color("f2c230")
const OUT_TIME := 0.6  ## un carton s'efface en douceur (plus lent qu'un élément d'interface)
const CREDIT_GAP := 0.32  ## d'un nom au suivant (générique)
const CREDIT_COLUMN := 250.0

var style := ""  ## "" : rien
var text := ""
var subtitle := ""
var credits: Array = []  ## [{name, role}]
var duration := 0.0
var elapsed := 0.0
var _sign: RoundaboutSign


func _init() -> void:
	name = "Carton"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign = RoundaboutSign.new(150.0)
	_sign.visible = false
	add_child(_sign)
	UiAudit.set_shapes(self, func() -> Array: return _shapes() if style != "" and _alpha_out() > 0.0 else [])


func show_card(card_style: String, card_text: String, card_subtitle: String, card_credits: Array, seconds: float) -> void:
	style = card_style
	text = card_text
	subtitle = card_subtitle
	credits = card_credits
	duration = seconds
	elapsed = 0.0
	_sign.visible = style == "titre"
	_sign.spin_speed = 0.6
	queue_redraw()


func hide_card() -> void:
	style = ""
	_sign.visible = false
	queue_redraw()


func set_time(t: float) -> void:
	elapsed = t
	if t >= duration:
		hide_card()
	queue_redraw()


## L'effacement de fin (1 → 0 pendant les OUT_TIME dernières secondes).
func _alpha_out() -> float:
	return 1.0 - UiMotion.ease_in(clampf((elapsed - (duration - OUT_TIME)) / OUT_TIME, 0.0, 1.0))


## Une entrée qui commence à l'instant `at` (alpha, décalage, échelle), plus lente que celle d'un bouton.
func _enter(at: float, length := 0.5, slide := Vector2(0, 14)) -> Dictionary:
	var k := clampf((elapsed - at) / length, 0.0, 1.0)
	var e := UiMotion.ease_out(k)
	return {"alpha": e * _alpha_out(), "offset": slide * (1.0 - e), "k": k}


# ---------------------------------------------------------------- mise en page

func _lieu_origin() -> Vector2:
	return Vector2(64.0, size.y - CinemaBars.full_height(size.y) - 40.0)


func _shapes() -> Array:
	match style:
		"lieu":
			var o := _lieu_origin()
			var w := maxf(_width(text.to_upper(), Fonts.title(), LIEU_SIZE), _width(subtitle, Fonts.heading(), LIEU_SUB_SIZE))
			return [Rect2(o.x, o.y - LIEU_SIZE - LIEU_SUB_SIZE - 14.0, w, LIEU_SIZE + LIEU_SUB_SIZE + 22.0)]
		"titre":
			var r := _title_rect()
			return [r]
		"ellipse":
			var out := []
			var w := _width(text, Fonts.title(), ELLIPSE_SIZE)
			out.append(Rect2((size.x - w) / 2.0, _ellipse_y() - ELLIPSE_SIZE * 0.85, w, ELLIPSE_SIZE + ELLIPSE_SUB_SIZE + 40.0))
			if not credits.is_empty():
				var cw := credits.size() * _column()
				out.append(Rect2((size.x - cw) / 2.0, _credits_y() - NAME_SIZE, cw, NAME_SIZE + ROLE_SIZE + 14.0))
			return out
	return []


func _title_rect() -> Rect2:
	var w := 150.0 + 28.0 + _width("ROND-", Fonts.title(), 64)
	return Rect2((size.x - w) / 2.0, size.y / 2.0 - 90.0, w, 180.0)


## La largeur d'une colonne du générique : assez pour le plus long nom ou rôle.
func _column() -> float:
	var w := CREDIT_COLUMN
	for c: Dictionary in credits:
		w = maxf(w, _width(str(c.get("name", "")).to_upper(), Fonts.title(), NAME_SIZE) + 40.0)
		w = maxf(w, _width(str(c.get("role", "")).to_upper(), Fonts.heading(), ROLE_SIZE) + 40.0)
	return minf(w, size.x / maxf(credits.size(), 1.0))


func _ellipse_y() -> float:
	return size.y * 0.40


func _credits_y() -> float:
	return size.y * 0.66


static func _width(s: String, font: Font, font_size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


# ---------------------------------------------------------------- dessin

func _draw() -> void:
	match style:
		"lieu":
			_draw_lieu()
		"titre":
			_draw_title()
		"ellipse":
			_draw_ellipse()


func _draw_lieu() -> void:
	var o := _lieu_origin()
	var rule := _enter(0.0, 0.6)
	var w := maxf(_width(text.to_upper(), Fonts.title(), LIEU_SIZE), _width(subtitle, Fonts.heading(), LIEU_SUB_SIZE))
	var y_rule := o.y - LIEU_SUB_SIZE - 10.0
	draw_rect(Rect2(o.x, y_rule, w * float(rule["k"]) * _alpha_out(), 3.0), Color(YELLOW, float(rule["alpha"])))
	var big := _enter(0.15, 0.55, Vector2(-26, 0))
	var shadow := Vector2(2, 2)
	var pos := Vector2(o.x, y_rule - 10.0) + (big["offset"] as Vector2)
	draw_string(Fonts.title(), pos + shadow, text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, LIEU_SIZE, Color(0, 0, 0, 0.45 * float(big["alpha"])))
	draw_string(Fonts.title(), pos, text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, LIEU_SIZE, Color(PAPER, float(big["alpha"])))
	var small := _enter(0.5, 0.55, Vector2(-18, 0))
	var sp := Vector2(o.x, o.y) + (small["offset"] as Vector2)
	draw_string(Fonts.heading(), sp + shadow, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, LIEU_SUB_SIZE, Color(0, 0, 0, 0.45 * float(small["alpha"])))
	draw_string(Fonts.heading(), sp, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, LIEU_SUB_SIZE, Color(PAPER, 0.92 * float(small["alpha"])))


func _draw_title() -> void:
	var r := _title_rect()
	var pop := clampf(elapsed / 0.45, 0.0, 1.0)
	var s := UiMotion.ease_out_back(pop, 1.6)
	_sign.size = Vector2(150, 150)
	_sign.pivot_offset = _sign.size / 2.0
	_sign.position = Vector2(r.position.x, r.get_center().y - 75.0)
	_sign.scale = Vector2.ONE * lerpf(0.55, 1.0, s)
	_sign.modulate.a = UiMotion.ease_out(minf(pop * 1.6, 1.0)) * _alpha_out()
	var words := _enter(0.25, 0.5, Vector2(30, 0))
	var x := r.position.x + 178.0 + (words["offset"] as Vector2).x
	var y := r.get_center().y - 52.0
	for line: String in ["LE", "ROND-", "POINT"]:
		draw_string(Fonts.title(), Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(Palette.INK, float(words["alpha"])))
		y += 50.0


func _draw_ellipse() -> void:
	# « Six semaines plus tard… » : les lettres arrivent espacées et se resserrent
	var head := _enter(0.0, 1.1, Vector2(0, 0))
	var k := float(head["k"])
	var spacing := lerpf(14.0, 1.5, UiMotion.ease_out(k))
	var font := Fonts.title()
	var total := 0.0
	for c in text:
		total += font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, ELLIPSE_SIZE).x + spacing
	total -= spacing
	var x := (size.x - total) / 2.0
	var y := _ellipse_y()
	for c in text:
		draw_string(font, Vector2(x, y), c, HORIZONTAL_ALIGNMENT_LEFT, -1, ELLIPSE_SIZE, Color(PAPER, float(head["alpha"])))
		x += font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, ELLIPSE_SIZE).x + spacing
	# le filet, puis la phrase
	var rule := _enter(1.0, 0.6)
	var rw := 120.0 * float(rule["k"])
	draw_rect(Rect2(size.x / 2.0 - rw / 2.0, y + 18.0, rw, 2.0), Color(YELLOW, float(rule["alpha"])))
	var sub := _enter(1.3, 0.6)
	var sw := _width(subtitle, Fonts.text(), ELLIPSE_SUB_SIZE)
	draw_string(Fonts.text(), Vector2((size.x - sw) / 2.0, y + 52.0) + (sub["offset"] as Vector2), subtitle,
		HORIZONTAL_ALIGNMENT_LEFT, -1, ELLIPSE_SUB_SIZE, Color(PAPER, 0.85 * float(sub["alpha"])))
	# le générique : un nom après l'autre
	var col := _column()
	var cx := (size.x - credits.size() * col) / 2.0 + col / 2.0
	var cy := _credits_y()
	for i in credits.size():
		var c: Dictionary = credits[i]
		var m := _enter(2.3 + i * CREDIT_GAP, 0.45)
		var off: Vector2 = m["offset"]
		var a := float(m["alpha"])
		var n := str(c.get("name", "")).to_upper()
		var nw := _width(n, font, NAME_SIZE)
		draw_string(font, Vector2(cx - nw / 2.0, cy) + off, n, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, Color(YELLOW, a))
		var role := str(c.get("role", "")).to_upper()
		var rw2 := _width(role, Fonts.heading(), ROLE_SIZE)
		draw_string(Fonts.heading(), Vector2(cx - rw2 / 2.0, cy + ROLE_SIZE + 8.0) + off, role, HORIZONTAL_ALIGNMENT_LEFT, -1,
			ROLE_SIZE, Color(PAPER, 0.75 * a))
		cx += col
