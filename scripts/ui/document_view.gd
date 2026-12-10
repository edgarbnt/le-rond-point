class_name DocumentView
extends Control
## Vue rapprochée d'un document (ticket #59) : « couleur + pictogramme de loin ; vrai formulaire avec ses cases de près »
## (docs/direction-artistique.md). Référence : planche de DA, section 4 (extrait du registre des délibérations).
## Une feuille posée sur l'écran, sans arrêter le jeu : en-tête de la commune, titre tapé à la machine, champs remplis à
## l'encre bleue, cadres signature / tampon / transmission en bas. Une case manquante est hachurée en rouge.
## Dessinée par le code, cotes pour 1280 × 720 (l'interface est mise à l'échelle).

const SIZE := Vector2(470, 610)
const PAD := 30.0
const PAPER := Color("fbf8f0")
const INK := Color("2a2118")
const BLUE := Color("2d55a5")
const RED := Color("c8372d")
const RULE := Color("d6cdbd")
const RAISE := 24.0  ## (ticket #253) remontée : la feuille laisse la place de l'étiquette d'action en bas
const BOTTOM_KINDS := ["signature", "tampon", "mention", "agrafe"]  ## cases dessinées en cadres, en bas de la feuille

var document: Prop
var game := {}  ## mini-jeu en cours (ticket #60), dessiné par-dessus la feuille
var _last_boxes := {}
var _field_rects := {}  ## case -> rectangle de sa valeur (dernier dessin)
var _bottom_rects := {}  ## case -> cadre du bas (dernier dessin)
var _bottom_span := Vector2(PAD, SIZE.x - PAD)  ## bord gauche et droit des cadres du bas


func _init() -> void:
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'elle soit rangée
	name = "VueDocument"
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -SIZE.x / 2.0
	offset_right = SIZE.x / 2.0
	offset_top = -SIZE.y / 2.0 - RAISE
	offset_bottom = SIZE.y / 2.0 - RAISE
	size = SIZE
	pivot_offset = SIZE / 2.0
	rotation = deg_to_rad(-1.2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	visibility_changed.connect(func() -> void:
		if not visible:  # rangée pour de bon (après sa sortie) : on oublie la feuille
			document = null)


## La feuille arrive comme toute l'interface (UiMotion, ticket #252) : elle monte un peu et se pose.
func show_document(doc: Prop) -> void:
	if doc == null:
		hide_document()
		return
	var arriving := not is_shown()
	document = doc
	_last_boxes = doc.boxes.duplicate(true)
	if arriving:
		UiMotion.enter(self, Vector2(0, 26))
	queue_redraw()


## Elle se range : elle s'efface en glissant vers le bas, puis se cache (elle compte comme rangée tout de suite).
func hide_document() -> void:
	game = {}
	UiMotion.leave(self, false, Vector2(0, 22))


## Une feuille est-elle ouverte ? (une feuille qui se range ne l'est plus)
func is_shown() -> bool:
	return visible and document != null and not UiMotion.is_leaving(self)


func set_game(g: Dictionary) -> void:
	game = g
	queue_redraw()


## Où est un cadre du bas, de 0 (bord gauche des cadres) à 1 (bord droit) : pour le curseur du tampon.
func box_range(box: String) -> Vector2:
	if not _bottom_rects.has(box):
		return Vector2(0, 1)
	var r: Rect2 = _bottom_rects[box]
	var w := _bottom_span.y - _bottom_span.x
	return Vector2((r.position.x - _bottom_span.x) / w, (r.end.x - _bottom_span.x) / w)


func _process(_delta: float) -> void:
	if visible and document != null and is_instance_valid(document) and document.boxes != _last_boxes:
		_last_boxes = document.boxes.duplicate(true)  # une case vient d'être remplie : on redessine
		queue_redraw()


## Comment dessiner une case selon son état (pur, testé) : « hachure » (vide), « faux », « travers » ou « ok ».
static func box_style(state: String) -> String:
	match state:
		"ok", "travers", "faux":
			return state
	return "hachure"


## Numéro du document (comme « N° 2026-014 »), stable pour un même objet.
static func number_for(id: String) -> String:
	return "N° 2026-%03d" % (absi(id.hash()) % 900 + 10)


func _draw() -> void:
	if document == null or not is_instance_valid(document):
		return
	var t := Documents.get_type(document.doc_type)
	# feuille et ombre
	draw_rect(Rect2(Vector2(6, 8), SIZE), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, SIZE), PAPER)
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE.x, 9)), PropModels.family_color(document.family))  # la chemise
	var letter: Dictionary = document.letter if not document.letter.is_empty() else t.get("lettre", {})
	if not letter.is_empty():  # une lettre de retour, ou un document qui est une lettre (accusé de réception)
		_draw_letter(letter)
		return
	var mono := Fonts.mono()
	var typer := Fonts.typewriter()
	draw_string(mono, Vector2(PAD, 42), "COMMUNE DE BOURG-LES-DOSSIERS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	draw_string(mono, Vector2(PAD, 42), number_for(document.prop_id), HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - PAD * 2, 12, INK)
	draw_line(Vector2(PAD, 52), Vector2(SIZE.x - PAD, 52), INK, 2.0)
	draw_multiline_string(typer, Vector2(PAD, 84), str(t.get("titre", "?")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER,
		SIZE.x - PAD * 2, 17, 3, INK)
	if t.has("tract"):  # un tract à lire (ticket #204) : le texte, un croquis, ce qu'on en fait
		_draw_tract(t["tract"])
		draw_string(mono, Vector2(PAD, SIZE.y - 14), "[E] ou marcher : ranger la feuille", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.5))
		return
	var y := 150.0
	var bottom: Array = []
	for c: Dictionary in t.get("cases", []):
		if BOTTOM_KINDS.has(c["type"]):
			bottom.append(c)
			continue
		_draw_field(c, y)
		y += 44.0
	if not bottom.is_empty():
		_draw_bottom_boxes(bottom, maxf(y + 10.0, SIZE.y - 190.0))
	draw_string(mono, Vector2(PAD, SIZE.y - 14), _hint(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.5))
	_draw_game()


func _box(c: Dictionary) -> Dictionary:
	return document.boxes.get(c["id"], {"etat": "vide"})


## Un champ sur une ligne : « Libellé : » à la machine, la valeur à l'encre bleue ; vide : hachuré rouge.
func _draw_field(c: Dictionary, y: float) -> void:
	var label := "%s :" % c.get("libelle", c["id"])
	var typer := Fonts.typewriter()
	draw_string(typer, Vector2(PAD, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	var x := PAD + typer.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10.0
	var area := Rect2(Vector2(x, y - 20), Vector2(SIZE.x - PAD - x, 26))
	_field_rects[c["id"]] = area
	draw_line(Vector2(PAD, y + 8), Vector2(SIZE.x - PAD, y + 8), RULE, 1.0)
	var b := _box(c)
	var style := box_style(b.get("etat", "vide"))
	if style == "hachure":
		_hatch(area)
		return
	var value := str(b.get("valeur", ""))
	if value == "":
		value = _today() if c["type"] == "date" else "…"
	draw_string(Fonts.hand(), Vector2(x, y + 2), value, HORIZONTAL_ALIGNMENT_LEFT, area.size.x, 22, BLUE)
	if style == "faux":
		_cross(area)


## Les cadres du bas : signature, tampon, transmission, agrafe.
func _draw_bottom_boxes(list: Array, top: float) -> void:
	var gap := 12.0
	var w := (SIZE.x - PAD * 2 - gap * (list.size() - 1)) / list.size()
	_bottom_span = Vector2(PAD, SIZE.x - PAD)
	var h := 120.0
	for i in list.size():
		var c: Dictionary = list[i]
		var r := Rect2(Vector2(PAD + i * (w + gap), top), Vector2(w, h))
		_bottom_rects[c["id"]] = r
		var b := _box(c)
		var style := box_style(b.get("etat", "vide"))
		if style == "hachure":
			_hatch(r, true)
		else:
			draw_rect(r, INK, false, 1.5)
		draw_multiline_string(Fonts.typewriter(), r.position + Vector2(7, 17), str(c.get("libelle", c["id"])),
			HORIZONTAL_ALIGNMENT_LEFT, w - 12, 11, 2, INK if style != "hachure" else RED)
		if style == "hachure":
			continue
		var inner := Rect2(r.position + Vector2(8, 34), r.size - Vector2(16, 42))
		var tilt := 0.25 if style == "travers" else 0.0
		match c["type"]:
			"signature":
				_signature(inner, str(b.get("valeur", "")), style == "travers")
			"tampon":
				_stamp(inner, str(b.get("valeur", "VU")), tilt)
			"mention":
				draw_string(Fonts.hand(), inner.position + Vector2(4, inner.size.y * 0.6), str(b.get("valeur", _today())),
					HORIZONTAL_ALIGNMENT_LEFT, inner.size.x, 22, BLUE)
			"agrafe":
				draw_line(inner.position + Vector2(10, 12), inner.position + Vector2(inner.size.x - 10, 12), Palette.METAL, 3.0)
		if style == "faux":
			_cross(r)


func _hint() -> String:
	match game.get("kind", ""):
		"signature":
			if not Props.may(multiplayer.get_unique_id(), "maire"):
				return "Maintenir [E] : une imitation (seul le maire signe)…"
			return "Maintenir [E] : la plume trace… relâcher au bon moment"
		"tampon":
			return "[E] : tamponner quand le curseur est sur la case"
		"champ":
			return "◀ ▶ choisir · [E] écrire"
	if Documents.get_type(document.doc_type).get("cases", []).is_empty():
		return "[E] ou marcher : ranger la feuille"  # rien à remplir (ticket #204)
	return "[E] avec le stylo ou le tampon : remplir · marcher : ranger la feuille"


## Le mini-jeu en cours, par-dessus la feuille (ticket #60).
func _draw_game() -> void:
	match game.get("kind", ""):
		"tampon":
			var box: String = game["box"]
			if _bottom_rects.has(box):
				draw_rect(_bottom_rects[box], Palette.MARKER, false, 3.0)  # la case à viser
			var k := DocGames.stamp_cursor(float(game["t"]))
			var x := lerpf(_bottom_span.x, _bottom_span.y, k)
			var top: float = (_bottom_rects.values()[0] as Rect2).position.y if not _bottom_rects.is_empty() else SIZE.y - 190.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - 9, top - 22), Vector2(x + 9, top - 22), Vector2(x, top - 6)]), BLUE)
			draw_line(Vector2(x, top - 6), Vector2(x, top + 120), Color(BLUE, 0.5), 2.0)
		"signature":
			var box: String = game["box"]
			if not _bottom_rects.has(box):
				return
			var r: Rect2 = _bottom_rects[box]
			draw_rect(r, Palette.MARKER, false, 3.0)
			# la plume avance tant qu'on appuie ; la zone verte : relâcher là
			var bar := Rect2(r.position + Vector2(8, r.size.y - 14), Vector2(r.size.x - 16, 6))
			draw_rect(bar, Color(INK, 0.15))
			var span := DocGames.SIGN_MAX + 1.5
			var good := Rect2(bar.position + Vector2(bar.size.x * DocGames.SIGN_MIN / span, 0),
				Vector2(bar.size.x * (DocGames.SIGN_MAX - DocGames.SIGN_MIN) / span, bar.size.y))
			draw_rect(good, Color(Palette.PLAYER_COLORS[2], 0.6))
			var k := clampf(float(game["hold"]) / span, 0.0, 1.0)
			draw_line(r.position + Vector2(10, r.size.y * 0.6), r.position + Vector2(10 + (r.size.x - 20) * k, r.size.y * 0.6 + sin(k * 20.0) * 6.0), BLUE, 2.5)
			var tick := bar.position.x + bar.size.x * k  # où en est la plume : relâcher dans le vert
			draw_line(Vector2(tick, bar.position.y - 5), Vector2(tick, bar.end.y + 5), BLUE, 3.0)
		"champ":
			var box: String = game["box"]
			if not _field_rects.has(box):
				return
			var area: Rect2 = _field_rects[box]
			var options: Array = (game["case"] as Dictionary)["propositions"]
			var y := area.end.y + 8.0
			var card := Rect2(Vector2(area.position.x - 10, y - 6), Vector2(area.size.x + 20, options.size() * 24.0 + 10))
			draw_rect(Rect2(card.position + Vector2(3, 4), card.size), Color(0, 0, 0, 0.15))  # une petite fiche par-dessus
			draw_rect(card, PAPER)
			draw_rect(card, INK, false, 1.5)
			for i in options.size():
				var chosen := i == int(game["choice"])
				var r := Rect2(Vector2(area.position.x - 4, y + i * 24.0), Vector2(area.size.x + 8, 22))
				if chosen:
					draw_rect(r, Color(Palette.MARKER, 0.8))
				draw_string(Fonts.typewriter(), r.position + Vector2(6, 16), str(options[i]), HORIZONTAL_ALIGNMENT_LEFT,
					r.size.x - 10, 13, INK)


## Une signature à l'encre bleue : le nom écrit à la main, penché, avec un paraphe (planche : « J. Bouchon ») ;
## ratée, c'est un gribouillis illisible (toujours le même pour un même nom).
func _signature(r: Rect2, who: String, messy: bool) -> void:
	if not messy and who != "":
		draw_set_transform(r.position + Vector2(6, r.size.y * 0.62), -0.12, Vector2.ONE)
		draw_string(Fonts.hand(), Vector2.ZERO, who, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, 30, BLUE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var w := minf(Fonts.hand().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, r.size.x - 8)
		draw_line(r.position + Vector2(10, r.size.y * 0.78), r.position + Vector2(8 + w, r.size.y * 0.66), BLUE, 1.5)  # paraphe
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = who.hash()
	var pts := PackedVector2Array()
	var n := 16
	for i in n:
		var k := float(i) / (n - 1)
		pts.append(r.position + Vector2(r.size.x * (0.08 + 0.84 * k), r.size.y * (0.55 + rng.randf_range(-0.45, 0.45))))
	draw_polyline(pts, BLUE, 2.0, true)


## Un tract (ticket #204) : le texte tapé à la machine, le croquis du carrefour devenu rond-point, l'encadré « ce qu'on
## en fait » et la signature.
func _draw_tract(tr: Dictionary) -> void:
	var typer := Fonts.typewriter()
	var w := SIZE.x - PAD * 2
	var y := 150.0
	for para: String in str(tr.get("corps", "")).split("\n"):
		draw_multiline_string(typer, Vector2(PAD, y), para, HORIZONTAL_ALIGNMENT_LEFT, w, 13, -1, INK)
		y += typer.get_multiline_string_size(para, HORIZONTAL_ALIGNMENT_LEFT, w, 13).y + 10.0
	# le croquis : la croix du carrefour, et le rond-point dessiné au feutre par-dessus
	var c := Vector2(SIZE.x / 2.0, y + 62.0)
	draw_line(c + Vector2(-110, 0), c + Vector2(110, 0), Color(INK, 0.35), 14.0)
	draw_line(c + Vector2(0, -50), c + Vector2(0, 50), Color(INK, 0.35), 14.0)
	draw_arc(c, 30.0, 0.0, TAU, 40, Palette.RED, 3.0)
	draw_circle(c, 14.0, Color("7fae5a"))
	for k in 4:  # les flèches du sens giratoire
		var a := k * PI / 2.0 + 0.5
		var p := c + Vector2(cos(a), sin(a)) * 30.0
		var tangent := Vector2(-sin(a), cos(a))
		draw_line(p, p - tangent.rotated(0.5) * 8.0, Palette.RED, 3.0)
		draw_line(p, p - tangent.rotated(-0.5) * 8.0, Palette.RED, 3.0)
	draw_string(Fonts.hand(), c + Vector2(48, -30), "ici !", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.RED)
	y += 140.0
	var todo := str(tr.get("a_faire", ""))
	if todo != "":
		var h := typer.get_multiline_string_size(todo, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 12).y + 18.0
		draw_rect(Rect2(PAD, y, w, h), Color(Palette.YELLOW, 0.35))
		draw_rect(Rect2(PAD, y, w, h), INK, false, 1.0)
		draw_multiline_string(typer, Vector2(PAD + 10, y + 20), todo, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 12, -1, INK)
		y += h + 14.0
	draw_string(Fonts.hand(), Vector2(PAD, y + 16), str(tr.get("signature", "")), HORIZONTAL_ALIGNMENT_RIGHT, w, 18, INK)


## Une lettre de retour (ticket #62) : en-tête de l'expéditeur, objet, corps tapé à la machine, ce qu'il faut renvoyer,
## et le tampon de travers (« RETOUR » en rouge ; « REÇU » en bleu pour un accusé de réception).
func _draw_letter(l: Dictionary) -> void:
	var mono := Fonts.mono()
	var typer := Fonts.typewriter()
	draw_string(Fonts.mono_bold(), Vector2(PAD, 42), str(l.get("expediteur", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	draw_string(mono, Vector2(PAD, 42), "à Bourg-les-Dossiers", HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - PAD * 2, 11, INK)
	draw_line(Vector2(PAD, 52), Vector2(SIZE.x - PAD, 52), INK, 1.0)
	draw_multiline_string(Fonts.mono_bold(), Vector2(PAD, 82), "Objet : " + str(l.get("objet", "")), HORIZONTAL_ALIGNMENT_LEFT,
		SIZE.x - PAD * 2, 13, 2, INK)
	var y := 130.0
	for para: String in str(l.get("corps", "")).split("\n"):
		var lines := typer.get_multiline_string_size(para, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - PAD * 2, 13).y
		draw_multiline_string(typer, Vector2(PAD, y), para, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - PAD * 2, 13, -1, INK)
		y += lines + 12.0
	if str(l.get("demande", "")) != "":
		draw_rect(Rect2(PAD, y, SIZE.x - PAD * 2, 1), RULE)
		draw_multiline_string(mono, Vector2(PAD, y + 22), "À RENVOYER : " + str(l["demande"]), HORIZONTAL_ALIGNMENT_LEFT,
			SIZE.x - PAD * 2, 12, -1, INK)
	draw_string(typer, Vector2(SIZE.x - 200, SIZE.y - 70), "Le service instructeur", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	_stamp(Rect2(SIZE.x - 190, SIZE.y - 190, 150, 74), str(l.get("tampon", "RETOUR")), 0.22, 24)
	draw_string(mono, Vector2(PAD, SIZE.y - 14), "[E] ou marcher : ranger la lettre", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.5))


## Un coup de tampon : ovale à l'encre, le texte du tampon, éventuellement de travers.
func _stamp(r: Rect2, text: String, tilt: float, max_size := 11) -> void:
	var c := r.get_center()
	draw_set_transform(c, -0.12 + tilt, Vector2.ONE)
	var rx := r.size.x * 0.46
	var ry := r.size.y * 0.42
	var pts := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	var ink := BLUE if text.begins_with("REÇU") or text.begins_with("MAIRIE") else RED
	draw_polyline(pts, ink, 2.0, true)
	var lines := text.split("\n")
	var fs := max_size  # le texte rétrécit jusqu'à tenir dans l'ovale
	for l in lines:
		while fs > 6 and Fonts.mono_bold().get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rx * 1.7:
			fs -= 1
	for i in lines.size():
		draw_string(Fonts.mono_bold(), Vector2(-rx + 4, (i - (lines.size() - 1) / 2.0) * (fs + 3.0) + 4), lines[i],
			HORIZONTAL_ALIGNMENT_CENTER, rx * 2 - 8, fs, ink)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Case manquante : cadre rouge en pointillés et hachures (planche, section 4).
func _hatch(r: Rect2, frame := false) -> void:
	var col := Color(RED, 0.35)
	var step := 9.0
	var x := -r.size.y
	while x < r.size.x:
		var from := r.position + Vector2(x, r.size.y)
		var to := r.position + Vector2(x + r.size.y, 0)
		# coupe le trait aux bords du cadre
		if from.x < r.position.x:
			from = Vector2(r.position.x, from.y - (r.position.x - from.x))
		if to.x > r.end.x:
			to = Vector2(r.end.x, to.y + (to.x - r.end.x))
		draw_line(from, to, col, 1.5)
		x += step
	if frame:
		var dash := 6.0
		for side: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end],
				[r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
			draw_dashed_line(side[0], side[1], RED, 2.0, dash)


## Contenu faux : une croix rouge par-dessus (le document reviendra).
func _cross(r: Rect2) -> void:
	draw_line(r.position, r.end, RED, 2.5)
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), RED, 2.5)


## La date du jour de la partie, « 14/03/2026 » (exemple d'une case de date vide).
func _today() -> String:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState if is_inside_tree() else null
	var p := (state.date if state != null else "2026-03-14").split("-")
	return "%s/%s/%s" % [p[2], p[1], p[0]] if p.size() == 3 else "14/03/2026"
