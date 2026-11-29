extends RefCounted
## La pause déjeuner : pétanque et boulettes de papier (ticket #38).

const LunchScript := preload("res://scripts/world/lunch_break.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var state := GameState.new()
	world.add_child(state)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	var lunch: Node3D = LunchScript.new()
	world.add_child(lunch)
	return {"world": world, "state": state, "props": props, "lunch": lunch}


func _free(s: Dictionary) -> void:
	s["world"].queue_free()
	await tree.process_frame


func test_la_caisse_de_boules_ne_sort_que_pendant_la_pause() -> String:
	var s := _scene()
	var state: GameState = s["state"]
	var lunch: Node3D = s["lunch"]
	var props: Node3D = s["props"]
	var msg := ""
	state.hour = 10.0
	await tree.process_frame
	if lunch.open or props.count() != 0:
		msg = "à 10h, pas de caisse de boules"
	state.hour = 12.5
	await tree.process_frame
	await tree.process_frame
	if msg == "" and (not lunch.open or not lunch.crate.visible or props.count() != LunchScript.BOULES + 1):
		msg = "à 12h30, la caisse sort avec 6 boules et un cochonnet (%d objets)" % props.count()
	state.hour = 13.6
	await tree.process_frame
	await tree.process_frame
	if msg == "" and (lunch.open or props.count() != LunchScript.BOULES + 1):
		msg = "à 13h30, la caisse rentre ; les boules restent là où elles sont"
	await _free(s)
	return msg


func test_le_point_va_a_la_boule_la_plus_proche() -> String:
	var a := Prop.new()
	var b := Prop.new()
	tree.root.add_child(a)
	tree.root.add_child(b)
	a.global_position = Vector3(1.0, 0, 0.5)
	b.global_position = Vector3(1.0, 0, 0.2)
	var r: Dictionary = LunchScript.closest([a, b], Vector3(1.0, 0, 0))
	var ok: bool = r.get("boule") == b and is_equal_approx(float(r["distance"]), 0.2)
	a.queue_free()
	b.queue_free()
	await tree.process_frame
	return "" if ok else "le point va à la boule la plus proche du cochonnet"


func test_une_boulette_froissee_va_dans_la_main_et_la_corbeille_compte() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var lunch: Node3D = s["lunch"]
	lunch.act(4, "froisser")
	var held: Prop = props.carried_by(4)["outil"]
	var msg := ""
	if held == null or held.kind != "boulette":
		msg = "à la ramette, « Froisser une feuille » met une boulette dans la main"
	elif not LunchScript.in_bin(LunchScript.BIN + Vector3(0.05, 0.1, 0)) or LunchScript.in_bin(LunchScript.BIN + Vector3(0.5, 0.1, 0)):
		msg = "une boulette dans la corbeille (et pas à côté) est un panier"
	await _free(s)
	return msg
