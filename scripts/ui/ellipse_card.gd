class_name EllipseCard
extends Control
## Le carton d'ellipse de fin de journée (ticket #76) : « Six mois plus tard… » écrit à la main sur une fiche kraft,
## au centre de l'écran assombri, avec le petit bilan de la journée en dessous. Le jeu ne s'arrête pas.

const SIZE := Vector2(560, 210)
const KRAFT := Color("e9d8b4")
const INK := Color("2a2118")
const FADE := 0.4  ## (le fond assombri) ; le carton, lui, entre et sort comme toute l'interface (UiMotion, #252)

const GROUP := "carton_ellipse"

var text := ""
var _alpha := 0.0
var _card := 0.0  ## avancée du carton : de 0 (absent) à 1 (en place)
var _card_in := true  ## il entre (sinon il sort)
var _target := ""


func _init() -> void:
	name = "Ellipse"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(GROUP)
	UiAudit.mark(self, UiAudit.VEIL)  # l'écran assombri, voulu ; la fiche par-dessus (ticket #253)
	UiAudit.set_shapes(self, func() -> Array: return [UiAudit.bounds(UiAudit.quad(_card_transform(), card_rect()))] if text != "" else [])


## Affiche ce texte (première ligne : l'ellipse ; la suite : le bilan) ; "" range le carton.
func show_text(t: String) -> void:
	if t != "":
		text = t
	visible = true
	set_process(true)


func is_shown() -> bool:
	return visible and _alpha > 0.0 and text != ""


## Un carton d'ellipse occupe-t-il l'écran (même en train de sortir) ?
static func on_screen() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return false
	for n in tree.get_nodes_in_group(GROUP):
		if (n as EllipseCard).is_shown():
			return true
	return false


func _process(delta: float) -> void:
	var want := 1.0 if _wanted() else 0.0
	_alpha = move_toward(_alpha, want, delta / FADE)
	_card_in = want > 0.0
	_card = move_toward(_card, want, delta / (UiMotion.ENTER_TIME if _card_in else UiMotion.LEAVE_TIME))
	if _alpha <= 0.0 and want == 0.0:
		visible = false
		text = ""
	queue_redraw()


## Le carton et une conversation ne se partagent jamais l'écran (ticket #319, CI du 08/12) : si le temps saute
## pendant une conversation, elle s'achève poliment (`set_target`) ; si le joueur engage la conversation pendant le
## carton (le matin, juste après « Rentrer dormir »), le carton s'efface : le joueur a repris la main, et les réponses
## attendent qu'il soit tout à fait parti (`on_screen`, `DialogueFocus.choices_ready` : ce qui s'en va tient sa place).
func _wanted() -> bool:
	return _target != "" and not _conversation_open()


static func _conversation_open() -> bool:
	return DialogueFocus.current() != null and DialogueFocus.current().is_open()


## Appelée par l'interface : le texte voulu (ou "").
func set_target(t: String) -> void:
	if t != "" and _target == "" and DialogueFocus.current() != null:
		DialogueFocus.current().leave_politely()  # le temps saute : la conversation s'achève, rien ne se chevauche
	_target = t
	show_text(t)


## La fiche, autour du centre de l'écran (avant la petite rotation de _card_transform).
func card_rect() -> Rect2:
	var extra := maxi(0, text.split("\n").size() - 2) * 24.0  # le bilan du chapitre a plus de lignes (ticket #177)
	return Rect2(-SIZE / 2.0 - Vector2(0, extra / 2.0), SIZE + Vector2(0, extra))


func _card_transform() -> Transform2D:
	return Transform2D(deg_to_rad(-1.5), size / 2.0)


func _draw() -> void:
	if text == "":
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.04, 0.45 * _alpha))
	var motion: Dictionary = UiMotion.enter_at(_card * UiMotion.ENTER_TIME, Vector2(0, 30)) if _card_in \
		else UiMotion.leave_at((1.0 - _card) * UiMotion.LEAVE_TIME, Vector2(0, -20))
	var a := float(motion["alpha"])
	var rest := _card_transform()  # (la place au repos, celle que vérifie l'audit d'interface)
	draw_set_transform_matrix(Transform2D(rest.get_rotation(), Vector2.ONE * float(motion["scale"]), 0.0,
		rest.origin + (motion["offset"] as Vector2)))
	var lines := text.split("\n")
	var r := card_rect()
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.25 * a))
	draw_rect(r, Color(KRAFT, a))
	var top := r.position.y + SIZE.y / 2.0
	draw_string(Fonts.hand(), Vector2(r.position.x, top - 10), lines[0], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 52, Color(INK, a))
	if lines.size() > 1:
		draw_line(Vector2(r.position.x + 60, top + 22), Vector2(r.end.x - 60, top + 22), Color(INK, 0.3 * a), 1.5)
	for k in range(1, lines.size()):
		draw_string(Fonts.mono(), Vector2(r.position.x + 16, top + 58 + (k - 1) * 24), lines[k], HORIZONTAL_ALIGNMENT_CENTER,
			SIZE.x - 32, 15, Color(INK, 0.8 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
