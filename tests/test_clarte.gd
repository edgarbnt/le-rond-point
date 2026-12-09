extends RefCounted
## Dire l'étape (ticket #363, docs/systemes/17-clarte.md, partie 1) : la carte d'étape qu'on ferme soi-même et la
## ligne d'objectif, en haut à gauche, tant que l'étape dure.

const CardScript := preload("res://scripts/ui/step_card.gd")
const StripScript := preload("res://scripts/ui/objective_strip.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const UI := preload("res://scripts/ui/interface.gd")
const GS := preload("res://scripts/core/game_state.gd")

var tree: SceneTree


func _card() -> Control:
	var card: Control = CardScript.new()
	tree.root.add_child(card)
	return card


func _end(card: Control) -> void:
	tree.paused = false
	card.free()
	CardScript.enabled_override = -1
	CardScript.pause_override = -1


## Chaque étape du chapitre a sa carte : sa place (« Étape 1 sur 10 »), un titre, un pourquoi, et des objectifs qui
## commencent par un verbe (« Glisser… », « Convaincre… »).
func test_chaque_etape_du_chapitre_a_sa_carte() -> String:
	var q := QuestScript.load_quest("rond_point")
	var steps: Array = q.get("etapes", [])
	for i in steps.size():
		var c: Dictionary = CardScript.content(q, i, {})
		var where := str((steps[i] as Dictionary).get("id", i))
		if not str(c.get("surtitre", "")).begins_with("ÉTAPE %d SUR %d" % [i + 1, steps.size()]):
			return "%s : sa place dans le chantier (« %s »)" % [where, c.get("surtitre", "")]
		if str(c.get("titre", "")) == "" or str(c.get("pourquoi", "")).length() < 20:
			return "%s : un titre et une phrase qui dit pourquoi" % where
		if (c.get("objectifs", []) as Array).is_empty():
			return "%s : au moins un objectif" % where
		for o: Dictionary in c["objectifs"]:
			var verb := str(o["texte"]).get_slice(" ", 0).to_lower()
			if not (verb.ends_with("er") or verb.ends_with("ir") or verb.ends_with("re")):
				return "%s : « %s » commence par un verbe" % [where, o["texte"]]
	return ""


## Les objectifs qui comptent disent leur nombre dès la carte : 3 boîtes, 2 habitants, puis 5 habitants à convaincre
## (le retour de l'auteur : « convainquez 5 habitants »).
func test_la_carte_dit_les_nombres() -> String:
	var q := QuestScript.load_quest("rond_point")
	var first: Array = CardScript.content(q, 0, {})["objectifs"]
	if first.size() != 2 or first[0]["compte"] != "0/3" or first[1]["compte"] != "0/2":
		return "étape 1 : 0/3 et 0/2 (%s)" % [first]
	var second: Array = CardScript.content(q, 1, {})["objectifs"]
	if second[0]["compte"] != "0/5" or not str(second[0]["texte"]).begins_with("Convaincre"):
		return "étape 2 : convaincre, 0/5 (%s)" % [second]
	var shown: Array = CardScript.content(q, 0, {"boites": "2/3"})["objectifs"]
	return "" if shown[0]["compte"] == "2/3" else "l'avancement du moteur de quêtes passe avant (%s)" % [shown]


## On la ferme soi-même, mais pas trop tôt : un appui sur E pendant les 0,8 premières secondes est avalé (il ne ferme
## rien, et ne fait rien d'autre dans le jeu) ; ensuite E la ferme, elle sort, puis n'est plus là.
func test_on_la_ferme_soi_meme_mais_pas_trop_tot() -> String:
	CardScript.enabled_override = 1
	CardScript.pause_override = 0
	var card := _card()
	card.call("_open", CardScript.content(QuestScript.load_quest("rond_point"), 0, {}))
	var msg := ""
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	card.call("_input", press)
	if not card.is_open() or card.call("armed"):
		msg = "trop tôt : l'appui ne la ferme pas"
	card.set("_t", CardScript.ARM + 0.05)
	if msg == "" and not card.call("close"):
		msg = "après %.1f s, elle se ferme" % CardScript.ARM
	for i in 40:
		await tree.process_frame
		if not card.is_open():
			break
	if msg == "" and card.is_open():
		msg = "elle est partie (sortie de %.2f s)" % CardScript.LEAVE
	_end(card)
	return msg


## En solo, le jeu attend derrière la carte ; il repart quand on la ferme.
func test_en_solo_le_jeu_attend() -> String:
	CardScript.enabled_override = 1
	CardScript.pause_override = 1
	var card := _card()
	card.call("_open", CardScript.content(QuestScript.load_quest("rond_point"), 1, {}))
	var paused := tree.paused
	card.set("_t", 1.0)
	card.call("close")
	var after := tree.paused
	_end(card)
	if not paused:
		return "en solo, le jeu se met en pause"
	return "" if not after else "fermée, le jeu repart"


## Une carte attend son tour : pas avant que l'objectif soit débloqué (le tuto le montre après la secrétaire).
func test_elle_attend_que_l_objectif_soit_debloque() -> String:
	CardScript.enabled_override = 1
	var card := _card()
	UI.reset_unlocked(false)
	var before: bool = card.can_show()
	UI.reset_unlocked(true)
	var after: bool = card.can_show()
	_end(card)
	if before:
		return "rien tant que l'objectif n'est pas débloqué"
	return "" if after else "débloqué : son tour"


## Une étape commence : sa carte part dans la file, et la ligne d'objectif attend qu'on l'ait lue.
func test_l_etape_qui_commence_a_sa_carte_et_la_ligne_attend() -> String:
	var state: Node = GS.new()
	tree.root.add_child(state)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	ui.bind(state)
	UI.reset_unlocked(true)
	CardScript.enabled_override = 1
	CardScript.pause_override = 0
	var world := Node3D.new()
	tree.root.add_child(world)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start("rond_point")
	var msg := ""
	for i in 6:
		await tree.physics_frame
		await tree.process_frame
	var card: Control = ui.step_card
	if not card.is_open() or str(card.data.get("titre", "")) != "Faire connaître le projet":
		msg = "la carte de l'étape 1 s'ouvre (vu : %s)" % [card.data]
	if msg == "" and ui.wants("objectif"):
		msg = "la ligne d'objectif attend que la carte soit lue"
	card.set("_t", 1.0)
	card.call("close")
	for i in 400:
		await tree.process_frame
		if not card.is_open():
			break
	if msg == "" and not ui.wants("objectif"):
		msg = "la carte lue, la ligne d'objectif est là"
	if msg == "" and (ui.objective_strip.rows as Array).size() != 2:
		msg = "la ligne porte les deux objectifs (%s)" % [ui.objective_strip.rows]
	world.free()
	ui.free()
	state.free()
	CardScript.enabled_override = -1
	CardScript.pause_override = -1
	return msg


## Une quête d'habitant découverte a sa carte : « Nouvelle quête · Monique Clocher », son titre, ses objectifs.
func test_une_quete_d_habitant_a_sa_carte() -> String:
	var q := QuestScript.load_quest("chat_monique")
	var c: Dictionary = CardScript.side_content(q, "Monique Clocher")
	if not str(c["surtitre"]).begins_with("NOUVELLE QUÊTE · MONIQUE"):
		return "qui la confie (« %s »)" % c["surtitre"]
	if str(c["titre"]) != str(q["titre"]) or (c["objectifs"] as Array).is_empty() or str(c["pourquoi"]) == "":
		return "son titre, pourquoi, ses objectifs : %s" % [c]
	return ""


## La ligne d'objectif (pur) : chaque objectif de l'étape, son compteur, fait ou non.
func test_la_ligne_suit_l_etape() -> String:
	var q := QuestScript.load_quest("rond_point")
	var step: Dictionary = (q["etapes"] as Array)[0]
	var rows: Array = StripScript.lines(step, {"boites": "1/3"}, ["en_parler"])
	if rows.size() != 2:
		return "deux lignes (%s)" % [rows]
	if rows[0]["compte"] != "1/3" or rows[0]["fait"] or not rows[1]["fait"]:
		return "compteur et objectif fait (%s)" % [rows]
	if not StripScript._ahead("2/3", "1/3") or StripScript._ahead("1/3", "1/3"):
		return "un compteur qui avance rebondit, pas un qui reste"
	return ""


## Une notification ne passe jamais sur la ligne d'objectif : centrée si elle a la place, sinon glissée à droite de la
## ligne (essai du chapitre en CI : « Interface/LigneObjectif / Notifications/Notification (37 px) »).
func test_une_notification_s_ecarte_de_la_ligne_d_objectif() -> String:
	var N := preload("res://scripts/ui/notifications.gd")
	if N.shift_for(1280.0, 300.0, 0.0) != 0.0:
		return "sans ligne d'objectif : centrée"
	if N.shift_for(1280.0, 300.0, 300.0) != 0.0:
		return "assez de place : centrée"
	var s: float = N.shift_for(1280.0, 560.0, 452.0)
	var left := 640.0 - 280.0 + s
	if left < 452.0 + N.SIDE_GAP - 0.01:
		return "la notification (bord gauche %.0f) passe sur la ligne (bord droit 452)" % left
	if left + 560.0 > 1280.0:
		return "la notification sort de l'écran"
	return ""


## Ni sur la fiche cartonnée, en haut à droite : entre la ligne et la fiche si elle y tient, sinon sous la ligne
## (essai « distrait », CI du 09/12 : « Interface/FicheCartonnee / Notifications/Notification (7.9 px) »).
func test_une_notification_ne_passe_pas_sur_la_fiche_cartonnee() -> String:
	var N := preload("res://scripts/ui/notifications.gd")
	var screen := 1280.0
	var fiche := 990.1
	var strip := 452.0
	for w: float in [200.0, 300.0, 480.0, 530.0, 560.0]:
		var beside: bool = N.fits_beside(screen, w, strip, fiche)
		var s: float = N.shift_for(screen, w, strip if beside else 0.0, fiche)
		var left := screen / 2.0 - w / 2.0 + s
		if left + w > fiche - N.SIDE_GAP + 0.01:
			return "largeur %.0f : la notification (bord droit %.0f) passe sur la fiche (bord gauche %.0f)" % [w, left + w, fiche]
		if beside and left < strip + N.SIDE_GAP - 0.01:
			return "largeur %.0f : à côté de la ligne, elle passe dessus (bord gauche %.0f)" % [w, left]
		if left < 0.0:
			return "largeur %.0f : elle sort de l'écran" % w
	if N.fits_beside(screen, 530.0, strip, fiche):
		return "530 px ne tiennent pas entre la ligne (452) et la fiche (990) : elle doit passer dessous"
	if not N.fits_beside(screen, 300.0, strip, fiche):
		return "300 px tiennent entre la ligne et la fiche"
	return ""


## La ligne d'objectif revient (après une conversation) pendant qu'une notification est centrée : la notification
## glisse d'abord de côté, la ligne n'entre qu'ensuite ; à aucune image l'une ne passe sur l'autre.
func test_la_ligne_d_objectif_attend_que_la_notification_s_ecarte() -> String:
	var N := preload("res://scripts/ui/notifications.gd")
	var S := preload("res://scripts/ui/objective_strip.gd")
	var screen := 1280.0
	var note_w := 497.9
	var strip_w := 408.0
	var reserved: float = S.LEFT + strip_w
	var shift := 0.0
	var show := 0.0
	var dt := 1.0 / 60.0
	for frame in 120:
		var k := UiMotion.ease_out(show)
		var drawn: float = S.LEFT - (1.0 - k) * 14.0 + strip_w if show > 0.0 else 0.0
		shift = N.next_shift(shift, screen, note_w, reserved, drawn, minf(dt * N.SHIFT_SPEED, 1.0))
		var note := Rect2(screen / 2.0 - note_w / 2.0 + shift, 22.0, note_w, 15.0)
		if show > 0.0 or S.may_enter(reserved, note):
			show = move_toward(show, 1.0, dt / S.ENTER)
		k = UiMotion.ease_out(show)
		if show > 0.0 and k > 0.02 and note.position.x < S.LEFT - (1.0 - k) * 14.0 + strip_w:
			return "image %d : la notification (bord gauche %.1f) passe sur la ligne qui entre" % [frame, note.position.x]
	if show < 1.0:
		return "la ligne d'objectif n'est jamais entrée"
	# La ligne s'élargit sous une notification déjà là : la notification se pousse, sans passer dessus.
	var s2: float = N.next_shift(0.0, screen, 560.0, 0.0, 452.0, 0.1)
	if screen / 2.0 - 280.0 + s2 < 452.0 + N.SIDE_GAP - 0.01:
		return "la ligne élargie passe sous la notification"
	if not S.may_enter(reserved, Rect2()):
		return "sans notification, la ligne entre tout de suite"
	return ""


## La fiche cartonnée arrive à droite pendant qu'une large notification est à côté de la ligne d'objectif : elle n'y
## tient plus, et passe sous la ligne dans la même image, sans rester ni sur la ligne ni sur la fiche (essai
## « distrait » de la PR #379 : « Interface/LigneObjectif / Notifications/Notification (14.9 px) » pendant qu'elle
## sortait pour revenir ailleurs).
func test_la_notification_change_de_place_dans_la_meme_image() -> String:
	var N := preload("res://scripts/ui/notifications.gd")
	var S := preload("res://scripts/ui/objective_strip.gd")
	var layer := CanvasLayer.new()
	tree.root.add_child(layer)
	var fixed := GDScript.new()  # (une ligne d'objectif posée là, sans quête derrière)
	fixed.source_code = "extends \"res://scripts/ui/objective_strip.gd\"\n" \
		+ "func _process(_d: float) -> void:\n\tpass\n" \
		+ "func reserved_right() -> float:\n\treturn 452.0\n"
	fixed.reload()
	var strip: Control = fixed.new()
	layer.add_child(strip)
	strip.position = Vector2(22, 22)
	strip.size = Vector2(430, 82)
	strip.visible = true
	strip.modulate.a = 1.0
	var card := Control.new()
	card.add_to_group(GaugeCard.GROUP)
	card.visible = false
	layer.add_child(card)
	var notes: CanvasLayer = N.new()
	tree.root.add_child(notes)
	notes.queue.append({"text": "★ Moment vécu : le stand de gaufres, à la fête du village", "seconds": 5.0})
	for i in 30:
		await tree.process_frame
	var msg := ""
	var r: Rect2 = notes.screen_rect()
	if r.size.x < 480.0 or r.position.x < 452.0 + N.SIDE_GAP - 0.5 or r.position.y > 40.0:
		msg = "au départ, la large notification est à côté de la ligne (%s)" % r
	card.position = Vector2(990.1, 19.1)
	card.size = Vector2(259.7, 200.7)
	card.visible = true
	await tree.process_frame
	r = notes.screen_rect()
	var strip_r := Rect2(22, 22, 430, 82)
	if msg == "" and (r.intersects(strip_r) or r.intersects(card.get_global_rect())):
		msg = "à l'image où la fiche arrive, la notification (%s) passe sur la ligne ou la fiche" % r
	elif msg == "" and r.position.y < strip_r.end.y:
		msg = "elle n'a plus la place à côté : elle passe sous la ligne (%s)" % r
	notes.free()
	layer.free()
	return msg
