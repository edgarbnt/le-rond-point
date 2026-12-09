class_name PaperSlip
extends RefCounted
## Le papier de l'interface : un vrai bout de papier posé sur l'écran, pas un cadre d'application. Partagé par la ligne
## d'objectif, les notifications et l'étape de la carte (charte 3.10 : « pas de cadre à liseré » ; retour de l'auteur
## du 09/12/2026 : « le liseré rouge vertical fait très IA »).
##
##   PaperSlip.draw_slip(self, Rect2(Vector2.ZERO, size))          le papier, son ombre, et un morceau de scotch
##   PaperSlip.draw_box(self, at, done, k)                          la case de formulaire, cochée à l'encre verte
##
## Fonctions pures de dessin : elles dessinent sur le `CanvasItem` donné, dans son repère.

const PAPER := Color("f3ead6")
const EDGE := Color("dccdac")
const TAPE := Color(0.90, 0.85, 0.68, 0.78)  ## du ruban adhésif mat, un peu jauni
const INK := Color("2b2a26")
const GREEN_INK := Color("3f8a4f")
const BOX := 13.0  ## (pixels) le côté d'une case


## Le papier : l'ombre douce, la feuille, son bord un peu plus foncé, un léger dégradé (la lumière vient d'en haut),
## et un morceau de scotch en travers du coin en haut à gauche (`tape` : false pour une feuille posée sans).
static func draw_slip(ci: CanvasItem, r: Rect2, alpha := 1.0, tape := true, paper := PAPER) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(2, 5), r.size), Color(0, 0, 0, 0.10 * alpha))  # l'ombre, large et douce
	ci.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.12 * alpha))
	var top := Color(paper.lightened(0.04), alpha)
	var bottom := Color(paper.darkened(0.035), alpha)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	ci.draw_rect(r, Color(EDGE, alpha), false, 1.0)
	if tape:
		draw_tape(ci, r.position + Vector2(8, 3), deg_to_rad(-38.0), alpha)


## Un morceau de scotch, centré sur `at`, tourné de `angle` : translucide, aux bouts un peu dentelés.
static func draw_tape(ci: CanvasItem, at: Vector2, angle: float, alpha := 1.0) -> void:
	var half := Vector2(26, 8)
	var pts := PackedVector2Array()
	for i in 5:  # le bord du haut, puis le bout droit dentelé, le bas, le bout gauche dentelé
		pts.append(Vector2(lerpf(-half.x, half.x, i / 4.0), -half.y))
	for i in 4:
		pts.append(Vector2(half.x + (1.5 if i % 2 == 0 else -1.0), lerpf(-half.y, half.y, (i + 1) / 4.0)))
	for i in 5:
		pts.append(Vector2(lerpf(half.x, -half.x, i / 4.0), half.y))
	for i in 3:
		pts.append(Vector2(-half.x + (1.5 if i % 2 == 0 else -1.0), lerpf(half.y, -half.y, (i + 1) / 4.0)))
	var t := Transform2D(angle, at)
	ci.draw_colored_polygon(t * pts, Color(TAPE, TAPE.a * alpha))
	var edge := t * pts
	edge.append(edge[0])
	ci.draw_polyline(edge, Color(0.55, 0.48, 0.32, 0.35 * alpha), 1.0, true)
	ci.draw_line(t * Vector2(-half.x, -half.y + 1.0), t * Vector2(half.x, -half.y + 1.0), Color(1, 1, 1, 0.35 * alpha), 1.0)


## La case de formulaire, son coin haut-gauche en `at` : un carré d'encre ; `done` : cochée d'un trait vert, tracé
## en `k` (0 à 1 : la coche s'écrit).
static func draw_box(ci: CanvasItem, at: Vector2, done: bool, k := 1.0, alpha := 1.0) -> void:
	ci.draw_rect(Rect2(at, Vector2(BOX, BOX)), Color(INK, 0.75 * alpha), false, 1.4)
	if not done or k <= 0.0:
		return
	var a := at + Vector2(2.5, 7.0)
	var b := at + Vector2(5.5, 11.0)
	var c := at + Vector2(BOX + 2.5, -2.5)  # (la coche déborde un peu de la case, comme à la main)
	var first := clampf(k / 0.35, 0.0, 1.0)
	var second := clampf((k - 0.35) / 0.65, 0.0, 1.0)
	var ink := Color(GREEN_INK, alpha)
	ci.draw_line(a, a.lerp(b, first), ink, 2.4, true)
	if second > 0.0:
		ci.draw_line(b, b.lerp(c, second), ink, 2.4, true)
