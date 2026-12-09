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


## Pendant un geste (pousser le tracteur), les pastilles ne recouvrent jamais la carte du geste, même avec une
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


## La ligne d'objectif (en haut à gauche) et la fiche cartonnée (en haut à droite) ne se chevauchent jamais, même avec
## la plus longue ligne et la fiche qui passe en même temps (ticket #363 ; avant : la ligne du moment, #334).
func test_la_ligne_d_objectif_et_la_fiche_ne_se_chevauchent_pas() -> String:
	var p := _make()
	var ui: CanvasLayer = p[1]
	UI.unlock_all()
	ui.objective_strip.title = "LE CHANTIER : BALISER"
	ui.objective_strip.rows = [{"texte": "Poser les cônes sur les marques orange du carrefour, une par une, sans se faire renverser par le tracteur de Sylvie", "compte": "12/14", "fait": false}]
	ui.objective_strip._resize()
	ui.flash("fiche")
	for i in 30:
		await tree.process_frame
	var strip: Rect2 = ui.objective_strip.get_global_rect()
	var card: Rect2 = ui.gauge_card.get_global_transform() * Rect2(Vector2.ZERO, ui.gauge_card.size)
	var shown: bool = ui.objective_strip.visible and ui.gauge_card.visible
	_free(p)
	if not shown:
		return "la ligne et la fiche s'affichent toutes les deux"
	return "" if not strip.grow(-2.0).intersects(card) else "la ligne %s chevauche la fiche %s" % [strip, card]


