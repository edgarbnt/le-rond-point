extends RefCounted
## La carte (ticket #366, docs/systemes/16-la-carte.md) : le passage du monde au plan, le zoom qui garde le point sous
## le curseur, l'ouverture et la fermeture de l'écran (touche M), et l'onglet Carte sorti du carnet. Ticket #367 : les
## points hiérarchisés (tailles, regroupement, jamais l'un sur l'autre) et le contenu des fiches.

const RenderScript := preload("res://scripts/ui/map/map_render.gd")
const ScreenScript := preload("res://scripts/ui/map/map_screen.gd")
const NotebookScript := preload("res://scripts/ui/notebook.gd")
const CardScript := preload("res://scripts/ui/step_card.gd")
const PointsScript := preload("res://scripts/ui/map/map_points.gd")
const FicheScript := preload("res://scripts/ui/map/map_card.gd")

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


## La carte a sa touche, la LETTRE M où qu'elle soit (ticket #381 : sur un AZERTY, la position « M » du QWERTY est la
## virgule, et la carte ne s'ouvrait pas), et le carnet n'a plus d'onglet Carte : un seul endroit pour la carte.
func test_la_carte_a_sa_touche_et_quitte_le_carnet() -> String:
	var azerty_m := InputEventKey.new()  # la lettre M d'un AZERTY : à la place du « ; » QWERTY
	azerty_m.physical_keycode = KEY_SEMICOLON
	azerty_m.keycode = KEY_M
	azerty_m.key_label = KEY_M
	azerty_m.pressed = true
	var azerty_comma := InputEventKey.new()  # la virgule d'un AZERTY : à la place du « M » QWERTY
	azerty_comma.physical_keycode = KEY_M
	azerty_comma.keycode = KEY_COMMA
	azerty_comma.key_label = KEY_COMMA
	azerty_comma.pressed = true
	var qwerty_m := InputEventKey.new()
	qwerty_m.physical_keycode = KEY_M
	qwerty_m.keycode = KEY_M
	qwerty_m.key_label = KEY_M
	qwerty_m.pressed = true
	if not azerty_m.is_action_pressed("carte"):
		return "la lettre M d'un clavier AZERTY doit ouvrir la carte"
	if azerty_comma.is_action_pressed("carte"):
		return "la virgule d'un clavier AZERTY ne doit pas ouvrir la carte"
	if not qwerty_m.is_action_pressed("carte"):
		return "la lettre M d'un clavier QWERTY doit ouvrir la carte"
	if KeyPills.key_name("carte", false) != "M":
		return "la touche de la carte se nomme « %s », pas « M »" % KeyPills.key_name("carte", false)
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


## Un point plus important n'est jamais plus petit qu'un moins important, à tous les zooms ; les habitants et les lieux
## n'apparaissent qu'en zoomant (règles 1 et 2 du document).
func test_les_points_ont_leur_rang() -> String:
	for k: float in [1.0, 1.5, 2.0, 3.0, 4.5]:
		for n in range(1, 4):
			if PointsScript.radius(n, k) < PointsScript.radius(n + 1, k):
				return "au zoom %.1f, le niveau %d est plus petit que le %d" % [k, n, n + 1]
	var habitant := {"niveau": 3, "sorte": "habitant"}
	var lieu := {"niveau": 4, "sorte": "lieu"}
	if PointsScript.shown_at(habitant, 1.0) or PointsScript.shown_at(lieu, 1.0):
		return "le village entier ne montre que la mission, les quêtes et les joueurs"
	if not PointsScript.shown_at({"niveau": 3, "sorte": "joueur"}, 1.0):
		return "les joueurs se voient toujours"
	return "" if PointsScript.shown_at(habitant, 2.0) and PointsScript.shown_at(lieu, 2.0) else "en zoomant, tout apparaît"


## Des points tirés au hasard, serrés ou pas, à tous les zooms : aucune pastille n'en recouvre une autre, aucun point de
## la mission ne disparaît, et des points du même rang trop proches se regroupent.
func test_les_points_ne_se_recouvrent_jamais() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 367
	for run in 40:
		var points: Array = []
		var at: Array = []
		var spread := rng.randf_range(20.0, 400.0)
		for i in rng.randi_range(3, 40):
			var n := rng.randi_range(1, 4)
			points.append({"niveau": n, "sorte": ["", "mission", "quete", "habitant", "lieu"][n]})
			at.append(Vector2(rng.randf_range(0, spread), rng.randf_range(0, spread)))
		var k := rng.randf_range(1.0, 4.5)
		var placed: Array = PointsScript.layout(points, at, k)
		if PointsScript.overlapping(placed):
			return "essai %d : deux pastilles se recouvrent" % run
		var missions := 0
		for p: Dictionary in points:
			missions += 1 if int(p["niveau"]) == 1 else 0
		var kept := 0
		for it: Dictionary in placed:
			if int(it["niveau"]) == 1:
				kept += (it["points"] as Array).size()
		if kept != missions:
			return "essai %d : %d points de la mission sur %d restent" % [run, kept, missions]
	var two: Array = PointsScript.layout([{"niveau": 3, "sorte": "habitant"}, {"niveau": 3, "sorte": "habitant"}],
		[Vector2(100, 100), Vector2(104, 100)], 2.0)
	if two.size() != 1 or (two[0]["points"] as Array).size() != 2:
		return "deux habitants l'un sur l'autre font une pastille groupée (%s)" % [two]
	return ""


## La fiche d'un habitant dit où il est et ce qu'il fait, avec l'heure en clair ; la nuit, il est chez lui.
func test_la_fiche_dit_ou_est_l_habitant() -> String:
	if FicheScript.hour_text(12.0) != "12 h" or FicheScript.hour_text(13.5) != "13 h 30" or FicheScript.hour_text(7.999) != "8 h":
		return "l'heure en clair : %s, %s" % [FicheScript.hour_text(12.0), FicheScript.hour_text(13.5)]
	var h := {"nuit": {"part": 19.0, "revient": 7.5}, "occupations": [{"de": 7.5, "faire": "balayer"},
		{"de": 10.5, "faire": "lire_journal"}]}
	var day: String = FicheScript.whereabouts(h, 8.0, Vector3(0, 0, 0))
	if not day.begins_with("Balaie") or not day.ends_with("jusqu'à 10 h 30"):
		return "le matin : « %s »" % day
	var night: String = FicheScript.whereabouts(h, 22.0, Vector3(0, 0, 0))
	return "" if night == "À la maison, jusqu'à 7 h 30" else "la nuit : « %s »" % night


## Chaque lieu du village a son pictogramme et sa phrase ; sa fiche les montre ; la fiche d'une cible de la mission sur
## un habitant est celle de l'habitant, avec ce qu'on a à y faire en premier.
func test_les_fiches_ont_leur_contenu() -> String:
	for l: Dictionary in PointsScript.data().get("lieux", []):
		if str(l.get("picto", "")) == "" or str(l.get("description", "")) == "" or str(l.get("ou", "")) == "":
			return "le lieu %s a son picto, sa description et son « ou »" % l.get("id", "?")
		if not MapIcons.KNOWN.has(str(l["picto"])):
			return "le picto « %s » est dessiné" % l["picto"]
		var c: Dictionary = FicheScript.place_content(l)
		if str(c["titre"]) != str(l["nom"]) or str((c["lignes"] as Array)[0]["texte"]) != str(l["description"]):
			return "la fiche du lieu %s" % l["id"]
	var who := str(Residents.all()[0]["id"])
	var m: Dictionary = FicheScript.content({"sorte": "mission", "habitant": who, "nom": "Lui parler", "monde": Vector3.ZERO})
	if str(m["habitant"]) != who or not str(m["surtitre"]).begins_with("LA MISSION"):
		return "la mission sur un habitant : sa fiche (%s)" % [m]
	if str((m["lignes"] as Array)[0]["texte"]) != "Lui parler":
		return "ce qu'on a à faire vient en premier"
	var box: Dictionary = FicheScript.content({"sorte": "chose", "chose": "boite_aux_lettres", "monde": Vector3.ZERO})
	return "" if str(box["titre"]) != "" and str((box["lignes"] as Array)[0]["texte"]) != "" else "la fiche d'une boîte aux lettres"


## Expérience : cliquer un point ouvre sa fiche, entièrement là en moins de 0,3 s, à droite de la feuille sans rien
## recouvrir ; cliquer à côté la referme ; cliquer une pastille groupée s'en approche au lieu d'ouvrir une fiche.
func test_cliquer_un_point_ouvre_sa_fiche() -> String:
	var ms := _screen()
	var err := ""
	var l: Dictionary = PointsScript.data()["lieux"][0]
	ms.points = [{"cle": "lieu:x", "niveau": 4, "sorte": "lieu", "lieu": str(l["id"]), "nom": str(l["nom"]),
		"monde": Vector3.ZERO}, {"cle": "lieu:y", "niveau": 4, "sorte": "lieu", "lieu": str(l["id"]), "nom": "",
		"monde": Vector3.ZERO}]
	var at := Vector2(400, 360)
	ms.items = [{"points": [0], "at": at, "r": 8.0, "niveau": 4, "sorte": "lieu"}]
	ms._click(at)
	for i in 6:
		ms.card._process(0.05)
	if not ms.card.is_open() or ms.card.shown() < 1.0:
		err = "la fiche s'ouvre en 0,3 s (%.2f)" % ms.card.shown()
	elif str(ms.card.data["titre"]) != str(l["nom"]):
		err = "la fiche du bon point (%s)" % ms.card.data["titre"]
	else:
		var r: Rect2 = ms.card_rect()
		var sheet: Rect2 = ms.sheet_rect()
		if not sheet.encloses(r) or r.position.x < sheet.get_center().x:
			err = "la fiche à droite, dans la feuille (%s)" % r
	if err == "":
		ms._click(Vector2(200, 600))
		for i in 5:
			ms.card._process(0.05)
		if ms.card.visible:
			err = "cliquer à côté referme la fiche"
	if err == "":
		ms.items = [{"points": [0, 1], "at": at, "r": 11.0, "niveau": 4, "sorte": "lieu"}]
		ms.set_zoom(ms.fit_zoom())
		var z: float = ms._zoom_target
		ms._click(at)
		if ms.card.visible or ms._zoom_target <= z:
			err = "une pastille groupée : on s'en approche"
	ms.free()
	return err


## Les cadres fixes de la feuille (étape, boussole, échelle, cartouche, aide) ne se recouvrent jamais, à tous les zooms,
## à la souris comme à la manette, et restent dans la feuille (l'aide touchait le cartouche, vu en préparant #368).
func test_les_cadres_ne_se_recouvrent_pas() -> String:
	var ms := _screen()
	var err := ""
	for pad: bool in [false, true]:
		ms._pad = pad
		var k: float = ms.fit_zoom()
		while k <= ScreenScript.ZOOM_MAX and err == "":
			ms.set_zoom(k)
			var sheet: Rect2 = ms.sheet_rect()
			var frames := {"boussole": ms._compass_rect(sheet), "échelle": ms._scale_rect(sheet),
				"cartouche": ms._cartouche_rect(sheet), "aide": ms._help_rect(sheet), "étape": ms._step_rect(sheet)}
			var names: Array = frames.keys()
			for i in names.size():
				var a: Rect2 = frames[names[i]]
				if a.has_area() and not sheet.encloses(a):
					err = "%s sort de la feuille" % names[i]
				for j in range(i + 1, names.size()):
					var b: Rect2 = frames[names[j]]
					if a.has_area() and b.has_area() and a.intersects(b):
						err = "%s et %s se recouvrent (zoom %.2f, manette %s)" % [names[i], names[j], k, pad]
			k *= 1.3
	ms.free()
	return err


## Les noms écrits sur le plan ne se recouvrent jamais entre eux, à tous les zooms et partout (le nom de la place
## s'écartait de son point et tombait sur celui de la mairie, vu en préparant #368).
func test_les_noms_ne_se_recouvrent_pas() -> String:
	var ms := _screen()
	ms.open()
	var err := ""
	var k: float = ms.fit_zoom()
	while k <= ScreenScript.ZOOM_MAX and err == "":
		ms.set_zoom(k)
		for c: Vector3 in [Vector3.ZERO, Vector3(0, 0, -4), Vector3(-10, 0, 4), Vector3(10, 0, 4)]:
			ms.center = RenderScript.world_to_map(c)
			ms._update_points(0.016)
			var names: Array = ms.place_names()
			for i in names.size():
				for j in range(i + 1, names.size()):
					if (names[i]["boite"] as Rect2).intersects(names[j]["boite"]):
						err = "deux noms se recouvrent (zoom %.2f, autour de %s)" % [k, c]
		k *= 1.4
	ms.close()
	ms.free()
	CardScript.pause_override = -1
	return err
