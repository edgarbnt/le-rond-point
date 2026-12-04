class_name UiMotion
extends RefCounted
## Les mouvements d'interface (docs/systemes/06-sensations.md, ticket #252) : toutes les apparitions et disparitions
## passent par là, avec les mêmes durées et les mêmes courbes (cohérence = impression de soin). Rien n'apparaît ni ne
## disparaît d'un coup.
##
##   UiMotion.enter(carte)                     arrive en glissant et en fondu (0,2 s, petit dépassement)
##   UiMotion.leave(carte)                     s'en va (0,15 s, en accélérant) puis se cache ; leave(b, true) : libéré
##   UiMotion.pulse(carte)                     mise en avant : un petit gonflement (0,3 s)
##   UiMotion.count(self, "shown_budget", 120000.0, 95000.0)   un nombre qui défile (0,6 s)
##   UiMotion.place(carte, Vector2(x, y))      la mise en page le déplace, même pendant un mouvement
##
## Un élément qui se place lui-même à chaque image (une bulle qui suit une tête) ne se laisse pas déplacer : il lit
## `UiMotion.offset(self)` et l'ajoute à sa place (`self_placed`). Les autres glissent par leur `position`.
## Les courbes sont des fonctions pures (testées).

const ENTER_TIME := 0.2
const LEAVE_TIME := 0.15
const PULSE_TIME := 0.3
const COUNT_TIME := 0.6
const ENTER_SLIDE := Vector2(0, 14)  ## d'où arrive un élément (pixels, sous sa place)
const LEAVE_SLIDE := Vector2(0, 10)
const ENTER_SCALE := 0.94  ## il arrive un peu plus petit…
const LEAVE_SCALE := 0.96
const OVERSHOOT := 1.1  ## « ease out back léger » : il dépasse à peine sa place avant de s'y poser
const PULSE_PEAK := 1.08

const META_TWEEN := "ui_motion_tween"
const META_REST := "ui_motion_rest"
const META_OFFSET := "ui_motion_offset"
const META_LEAVING := "ui_motion_leaving"
const META_NO_ZOOM := "ui_motion_fondu"  ## fondu seul : l'échelle ne change pas
const META_SCALE := "ui_motion_scale"  ## l'échelle propre de l'élément (une bulle agrandie reste agrandie)


# ---------------------------------------------------------------- courbes (pures)

## Sortie douce avec un léger dépassement : 0 → un peu plus que 1 → 1 (k de 0 à 1).
static func ease_out_back(k: float, overshoot := OVERSHOOT) -> float:
	k = clampf(k, 0.0, 1.0)
	var u := k - 1.0
	return 1.0 + (overshoot + 1.0) * u * u * u + overshoot * u * u


## Départ lent qui accélère (k de 0 à 1).
static func ease_in(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * k


static func ease_out(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


static func ease_in_out(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## Entrée à l'instant t (secondes) : {alpha, offset, scale}. Le fondu va un peu plus vite que le glissement.
static func enter_at(t: float, slide := ENTER_SLIDE) -> Dictionary:
	var k := clampf(t / ENTER_TIME, 0.0, 1.0)
	var e := ease_out_back(k)
	return {"alpha": ease_out(minf(k * 1.4, 1.0)), "offset": slide * (1.0 - e), "scale": lerpf(ENTER_SCALE, 1.0, e)}


## Sortie à l'instant t : {alpha, offset, scale}.
static func leave_at(t: float, slide := LEAVE_SLIDE) -> Dictionary:
	var k := ease_in(clampf(t / LEAVE_TIME, 0.0, 1.0))
	return {"alpha": 1.0 - k, "offset": slide * k, "scale": lerpf(1.0, LEAVE_SCALE, k)}


## Mise en avant à l'instant t : facteur d'échelle 1 → 1,08 → 1 (aller-retour en douceur).
static func pulse_at(t: float, peak := PULSE_PEAK) -> float:
	if t <= 0.0 or t >= PULSE_TIME:
		return 1.0
	return 1.0 + (peak - 1.0) * sin(PI * ease_in_out(t / PULSE_TIME))


## Le nombre affiché à l'instant t quand il passe de `from` à `to` : vite au début, il se pose sur la valeur.
static func count_at(from: float, to: float, t: float) -> float:
	return lerpf(from, to, ease_out(clampf(t / COUNT_TIME, 0.0, 1.0)))


# ---------------------------------------------------------------- mouvements

## Fait entrer un élément (le rend visible). `self_placed` : il se place lui-même (il ajoute `offset`).
static func enter(c: CanvasItem, slide := ENTER_SLIDE, self_placed := false) -> void:
	if c == null:
		return
	var leaving := bool(c.get_meta(META_LEAVING, false))
	var alpha_now := c.modulate.a
	_stop(c)
	c.visible = true
	if not c.is_inside_tree():
		_finish(c, self_placed)
		return
	var start := 0.0
	if leaving:  # il partait : il revient d'où il en était, sans clignoter
		start = ENTER_TIME * clampf(alpha_now, 0.0, 1.0) * 0.5
	_apply(c, enter_at(start, slide), self_placed)
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void: _apply(c, enter_at(t, slide), self_placed), start, ENTER_TIME, ENTER_TIME - start)
	tw.tween_callback(func() -> void: _finish(c, self_placed))
	c.set_meta(META_TWEEN, tw)


## Fait sortir un élément, puis le cache (ou le libère : `free_after`).
static func leave(c: CanvasItem, free_after := false, slide := LEAVE_SLIDE, self_placed := false) -> void:
	if c == null or (not c.visible and not free_after):
		return
	if bool(c.get_meta(META_LEAVING, false)) and not free_after:
		return  # il s'en va déjà
	_stop(c)
	if not c.is_inside_tree():
		if free_after:
			c.queue_free()
		else:
			c.visible = false
		return
	c.set_meta(META_LEAVING, true)
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void: _apply(c, leave_at(t, slide), self_placed), 0.0, LEAVE_TIME, LEAVE_TIME)
	tw.tween_callback(func() -> void:
		_finish(c, self_placed)
		if free_after:
			c.queue_free()
		else:
			c.visible = false)
	c.set_meta(META_TWEEN, tw)


## Fondu seul (un fond assombri, un écran entier) : même durée et même courbe qu'une entrée, sans glisser ni grandir.
static func fade_in(c: CanvasItem) -> void:
	if c != null:
		c.set_meta(META_NO_ZOOM, true)
		enter(c, Vector2.ZERO)


static func fade_out(c: CanvasItem, free_after := false) -> void:
	if c != null:
		c.set_meta(META_NO_ZOOM, true)
		leave(c, free_after, Vector2.ZERO)


## Est-il en train de s'en aller ?
static func is_leaving(c: CanvasItem) -> bool:
	return c != null and bool(c.get_meta(META_LEAVING, false))


## Mise en avant : un petit gonflement (un nombre qui change, un objectif qui arrive).
static func pulse(c: CanvasItem, peak := PULSE_PEAK) -> void:
	if c == null or not c.is_inside_tree() or not ("scale" in c):
		return
	var key := "ui_motion_pulse"
	var old: Variant = (c.get_meta(key) if c.has_meta(key) else null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var base: Vector2 = c.get_meta(key + "_base", c.get("scale"))
	c.set_meta(key + "_base", base)
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void: c.set("scale", base * pulse_at(t, peak)), 0.0, PULSE_TIME, PULSE_TIME)
	tw.tween_callback(func() -> void:
		c.set("scale", base)
		c.remove_meta(key + "_base"))
	c.set_meta(key, tw)


## Fait défiler un nombre : la propriété `property` de `target` passe de `from` à `to` en 0,6 s (chiffres qui
## défilent). `on_step` est appelé à chaque pas (pour redessiner). Renvoie le tween (ou null hors de l'arbre : la
## valeur est posée directement).
static func count(target: Node, property: StringName, from: float, to: float, on_step := Callable()) -> Tween:
	var key := "ui_motion_count_" + String(property)
	var old: Variant = (target.get_meta(key) if target.has_meta(key) else null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	if not target.is_inside_tree() or is_equal_approx(from, to):
		target.set(property, to)
		if on_step.is_valid():
			on_step.call()
		return null
	var tw := target.create_tween()
	tw.tween_method(func(t: float) -> void:
		target.set(property, count_at(from, to, t))
		if on_step.is_valid():
			on_step.call(), 0.0, COUNT_TIME, COUNT_TIME)
	target.set_meta(key, tw)
	return tw


## Le décalage en cours d'un élément qui se place lui-même (Vector2.ZERO au repos).
static func offset(c: CanvasItem) -> Vector2:
	return c.get_meta(META_OFFSET, Vector2.ZERO) if c != null else Vector2.ZERO


static func _stop(c: CanvasItem) -> void:
	var old: Variant = (c.get_meta(META_TWEEN) if c.has_meta(META_TWEEN) else null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	c.remove_meta(META_TWEEN)
	c.remove_meta(META_LEAVING)
	if c is Control and c.has_meta(META_REST):  # revient à sa place avant de repartir
		(c as Control).position = c.get_meta(META_REST)
		c.remove_meta(META_REST)
	if c is Control and c.has_meta(META_SCALE):
		(c as Control).scale = c.get_meta(META_SCALE)
		c.remove_meta(META_SCALE)


## La mise en page déplace un élément, même pendant son entrée ou sa sortie : sa place de repos change, le glissement
## en cours s'y ajoute (sans cela, l'animation le remettait chaque image à son ancienne place : la fiche cartonnée
## restait sous le pense-bête qui s'allongeait, essai du chapitre du 04/12).
static func place(c: Control, at: Vector2) -> void:
	if c.has_meta(META_REST):
		var off := c.position - (c.get_meta(META_REST) as Vector2)
		c.set_meta(META_REST, at)
		c.position = at + off
	else:
		c.position = at


## La place de repos d'un élément (sans le glissement d'une entrée ou d'une sortie en cours).
static func rest_position(c: Control) -> Vector2:
	return c.get_meta(META_REST) if c.has_meta(META_REST) else c.position


static func _apply(c: CanvasItem, s: Dictionary, self_placed: bool) -> void:
	c.modulate.a = float(s["alpha"])
	var off: Vector2 = s["offset"]
	if self_placed or not (c is Control):
		c.set_meta(META_OFFSET, off)
	elif off != Vector2.ZERO or c.has_meta(META_REST):  # (un fondu seul ne touche pas à la place : sa mise en page reste libre)
		var ctrl := c as Control
		if not c.has_meta(META_REST):
			c.set_meta(META_REST, ctrl.position)
		ctrl.position = (c.get_meta(META_REST) as Vector2) + off
	if c is Control and not c.has_meta(META_NO_ZOOM):
		if not c.has_meta(META_SCALE):
			c.set_meta(META_SCALE, (c as Control).scale)
		(c as Control).scale = (c.get_meta(META_SCALE) as Vector2) * float(s["scale"])


static func _finish(c: CanvasItem, self_placed: bool) -> void:
	c.modulate.a = 1.0
	if c is Control:
		if c.has_meta(META_SCALE):
			(c as Control).scale = c.get_meta(META_SCALE)
		if c.has_meta(META_REST) and not self_placed:
			(c as Control).position = c.get_meta(META_REST)
	c.remove_meta(META_SCALE)
	c.remove_meta(META_NO_ZOOM)
	c.remove_meta(META_REST)
	c.remove_meta(META_OFFSET)
	c.remove_meta(META_TWEEN)
	c.remove_meta(META_LEAVING)
