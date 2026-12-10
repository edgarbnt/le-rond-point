extends RefCounted
## Les pastilles de touche (ticket #335, docs/systemes/03-interface.md « Version 2 ») : ce que vit le joueur.

const UI := preload("res://scripts/ui/interface.gd")

var tree: SceneTree


## Une scène : une caméra qui regarde la place, l'interface, un personnage (le joueur) et une cible devant lui.
func _scene() -> Dictionary:
	var root := Node3D.new()
	tree.root.add_child(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 50.0
	cam.position = Vector3(0, 4.4, 6.8)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.make_current()
	var player := _body("Joueur", Vector3(0, 0, 0))
	root.add_child(player)
	var npc := _body("Gerard", Vector3(0, 0, -2.5))
	root.add_child(npc)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	KeyPills.uses = {}
	return {"root": root, "cam": cam, "player": player, "npc": npc, "ui": ui, "pills": ui.key_pills}


func _body(n: String, at: Vector3) -> Node3D:
	var b := Node3D.new()
	b.name = n
	b.position = at
	var m := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.height = 1.3
	c.radius = 0.27
	m.mesh = c
	m.position = Vector3(0, 0.65, 0)
	b.add_child(m)
	return b


func _free(s: Dictionary) -> void:
	(s["ui"] as Node).free()
	(s["root"] as Node).free()


func _settle(frames := 40) -> void:
	for _f in frames:
		await tree.process_frame


func _rect_of(pills: KeyPills, id: String) -> Rect2:
	for d: Dictionary in pills.shown():
		if str(d["id"]) == id:
			return d["rect"]
	return Rect2()


## La pastille se pose au-dessus de sa cible, et la suit quand elle bouge.
func test_la_pastille_suit_sa_cible() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	UI.set_actions([{"id": "parler", "texte": "Parler à Gérard", "touche": "interact", "prio": 60, "ancre": s["npc"]}], s["player"])
	await _settle()
	var cam: Camera3D = s["cam"]
	var npc: Node3D = s["npc"]
	var head := cam.unproject_position(npc.global_position + Vector3(0, 1.3 + KeyPills.ABOVE, 0))
	var r1 := _rect_of(pills, "parler")
	npc.position.x = 2.0
	await _settle()
	var r2 := _rect_of(pills, "parler")
	var head2 := cam.unproject_position(npc.global_position + Vector3(0, 1.3 + KeyPills.ABOVE, 0))
	_free(s)
	if r1.size == Vector2.ZERO:
		return "pas de pastille pour « Parler »"
	if absf(r1.get_center().x - head.x) > 4.0 or r1.end.y > head.y:
		return "la pastille %s doit être centrée au-dessus de la tête (%s)" % [r1, head]
	return "" if absf(r2.get_center().x - head2.x) < 4.0 else "elle ne suit pas : %s pour une tête en %s" % [r2, head2]


## Une cible au bord de l'écran : la pastille reste entière dans l'écran.
func test_la_pastille_ne_sort_pas_de_l_ecran() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	npc.position = Vector3(5.6, 0, -1.0)  # presque hors du champ, à droite
	UI.set_actions([{"id": "donner", "texte": "Donner le projet du rond-point à Gérard Pinçon", "touche": "interact",
		"prio": 70, "ancre": npc}], s["player"])
	await _settle()
	var screen := pills.get_viewport_rect().size
	var r := _rect_of(pills, "donner")
	_free(s)
	if r.size == Vector2.ZERO:
		return "pas de pastille"
	var inside := Rect2(Vector2.ZERO, screen).grow(-KeyPills.MARGIN + 1.0).encloses(r)
	return "" if inside else "la pastille %s sort de l'écran %s" % [r, screen]


## Plusieurs actions sur la même cible : la principale en premier et plus grande, la seconde dessous ; deux au plus (ticket #364).
func test_plusieurs_actions_s_empilent() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	UI.set_actions([
		{"id": "tamponner_q", "texte": "Tamponner", "touche": "interact", "prio": 30, "ancre": npc},
		{"id": "parler", "texte": "Parler", "touche": "interact", "prio": 60, "ancre": npc},
		{"id": "examiner", "texte": "Regarder", "touche": "interact", "prio": 20, "ancre": npc},
		{"id": "pousser", "texte": "Pousser", "touche": "drop", "prio": 10, "ancre": npc}], s["player"])
	await _settle()
	var shown := pills.shown()
	var main := _rect_of(pills, "parler")
	var second := _rect_of(pills, "tamponner_q")
	_free(s)
	if shown.size() != 2:
		return "deux pastilles au plus sur une cible : %d" % shown.size()
	if main.size.y <= second.size.y or main.position.y >= second.position.y:
		return "la principale (Parler, %s) doit être au-dessus et plus grande que « Tamponner » (%s)" % [main, second]
	for a: Dictionary in shown:
		for b: Dictionary in shown:
			if a != b and (a["rect"] as Rect2).grow(-1.0).intersects(b["rect"]):
				return "deux pastilles se chevauchent : %s et %s" % [a["texte"], b["texte"]]
	return ""


## Ce qu'on porte (ticket #403) : l'étiquette sur la cible ; « Poser » à côté de soi tant qu'on apprend, puis plus
## rien (il n'y a plus de liste en bas à droite) ; les deux ne se chevauchent jamais.
func test_ce_qu_on_porte_pendant_l_apprentissage() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	npc.position = Vector3(0.6, 0, -0.6)
	var rows := [{"id": "poser", "texte": "Poser", "touche": "drop", "prio": 20, "voulue": true},
		{"id": "donner", "texte": "Donner le projet à Gérard", "touche": "interact", "prio": 70, "ancre": npc,
			"voulue": true}]
	UI.set_actions(rows, s["player"])
	await _settle()
	var give := _rect_of(pills, "donner")
	var put := _rect_of(pills, "poser")
	rows[0]["voulue"] = false  # (appris : les mains ne la marquent plus)
	UI.set_actions(rows, s["player"])
	await _settle()
	var after := _rect_of(pills, "poser")
	_free(s)
	if give.size == Vector2.ZERO or put.size == Vector2.ZERO:
		return "deux pastilles pendant l'apprentissage : %s / %s" % [give, put]
	if put.intersects(give):
		return "« Poser » chevauche l'étiquette"
	return "" if after.size == Vector2.ZERO else "« Poser » appris reste à l'écran"


## Une action non marquée n'a pas de pastille ; la feuille ouverte garde toujours les siennes.
func test_une_action_impossible_reste() -> String:
	var off := {"id": "poser", "actif": false, "raison": "pas ici", "voulue": false}
	var doc := KeyPills.wanted({"id": "ranger", "voulue": false})
	return "" if doc and not KeyPills.wanted(off) else "non voulue : rien ; la feuille ouverte : sous la feuille"


## Un verbe appris (trois fois) : l'étiquette n'a plus de touche, le verbe seul (ticket #403).
func test_la_touche_trois_fois() -> String:
	KeyPills.uses = {}
	var out := ""
	for i in 3:
		if KeyPills.learned("parler"):
			out = "appris après %d fois" % i
		KeyPills.note_use("parler")
	if out == "" and not KeyPills.learned("parler"):
		out = "pas appris après trois fois"
	KeyPills.note_use("poste:monter:velo")
	if out == "" and int(KeyPills.uses.get("poste:monter", 0)) != 1:
		out = "le verbe d'un poste : %s" % str(KeyPills.uses)
	var pill := KeyPill.new()
	pill.data = {"id": "parler", "texte": "Parler à Gérard", "touche": "interact", "sans_touche": true}
	pill.refresh()
	var with_key := KeyPill.new()
	with_key.data = {"id": "parler", "texte": "Parler à Gérard", "touche": "interact"}
	with_key.refresh()
	if out == "" and (pill.key_text != "" or pill.size.x >= with_key.size.x):
		out = "sans touche : %s, %s / %s" % [pill.key_text, pill.size, with_key.size]
	pill.free()
	with_key.free()
	KeyPills.uses = {}
	return out


## Une cible derrière la caméra : pas de pastille au milieu de l'écran.
func test_cible_derriere_la_camera() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	npc.position = Vector3(0, 0, 12.0)
	UI.set_actions([{"id": "parler", "texte": "Parler", "touche": "interact", "prio": 60, "ancre": npc}], s["player"])
	await _settle()
	var n := pills.shown().size()
	_free(s)
	return "" if n == 0 else "une cible derrière la caméra ne doit rien montrer"


## Un habitant parle (sa bulle au-dessus de sa tête) et une action est possible sur lui : la pastille cède la place à la
## bulle, jamais l'une sur l'autre (essai du chapitre, ticket #335 : 8,7 px de chevauchement).
func test_la_pastille_cede_a_la_bulle() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	var d: CanvasLayer = (load("res://scripts/ui/dialogue.gd") as GDScript).new()
	tree.root.add_child(d)
	d._show(npc, "Dominique", "Le conseil est à neuf heures, n'oubliez pas les chaises !")
	UI.set_actions([{"id": "parler", "texte": "Parler à Dominique", "touche": "interact", "prio": 60, "ancre": npc},
		{"id": "donner", "texte": "Donner le projet", "touche": "interact", "prio": 70, "ancre": npc}], s["player"])
	await _settle(90)
	var r := UiAudit.audit(tree.root.get_viewport())
	var bubbles := UiAudit.bubbles(tree.root.get_viewport())
	var shown := pills.shown().size()
	d.free()
	_free(s)
	if bubbles.is_empty() or shown != 2:
		return "la scène : une bulle (%d) et deux pastilles (%d)" % [bubbles.size(), shown]
	for e: Dictionary in r["defauts"]:
		if str(e).contains("Pastilles"):
			return "chevauchement : " + str(e).left(200)
	return ""


## L'écran plein (l'écran de conversation qui s'efface couvre tout) : la pile ne trouve aucune place tout à fait libre,
## mais ne se pose quand même jamais sur la bulle (31 px, joueur distrait qui quitte une conversation, ticket #337).
func test_ecran_plein_jamais_sur_la_bulle() -> String:
	var s := _scene()
	var pills: KeyPills = s["pills"]
	var npc: Node3D = s["npc"]
	var d: CanvasLayer = (load("res://scripts/ui/dialogue.gd") as GDScript).new()
	tree.root.add_child(d)
	d._show(npc, "Dominique", "Le conseil est à neuf heures, n'oubliez pas les chaises !")
	var veil_layer := CanvasLayer.new()
	veil_layer.name = "Voile"
	tree.root.add_child(veil_layer)
	var veil := ColorRect.new()  # presque effacé : l'audit ne le compte plus, les pastilles l'évitent encore
	veil.color = Color(0, 0, 0, 0.03)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil_layer.add_child(veil)
	UI.set_actions([{"id": "parler", "texte": "Parler à Dominique", "touche": "interact", "prio": 60, "ancre": npc}],
		s["player"])
	await _settle(90)
	var bubbles := UiAudit.bubbles(tree.root.get_viewport())
	var shown := pills.shown()
	veil_layer.free()
	d.free()
	_free(s)
	if bubbles.is_empty() or shown.size() != 1:
		return "la scène : une bulle (%d) et une pastille (%d)" % [bubbles.size(), shown.size()]
	var r: Rect2 = shown[0]["rect"]
	for b in bubbles:
		if r.intersects(b):
			return "la pastille %s est sur la bulle %s" % [r, b]
	return ""


## La place libre : jamais sur un obstacle, jamais hors de l'écran, la plus proche de la place voulue (une pile coincée
## près d'un bord passait sur l'autre : 25 px, essai du chapitre en CI, ticket #335).
func test_la_place_libre_la_plus_proche() -> String:
	var area := Rect2(16, 16, 1248, 688)
	var taken: Array[Rect2] = [Rect2(500, 600, 300, 100)]
	var box := Rect2(560, 620, 160, 70)  # voulue sur l'obstacle, au bas de l'écran : ni dessous ni dans l'écran
	var p := KeyPills.free_spot(box, taken, area)
	var at := Rect2(p, box.size)
	if at.intersects(taken[0]):
		return "la pile %s reste sur l'obstacle" % at
	if not area.encloses(at):
		return "la pile %s sort de l'écran" % at
	var far := KeyPills.free_spot(Rect2(100, 100, 50, 30), taken, area)
	return "" if far == Vector2(100, 100) else "sans obstacle, la place voulue : %s" % far
