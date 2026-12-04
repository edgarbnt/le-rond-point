extends RefCounted
## Interface papeterie : état de la partie, éphéméride, fiche cartonnée.

const GS := preload("res://scripts/core/game_state.gd")
const UI := preload("res://scripts/ui/interface.gd")

var tree: SceneTree


func _make() -> Array:
	var state: Node = GS.new()
	tree.root.add_child(state)
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	ui.bind(state)
	return [state, ui]


func _free(pair: Array) -> void:
	for n: Node in pair:
		n.free()


func test_valeurs_de_depart() -> String:
	var s: Node = GS.new()
	var ok: bool = s.budget == 260000 and s.date == "2026-03-14" and is_equal_approx(s.hour, 8.5) \
		and s.cube_value == 10000 and is_equal_approx(s.popularity_threshold, 50.0)
	s.free()
	return "" if ok else "valeurs de départ différentes de data/depart.json et des fiches"


func test_jour_de_la_semaine() -> String:
	var s: Node = GS.new()
	var cases := {"2026-03-14": "samedi", "2026-09-14": "lundi", "2026-09-18": "vendredi", "2028-04-01": "samedi"}
	for d: String in cases:  # dates du calendrier de la fiche 00
		s.date = d
		if s.weekday_name() != cases[d]:
			s.free()
			return "%s : %s au lieu de %s" % [d, s.weekday_name(), cases[d]]
	s.free()
	return ""


func test_etat_du_guichet() -> String:
	var s: Node = GS.new()
	var cases := [[8.0, GS.Counter.CLOSED], [8.5, GS.Counter.OPEN], [11.99, GS.Counter.OPEN], [12.0, GS.Counter.LUNCH],
		[13.5, GS.Counter.OPEN], [16.9, GS.Counter.OPEN], [17.0, GS.Counter.CLOSED]]
	for c: Array in cases:
		s.hour = c[0]
		if s.counter_state() != c[1]:
			s.free()
			return "à %.2f h, guichet dans l'état %d au lieu de %d" % [c[0], s.counter_state(), c[1]]
	s.free()
	return ""


func test_format_des_euros() -> String:
	var got: String = GS.format_euros(1236000)
	return "" if got == "1 236 000 €" and GS.format_euros(950) == "950 €" else "format : " + got


func test_changer_le_budget_met_a_jour_l_affichage() -> String:
	var p := _make()
	var card: Control = p[1].gauge_card
	var before: String = card.budget_text
	p[0].budget = 180000
	var after: String = card.budget_text
	var full: int = card.cubes_full
	var empty: int = card.cubes_empty
	_free(p)
	if before == after:
		return "le montant affiché n'a pas changé"
	if not after.begins_with("180"):
		return "montant affiché : " + after
	return "" if full == 18 and empty == 8 else "cubes : %d pleins, %d vides (attendu 18 et 8)" % [full, empty]


func test_popularite_affichee() -> String:
	var p := _make()
	p[0].popularity = 46.4
	var card: Control = p[1].gauge_card
	var ok: bool = card.popularity_text == "46 %" and is_equal_approx(card.threshold, 50.0)
	_free(p)
	return "" if ok else "popularité affichée : " + card.popularity_text


func test_ephemeride_suit_l_heure_et_la_date() -> String:
	var p := _make()
	p[0].date = "2027-04-13"
	p[0].hour = 12.25
	var e: Control = p[1].ephemeride
	var got := [e.month_text, e.day_text, e.weekday_text, e.hour_text, e.counter_text]
	_free(p)
	return "" if got == ["AVRIL 2027", "13", "Mardi", "12:15", "Pause déjeuner"] else str(got)


## La liste des actions ne recouvre jamais « Dans les bras » (l'essai du chapitre les voyait se chevaucher, ticket #286).
## L'essai du chapitre (#286) : une pile de feuilles fait « Dans les bras » presque aussi large que l'écran ; les lignes
## ne peuvent plus se mettre à côté : elles passent au-dessus.
func test_liste_d_actions_au_dessus_d_une_grosse_pile() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	UI.unlock_all()
	var pile: Array = []
	for i in 40:
		pile.append(Color.WHITE if i % 2 else Color.ORANGE)
	UI.set_arms(pile, true)
	UI.set_actions([
		{"id": "a", "touche": "E", "texte": "Photocopier (6 exemplaires)"},
		{"id": "b", "touche": "R", "texte": "Poser"},
		{"id": "c", "touche": "F", "texte": "Lancer"},
		{"id": "d", "touche": "V", "texte": "Lire la feuille"}])
	await tree.create_timer(1.2).timeout
	var r := UiAudit.audit(ui.get_viewport())
	var msg := ""
	for d: Dictionary in r.get("defauts", []):
		msg = "défaut : " + str(d).left(200)
	if msg == "" and ui.arms_indicator.size.x > 520.0:
		msg = "« Dans les bras » large de %d px pour 40 feuilles (la pile doit s'entasser)" % ui.arms_indicator.size.x
	_free(p)
	return msg


func test_liste_d_actions_a_cote_de_dans_les_bras() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	UI.unlock_all()
	UI.set_arms([Color.RED, Color.BLUE, Color.ORANGE, Color.GREEN, Color.YELLOW, Color.PURPLE], true)  # six : il est large
	UI.set_actions([
		{"id": "a", "touche": "E", "texte": "Donner la chemise orange à un conseiller municipal"},
		{"id": "b", "touche": "T", "texte": "Parler à Thibault Calculo, du bureau d'études"},
		{"id": "c", "touche": "V", "texte": "Lire le projet du rond-point"}])
	await tree.create_timer(1.2).timeout
	var r := UiAudit.audit(ui.get_viewport())
	var msg := ""
	for d: Dictionary in r.get("defauts", []):
		var t := str(d)
		if t.contains("DansLesBras"):
			msg = "chevauchement : " + t.left(200)
	_free(p)
	return msg


## Pendant un geste (pousser le tracteur), la liste des actions ne recouvre jamais la carte du geste, même avec une
## longue ligne (l'essai du chapitre les voyait se chevaucher de 27 px, ticket #286).
func test_liste_d_actions_a_cote_d_un_geste() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var g: CanvasLayer = (load("res://scripts/ui/gestures.gd") as GDScript).new()
	tree.root.add_child(g)
	p.append(g)
	UI.unlock_all()
	g.start({"type": "sequence", "touches": 4}, "Pousser le tracteur", "", func(_ok: bool) -> void: pass)
	UI.set_actions([
		{"id": "a", "touche": "E", "texte": "Pousser le tracteur pour qu'il démarre (à deux)"},
		{"id": "b", "touche": "R", "texte": "Poser"},
		{"id": "c", "touche": "F", "texte": "Lancer"},
		{"id": "d", "touche": "V", "texte": "Lire la feuille"}])
	await tree.create_timer(1.2).timeout
	var r := UiAudit.audit(ui.get_viewport())
	var msg := ""
	for d: Dictionary in r.get("defauts", []):
		if str(d).contains("Gestes"):
			msg = "chevauchement : " + str(d).left(200)
	if msg == "" and not g.active():
		msg = "le geste a commencé"
	g.stop(false)
	# la carte se range : la liste l'évite encore (32 px de chevauchement à la fin d'un geste, essai du 04/12)
	for i in 3:
		await tree.process_frame
		r = UiAudit.audit(ui.get_viewport())
		for d: Dictionary in r.get("defauts", []):
			if msg == "" and str(d).contains("Gestes"):
				msg = "la carte se range, la liste l'évite encore : " + str(d).left(200)
	_free(p)
	return msg


## L'essai du chapitre (04/12) : au passage d'étape, le pense-bête arrive agrandi (118 %) ; la fiche cartonnée se
## réglait sur sa taille de mise en page et il la recouvrait de 28 px.
func test_la_fiche_reste_sous_le_pense_bete_qui_arrive_agrandi() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	UI.unlock_all()
	var texts: Array[String] = []
	for i in 4:
		texts.append("Poser les cônes sur les marques orange du carrefour, une par une, sans se faire renverser")
	ui.post_it.set_objectives(texts)
	await tree.process_frame
	ui.post_it.scale = Vector2(1.18, 1.18)
	ui.post_it.rotation = deg_to_rad(6.0)
	await tree.process_frame
	await tree.process_frame
	var post: Rect2 = ui.post_it.get_global_transform() * Rect2(Vector2.ZERO, ui.post_it.size)
	var card: Rect2 = ui.gauge_card.get_global_transform() * Rect2(Vector2.ZERO, ui.gauge_card.size)
	_free(p)
	return "" if post.end.y <= card.position.y + 2.0 else "le pense-bête descend à %d px, la fiche commence à %d px" % [post.end.y, card.position.y]


## L'essai du chapitre (04/12) : quand le pense-bête s'allonge (nouvelle étape), il grandit en glissant ; la fiche se
## réglait sur lui avec une image de retard et il la recouvrait de 33 px. Aucune image de chevauchement.
func test_la_fiche_suit_le_pense_bete_qui_grandit_image_par_image() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	UI.unlock_all()
	var one: Array[String] = ["Rallier des habitants au projet"]
	ui.post_it.set_objectives(one)
	await tree.process_frame
	await tree.process_frame
	var texts: Array[String] = []
	for i in 4:
		texts.append("Poser les cônes sur les marques orange du carrefour, une par une, sans se faire renverser")
	ui.post_it.set_objectives(texts)
	await tree.process_frame  # (process_frame arrive avant les _process : on regarde chaque image une fois calculée)
	var msg := ""
	for i in 40:
		await tree.process_frame
		var post: Rect2 = ui.post_it.get_global_transform() * Rect2(Vector2.ZERO, ui.post_it.size)
		var card: Rect2 = ui.gauge_card.get_global_transform() * Rect2(Vector2.ZERO, ui.gauge_card.size)
		if post.end.y > card.position.y + 2.0:
			msg = "image %d : le pense-bête descend à %d px, la fiche commence à %d px" % [i, post.end.y, card.position.y]
			break
	_free(p)
	return msg


## « Dans les bras » cède sa place à un geste (sa carte monte du bas de l'écran : chevauchement, CI du 04/12) ; la
## fin du geste ne la rend pas pendant qu'on lit encore une feuille.
func test_dans_les_bras_cede_sa_place_a_un_geste() -> String:
	var arms := ArmsIndicator.new()
	tree.root.add_child(arms)
	var msg := ""
	arms.set_colors([Color.RED], true)
	arms.suppress("geste", true)
	if not arms.suppressed:
		msg = "pendant un geste, la jauge se range"
	arms.suppress("lecture", true)
	arms.suppress("geste", false)
	if msg == "" and not arms.suppressed:
		msg = "la feuille lue tient encore la place"
	arms.suppress("lecture", false)
	if msg == "" and arms.suppressed:
		msg = "plus rien ne la cache : elle revient"
	arms.free()
	return msg


## À la fin d'un geste, « Dans les bras » attend que la carte soit rangée pour revenir (il revenait pendant qu'elle
## partait : 3 px de chevauchement, essai du 04/12 ; règle « ce qui s'en va tient sa place », 03-interface.md).
func test_dans_les_bras_attend_que_la_carte_du_geste_soit_partie() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	var g: CanvasLayer = (load("res://scripts/ui/gestures.gd") as GDScript).new()
	tree.root.add_child(g)
	p.append(g)
	UI.unlock_all()
	g.start({"type": "sequence", "touches": 4}, "Monter le podium", "", func(_ok: bool) -> void: pass)
	await tree.create_timer(0.5).timeout
	var msg := ""
	if not ui.arms_indicator.suppressed:
		msg = "pendant le geste, « Dans les bras » est rangé"
	g.stop(true)
	await tree.process_frame
	if msg == "" and g.on_screen() and not ui.arms_indicator.suppressed:
		msg = "la carte se range : « Dans les bras » attend encore"
	await tree.create_timer(0.6).timeout
	if msg == "" and g.on_screen():
		msg = "la carte finit par partir"
	if msg == "" and ui.arms_indicator.suppressed:
		msg = "la carte partie, « Dans les bras » reprend sa place"
	_free(p)
	return msg
