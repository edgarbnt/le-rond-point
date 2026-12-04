extends RefCounted
## L'ordre de mission (ticket #334, docs/systemes/03-interface.md, « Version 2 ») : le papier qu'on garde en poche et
## qu'on relit en maintenant A. Ce qu'il porte, quand il vient en main, et ce qui s'annonce quand il change.

const UI := preload("res://scripts/ui/interface.gd")
const GS := preload("res://scripts/core/game_state.gd")
const OrderScript := preload("res://scripts/ui/mission_order.gd")
const NotesScript := preload("res://scripts/ui/notifications.gd")

var tree: SceneTree


func _make() -> Array:
	var state: Node = GS.new()
	tree.root.add_child(state)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	ui.bind(state)
	UI.reset_unlocked(true)
	return [state, ui]


func _free(pair: Array) -> void:
	Input.action_release("mission")
	for n: Node in pair:
		n.free()


## À qui il s'adresse : le prénom et les rôles (seul, on tient les quatre : « toute l'équipe municipale »).
func test_il_est_au_nom_du_joueur() -> String:
	var one: Dictionary = OrderScript.content([], [], {"prenom": "Dominique", "roles": ["maire"]}, {}, {})
	if one["a"] != "Dominique, le maire":
		return "un rôle : « %s »" % one["a"]
	var two: Dictionary = OrderScript.content([], [], {"prenom": "Camille", "roles": ["adjoint", "agent"]}, {}, {})
	if two["a"] != "Camille, l'adjoint et l'agent":
		return "deux rôles : « %s »" % two["a"]
	var all: Dictionary = OrderScript.content([], [], {"prenom": "", "roles": Roster.ROLES}, {}, {})
	if all["a"] != "toute l'équipe municipale":
		return "seul, les quatre rôles : « %s »" % all["a"]
	return ""


## La mission du jour, ses moments (facultatifs, à part), la date et l'heure, et le défi secret au dos.
func test_il_porte_la_mission_les_moments_l_heure_et_le_defi() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var lines: Array[String] = ["Glisser le projet dans les boîtes aux lettres (0/3)", "Donner le projet en main propre"]
	ui.post_it.set_objectives(lines)
	ui.secret_post_it.show_challenge("Traverser la mairie en chaise à roulettes", false)
	var d: Dictionary = ui.mission_content()
	var msg := ""
	if (d["mission"] as Array).size() != 2 or str(d["mission"][0]["texte"]) != lines[0]:
		msg = "la mission du jour : %s" % [d["mission"]]
	elif str(d["heure"]) == "" or str(d["date"]) == "":
		msg = "la date et l'heure en tête (vu : « %s », « %s »)" % [d["date"], d["heure"]]
	elif str(d["defi"].get("texte", "")) != "Traverser la mairie en chaise à roulettes":
		msg = "le défi secret au dos"
	_free(p)
	return msg


## Il vient en main tant qu'on maintient A, et seulement s'il y a quelque chose d'écrit ; il repart quand on lâche.
func test_il_vient_en_main_tant_qu_on_maintient_a() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var msg := ""
	Input.action_press("mission")
	for i in 20:
		await tree.process_frame
	if ui.mission_order.visible:
		msg = "rien d'écrit : la touche ne fait rien"
	var lines: Array[String] = ["Glisser le projet dans les boîtes aux lettres"]
	ui.post_it.set_objectives(lines)
	for i in 30:
		await tree.process_frame
	if msg == "" and not ui.mission_order.is_up():
		msg = "A maintenue : la feuille vient en main"
	Input.action_release("mission")
	for i in 40:
		await tree.process_frame
	if msg == "" and ui.mission_order.visible:
		msg = "A lâchée : la feuille repart"
	_free(p)
	return msg


## Bien lisible en 1280 × 720 : la feuille la plus chargée (mission, moments, défi) tient dans l'écran.
func test_la_feuille_tient_dans_l_ecran() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var lines: Array[String] = []
	for i in 4:
		lines.append("Poser les cônes sur les marques orange du carrefour, une par une, sans se faire renverser")
	ui.post_it.set_objectives(lines)
	ui.secret_post_it.show_challenge("Tamponner M. Calculo sur le front sans qu'il s'en aperçoive", false)
	Input.action_press("mission")
	for i in 40:
		await tree.process_frame
	var sheet: Rect2 = ui.mission_order.sheet_rect()
	var screen := Rect2(Vector2.ZERO, ui.mission_order.get_viewport_rect().size)
	_free(p)
	if sheet.size.y < 200.0:
		return "la feuille est dessinée (%s)" % sheet
	return "" if screen.grow(-8.0).encloses(sheet) else "la feuille %s sort de l'écran %s" % [sheet, screen.size]


## Ce qui change sur l'ordre de mission s'annonce par la ligne du moment ; l'avancement (« 1/3 » → « 2/3 ») et une
## ligne faite ne s'annoncent pas (on entend le tampon).
func test_une_nouvelle_ligne_s_annonce() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var msg := ""
	await tree.process_frame  # (ce qui est écrit dès l'arrivée, une partie reprise, ne s'annonce pas : on part d'une page blanche)
	var first: Array[String] = ["Glisser le projet dans les boîtes aux lettres (1/3)"]
	ui.post_it.set_objectives(first)
	await tree.process_frame
	await tree.process_frame
	var told: String = ui.mission_note.text
	if not told.begins_with("Glisser le projet"):
		msg = "la première mission s'annonce (vu : « %s »)" % told
	ui.mission_note.queue.clear()
	ui.mission_note._next()
	var progress: Array[String] = ["Glisser le projet dans les boîtes aux lettres (2/3)"]
	ui.post_it.set_objectives(progress)
	await tree.process_frame
	await tree.process_frame
	if msg == "" and ui.mission_note.text != "":
		msg = "l'avancement ne s'annonce pas (vu : « %s »)" % ui.mission_note.text
	var more: Array[String] = ["Glisser le projet dans les boîtes aux lettres (2/3)", "Donner le projet en main propre"]
	ui.post_it.set_objectives(more)
	await tree.process_frame
	await tree.process_frame
	if msg == "" and ui.mission_note.text != "Donner le projet en main propre":
		msg = "une nouvelle ligne s'annonce (vu : « %s »)" % ui.mission_note.text
	_free(p)
	return msg


## La touche : A en AZERTY (touche physique Q), et l'épaule gauche à la manette.
func test_la_touche_de_l_ordre_de_mission() -> String:
	if not InputMap.has_action("mission"):
		return "l'action « mission » existe"
	var key := false
	var pad := false
	for e: InputEvent in InputMap.action_get_events("mission"):
		key = key or (e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_Q)
		pad = pad or (e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER)
	return "" if key and pad else "touche physique Q (A en AZERTY) et épaule gauche"


## Plusieurs lignes arrivent ensemble (les quatre moments d'une étape) : une seule annonce, pas quatre à la suite.
func test_plusieurs_lignes_une_seule_annonce() -> String:
	var four := ["Ouvrir la séance", "Distribuer l'ordre du jour", "Préparer le procès-verbal", "Installer les chaises"]
	var t := UI.note_text(four, MissionNote.MOMENT)
	if t != "Ouvrir la séance, et 3 autres moments":
		return "quatre moments : « %s »" % t
	var two := UI.note_text(["Convoquer le conseil", "Poser le projet"], MissionNote.MISSION)
	if two != "Convoquer le conseil, et 1 autre ligne":
		return "deux lignes : « %s »" % two
	return "" if UI.note_text(["Seule"], MissionNote.MISSION) == "Seule" else "une ligne : telle quelle"


## La ligne du moment et les notifications partagent le haut de l'écran : jamais ensemble. La ligne passe d'abord, la
## notification interrompue se range et revient après elle.
func test_la_ligne_et_les_notifications_ne_se_montrent_jamais_ensemble() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var notes: Notifications = NotesScript.new()
	tree.root.add_child(notes)
	var msg := ""
	notes.add("Qualité de l'image : moyen", 30.0)
	for i in 10:
		await tree.process_frame
	ui.mission_note.add("Glisser le projet dans les boîtes aux lettres")
	var saw_note := false
	for i in 60:
		await tree.process_frame
		var strip: bool = ui.mission_note.visible and ui.mission_note.modulate.a > 0.0
		saw_note = saw_note or strip
		if strip and notes.showing():
			msg = "les deux à l'écran ensemble (image %d)" % i
			break
	if msg == "" and not saw_note:
		msg = "la ligne du moment passe d'abord"
	ui.mission_note.queue.clear()
	ui.mission_note._next()
	for i in 40:
		await tree.process_frame
	if msg == "" and notes.current != "Qualité de l'image : moyen":
		msg = "la notification revient après la ligne (vu : « %s »)" % notes.current
	notes.free()
	_free(p)
	return msg
