extends RefCounted
## Bulles de dialogue tapées à la machine.

const DL := preload("res://scripts/ui/dialogue.gd")
const TZ := preload("res://scripts/world/talk_zone.gd")

var tree: SceneTree


func _setup() -> Array:
	var d: CanvasLayer = DL.new()
	tree.root.add_child(d)
	var npc := Node3D.new()
	npc.name = "PNJ"
	tree.root.add_child(npc)
	return [d, npc]


func _free(nodes: Array) -> void:
	for n: Node in nodes:
		if is_instance_valid(n):
			n.free()


func test_donnees_coherentes() -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DL.DATA_PATH))
	if not data is Dictionary:
		return "data/dialogues.json illisible"
	for id: String in data["repliques"]:
		var line: Dictionary = data["repliques"][id]
		if line.has("personnage") and not data["personnages"].has(line["personnage"]):  # sans : réplique commune
			return "%s : personnage inconnu %s" % [id, line["personnage"]]
		if (line["lignes"] as Array).is_empty():
			return id + " : aucune ligne"
	return ""


func test_replique_affiche_une_bulle() -> String:
	var n := _setup()
	DL.say_line(n[1], "calculo_estimation")
	var b: Control = n[0].bubble_of(n[1])
	var ok: bool = b != null and b.header == "M. CALCULO · BUREAU D'ÉTUDES" and b.text == "C'est une première estimation. À affiner."
	_free(n)
	return "" if ok else "bulle absente ou en-tête / texte inattendus"


func test_texte_tape_lettre_par_lettre() -> String:
	var n := _setup()
	n[0].chars_per_second = 40.0
	DL.say(n[1], "Tout est à affiner.", "M. Calculo")
	var b: Control = n[0].bubble_of(n[1])
	var typed: String = b.type_step(0.1)
	var partial: bool = b.is_typing()
	n[0].advance()  # touche d'action pendant la frappe : tout s'affiche
	var finished: bool = not b.is_typing()
	n[0].advance()  # deuxième appui : la bulle se ferme
	var closed: bool = n[0].bubble_of(n[1]) == null
	_free(n)
	if typed != "Tout":
		return "4 lettres attendues en 0,1 s à 40 lettres/s, reçu « %s »" % typed
	if not partial or not finished:
		return "la touche d'action doit terminer la frappe"
	return "" if closed else "le deuxième appui doit fermer la bulle"


func test_repliques_a_la_suite() -> String:
	var n := _setup()
	DL.say(n[1], "Première.", "X")
	DL.say(n[1], "Deuxième.", "X")
	var first: String = n[0].bubble_of(n[1]).text
	n[0].advance()
	n[0].advance()
	var second: String = n[0].bubble_of(n[1]).text
	_free(n)
	return "" if first == "Première." and second == "Deuxième." else "%s puis %s" % [first, second]


func test_la_bulle_se_ferme_seule() -> String:
	var n := _setup()
	DL.say(n[1], "Court.", "X")
	n[0].bubble_of(n[1]).finish()
	for i in 60:
		n[0]._process(0.1)
	var closed: bool = n[0].bubble_of(n[1]) == null
	_free(n)
	return "" if closed else "la bulle doit se fermer après le temps de lecture"


func test_replique_inconnue_sans_plantage() -> String:
	var n := _setup()
	var warnings := Log.warning_count
	DL.say_line(n[1], "calculo_poeme")
	var ok: bool = n[0].bubble_of(n[1]) == null and Log.warning_count == warnings + 1
	_free(n)
	return "" if ok else "une réplique inconnue doit avertir sans afficher de bulle"


func test_calculo_parle_quand_on_approche() -> String:
	var n := _setup()
	var zone: Node = TZ.new("calculo_estimation", 2.0)
	n[1].add_child(zone)
	var visitor := Node3D.new()
	visitor.add_to_group("player")
	visitor.position = Vector3(5, 0, 0)
	tree.root.add_child(visitor)
	zone._process(0.3)
	var silent_far: bool = n[0].bubble_of(n[1]) == null
	visitor.position = Vector3(1.2, 0, 0)
	zone._process(0.3)
	var talks_near: bool = n[0].bubble_of(n[1]) != null
	n.append(visitor)
	_free(n)
	if not silent_far:
		return "il ne doit pas parler à un joueur éloigné"
	return "" if talks_near else "il doit parler quand un joueur s'approche"


func test_calculo_dans_le_village() -> String:
	var v: Node3D = load("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var c: Node3D = v.npcs.get("calculo")
	var ok: bool = c != null and c.get_node_or_null("Parole") != null and v.find_child("Camionnette", true, false) != null
	v.free()
	return "" if ok else "M. Calculo, sa camionnette ou sa zone de parole manque"
