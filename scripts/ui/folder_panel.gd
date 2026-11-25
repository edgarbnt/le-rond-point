class_name FolderPanel
extends MarginContainer
## Chemise cartonnée à onglet (menu, planche de DA) : couverture kraft, onglet avec son étiquette,
## feuille de papier glissée dedans. Le contenu se place sur la feuille (marges du conteneur).

const TAB_H := 32.0
const SHEET_INSET := Vector2(14, 14)
const INK := Color("2a2118")

var tab_text := ""


func _init(label := "") -> void:
	name = "Chemise"
	tab_text = label
	add_theme_constant_override("margin_left", 40)
	add_theme_constant_override("margin_right", 40)
	add_theme_constant_override("margin_top", int(TAB_H + SHEET_INSET.y + 24.0))
	add_theme_constant_override("margin_bottom", 34)
	resized.connect(func() -> void: pivot_offset = size / 2.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var kraft := Palette.KRAFT
	for i in 6:  # ombre douce sous la chemise
		draw_rect(Rect2(Vector2(-i + 4, TAB_H + i + 4), Vector2(w + i * 2 - 8, h - TAB_H + i - 4)), Color(0, 0, 0, 0.05))
	# onglet (dos de la chemise), puis couverture
	var tab := Rect2(28, 0, 250, TAB_H + 8)
	_rounded(tab, kraft.darkened(0.06), 6, true)
	draw_string(Fonts.mono_bold(), tab.position + Vector2(14, 21), tab_text, HORIZONTAL_ALIGNMENT_LEFT, tab.size.x - 20, 11, INK)
	_rounded(Rect2(0, TAB_H, w, h - TAB_H), kraft, 6, false)
	draw_line(Vector2(10, TAB_H + 6), Vector2(w - 10, TAB_H + 6), kraft.darkened(0.12), 1.0)  # pli de la couverture
	# feuille glissée dans la chemise (droite : un rectangle penché serait crénelé, la chemise penche déjà)
	var sheet := Rect2(SHEET_INSET.x, TAB_H + SHEET_INSET.y, w - SHEET_INSET.x * 2.0, h - TAB_H - SHEET_INSET.y * 2.0)
	draw_rect(Rect2(sheet.position + Vector2(2, 3), sheet.size), Color(0, 0, 0, 0.08))
	draw_rect(sheet, Palette.CARD)
	draw_line(Vector2(sheet.position.x + 26, sheet.position.y), Vector2(sheet.position.x + 26, sheet.end.y), Color("e8b9b0"), 1.0)  # marge rouge


func _rounded(r: Rect2, color: Color, radius: int, top_only: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = 0 if top_only else radius
	sb.corner_radius_bottom_right = 0 if top_only else radius
	draw_style_box(sb, r)
