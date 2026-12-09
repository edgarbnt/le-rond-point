extends RefCounted
## La destination (scripts/ui/map/destination.gd, ticket #368 ; l'épingle du #274 avant elle) : l'itinéraire suit les
## rues sans traverser un bâtiment, les marques au sol sont devant le joueur et s'effacent en arrivant, la carte pose et
## enlève une destination. Et la flèche du bord de l'écran ne passe jamais sur un autre élément d'interface,
## qu'on le lui ait dit ou non (essai du chapitre de la PR #352 : la flèche sur une notification du haut de l'écran).

const PinScript := preload("res://scripts/ui/map/destination.gd")
const NavScript := preload("res://scripts/core/nav_grid.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const ScreenScript := preload("res://scripts/ui/map/map_screen.gd")

var tree: SceneTree


func test_la_fleche_evite_une_notification() -> String:
	var hud := CanvasLayer.new()
	hud.layer = 5
	tree.root.add_child(hud)
	var pin: Control = PinScript.new()
	hud.add_child(pin)
	var notes := CanvasLayer.new()
	notes.layer = 20
	tree.root.add_child(notes)
	var note := ColorRect.new()  # (une notification en haut, au milieu)
	note.position = Vector2(455, 22)
	note.size = Vector2(369, 37)
	note.draw.connect(func() -> void: pass)  # (elle dessine : un élément, pas un conteneur)
	notes.add_child(note)
	await tree.process_frame
	var screen := Vector2(1280, 720)
	var msg := ""
	for x: float in [470.0, 640.0, 800.0]:
		var at: Vector2 = pin._clear_of(Vector2(x, 46.0), screen)
		if note.get_global_rect().grow(PinScript.ARROW_CLEAR - 1.0).has_point(at):
			msg = "la flèche reste sur la notification (%s)" % str(at)
	var far: Vector2 = pin._clear_of(Vector2(46.0, 400.0), screen)
	if msg == "" and far != Vector2(46.0, 400.0):
		msg = "loin de tout, la flèche ne doit pas bouger"
	hud.queue_free()
	notes.queue_free()
	await tree.process_frame
	return msg


## Les marques au sol : toutes devant le joueur, sur les quinze mètres suivants, une tous les 1,2 m, en fondu près des
## pieds ; plus aucune quand on arrive ; elles suivent le chemin dans ses tournants.
func test_les_marques_sont_devant_le_joueur() -> String:
	var route: Array[Vector3] = [Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(20, 0, 20)]
	var me := Vector3(10, 0, 0.4)
	var marks: Array = PinScript.marks_along(route, me, 0.3)
	if marks.is_empty():
		return "des marques devant le joueur"
	for mk: Dictionary in marks:
		var s: float = PinScript.progress_on(route, mk["at"])
		if s <= 10.0 or s > 10.0 + PinScript.AHEAD + 0.01:
			return "une marque hors des 15 m devant (%.1f m)" % s
		if PinScript.distance_to_route(route, mk["at"]) > 0.01:
			return "une marque hors du chemin"
	if absf(float(marks[0]["alpha"])) > 0.5:
		return "la première marque naît en fondu (%.2f)" % marks[0]["alpha"]
	var turned := false
	for mk: Dictionary in marks:
		if (mk["dir"] as Vector3).dot(Vector3(0, 0, 1)) > 0.99:
			turned = true
	if not turned:
		return "après le tournant, les marques suivent la nouvelle rue"
	var near_end: Array = PinScript.marks_along(route, Vector3(20, 0, 19), 0.0)
	if not near_end.is_empty():
		return "en arrivant, plus de marque (%d)" % near_end.size()
	if absf(PinScript.route_length(route) - 40.0) > 0.001:
		return "la longueur du chemin"
	return ""


## Dans le vrai village, l'itinéraire d'un lieu à l'autre suit des cases libres : aucun de ses segments ne traverse un
## bâtiment (le chemin de la carte et celui du sol sont le même).
func test_l_itineraire_ne_traverse_aucun_batiment() -> String:
	var village: Node3D = VillageScript.new()
	tree.root.add_child(village)
	await tree.process_frame
	await tree.physics_frame
	var nav: NavGrid = NavScript.build(village, false)
	var lieux: Array = MapPoints.data()["lieux"]
	var msg := ""
	var tried := 0
	for i in lieux.size():
		var a: Array = lieux[i]["centre"]
		var b: Array = lieux[(i + 3) % lieux.size()]["centre"]
		var route: Array[Vector3] = nav.path(Vector3(a[0], 0, a[1]), Vector3(b[0], 0, b[1]))
		if route.size() < 2:
			continue
		tried += 1
		for j in route.size() - 1:
			if not nav.segment_free(route[j], route[j + 1], 0.0):
				msg = "de %s à %s, un segment traverse un obstacle (%s → %s)" % [lieux[i]["id"],
					lieux[(i + 3) % lieux.size()]["id"], route[j], route[j + 1]]
				break
		if msg != "":
			break
	village.queue_free()
	await tree.process_frame
	if msg == "" and tried < lieux.size() / 2:
		msg = "la plupart des lieux se rejoignent (%d sur %d)" % [tried, lieux.size()]
	return msg


## Sur la carte : un clic droit sur le sol pose une destination libre ; un clic droit dessus l'enlève ; « y aller »
## sur une cible de la mission en fait une destination de la mission.
func test_la_carte_pose_et_enleve_la_destination() -> String:
	var dest: Control = PinScript.new()
	tree.root.add_child(dest)
	var ms: Control = ScreenScript.new()
	tree.root.add_child(ms)
	ms.size = Vector2(1280, 720)
	await tree.process_frame
	ms._inner = ms.sheet_rect().grow(-14.0)
	var at := Vector2(500, 400)
	var msg := ""
	ms.go_to_ground(at)
	if not dest.has_pin() or dest.kind != PinScript.FREE:
		msg = "le clic droit pose une destination libre"
	elif ms.map_to_screen(MapRender.world_to_map(dest.target)).distance_to(at) > 1.0:
		msg = "la destination est là où l'on a cliqué"
	else:
		ms.go_to_ground(at + Vector2(3, 2))
		if dest.has_pin():
			msg = "un clic droit sur la destination l'enlève"
	if msg == "":
		ms.go_to({"sorte": "mission", "monde": Vector3(3, 0, 4), "nom": "Glisser le projet"})
		if not dest.has_pin() or dest.kind != PinScript.MISSION or dest.label != "Glisser le projet":
			msg = "y aller sur une cible de la mission (%s, %s)" % [dest.kind, dest.label]
		ms.go_to({"sorte": "mission", "monde": Vector3(3, 0, 4), "nom": "Glisser le projet"})
		if msg == "" and dest.has_pin():
			msg = "recliquer y aller enlève la destination"
	ms.free()
	dest.free()
	return msg


## Même quand un grand élément couvre tout le bord (l'écran de la carte, audit de la capture 53i), la flèche reste dans
## l'écran.
func test_la_fleche_reste_dans_l_ecran() -> String:
	var hud := CanvasLayer.new()
	tree.root.add_child(hud)
	var pin: Control = PinScript.new()
	hud.add_child(pin)
	var cover := ColorRect.new()  # (un élément qui prend tout l'écran)
	cover.size = Vector2(1280, 720)
	cover.draw.connect(func() -> void: pass)
	hud.add_child(cover)
	await tree.process_frame
	var screen := Vector2(1280, 720)
	var msg := ""
	for start: Vector2 in [Vector2(46, 46), Vector2(640, 674), Vector2(1234, 300)]:
		var at: Vector2 = pin._clear_of(start, screen)
		if not Rect2(Vector2.ZERO, screen).grow(-PinScript.EDGE + 0.5).has_point(at):
			msg = "la flèche sort de l'écran (%s, depuis %s)" % [str(at), str(start)]
			break
	hud.queue_free()
	await tree.process_frame
	return msg
