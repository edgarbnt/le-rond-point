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
	if msg == "" and (c.phase != c.index_of("bordures") or not quests.is_finished()):
		msg = "zones creusées : les bordures attendent (phase %d)" % c.phase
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


# ---------------------------------------------------------------- de la phase 3 au rond-point fini (ticket #176)

const RelationsForChantier := preload("res://scripts/world/relations.gd")


func _world() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var props: Node3D = PropsForChantier.new()
	world.add_child(props)
	var rel: Node = RelationsForChantier.new()
	world.add_child(rel)
	var c: Node3D = ChantierScript.new()
	world.add_child(c)
	return {"world": world, "props": props, "rel": rel, "c": c}


## Pose chaque objet livré de la phase en cours sur son emplacement, et laisse le chantier vérifier.
func _place_all(c: Node3D, props: Node3D, kind: String) -> void:
	var slots: Array = c.spots(c.phase)
	var k := 0
	for p in props.all():
		if p.kind == kind and k < slots.size():
			p.freeze = true
			p.global_position = Vector3(slots[k].x, 0.3, slots[k].y)
			k += 1
	c._check = 1.0
	c._process(0.0)


func test_des_bordures_au_rond_point_fini_avec_la_fontaine() -> String:
	var w := _world()
	var c: Node3D = w["c"]
	var props: Node3D = w["props"]
	w["rel"].record(1, "monique", "aide")  # Monique soutient le projet : elle aura sa fontaine
	c.begin("bordures")
	var msg := ""
	var kerbs: int = props.all().filter(func(p: Prop) -> bool: return p.kind == "bordure").size()
	if kerbs != c.spots(c.phase).size():
		msg = "les bordures sont livrées (%d)" % kerbs
	_place_all(c, props, "bordure")
	var left: int = props.all().filter(func(p: Prop) -> bool: return p.kind == "bordure").size()
	if msg == "" and (c.phase != c.index_of("enrobe") or left != 0):
		msg = "bordures posées : elles sont scellées (reste %d) et l'enrobé commence (phase %d)" % [left, c.phase]
	for i in c.spots(c.phase).size():  # le rouleau passe partout
		c.mark_done(i)
	if msg == "" and c.phase != c.index_of("centre"):
		msg = "enrobé roulé : le centre (phase %d)" % c.phase
	c.begin("centre")  # la quête commence la phase : les jardinières sont livrées
	_place_all(c, props, "fleurs")
	if msg == "" and (not c.finished() or not c.fountain):
		msg = "jardinières posées : le rond-point est fini, avec la fontaine (phase %d, fontaine %s)" % [c.phase, c.fountain]
	var saved: Dictionary = c.snapshot()
	w["world"].queue_free()
	await tree.process_frame
	if msg == "":
		var again: Node3D = ChantierScript.new()
		again.restore(saved)
		if not again.finished() or not again.fountain:
			msg = "repris d'une sauvegarde, le rond-point est toujours là (%s)" % saved
		again.free()
	return msg


func test_sans_monique_pas_de_fontaine() -> String:
	var w := _world()
	var c: Node3D = w["c"]
	c.begin("centre")
	_place_all(c, w["props"], "fleurs")
	var msg := "" if c.finished() and not c.fountain else "Monique n'est pas convaincue : un massif, pas de fontaine"
	w["world"].queue_free()
	await tree.process_frame
	return msg


# ---------------------------------------------------------------- l'inauguration (ticket #177)

func test_couper_le_ruban_inaugure_et_finit_le_chapitre() -> String:
	var w := _world()
	var c: Node3D = w["c"]
	var quests: Node = QuestsForChantier.new()
	w["world"].add_child(quests)
	var q := {"id": "t", "titre": "T", "etapes": [{"id": "i", "objectifs": [
		{"id": "ruban", "texte": "Couper", "condition": {"type": "evenement", "nom": "ruban_coupe"}}]}]}
	quests.start_data("t", q)
	c.cut_ribbon(1)
	var msg := ""
	if c.inaugurated:
		msg = "pas d'inauguration avant la fin du chantier"
	c.restore({"phase": c.phases.size()})
	c.cut_ribbon(1)
	if msg == "" and (not c.inaugurated or not quests.is_finished()):
		msg = "le ruban coupé : inauguré, quête finie (%s, %s)" % [c.inaugurated, quests.is_finished()]
	if msg == "" and not str(c.report).contains("CHAPITRE CLOS"):  # (le rapport du bilan, en JSON : ticket #292)
		msg = "le bilan du chapitre s'affiche : « %s »" % c.report
	c.report_time = 0.0
	c._report_left = 0.0
	c._process(0.1)
	if msg == "" and c.report != "":
		msg = "le bilan se range : le monde reste ouvert"
	w["world"].queue_free()
	await tree.process_frame
	return msg


## Entre deux phases, le rouleau laissé sur l'anneau retourne à sa place (il coinçait les jardinières, essai du chapitre,
## ticket #286) ; un engin qu'on conduit, ou celui de la phase qui commence, ne bouge pas.
func test_les_engins_laisses_sur_le_chantier_retournent_a_leur_place() -> String:
	var v: Node = (load("res://scripts/world/vehicles.gd") as GDScript).new()
	tree.root.add_child(v)
	var site: Node3D = ChantierScript.new()
	tree.root.add_child(site)
	var copy: Dictionary = v.state.duplicate(true)
	copy["rouleau"]["position"] = Vector3(8.7, 0, 3.7)
	copy["pelleteuse"]["position"] = Vector3(6.0, 0, 2.0)
	v.state = copy
	site.phase = site.index_of("enrobe")
	site.begin("enrobe")
	var msg := ""
	if (v.state["rouleau"]["position"] as Vector3).distance_to(Vector3(8.7, 0, 3.7)) > 0.01:
		msg = "le rouleau de la phase qui commence ne bouge pas"
	elif (v.state["pelleteuse"]["position"] as Vector3).distance_to(v.DEFS["pelleteuse"]["position"]) > 0.01:
		msg = "la pelleteuse laissée sur le chantier retourne à sa place"
	else:
		site.begin("centre")
		if (v.state["rouleau"]["position"] as Vector3).distance_to(v.DEFS["rouleau"]["position"]) > 0.01:
			msg = "le rouleau laissé sur l'anneau retourne à sa place"
	site.free()
	v.free()
	return msg
