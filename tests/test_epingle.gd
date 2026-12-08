extends RefCounted
## L'épingle (scripts/ui/world_pin.gd) : la flèche du bord de l'écran ne passe jamais sur un autre élément d'interface,
## qu'on le lui ait dit ou non (essai du chapitre de la PR #352 : la flèche sur une notification du haut de l'écran).

const PinScript := preload("res://scripts/ui/world_pin.gd")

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
