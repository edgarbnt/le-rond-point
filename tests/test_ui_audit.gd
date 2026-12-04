extends RefCounted
## Le vérificateur d'interface (ticket #253) : géométrie pure, marques, et une vraie interface montée avec plusieurs
## bulles, la notification et l'étiquette d'action, sans chevauchement ni sortie d'écran.

const Audit := preload("res://scripts/core/ui_audit.gd")
const DL := preload("res://scripts/ui/dialogue.gd")
const GS := preload("res://scripts/core/game_state.gd")
const UI := preload("res://scripts/ui/interface.gd")
const NotificationsScript := preload("res://scripts/ui/notifications.gd")

var tree: SceneTree

const SCREEN := Rect2(0, 0, 1280, 720)


func _el(nom: String, r: Rect2, type := "", plan := 0, angle := 0.0) -> Dictionary:
	var xform := Transform2D(angle, r.get_center())
	return {"nom": nom, "type": type, "plan": plan, "coins": Audit.quad(xform, Rect2(-r.size / 2.0, r.size))}


func _kinds(defects: Array) -> Array:
	return defects.map(func(d: Dictionary) -> String: return str(d["defaut"]))


func test_deux_rectangles_qui_se_chevauchent() -> String:
	var d := Audit.find_defects([_el("a", Rect2(100, 100, 200, 100)), _el("b", Rect2(250, 150, 200, 100))], SCREEN)
	if _kinds(d) != [Audit.OVERLAP]:
		return "un chevauchement attendu, reçu %s" % [d]
	return "" if is_equal_approx(float(d[0]["profondeur"]), 50.0) else "profondeur 50 attendue : %s" % d[0]["profondeur"]


func test_se_froler_n_est_pas_se_chevaucher() -> String:
	var d := Audit.find_defects([_el("a", Rect2(100, 100, 200, 100)), _el("b", Rect2(299, 100, 200, 100))], SCREEN)
	return "" if d.is_empty() else "1 px de contact ne compte pas : %s" % [d]


func test_rectangles_penches() -> String:
	# deux cartes penchées de 30° dont les boîtes droites se touchent, mais pas les cartes elles-mêmes
	var a := _el("a", Rect2(100, 100, 200, 40), "", 0, deg_to_rad(30))
	var b := _el("b", Rect2(100, 230, 200, 40), "", 0, deg_to_rad(30))
	if not Audit.bounds(a["coins"]).intersects(Audit.bounds(b["coins"])):
		return "cas mal construit : les boîtes droites devraient se toucher"
	var d := Audit.find_defects([a, b], SCREEN)
	if not d.is_empty():
		return "les cartes penchées ne se touchent pas : %s" % [d]
	var c := _el("c", Rect2(120, 120, 200, 40), "", 0, deg_to_rad(-20))
	return "" if _kinds(Audit.find_defects([a, c], SCREEN)) == [Audit.OVERLAP] else "chevauchement penché non vu"


func test_hors_de_l_ecran() -> String:
	var d := Audit.find_defects([_el("a", Rect2(1200, 650, 120, 40)), _el("b", Rect2(-0.5, 0, 50, 50))], SCREEN)
	if _kinds(d) != [Audit.OFF_SCREEN] or str(d[0]["a"]) != "a":
		return "seul « a » sort de l'écran (de 40 px) : %s" % [d]
	return "" if is_equal_approx(float(d[0]["profondeur"]), 40.0) else "profondeur : %s" % d[0]["profondeur"]


func test_bulles_et_plans() -> String:
	var els := [_el("b1", Rect2(100, 100, 300, 100), Audit.BUBBLE), _el("b2", Rect2(200, 150, 300, 100), Audit.BUBBLE),
		_el("carte", Rect2(150, 120, 100, 50), "", 1)]  # la carte est sur un voile : un autre plan
	var d := Audit.find_defects(els, SCREEN)
	return "" if _kinds(d) == [Audit.BUBBLES] else "seules les deux bulles se chevauchent : %s" % [d]


func test_marques_voile_ignore_conteneur() -> String:
	var root := SubViewport.new()
	root.size = Vector2i(1280, 720)
	tree.root.add_child(root)
	var layer := CanvasLayer.new()
	layer.name = "Couche"
	root.add_child(layer)
	var a := _rect("A", Rect2(100, 100, 200, 100))
	layer.add_child(a)
	var box := VBoxContainer.new()  # simple mise en page : on regarde dedans
	box.name = "Boite"
	box.position = Vector2(600, 100)
	layer.add_child(box)
	box.add_child(_rect("B", Rect2(0, 0, 200, 100)))
	var debug := _rect("Debug", Rect2(0, 0, 1280, 720))
	Audit.mark(debug, Audit.IGNORED)
	layer.add_child(debug)
	var veil := _rect("Voile", Rect2(0, 0, 1280, 720))
	Audit.mark(veil, Audit.VEIL)
	layer.add_child(veil)
	var card := _rect("Carte", Rect2(150, 150, 200, 100))  # sur le voile : pas comparée à A, dessous
	layer.add_child(card)
	var hidden := _rect("Cachee", Rect2(150, 150, 200, 100))
	hidden.modulate.a = 0.0
	layer.add_child(hidden)
	var shaped := _rect("Plein", Rect2(0, 0, 1280, 720))  # plein écran, mais ne dessine qu'une petite carte
	Audit.set_shapes(shaped, func() -> Array: return [Rect2(900, 500, 100, 50)])
	layer.add_child(shaped)
	var r := Audit.audit(root)
	var names: Array = (r["elements"] as Array).map(func(e: Dictionary) -> String: return str(e["nom"]))
	root.free()
	if names != ["Couche/A", "Couche/Boite/B", "Couche/Carte", "Couche/Plein"]:
		return "éléments vus : %s" % [names]
	return "" if (r["defauts"] as Array).is_empty() else "aucun défaut attendu : %s" % [r["defauts"]]


func _rect(n: String, r: Rect2) -> ColorRect:
	var c := ColorRect.new()
	c.name = n
	c.position = r.position
	c.size = r.size
	return c


## Place libre (ticket #253) : la bulle coincée entre le pense-bête et la feuille ouverte trouve une place libre.
func test_bulle_coincee_trouve_une_place() -> String:
	var obstacles: Array[Rect2] = [Rect2(985, 18, 263, 229), Rect2(398, 26, 483, 620), Rect2(23, 19, 172, 178)]
	var want := Rect2(740, 8, 311, 101)
	var at: Array = DL.resolve([want], Vector2(1280, 720), obstacles)
	var r := Rect2(at[0], want.size)
	for o in obstacles:
		if r.intersects(o):
			return "la bulle %s chevauche %s" % [r, o]
	return "" if Rect2(8, 8, 1264, 704).encloses(r) else "bulle hors de l'écran : %s" % r


## Une vraie interface, des bulles qui veulent toutes la même place (dont celle du pense-bête), la notification et
## l'étiquette d'action : après placement, aucun défaut.
func test_interface_et_bulles_sans_chevauchement() -> String:
	var root := SubViewport.new()
	root.size = Vector2i(1280, 720)
	tree.root.add_child(root)
	var state: Node = GS.new()
	root.add_child(state)
	var ui: CanvasLayer = UI.new()
	root.add_child(ui)
	ui.bind(state)
	var notes: CanvasLayer = NotificationsScript.new()
	root.add_child(notes)
	var d: CanvasLayer = DL.new()
	root.add_child(d)
	var wants := [Vector2(1000, 40), Vector2(1010, 60), Vector2(520, 30), Vector2(540, 50), Vector2(450, 600)]
	for i in wants.size():
		var npc := Node3D.new()
		npc.name = "Habitant%d" % i
		root.add_child(npc)
		d._show(npc, "Habitant %d" % i, "Bonjour, c'est un rond-point ou un carrefour ?")
	notes.add("Nouvelle quête dans le carnet (J) : Le chat de Mme Clocher", 5.0)
	ui.action_list.set_rows([{"id": "remettre", "texte": "Remettre le plan de situation", "touche": "interact"},
		{"id": "poser", "texte": "Poser le plan", "touche": "drop"}])
	for _f in 20:  # les animations d'entrée finissent, les bulles glissent à leur place
		await tree.process_frame
		var i := 0
		for b: Control in d._bubbles.values():
			b.desired = wants[i]
			i += 1
		d._arrange(1.0)
	var r := Audit.audit(root)
	var bubbles := (r["elements"] as Array).filter(func(e: Dictionary) -> bool: return str(e["type"]) == Audit.BUBBLE)
	var names: Array = (r["elements"] as Array).map(func(e: Dictionary) -> String: return str(e["nom"]))
	root.free()
	if bubbles.size() != wants.size():
		return "%d bulles vues sur %d : %s" % [bubbles.size(), wants.size(), names]
	if not names.has("Notifications/Notification") or not names.any(func(n: String) -> bool: return n.begins_with("Interface/")):
		return "la notification et l'interface parmi les éléments vus : %s" % [names]
	return "" if (r["defauts"] as Array).is_empty() else Audit.report_text(r)
