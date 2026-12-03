class_name CinemaBars
extends Control
## Les bandes noires des cinématiques (ticket #262) : le format cinéma, en haut et en bas. Elles entrent et sortent en
## douceur (courbe de UiMotion, plus lente qu'un élément d'interface : c'est le cadre de l'image qui change).
## Un fond voulu pour l'audit d'interface (UiAudit.VEIL) : les sous-titres et l'invite pour passer sont posés dessus.

const FRACTION := 0.13  ## hauteur de chaque bande (part de la hauteur de l'écran)
const ENTER_TIME := 0.9
const LEAVE_TIME := 0.7
const COLOR := Color("0d0b09")

var shown := false
var amount := 0.0  ## 0 : pas de bandes ; 1 : en place


func _init() -> void:
	name = "BandesNoires"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.mark(self, UiAudit.VEIL)


## Les bandes entrent (ou sortent) ; `instant` : sans animation (captures qui commencent au milieu).
func set_shown(on: bool, instant := false) -> void:
	shown = on
	if instant:
		amount = 1.0 if on else 0.0
		queue_redraw()


## Hauteur d'une bande en ce moment (pixels d'interface).
func bar_height() -> float:
	return FRACTION * size.y * UiMotion.ease_in_out(amount)


## Hauteur d'une bande en place.
static func full_height(screen_height: float) -> float:
	return FRACTION * screen_height


func _process(delta: float) -> void:
	var want := 1.0 if shown else 0.0
	if not is_equal_approx(amount, want):
		amount = move_toward(amount, want, delta / (ENTER_TIME if shown else LEAVE_TIME))
		queue_redraw()


func _draw() -> void:
	var h := bar_height()
	if h <= 0.0:
		return
	draw_rect(Rect2(0, 0, size.x, h), COLOR)
	draw_rect(Rect2(0, size.y - h, size.x, h), COLOR)
