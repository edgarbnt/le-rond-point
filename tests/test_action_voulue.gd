extends RefCounted
## L'action voulue (ticket #382, docs/systemes/18-le-jeu-qui-comprend.md, partie 1) : ce que vit le joueur. Au plus une
## pastille dans le monde, celle de ce qu'il veut (ou devrait) faire ; tout le reste en bas à droite, quatre lignes au
## plus, sans doublon ; la pastille ne saute pas d'une cible à l'autre à chaque pas.

const IA := preload("res://scripts/interaction/interactions.gd")
const ActionScript := preload("res://scripts/interaction/interaction_action.gd")
const UI := preload("res://scripts/ui/interface.gd")

var tree: SceneTree


func _at(x: float, z: float) -> Node3D:
	var n := Node3D.new()
	tree.root.add_child(n)
	n.global_position = Vector3(x, 0, z)
	return n


func _a(id: String, key: String, prio: int, who: Node3D = null, fallback := "") -> InteractionAction:
	var a: InteractionAction = ActionScript.make(id, id, key, prio, "pop", Callable())
	a.target = who
	a.fallback_input = fallback
	return a


func _ids(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for a: InteractionAction in actions:
		out.append(a.id)
	return out


func _ctx(from := Vector3.ZERO, forward := Vector3(0, 0, 1), mission: Array[Vector3] = [], suite := "") -> Dictionary:
	return {"from": from, "forward": forward, "mission": mission, "suite": suite}


## Ce que montre le jeu : {voulue (id ou ""), liste (ids, dans l'ordre affiché)}.
func _shown(c: Array[InteractionAction], ctx: Dictionary, previous := "") -> Dictionary:
	var f: Dictionary = IA.intent(c, ctx, previous)
	var order: Array[InteractionAction] = []
	order.assign(f["ordre"])
	var shown: Dictionary = IA.arrange(order, f["voulue"])
	var wanted: InteractionAction = shown["voulue"]
	var rest: Array[String] = []
	for a: InteractionAction in shown["actions"]:
		if a != wanted:
			rest.append(a.id)
	return {"voulue": wanted.id if wanted != null else "", "liste": rest, "cle": f["cle"], "cible": f["cible"]}


## Devant un habitant qui n'a pas le projet, la feuille en main : la pastille « Donner » sur lui ; en bas à droite,
## parler, lire, poser, lancer (le cas du ticket). « Donner » n'est pas répété dans la liste.
func test_devant_un_habitant_la_feuille_en_main() -> String:
	var gerard := _at(0, 1.0)
	var c: Array[InteractionAction] = [_a("donner", "interact", 70, gerard), _a("parler", "interact", 60, gerard, "use"),
		_a("lire", "examine", 40), _a("poser", "drop", 20), _a("viser", "throw", 20)]
	var s := _shown(c, _ctx())
	var cible: Variant = s["cible"]
	gerard.free()
	if s["voulue"] != "donner":
		return "la pastille devrait être « Donner » : %s" % str(s)
	for id: String in ["lire", "poser", "viser"]:
		if not (s["liste"] as Array).has(id):
			return "« %s » manque en bas à droite : %s" % [id, str(s["liste"])]
	if (s["liste"] as Array).has("donner") or (s["liste"] as Array).size() > IA.LIST_LINES:
		return "la liste : %s" % str(s["liste"])
	return "" if cible == gerard else "le chevron devrait aller sur Gérard"


## Un habitant seulement à portée, sur le côté (2 m) : pas de pastille, sa conversation est dans la liste.
func test_a_portee_sur_le_cote_pas_de_pastille() -> String:
	var monique := _at(2.0, 0.3)
	var c: Array[InteractionAction] = [_a("parler", "interact", 60, monique, "use"), _a("poser", "drop", 20)]
	var s := _shown(c, _ctx())
	monique.free()
	if s["voulue"] != "":
		return "pas de pastille pour un habitant sur le côté : %s" % str(s)
	return "" if (s["liste"] as Array).has("parler") else "« Parler » doit être en bas à droite : %s" % str(s)


## Ce que demande la mission l'emporte : Gérard (pas encore pour le projet) à 1,8 m l'emporte sur Nadia, juste devant,
## qui l'est déjà.
func test_la_mission_l_emporte() -> String:
	var nadia := _at(0, 1.0)
	var gerard := _at(1.6, 0.8)
	var talk_g := _a("parler", "interact", 60, gerard, "use")
	var c: Array[InteractionAction] = [_a("parler", "interact", 60, nadia, "use"), talk_g]
	var mission: Array[Vector3] = [Vector3(1.6, 0, 0.8)]
	var f: Dictionary = IA.intent(c, _ctx(Vector3.ZERO, Vector3(0, 0, 1), mission))
	nadia.free()
	gerard.free()
	return "" if f["voulue"] == talk_g else "la pastille va à celui que demande la mission"


## La suite logique : on vient de prendre une feuille, la pastille dit « Lire », au-dessus de la tête du maire (sans
## cible : pas de chevron ailleurs). Assis, « Se lever » est voulu.
func test_la_suite_logique() -> String:
	var c: Array[InteractionAction] = [_a("lire", "examine", 40), _a("poser", "drop", 20), _a("viser", "throw", 20)]
	var s := _shown(c, _ctx(Vector3.ZERO, Vector3(0, 0, 1), [], "lire"))
	if s["voulue"] != "lire" or s["cible"] != null:
		return "après avoir pris une feuille, la pastille dit « Lire », sur soi : %s" % str(s)
	var none := _shown(c, _ctx())
	if none["voulue"] != "":
		return "sans suite logique, poser et lancer n'ont pas de pastille : %s" % str(none)
	var seated: Array[InteractionAction] = [_a("se_lever", "interact", 100)]
	return "" if _shown(seated, _ctx())["voulue"] == "se_lever" else "assis, « Se lever » est voulu"


## En longeant la place devant cinq habitants, la pastille change au plus une fois par seconde, et ne revient jamais
## sur celui d'avant (pas de va-et-vient).
func test_la_pastille_ne_saute_pas() -> String:
	var people: Array[Node3D] = []
	for i in 5:
		people.append(_at(1.5 * i, 1.0))
	var previous := ""
	var changes: Array[float] = []
	var seen: Array[String] = []
	var out := ""
	var t := 0.0
	var dt := 1.0 / 30.0
	while t < 5.5 and out == "":
		var from := Vector3(-0.5 + 1.4 * t, 0, 0)  # (on marche à 1,4 m/s en regardant devant soi, un peu vers eux)
		var c: Array[InteractionAction] = []
		for p in people:
			if Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() < 2.2:
				c.append(_a("parler", "interact", 60, p, "use"))
		var f: Dictionary = IA.intent(c, _ctx(from, Vector3(1, 0, 0.6).normalized()), previous)
		var key := str(f["cle"])
		if key != previous:
			if key != "" and seen.has(key):
				out = "la pastille revient sur %s (va-et-vient)" % key
			if not changes.is_empty() and t - changes.back() < 0.5 and key != "":
				out = "la pastille change deux fois en %.2f s" % (t - changes.back())
			changes.append(t)
			if previous != "":
				seen.append(previous)
			previous = key
		t += dt
	var wanted_changes := changes.size()
	for p in people:
		p.free()
	if out != "":
		return out
	return "" if wanted_changes / 5.5 <= 2.0 else "%d changements en 5,5 s" % wanted_changes


## Debout sur le rouleau, un cône à ses pieds déjà voulu : « Conduire le rouleau » garde sa touche E (la liste), le cône
## passe sur T (PR #371 : bloqué 600 s à l'étape « enrobe »). Contre la pelleteuse, même chose.
func test_l_engin_garde_sa_touche() -> String:
	var roller := _at(0, 0)
	var cone := _at(0, 0.6)
	var drive := _a("poste:monter:rouleau", "interact", 80)
	drive.anchor = roller
	drive.radius = 1.3
	var take := _a("prendre", "interact", 65, cone, "use")
	var c: Array[InteractionAction] = [drive, take]
	var prev: String = IA.want_key(take)
	var s := _shown(c, _ctx(), prev)
	roller.free()
	cone.free()
	if drive.key != "interact":
		return "« Conduire » a perdu sa touche : %s" % str(s)
	if not (s["liste"] as Array).has("poste:monter:rouleau") and s["voulue"] != "poste:monter:rouleau":
		return "« Conduire » n'est plus proposé : %s" % str(s)
	return "" if take.key == "use" else "le cône passe sur sa touche de repli"


## La cible d'avant a disparu (une feuille froissée, un habitant rentré) : pas d'erreur, une nouvelle pastille.
func test_la_cible_d_avant_a_disparu() -> String:
	var gone := _at(0, 0.8)
	var prev: String = IA.want_key(_a("prendre", "interact", 65, gone))
	gone.free()
	var other := _at(0.2, 0.7)
	var c: Array[InteractionAction] = [_a("prendre", "interact", 65, other, "use")]
	var s := _shown(c, _ctx(), prev)
	other.free()
	return "" if s["voulue"] == "prendre" else "la nouvelle chose devant soi n'a pas la pastille : %s" % str(s)


## À l'écran : une seule pastille dans le monde, la liste en bas à droite (quatre lignes au plus, dans l'ordre des
## touches), rien ne se chevauche ; plus rien à faire : tout s'en va.
func test_a_l_ecran_une_pastille_et_la_liste_en_bas_a_droite() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 4.4, 6.8)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.make_current()
	var me := Node3D.new()
	root.add_child(me)
	var gerard := Node3D.new()
	root.add_child(gerard)
	gerard.position = Vector3(0, 0, -1.0)
	var ui: Interface = UI.new()
	tree.root.add_child(ui)
	var rows := [{"id": "donner", "texte": "Donner le projet à Gérard", "touche": "interact", "prio": 70,
			"ancre": gerard, "voulue": true},
		{"id": "parler", "texte": "Parler à Gérard", "touche": "use", "prio": 60, "ancre": gerard, "voulue": false},
		{"id": "poser", "texte": "Poser", "touche": "drop", "prio": 20, "voulue": false},
		{"id": "viser", "texte": "Lancer", "touche": "throw", "prio": 20, "maintenir": true, "voulue": false},
		{"id": "lire", "texte": "Lire la feuille", "touche": "examine", "prio": 40, "voulue": false}]
	UI.set_actions(rows, me)
	for _f in 40:
		await tree.process_frame
	var pills := ui.key_pills.shown()
	var listed := ui.action_list.shown()
	var screen := ui.get_viewport().get_visible_rect().size
	var out := ""
	if pills.size() != 1 or str(pills[0]["id"]) != "donner":
		out = "une seule pastille dans le monde, « Donner » : %s" % str(pills)
	elif listed.size() != 4:
		out = "quatre lignes en bas à droite : %s" % str(listed)
	else:
		var ids := listed.map(func(d: Dictionary) -> String: return str(d["id"]))
		if ids != ["parler", "poser", "viser", "lire"]:
			out = "l'ordre des touches (E, T, poser, lancer, lire) : %s" % str(ids)
		for d: Dictionary in listed:
			var r: Rect2 = d["rect"]
			if r.end.x < screen.x * 0.75 or r.position.y < screen.y * 0.5 or r.end.x > screen.x or r.end.y > screen.y:
				out = "« %s » n'est pas en bas à droite : %s" % [d["texte"], r]
			if r.intersects(pills[0]["rect"]):
				out = "« %s » chevauche la pastille" % d["texte"]
	UI.set_actions([], me)
	for _f in 30:
		await tree.process_frame
	if out == "" and (not ui.action_list.shown().is_empty() or not ui.key_pills.shown().is_empty()):
		out = "plus rien à faire : la liste et la pastille s'en vont"
	ui.free()
	root.free()
	return out
