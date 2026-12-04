class_name ReportView
extends Control
## Le bilan de fin de chapitre (ticket #292) : un rapport d'observations définitives posé sur l'écran assombri. En-tête
## de la chambre (inventée), la note absurde et sa mention, les observations (les chiffres de la partie), la photo
## souvenir du ruban coupé (prise pendant l'inauguration), puis chaque joueur et ses trophées. Le tampon « CHAPITRE
## CLOS » s'abat une fois la feuille posée (avec son coup). Entrée ou Échap la range (chez soi seulement).
## Données : ChapterSummary (data/bilan.json), envoyées par l'hôte (Chantier.report). Cotes pour 1280 × 720.

const SIZE := Vector2(840, 610)
const PAD := 34.0
const PAPER := Color("fbf8f0")
const INK := Color("2a2118")
const BLUE := Color("2d55a5")
const RED := Color("c8372d")
const RULE := Color("d6cdbd")
const VEIL_ALPHA := 0.55
const STAMP_DELAY := 0.7  ## le tampon tombe une fois la feuille posée
const STAMP_TIME := 0.18
const PHOTO := Rect2(Vector2(SIZE.x - PAD - 280, 112), Vector2(280, 186))
const PEOPLE_TOP := 368.0

static var photo: Texture2D  ## la photo souvenir (CutscenePlayer, évènement « photo » ; null : égarée)

var summary := {}
var _alpha := 0.0
var _card := 0.0
var _card_in := true
const HUD_WAIT := UiMotion.LEAVE_TIME + 0.05  ## le temps que l'interface de jeu se range
var _wanted := false
var _clock := 0.0  ## depuis l'arrivée de la feuille
var _stamped := false


func _init() -> void:
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'elle soit rangée
	name = "Bilan"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	UiAudit.mark(self, UiAudit.VEIL)  # l'écran assombri, voulu ; la feuille par-dessus
	# (la feuille comptée quand elle est dessinée : pas pendant qu'elle attend d'entrer)
	UiAudit.set_shapes(self, func() -> Array:
		return [UiAudit.bounds(UiAudit.quad(_sheet_transform(), sheet_rect()))] if not summary.is_empty() and _card > 0.0 else [])


## Affiche ce bilan (le JSON de ChapterSummary) ; "" le range.
func show_report(json: String) -> void:
	var d: Variant = JSON.parse_string(json) if json != "" else null
	if d is Dictionary and not (d as Dictionary).is_empty():
		if not _wanted or d != summary:
			_clock = 0.0
			_stamped = false
		summary = d
		_wanted = true
		visible = true
		set_process(true)
		Audio.play("ui_entree")
	elif _wanted:
		_close()


func is_shown() -> bool:
	return visible and _wanted and not summary.is_empty()


func _close() -> void:
	if _wanted:
		_wanted = false
		Audio.play("ui_sortie")


func _process(delta: float) -> void:
	var want := 1.0 if _wanted else 0.0
	_alpha = move_toward(_alpha, want, delta / 0.35)
	_card_in = want > 0.0
	# la feuille attend que l'interface de jeu soit partie (le défi secret se décollait sous elle, audit d'interface du
	# 04/12) : rien n'apparaît sur ce qui s'en va
	var card_want := want if not (_wanted and _clock < HUD_WAIT) else 0.0
	_card = move_toward(_card, card_want, delta / (UiMotion.ENTER_TIME if _card_in else UiMotion.LEAVE_TIME))
	if _wanted:
		_clock += delta
		if not _stamped and _clock >= STAMP_DELAY + STAMP_TIME:
			_stamped = true
			Audio.play("tamponner")
	if _alpha <= 0.0 and want == 0.0:
		visible = false
		summary = {}
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_shown() and _clock > STAMP_DELAY and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		_close()
		get_viewport().set_input_as_handled()


func sheet_rect() -> Rect2:
	return Rect2(-SIZE / 2.0, SIZE)


func _sheet_transform() -> Transform2D:
	return Transform2D(deg_to_rad(-0.8), size / 2.0)


## Où en est le tampon : 0 (pas encore) → 1 (posé) ; il arrive de haut, plus gros, et s'écrase (pur).
static func stamp_at(clock: float) -> float:
	return clampf((clock - STAMP_DELAY) / STAMP_TIME, 0.0, 1.0)


func _draw() -> void:
	if summary.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.04, VEIL_ALPHA * _alpha))
	var motion: Dictionary = UiMotion.enter_at(_card * UiMotion.ENTER_TIME, Vector2(0, 34)) if _card_in \
		else UiMotion.leave_at((1.0 - _card) * UiMotion.LEAVE_TIME, Vector2(0, -24))
	var a := float(motion["alpha"])
	var rest := _sheet_transform()
	draw_set_transform_matrix(Transform2D(rest.get_rotation(), Vector2.ONE * float(motion["scale"]), 0.0,
		rest.origin + (motion["offset"] as Vector2)))
	var o := -SIZE / 2.0
	draw_rect(Rect2(o + Vector2(7, 9), SIZE), Color(0, 0, 0, 0.22 * a))
	draw_rect(Rect2(o, SIZE), Color(PAPER, a))
	draw_rect(Rect2(o, Vector2(SIZE.x, 8)), Color(BLUE, a))
	_header(o, a)
	_grade(o, a)
	_photo(o, a)
	_people(o, a)
	_stamp(o, a)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _header(o: Vector2, a: float) -> void:
	var mono := Fonts.mono()
	draw_string(mono, o + Vector2(PAD, 36), str(summary.get("organisme", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(INK, a))
	draw_string(mono, o + Vector2(PAD, 36), "Chapitre 1", HORIZONTAL_ALIGNMENT_RIGHT, SIZE.x - PAD * 2, 12, Color(INK, a))
	draw_string(Fonts.typewriter(), o + Vector2(PAD, 72), str(summary.get("titre", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
		Color(INK, a))
	draw_string(mono, o + Vector2(PAD, 94), str(summary.get("objet", "")), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - PAD * 2, 12,
		Color(INK, 0.75 * a))
	draw_line(o + Vector2(PAD, 104), o + Vector2(SIZE.x - PAD, 104), Color(INK, a), 2.0)


func _grade(o: Vector2, a: float) -> void:
	var left := o + Vector2(PAD, 0)
	var width := PHOTO.position.x - PAD * 2.0
	draw_string(Fonts.mono(), left + Vector2(0, 132), "NOTE DE GESTION", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, 0.6 * a))
	draw_string(Fonts.hand(), left + Vector2(0, 180), str(summary.get("note_texte", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 54,
		Color(RED, a))
	draw_string(Fonts.typewriter(), left + Vector2(170, 172), str(summary.get("mention", "")), HORIZONTAL_ALIGNMENT_LEFT,
		width - 170, 15, Color(INK, a))
	var y := 214.0
	for line: Variant in summary.get("observations", []):
		draw_string(Fonts.mono(), left + Vector2(0, y), "–", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, 0.8 * a))
		var font := Fonts.mono()
		draw_multiline_string(font, left + Vector2(16, y), str(line), HORIZONTAL_ALIGNMENT_LEFT, width - 16, 12, 2,
			Color(INK, 0.85 * a))
		y += 30.0 if font.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > width - 16 else 17.0


func _photo(o: Vector2, a: float) -> void:
	var r := Rect2(o + PHOTO.position, PHOTO.size)
	var frame := r.grow(9.0)
	frame.size.y += 18.0
	draw_rect(Rect2(frame.position + Vector2(4, 5), frame.size), Color(0, 0, 0, 0.18 * a))
	draw_rect(frame, Color(Color.WHITE, a))
	if photo != null:
		draw_texture_rect(photo, r, false, Color(1, 1, 1, a))
	else:
		draw_rect(r, Color("d9cdb4", a))
		draw_string(Fonts.hand(), r.position + Vector2(0, r.size.y / 2.0 + 8), "(photo égarée par le service)",
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(INK, 0.7 * a))
	draw_string(Fonts.hand(), Vector2(r.position.x, r.end.y + 22), "Le ruban, coupé.", HORIZONTAL_ALIGNMENT_CENTER, r.size.x,
		18, Color(INK, a))
	draw_rect(Rect2(r.position + Vector2(r.size.x / 2.0 - 36, -16), Vector2(72, 20)), Color("efe2a6", 0.85 * a))  # scotch


func _people(o: Vector2, a: float) -> void:
	var people: Array = summary.get("joueurs", [])
	if people.is_empty():
		return
	draw_line(o + Vector2(PAD, PEOPLE_TOP - 18), o + Vector2(SIZE.x - PAD, PEOPLE_TOP - 18), Color(RULE, a), 1.5)
	draw_string(Fonts.mono(), o + Vector2(PAD, PEOPLE_TOP), "DISTINCTIONS INDIVIDUELLES", HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
		Color(INK, 0.6 * a))
	var col := (SIZE.x - PAD * 2.0) / maxf(people.size(), 1)
	for i in people.size():
		var p: Dictionary = people[i]
		var x := o.x + PAD + col * i
		var y := o.y + PEOPLE_TOP + 30.0
		draw_string(Fonts.typewriter(), Vector2(x, y), str(p.get("prenom", "?")), HORIZONTAL_ALIGNMENT_LEFT, col - 14, 17,
			Color(INK, a))
		var roles := " · ".join((p.get("roles", []) as Array).filter(func(r: Variant) -> bool: return str(r) != ""))
		draw_string(Fonts.mono(), Vector2(x, y + 16), roles, HORIZONTAL_ALIGNMENT_LEFT, col - 14, 11, Color(INK, 0.6 * a))
		y += 44.0
		for t: Variant in p.get("trophees", []):
			var td := t as Dictionary
			draw_string(Fonts.hand(), Vector2(x, y), "★ " + str(td.get("nom", "")), HORIZONTAL_ALIGNMENT_LEFT, col - 14, 19,
				Color(BLUE, a))
			draw_multiline_string(Fonts.mono(), Vector2(x + 14, y + 15), str(td.get("condition", "")), HORIZONTAL_ALIGNMENT_LEFT,
				col - 28, 10, 2, Color(INK, 0.7 * a))
			y += 50.0


func _stamp(o: Vector2, a: float) -> void:
	var k := stamp_at(_clock)
	if k <= 0.0:
		return
	var grow := lerpf(1.8, 1.0, UiMotion.ease_in(k))
	var center := o + Vector2(PHOTO.position.x - 110, 140)
	draw_set_transform_matrix(_current_sheet() * Transform2D(deg_to_rad(-12.0), Vector2.ONE * grow, 0.0, center))
	var text := str(summary.get("tampon", ""))
	var font := Fonts.mono_bold()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 28.0
	var box := Rect2(Vector2(-w / 2.0, -22), Vector2(w, 44))
	var ink := Color(RED, 0.82 * a * k)
	draw_rect(box, ink, false, 3.0)
	draw_rect(box.grow(-5.0), ink, false, 1.5)
	draw_string(font, Vector2(-w / 2.0 + 14, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)


## La transformation de la feuille à cette image (pour poser le tampon dessus).
func _current_sheet() -> Transform2D:
	var motion: Dictionary = UiMotion.enter_at(_card * UiMotion.ENTER_TIME, Vector2(0, 34)) if _card_in \
		else UiMotion.leave_at((1.0 - _card) * UiMotion.LEAVE_TIME, Vector2(0, -24))
	var rest := _sheet_transform()
	return Transform2D(rest.get_rotation(), Vector2.ONE * float(motion["scale"]), 0.0, rest.origin + (motion["offset"] as Vector2))
