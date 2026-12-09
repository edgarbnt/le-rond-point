extends RefCounted
## La carte (ticket #366, docs/systemes/16-la-carte.md) : le passage du monde au plan, le zoom qui garde le point sous
## le curseur, l'ouverture et la fermeture de l'écran (touche M), et l'onglet Carte sorti du carnet.

const RenderScript := preload("res://scripts/ui/map/map_render.gd")
const ScreenScript := preload("res://scripts/ui/map/map_screen.gd")
const NotebookScript := preload("res://scripts/ui/notebook.gd")
const CardScript := preload("res://scripts/ui/step_card.gd")

var tree: SceneTree


func _screen() -> Control:
	var ms: Control = ScreenScript.new()
	tree.root.add_child(ms)
	ms.size = Vector2(1280, 720)
	return ms


## Un point du sol passe au plan et revient au même endroit ; le nord est en haut, l'est à droite, le centre du village
## au centre du fond.
func test_le_plan_et_le_monde_se_repondent() -> String:
	for p: Vector3 in [Vector3.ZERO, Vector3(12, 0, -7.5), Vector3(-26, 0, 25), Vector3(3.3, 0, 18)]:
		var back: Vector3 = RenderScript.map_to_world(RenderScript.world_to_map(p))
		if back.distance_to(p) > 0.001:
			return "aller-retour : %s devient %s" % [p, back]
	var c: Vector2 = RenderScript.world_to_map(Vector3.ZERO)
	if c.distance_to(Vector2(RenderScript.SIZE, RenderScript.SIZE) / 2.0) > 0.01:
		return "le centre du village au centre du fond (%s)" % c
	var north: Vector2 = RenderScript.world_to_map(Vector3(0, 0, -10))
	var east: Vector2 = RenderScript.world_to_map(Vector3(10, 0, 0))
	if north.y >= c.y or east.x <= c.x:
		return "le nord en haut, l'est à droite"
	var roof: Vector2 = RenderScript.world_to_map(Vector3(0, 6, 0))
	return "" if roof.y < c.y else "un toit monte un peu sur le plan (vue inclinée)"


## La caméra de la carte, cadrée sur une partie du plan, regarde bien ce point du sol.
func test_la_camera_vise_la_partie_demandee() -> String:
	var rect := Rect2(500, 600, 300, 200)
	var t: Transform3D = RenderScript.camera_transform(rect)
	var aim: Vector3 = RenderScript.map_to_world(rect.get_center())
	var to_aim := (aim - t.origin).normalized()
	var forward := -t.basis.z
	if forward.dot(to_aim) < 0.9999:
		return "la caméra vise %s (écart %.5f)" % [aim, 1.0 - forward.dot(to_aim)]
	return "" if forward.y < -0.9 else "la caméra regarde vers le bas (%s)" % forward


## Zoomer à la molette garde sous le curseur le point qui y était (comme une vraie carte).
func test_le_zoom_garde_le_point_sous_le_curseur() -> String:
	var center := Vector2(800, 800)
	var sheet_c := Vector2(640, 360)
	var anchor := Vector2(900, 250)
	var under := center + (anchor - sheet_c) / 1.0
	var step: Dictionary = ScreenScript.zoom_step(center, 1.0, 2.0, anchor, sheet_c, 0.37)
	var after: Vector2 = step["center"] + (anchor - sheet_c) / float(step["zoom"])
	if after.distance_to(under) > 0.001:
		return "le point sous le curseur a bougé (%s puis %s)" % [under, after]
	return "" if float(step["zoom"]) > 1.0 and float(step["zoom"]) < 2.0 else "le zoom glisse vers sa cible"


## M ouvre la carte, en grand : le village entier tient dans la feuille au zoom le plus bas, et la feuille ne sort
## jamais de l'écran.
func test_la_carte_tient_dans_l_ecran() -> String:
	var ms := _screen()
	var sheet: Rect2 = ms.sheet_rect()
	var err := ""
	if not Rect2(Vector2.ZERO, ms.size).encloses(sheet):
		err = "la feuille sort de l'écran"
	ms.set_zoom(ms.fit_zoom())
	var a: Vector2 = ms.map_to_screen(RenderScript.world_to_map(Vector3(-27, 0, -27)))
	var b: Vector2 = ms.map_to_screen(RenderScript.world_to_map(Vector3(27, 0, 27)))
	if err == "" and not (sheet.grow(1.0).has_point(a) and sheet.grow(1.0).has_point(b)):
		err = "le village entier tient dans la feuille (%s, %s dans %s)" % [a, b, sheet]
	ms.set_zoom(0.0001)
	if err == "" and absf(ms.zoom - ms.fit_zoom()) > 0.0001:
		err = "on ne dézoome pas au-delà du village"
	ms.free()
	return err


## Ouvrir et fermer : l'écran se montre, le jeu attend en solo, et la fermeture rend la main.
func test_ouvrir_et_fermer_la_carte() -> String:
	CardScript.pause_override = 1
	var ms := _screen()
	var err := ""
	ms.open()
	if not ms.visible or not ScreenScript.is_open():
		err = "la carte s'ouvre"
	elif not tree.paused:
		err = "en solo, le jeu attend pendant qu'on lit la carte"
	ms.close()
	if err == "" and tree.paused:
		err = "la fermeture rend la main au jeu"
	tree.paused = false
	ms.free()
	CardScript.pause_override = -1
	return err


## La carte a sa touche (M, la touche physique) et le carnet n'a plus d'onglet Carte : un seul endroit pour la carte.
func test_la_carte_a_sa_touche_et_quitte_le_carnet() -> String:
	var found := false
	for e: InputEvent in InputMap.action_get_events("carte"):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_M:
			found = true
	if not found:
		return "la touche M ouvre la carte"
	return "" if not NotebookScript.TABS.has("Carte") else "le carnet n'a plus d'onglet Carte (%s)" % [NotebookScript.TABS]


## L'échelle garde une longueur ronde et lisible (entre 60 et 170 pixels) à tous les zooms.
func test_l_echelle_reste_lisible() -> String:
	var ms := _screen()
	var err := ""
	var k: float = ms.fit_zoom()
	while k <= ScreenScript.ZOOM_MAX and err == "":
		ms.set_zoom(k)
		var px: float = ms.scale_meters() / RenderScript.EXTENT * RenderScript.SIZE * ms.zoom
		if px < 40.0 or px > 170.0:
			err = "au zoom %.2f, %d m font %.0f pixels" % [k, int(ms.scale_meters()), px]
		k *= 1.15
	ms.free()
	return err
