extends RefCounted
## Le chantier du rond-point en phases (ticket #175).

const ChantierScript := preload("res://scripts/world/chantier.gd")
const QuestsForChantier := preload("res://scripts/core/quest_engine.gd")
const PropsForChantier := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func test_les_emplacements_font_un_cercle_autour_du_carrefour() -> String:
	var pts: Array = ChantierScript.spots_of({"nombre": 8, "rayon": 2.9}, Vector2(7, 3))
	if pts.size() != 8:
		return "8 marques attendues, %d" % pts.size()
	for p: Vector2 in pts:
		if absf(p.distance_to(Vector2(7, 3)) - 2.9) > 0.001:
			return "marque hors du cercle : %s" % p
	return ""


func test_poser_les_cones_acheve_le_balisage() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsForChantier.new()
	world.add_child(props)
	var c: Node3D = ChantierScript.new()
	world.add_child(c)
	var quests: Node = QuestsForChantier.new()
	world.add_child(quests)
	var q := {"id": "t", "titre": "T", "etapes": [
		{"id": "b", "au_debut": [{"type": "chantier", "phase": "baliser"}],
			"objectifs": [{"id": "b", "texte": "Baliser", "condition": {"type": "chantier", "phase": "baliser"}}]},
		{"id": "c", "au_debut": [{"type": "chantier", "phase": "creuser"}],
			"objectifs": [{"id": "c", "texte": "Creuser", "condition": {"type": "chantier", "phase": "creuser"}}]}]}
	quests.start_data("t", q)
	var msg := ""
	var cones := 0
	for p in props.all():
		cones += 1 if p.kind == "cone" else 0
	if c.phase != 0 or cones != 8:
		msg = "le balisage commence avec 8 cônes (phase %d, %d cônes)" % [c.phase, cones]
	var marks: Array = c.spots(0)
	var k := 0
	for p in props.all():  # chaque cône sur sa marque
		if p.kind == "cone" and k < marks.size():
			p.freeze = true
			p.global_position = Vector3(marks[k].x, 0.3, marks[k].y)
			k += 1
	c._check = 1.0
	c._process(0.0)
	quests._physics_process(0.1)
	if msg == "" and (c.phase != 1 or quests.step_index != 1):
		msg = "cônes posés : la phase « creuser » (phase %d, étape %d)" % [c.phase, quests.step_index]
	for i in c.spots(1).size():
		c.mark_done(i)
	quests._physics_process(0.1)
	if msg == "" and (not c.finished() or not quests.is_finished()):
		msg = "zones creusées : le chantier de #175 est fini (phase %d)" % c.phase
	world.queue_free()
	await tree.process_frame
	return msg


func test_un_cone_porte_ne_compte_pas() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsForChantier.new()
	world.add_child(props)
	var c: Node3D = ChantierScript.new()
	world.add_child(c)
	c.phase = 0
	var mark: Vector2 = c.spots(0)[0]
	var cone: Node = PropsForChantier.make_prop({"id": "cone_1", "type": "cone", "position": [mark.x, 0.3, mark.y]})
	props.add_child(cone)
	cone.freeze = true
	cone.carrier = 5  # dans les bras d'un joueur
	c._check = 1.0
	c._process(0.0)
	var msg := "" if c.done.is_empty() else "un cône porté au-dessus de la marque ne la fait pas"
	world.queue_free()
	await tree.process_frame
	return msg
