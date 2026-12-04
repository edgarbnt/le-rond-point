extends RefCounted
## Bulles de dialogue tapées à la machine.

const DL := preload("res://scripts/ui/dialogue.gd")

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


func test_calculo_ne_parle_pas_quand_on_passe() -> String:
	# ticket #259 (retour de l'auteur) : plus personne ne parle du rond-point parce qu'on passe à côté ; la réplique de
	# M. Calculo ouvre sa conversation, sur E
	var v: Node3D = load("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var c: Node3D = v.npcs.get("calculo")
	var ok: bool = c != null and c.get_node_or_null("Parole") == null and v.find_child("Camionnette", true, false) != null
	v.free()
	if not ok:
		return "M. Calculo et sa camionnette sont là, sans zone de parole"
	var own: Dictionary = Residents.by_id("calculo").get("parle", {})
	return "" if Dialogue.has_line(str(own.get("replique", ""))) else "sa réplique (« parle ») ouvre sa conversation"


## Une réaction tirée parmi des variantes : une seule phrase, pas les trois d'affilée (film du joueur virtuel du 03/12).
## Un discours (sans « au_choix ») : toutes ses lignes, dans l'ordre.
func test_variantes_une_seule_phrase() -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DL.DATA_PATH))
	var rep: Dictionary = data["repliques"]
	for id: String in ["reaction_projet_pour", "reaction_projet_hesite", "reaction_projet_contre", "remise_projet_en_plus",
			"remise_pas_pour_moi", "donner_projet_joueur"]:
		if DL.to_say(rep[id]).size() != 1:
			return id + " : plusieurs phrases d'affilée"
	if DL.to_say(rep["discours_inauguration"]).size() != (rep["discours_inauguration"]["lignes"] as Array).size():
		return "le discours d'inauguration doit être dit en entier"
	return ""


## Une nouvelle bulle pousse l'ancienne : l'ancienne va à sa nouvelle place sans qu'on les voie jamais se recouvrir,
## même une image (le joueur virtuel l'a vu sur tout le chapitre, ticket #286).
func test_une_bulle_poussee_ne_recouvre_jamais_l_autre() -> String:
	var n := _setup()
	var other := Node3D.new()
	tree.root.add_child(other)
	n.append(other)
	DL.say(n[1], "Alors, ce budget ? Vous en êtes à combien ?", "Gérard · retraité")
	var old: SpeechBubble = n[0].bubble_of(n[1])
	old.fixed = true
	old.desired = Vector2(500, 300)
	n[0]._arrange(1.0)
	old.position = Vector2(500, 300)
	DL.say(other, "On dit que vous avez aidé Monique Clocher.", "Nadia · factrice")
	var young: SpeechBubble = n[0].bubble_of(other)
	young.fixed = true
	young.born = old.born + 1
	young.desired = Vector2(520, 330)  # presque au même endroit : l'ancienne doit laisser la place
	var msg := ""
	for i in 30:
		n[0]._arrange(1.0 / 60.0)
		var a := Rect2(old.position - UiMotion.offset(old), old.size).grow(-2.0)
		var b := Rect2(young.position - UiMotion.offset(young), young.size).grow(-2.0)
		if a.intersects(b):
			msg = "les bulles se recouvrent à l'image %d (%s / %s)" % [i, a, b]
			break
	_free(n)
	return msg


## Une bulle qui n'a pas encore trouvé sa place (au-dessus d'une tête) ne se montre pas : jamais une image dans le coin
## de l'écran, où deux bulles nées ensemble se recouvraient (essai du chapitre, ticket #286).
func test_une_bulle_pas_encore_placee_ne_se_montre_pas() -> String:
	var n := _setup()
	DL.say(n[1], "Bonjour.", "Dubéton · notaire")
	var b: SpeechBubble = n[0].bubble_of(n[1])
	b.fixed = true  # (personne à suivre : elle n'a pas de place)
	n[0]._arrange(1.0 / 60.0)
	var msg := "" if not b.visible else "la bulle se montre avant d'être placée"
	b.desired = Vector2(400, 200)
	n[0]._arrange(1.0 / 60.0)
	if msg == "" and not b.visible:
		msg = "placée, elle se montre"
	_free(n)
	return msg


## L'essai du chapitre (04/12) : après un dialogue en grand, la fiche cartonnée revenait (entrée en fondu) sur une
## bulle ; la bulle ne s'écartait qu'une fois la fiche déjà visible. Elle s'écarte dès que l'entrée commence.
func test_la_bulle_s_ecarte_d_un_element_qui_commence_son_entree() -> String:
	var n := _setup()
	DL.say(n[1], "N'est-ce pas ? Avec des jets. Et des lumières. Et un petit dauphin.", "Monique · comité des fêtes")
	var b: SpeechBubble = n[0].bubble_of(n[1])
	b.fixed = true
	b.desired = Vector2(500, 300)
	n[0]._arrange(1.0)
	var hud := CanvasLayer.new()
	hud.layer = n[0].layer + 1
	tree.root.add_child(hud)
	n.append(hud)
	var card := ColorRect.new()
	card.position = Vector2(480, 280)
	card.size = Vector2(260, 200)
	card.modulate.a = 0.0  # (UiMotion.enter : visible, encore transparente)
	hud.add_child(card)
	n[0]._obstacles_age = INF
	n[0]._arrange(1.0 / 60.0)
	var here := Rect2(b.position - UiMotion.offset(b), b.size).grow(-2.0)
	var msg := "" if not here.intersects(Rect2(card.position, card.size)) else "la bulle reste sous la fiche qui arrive (%s)" % here
	_free(n)
	return msg
