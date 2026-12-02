class_name ActionRow
extends Control
## Une ligne de la liste des actions (ActionList) : l'étiquette Dymo « [E] PRENDRE LE PROJET ».
## Grisée avec sa raison si l'action est impossible ; « (maintenir) » si elle se maintient.

var list: ActionList
var data := {}
var key_text := "E"
var text := ""
var natural_width := 0.0  ## largeur sans abréviation (pour choisir le côté de l'écran sans osciller)
var max_px := 0.0  ## largeur imposée par la liste (place libre à côté d'un élément à éviter), 0 : la règle d'écran


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh() -> void:
	key_text = ActionList.key_name(str(data.get("touche", "interact")), list != null and list.using_gamepad)
	text = str(data.get("texte", "")).to_upper()
	if data.get("maintenir", false):
		text += " (MAINTENIR)"
	if not data.get("actif", true) and str(data.get("raison", "")) != "":
		text += " · " + str(data["raison"]).to_upper()
	var font := Fonts.mono_bold()
	var key_w := ActionList.spaced_width(key_text, font) + 12.0
	var screen_w := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	natural_width = ActionList.PAD.x * 2.0 + key_w + 10.0 + ActionList.spaced_width(text, font)
	var limit := screen_w * ActionList.MAX_WIDTH if max_px <= 0.0 else minf(max_px, screen_w * ActionList.MAX_WIDTH)
	var room := limit - ActionList.PAD.x * 2.0 - key_w - 10.0
	while text.length() > 4 and ActionList.spaced_width(text, font) > room:  # trop long : abrégé, jamais sur le reste
		text = text.left(text.length() - 2).strip_edges() + "…"
	size = Vector2(ActionList.PAD.x * 2.0 + key_w + 10.0 + ActionList.spaced_width(text, font), ActionList.ROW_H)
	pivot_offset = size / 2.0
	rotation = deg_to_rad(-0.4)  # (le même pour toutes : les lignes restent parallèles, jamais l'une sur l'autre)
	queue_redraw()


func _draw() -> void:
	var font := Fonts.mono_bold()
	var on: bool = data.get("actif", true)
	var bg := ActionList.BG if on else ActionList.BG_OFF
	var fg := ActionList.FG if on else ActionList.FG_OFF
	var r := Rect2(Vector2.ZERO, size)
	for i in 3:  # ombre douce
		draw_rect(Rect2(r.position + Vector2(-i, 3 + i * 0.5), r.size + Vector2(i * 2, 0)), Color(0, 0, 0, 0.09))
	draw_rect(r, bg)
	draw_line(Vector2(2, 1), Vector2(size.x - 2, 1), Color(1, 1, 1, 0.12), 1.0)  # ruban en relief
	var baseline := ActionList.PAD.y + 14.0
	var key_w := ActionList.spaced_width(key_text, font) + 12.0
	draw_rect(Rect2(ActionList.PAD.x, ActionList.PAD.y, key_w, size.y - ActionList.PAD.y * 2.0), fg)
	ActionList.draw_spaced(self, font, key_text, Vector2(ActionList.PAD.x + 6.0, baseline), bg)
	var tx := ActionList.PAD.x + key_w + 10.0
	ActionList.draw_spaced(self, font, text, Vector2(tx, baseline + 1.0), Color("777777"))  # lettres embossées
	ActionList.draw_spaced(self, font, text, Vector2(tx, baseline), fg)
