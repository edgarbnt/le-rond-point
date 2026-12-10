class_name KeyPill
extends Control
## Une pastille de touche (KeyPills) : une touche de clavier en relief, crème, sa lettre à l'encre, et le verbe à côté,
## sur une capsule d'encre douce (piste B des maquettes d'interface, charte 3.10 : pas de cadre à liseré). La principale
## est plus grande ; une action impossible est pâle et dit pourquoi ; une action à maintenir le dit.

const INK := Color("2a2118")
const CAP := Color("f6efe0")  ## la touche
const CAP_EDGE := Color("c9b994")  ## son flanc (le relief)
const TEXT := Color("fbf6ea")
const OFF := 0.55  ## une action impossible : plus pâle
const MAX_WIDTH := 0.4  ## une pastille ne dépasse pas ce morceau de la largeur de l'écran (le texte s'abrège : « … »)

var pills: Control  ## KeyPills : son appareil (manette ou clavier)
var yields := true  ## elle s'écarte des bulles (et non l'inverse)
var data := {}
var stack_key: Variant = ""
var main := true
var key_text := "E"
var text := ""
var font_size := 20


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _enter_tree() -> void:
	if yields:
		set_meta(UiAudit.META_YIELDS, true)  # elle s'écarte des bulles (et non l'inverse)
	elif has_meta(UiAudit.META_YIELDS):
		remove_meta(UiAudit.META_YIELDS)


func refresh() -> void:
	key_text = "" if bare() else KeyPills.key_name(str(data.get("touche", "interact")), pills != null and bool(pills.get("using_gamepad")))
	text = str(data.get("texte", ""))
	if data.get("maintenir", false):
		text += " (maintenir)"
	if not data.get("actif", true) and str(data.get("raison", "")) != "":
		text += " · " + str(data["raison"])
	font_size = 20 if main else 15
	var font := Fonts.heading()
	var screen_w := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var cap := _cap_size()
	var room := screen_w * MAX_WIDTH - cap.x - _pad().x * 3.0
	while text.length() > 4 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
		text = text.left(text.length() - 2).strip_edges() + "…"  # trop long : abrégé, jamais sur le reste
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	size = Vector2(_pad().x * 3.0 + cap.x + tw, cap.y + _pad().y * 2.0)
	pivot_offset = size / 2.0
	modulate.a = 1.0 if data.get("actif", true) else OFF
	queue_redraw()


## Le verbe est appris : plus de touche dessinée, le verbe seul (ticket #403).
func bare() -> bool:
	return bool(data.get("sans_touche", false))


func _pad() -> Vector2:
	return Vector2(8, 5) if main else Vector2(6, 4)


func _cap_size() -> Vector2:
	if bare():
		return Vector2(0, font_size + 8.0)
	var font := Fonts.heading()
	var w := font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var h := font_size + 8.0
	return Vector2(maxf(w + 12.0, h), h)


func _draw() -> void:
	var font := Fonts.heading()
	var r := Rect2(Vector2.ZERO, size)
	var radius := size.y / 2.0
	_round(Rect2(r.position + Vector2(0, 3), r.size), radius, Color(0, 0, 0, 0.18))  # ombre portée douce
	_round(r, radius, Color(INK, 0.86))
	var cap := _cap_size()
	var pad := _pad()
	var c := Rect2(Vector2(pad.x, pad.y), cap)
	var base := c.position.y + (cap.y + font_size * 0.72) / 2.0
	if bare():  # (le verbe seul, centré : la capsule garde ses marges)
		draw_string(font, Vector2(pad.x * 1.5, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)
		return
	_round(Rect2(c.position + Vector2(0, 2), c.size), 6.0, CAP_EDGE)  # le flanc de la touche
	_round(c, 6.0, CAP)
	var kw := font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2(c.position.x + (cap.x - kw) / 2.0, base), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	draw_string(font, Vector2(c.end.x + pad.x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)


func _round(rect: Rect2, radius: float, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
