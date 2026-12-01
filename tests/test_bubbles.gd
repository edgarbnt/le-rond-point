extends RefCounted
## Bulles de dialogue sans chevauchement et écran de dialogue (ticket #193).

const DialogueScript := preload("res://scripts/ui/dialogue.gd")

var tree: SceneTree


func _any_overlap(rects: Array, at: Array) -> bool:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if Rect2(at[i], (rects[i] as Rect2).size).intersects(Rect2(at[j], (rects[j] as Rect2).size)):
				return true
	return false


func test_les_bulles_proches_s_empilent() -> String:
	var rects := [Rect2(500, 300, 300, 80), Rect2(520, 310, 300, 80), Rect2(540, 305, 300, 80)]
	var at: Array = DialogueScript.resolve(rects, Vector2(1280, 720))
	if _any_overlap(rects, at):
		return "des bulles se chevauchent encore : %s" % [at]
	if not (at[2] as Vector2).is_equal_approx(Vector2(540, 305)):
		return "la plus récente garde sa place"
	return ""


func test_en_haut_de_l_ecran_on_se_decale() -> String:
	var rects := [Rect2(600, 10, 300, 80), Rect2(640, 20, 300, 80), Rect2(940, 30, 300, 80)]
	var at: Array = DialogueScript.resolve(rects, Vector2(1280, 720))
	if _any_overlap(rects, at):
		return "des bulles se chevauchent encore : %s" % [at]
	for i in at.size():
		var r := Rect2(at[i], (rects[i] as Rect2).size)
		if r.position.x < 0 or r.position.y < 0 or r.end.x > 1280 or r.end.y > 720:
			return "bulle hors de l'écran : %s" % r
	return ""


func test_une_bulle_seule_ne_bouge_pas() -> String:
	var at: Array = DialogueScript.resolve([Rect2(100, 100, 300, 80)], Vector2(1280, 720))
	return "" if (at[0] as Vector2).is_equal_approx(Vector2(100, 100)) else "elle a bougé"
