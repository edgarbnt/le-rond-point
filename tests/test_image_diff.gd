extends RefCounted
## La comparaison des captures (ticket #164) : sur des images construites à la main.

const ID := preload("res://scripts/core/image_diff.gd")

var tree: SceneTree


func _plain(w: int, h: int, c: Color) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(c)
	return img


func test_deux_images_identiques() -> String:
	var r: Dictionary = ID.compare(_plain(20, 10, Color.WHITE), _plain(20, 10, Color.WHITE))
	if int(r["changes"]) != 0 or float(r["part"]) != 0.0:
		return "aucun pixel ne devrait changer : %s" % r["changes"]
	return ""


func test_les_pixels_changes_et_leur_zone() -> String:
	var a := _plain(20, 10, Color.WHITE)
	var b := _plain(20, 10, Color.WHITE)
	b.fill_rect(Rect2i(4, 2, 3, 5), Color.BLACK)  # 15 pixels
	var r: Dictionary = ID.compare(a, b)
	if int(r["changes"]) != 15:
		return "15 pixels changés attendus, %d" % r["changes"]
	if r["zone"] != Rect2i(4, 2, 3, 5):
		return "zone attendue (4,2) 3x5 : %s" % r["zone"]
	if not is_equal_approx(float(r["part"]), 15.0 / 200.0):
		return "part : %f" % r["part"]
	var diff: Image = r["image"]
	if diff.get_pixel(5, 3).r < 0.8 or diff.get_pixel(5, 3).g > 0.3:
		return "un pixel changé doit être rouge sur l'image de différence : %s" % diff.get_pixel(5, 3)
	if absf(diff.get_pixel(0, 0).r - diff.get_pixel(0, 0).g) > 0.01:
		return "un pixel inchangé doit être gris : %s" % diff.get_pixel(0, 0)
	return ""


func test_le_seuil_ignore_les_arrondis() -> String:
	var a := _plain(8, 8, Color8(100, 100, 100))
	var b := _plain(8, 8, Color8(105, 100, 96))  # moins de 12/255 d'écart
	if int(ID.compare(a, b)["changes"]) != 0:
		return "un écart de quelques niveaux ne doit pas compter"
	if int(ID.compare(a, _plain(8, 8, Color8(140, 100, 100)))["changes"]) != 64:
		return "un écart de 40 niveaux doit compter"
	return ""


func test_tailles_differentes() -> String:
	var r: Dictionary = ID.compare(_plain(8, 8, Color.WHITE), _plain(10, 8, Color.WHITE))
	if not r["tailles_differentes"] or float(r["part"]) != 1.0:
		return "deux tailles différentes : toute l'image a changé"
	return ""
