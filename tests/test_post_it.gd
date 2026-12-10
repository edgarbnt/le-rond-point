extends RefCounted
## Post-it du pense-bête et étiquette d'action.

const PI_ := preload("res://scripts/ui/post_it.gd")
const UI := preload("res://scripts/ui/interface.gd")

const Essai := preload("res://tests/quetes_essai.gd")

var tree: SceneTree


func _items(done: Array, now: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in 5:
		out.append({"text": "objectif %d" % i, "done": i in done, "done_at": now - 100.0 if i in done else -1.0})
	return out


func test_plus_de_3_objectifs_seuls_les_3_premiers_non_faits() -> String:
	var none: Array[int] = PI_.visible_indices(_items([], 0.0), 0.0)
	var one_done: Array[int] = PI_.visible_indices(_items([1], 0.0), 0.0)
	var two_done: Array[int] = PI_.visible_indices(_items([0, 2], 0.0), 0.0)
	if none != [0, 1, 2]:
		return "aucun fait : %s" % [none]
	if one_done != [0, 2, 3]:
		return "le 2e fait : %s" % [one_done]
	return "" if two_done == [1, 3, 4] else "1er et 3e faits : %s" % [two_done]


func test_objectif_tout_juste_coche_reste_visible() -> String:
	var items := _items([], 10.0)
	items[0]["done"] = true
	items[0]["done_at"] = 9.0  # coché il y a 1 s
	var soon: Array[int] = PI_.visible_indices(items, 10.0)
	var later: Array[int] = PI_.visible_indices(items, 9.0 + PI_.LINGER_TIME + 0.1)
	return "" if soon == [0, 1, 2] and later == [1, 2, 3] else "%s puis %s" % [soon, later]


func test_cocher_barre_avec_une_animation() -> String:
	var p: Control = PI_.new()
	var texts: Array[String] = ["Convaincre les habitants", "Dépouiller"]
	p.set_objectives(texts)
	if not p.check("Dépouiller"):
		p.free()
		return "cocher un objectif existant a échoué"
	var start: float = p.strike_progress(1)
	p.advance(PI_.STRIKE_TIME / 2.0)
	var middle: float = p.strike_progress(1)
	p.advance(PI_.STRIKE_TIME)
	var end: float = p.strike_progress(1)
	var again: bool = p.check(1)
	var unknown: bool = p.check("Repeindre la mairie")
	var other: float = p.strike_progress(0)
	p.free()
	if not (is_zero_approx(start) and middle > 0.2 and middle < 0.8 and is_equal_approx(end, 1.0)):
		return "le trait doit avancer : %.2f, %.2f, %.2f" % [start, middle, end]
	if again or unknown:
		return "cocher deux fois ou un objectif inconnu doit renvoyer false"
	return "" if is_zero_approx(other) else "un objectif non coché ne doit pas être barré"


func test_suit_l_etape_de_la_quete() -> String:
	var quests: Node = load("res://scripts/core/quest_engine.gd").new()
	tree.root.add_child(quests)
	quests.start_data("essai", Essai.charger("essai"))
	var p: Control = PI_.new()
	p.follow(quests)
	p._process(0.1)
	var msg := ""
	var first: String = quests.objectives()[0]["texte"]
	if p.objectives.size() != 1 or p.objectives[0]["text"] != first:
		msg = "le post-it montre l'objectif de la première étape (%s)" % [p.objectives]
	if msg == "":
		quests.force_next_step()
		p._process(0.1)
		var second: String = quests.objectives()[0]["texte"]
		if p.objectives.size() != 2 or not p.objectives[0]["done"] or p.objectives[1]["text"] != second:
			msg = "à l'étape suivante, l'ancien objectif est coché et le nouveau arrive"
		else:
			p._process(PI_.LINGER_TIME + 1.5)
			if p.objectives.size() != 1 or p.objectives[0]["text"] != second:
				msg = "l'objectif fait laisse sa place"
	p.free()
	quests.queue_free()
	await tree.process_frame
	return msg


func test_pastilles_de_touche() -> String:
	# les pastilles de touche (ticket #335) : une par action, la touche du clavier ou de la manette
	var ui: CanvasLayer = UI.new()
	tree.root.add_child(ui)
	UI.set_actions([{"id": "prendre", "texte": "Prendre le projet", "touche": "interact", "prio": 65},
		{"id": "glisser", "texte": "Glisser le projet dans la boîte", "touche": "interact", "prio": 90}])
	var pills: KeyPills = ui.key_pills
	var shown := pills.shown()
	var main: Array = shown.filter(func(d: Dictionary) -> bool: return d["principale"])
	var key_pad := KeyPills.key_name("interact", true)
	UI.hide_action()
	var leaving := pills.get_children().all(func(c: Node) -> bool: return UiMotion.is_leaving(c as CanvasItem) or not is_instance_valid(c))
	ui.free()
	if shown.size() != 2 or main.size() != 1 or str(main[0]["texte"]) != "Glisser le projet dans la boîte":
		return "deux pastilles, la plus prioritaire en principale : %s" % [shown]
	var keys := shown.map(func(d: Dictionary) -> String: return str(d["touche"]))
	if not keys.has("E") or key_pad != "A":
		return "touches : clavier %s, manette %s" % [keys, key_pad]
	return "" if leaving else "les pastilles doivent s'en aller quand il n'y a plus rien à faire"
