extends RefCounted
## Le contrôle géométrique du décor (ticket #160) : il doit voir juste, sur des cas qu'on sait calculer à la main.

const DC := preload("res://scripts/core/decor_check.gd")
const DA := preload("res://scripts/core/decor_assemblies.gd")

var tree: SceneTree


func _box(root: Node3D, n: String, size: Vector3, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation.y = rot_y
	root.add_child(m)
	return m


func _types(errors: Array) -> Array:
	return errors.map(func(e: Dictionary) -> String: return e["type"])


func test_traversee_et_sa_profondeur() -> String:
	var r := Node3D.new()
	_box(r, "A", Vector3(1, 1, 1), Vector3(0, 0.5, 0))
	_box(r, "B", Vector3(1, 1, 1), Vector3(0.9, 0.5, 0))  # se recouvrent de 10 cm
	var e: Array = DC.check(r)
	r.free()
	if e.is_empty() or e[0]["type"] != "traverse":  # (leurs faces du dessus, au même plan, scintillent aussi)
		return "attendu une traversée : %s" % [e]
	return "" if absf(float(e[0]["profondeur"]) - 0.1) < 0.001 else "profondeur %.4f (attendu 0,1)" % e[0]["profondeur"]


func test_deux_pieces_qui_se_touchent() -> String:
	var r := Node3D.new()
	_box(r, "Socle", Vector3(1, 1, 1), Vector3(0, 0.5, 0))
	_box(r, "Dessus", Vector3(0.5, 0.2, 0.5), Vector3(0, 1.1, 0))  # posé pile dessus
	var e: Array = DC.check(r)
	r.free()
	return "" if e.is_empty() else "posé dessus : aucune erreur attendue (%s)" % [e]


func test_une_piece_qui_flotte() -> String:
	var r := Node3D.new()
	_box(r, "Socle", Vector3(1, 1, 1), Vector3(0, 0.5, 0))
	_box(r, "Chapeau", Vector3(0.5, 0.2, 0.5), Vector3(0, 1.15, 0))  # 5 cm au-dessus
	var e: Array = DC.check(r)
	r.free()
	return "" if _types(e) == ["flotte"] and str(e[0]["b"]).contains("Chapeau") else "le chapeau flotte : %s" % [e]


func test_encastrement_declare() -> String:
	var r := Node3D.new()
	_box(r, "Mur", Vector3(2, 2, 0.2), Vector3(0, 1, 0))
	var frame := _box(r, "Cadre", Vector3(0.6, 0.6, 0.1), Vector3(0, 1, 0.12))  # 3 cm dans le mur
	DC.embed(frame, "Mur", 0.04)
	var ok: Array = DC.check(r)
	frame.position.z = 0.08  # 7 cm dans le mur : trop
	var too_deep: Array = DC.check(r)
	r.free()
	if not ok.is_empty():
		return "encastré de 3 cm (déclaré 4) : pas d'erreur (%s)" % [ok]
	return "" if _types(too_deep) == ["encastre"] else "encastré de 7 cm : trop (%s)" % [too_deep]


func test_les_faces_qui_scintillent() -> String:
	var r := Node3D.new()
	_box(r, "Dalle", Vector3(1, 0.02, 1), Vector3(0, 0.01, 0))
	_box(r, "Tapis", Vector3(0.6, 0.02, 0.6), Vector3(0.1, 0.01, 0.1))  # exactement au même niveau
	var e: Array = DC.check(r)
	r.free()
	return "" if _types(e).has("scintille") else "deux faces au même plan : elles scintillent (%s)" % [e]


func test_piece_tournee() -> String:
	var r := Node3D.new()
	_box(r, "Socle", Vector3(1, 1, 1), Vector3(0, 0.5, 0))
	var turned := _box(r, "Tourne", Vector3(1, 1, 1), Vector3(1.21, 0.5, 0), PI / 4.0)  # coin à 0,7071 m : écart de 2,9 mm
	var near: Array = DC.check(r)
	turned.position.x = 1.19  # 1,7 cm de recouvrement
	var into: Array = DC.check(r)
	r.free()
	if not near.is_empty():
		return "un cube tourné de 45° à 2,9 mm : en contact, pas d'erreur (%s)" % [near]
	# (au sol, leurs faces du dessous se recouvrent sur un petit triangle : elles scintillent aussi)
	return "" if into[0]["type"] == "traverse" and absf(float(into[0]["profondeur"]) - 0.0171) < 0.001 else "1,7 cm : %s" % [into]


func test_tous_les_assemblages_se_controlent() -> String:
	for name: String in DA.all():
		var root: Node3D = DA.build(name)
		var e: Array = DA.errors_of(name, root)
		var n: int = DC.pieces(root).size()
		var kit := not root.find_children("*", "Node3D", true, false).filter(func(x: Node) -> bool: return x.has_meta("kit")).is_empty()
		root.free()
		if n < 5 and not kit:  # (un modèle du kit Blender est un seul objet : sa planche à 4 angles le vérifie)
			return "%s : trop peu de pièces (%d)" % [name, n]
		if DA.STRICT.has(name) and not e.is_empty():
			return DC.report(name, e)
	return ""


func test_les_regles_voient_ce_qui_manque() -> String:
	var root := Node3D.new()  # un petit assemblage : une caisse, un phare reculé, et pas de pare-chocs
	var body := MeshInstance3D.new()
	body.name = "Caisse"
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.5, 2)
	body.mesh = bm
	root.add_child(body)
	var lamp := MeshInstance3D.new()
	lamp.name = "Phare0"
	var lm := BoxMesh.new()
	lm.size = Vector3(0.1, 0.1, 0.05)
	lamp.mesh = lm
	lamp.position = Vector3(0.3, 0, -0.4)  # 60 cm derrière l'avant (-1)
	root.add_child(lamp)
	var e: Array = DC.check_rules(root, {"requis": {"PareChocsAvant": 1, "Phare": 2}, "avant": Vector3(0, 0, -1)})
	root.free()
	return "" if _types(e).has("manque") and _types(e).has("phares") else "pare-chocs manquant, phare reculé : %s" % [e]


func test_les_phares_d_un_vehicule_du_kit_sont_devant() -> String:
	for name: String in ["voiture_bleue", "camionnette", "tracteur", "camion", "voiture_sans_permis"]:
		var root: Node3D = DA.build(name)
		var e: Array = DC.check_rules(root, DA.RULES[name])
		var depths: Array = DC.lamp_depths(root, DA.RULES[name]["avant"], 0.0)
		root.free()
		if depths.is_empty():
			return "%s : ses phares (couleur fff3c4) sont introuvables" % name
		if _types(e).has("phares"):
			return "%s : monté à l'envers ? %s" % [name, e]
	return ""


## Une pièce très détaillée (un feuillage : des milliers de directions d'arêtes) est approchée par un k-DOP : deux
## feuillages qui se traversent se voient, deux à distance non, et le contrôle reste rapide (les tilleuls du #318 :
## des heures pour un seul assemblage, la CI bloquée).
func test_une_piece_detaillee_reste_rapide() -> String:
	var r := Node3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 96
	sphere.rings = 48
	var piece: Dictionary = DC.piece_from_mesh(sphere, Transform3D.IDENTITY)
	if not piece.get("detaillee", false):
		return "une sphère de 96 × 48 : pièce détaillée"
	if DC.piece_from_mesh(BoxMesh.new(), Transform3D.IDENTITY).get("detaillee", false):
		return "un bloc garde son enveloppe exacte"
	var t0 := Time.get_ticks_msec()
	for x: float in [0.0, 0.9, 3.0]:  # la deuxième traverse la première de 10 cm ; la troisième est à part
		var m := MeshInstance3D.new()
		m.mesh = sphere
		m.position = Vector3(x, 0.5, 0)
		m.name = "Boule%d" % int(x * 10)
		r.add_child(m)
	var e: Array = DC.check(r)
	var ms := Time.get_ticks_msec() - t0
	r.free()
	var crossing := e.filter(func(x: Dictionary) -> bool: return x["type"] == "traverse")
	if crossing.size() != 1 or absf(float(crossing[0]["profondeur"]) - 0.1) > 0.03:
		return "une traversée d'environ 10 cm entre les deux premières : %s" % [e]
	return "" if ms < 5000 else "trop lent : %d ms" % ms
