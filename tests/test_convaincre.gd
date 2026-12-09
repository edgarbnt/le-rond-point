extends RefCounted
## Convaincre, pour de vrai (ticket #383, docs/systemes/18-le-jeu-qui-comprend.md, partie 3) : chaque habitant qui
## hésite dit ce qui le ferait changer d'avis ; le bon argument le convainc, un mauvais ne fâche pas ; un partisan
## acquis le reste (bousculé, il se fâche, mais le compteur ne redescend pas) ; chaque nouveau partisan s'annonce.

const RelationsScript := preload("res://scripts/world/relations.gd")
const ConversationsScript := preload("res://scripts/world/conversations.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const NotificationsScript := preload("res://scripts/ui/notifications.gd")

var tree: SceneTree


## Le rond-point en cours, à l'étape du soutien (5 habitants), avec les relations et les notifications.
func _scene() -> Dictionary:
	var world := Node.new()
	tree.root.add_child(world)
	var quests: Node = QuestScript.new()
	world.add_child(quests)
	quests.start_data("rond_point", {"id": "rond_point", "titre": "Le rond-point", "etapes": [{"id": "soutien",
		"objectifs": [{"id": "soutien", "texte": "Convaincre", "condition": {"type": "soutien", "nombre": 5}}]}]})
	var rel: Node = RelationsScript.new()
	world.add_child(rel)
	var notes: Node = NotificationsScript.new()
	world.add_child(notes)
	return {"world": world, "quests": quests, "rel": rel, "notes": notes}


func _said(notes: Node) -> Array[String]:
	var out: Array[String] = []
	if str(notes.get("current")) != "":
		out.append(str(notes.get("current")))
	for q: Dictionary in notes.get("queue"):
		out.append(str(q["text"]))
	return out


## Le bon argument convainc Gérard : il est pour, la notification le dit (« 1 sur 5 ») ; bousculé ensuite, il se fâche
## mais reste pour ; envoyé bouler, il retire son soutien, et c'est annoncé.
func test_le_bon_argument_convainc_et_reste_acquis() -> String:
	var s := _scene()
	var rel: Relations = s["rel"]
	rel._announce()  # (la première lecture : rien à annoncer)
	rel.record(1, "gerard", "convaincu")
	rel._announce()
	var said := _said(s["notes"])
	var out := ""
	if rel.supporters() != ["gerard"]:
		out = "Gérard devrait être pour : %s" % str(rel.supporters())
	elif not said.has("Gérard Pinçon est pour le projet ! (1 sur 5)"):
		out = "la notification : %s" % str(said)
	if out == "":
		for i in 4:
			rel.record(1, "gerard", "bouscule")
		rel._announce()
		if rel.best_sympathy("gerard") >= 0 or rel.supporters() != ["gerard"]:
			out = "bousculé, il se fâche (%d) mais reste pour : %s" % [rel.best_sympathy("gerard"), str(rel.supporters())]
	if out == "":
		rel.record(1, "gerard", "envoye_bouler")
		rel._announce()
		if not rel.supporters().is_empty():
			out = "envoyé bouler, il retire son soutien"
		elif not _said(s["notes"]).has("Gérard Pinçon retire son soutien… (0 sur 5)"):
			out = "le retrait s'annonce : %s" % str(_said(s["notes"]))
	s["world"].free()
	return out


## Un service rendu convainc, même Jean-Pierre (que sa sympathie seule ne fait jamais changer d'avis) ; une sympathie
## qui atteint le seuil aussi, et elle reste acquise quand une rumeur la fait redescendre.
func test_un_service_convainc_et_le_seuil_reste_acquis() -> String:
	var s := _scene()
	var rel: Relations = s["rel"]
	rel.record(1, "jean_pierre", "aide")
	rel.set_sympathy("kevin", 0, RelationsScript.SUPPORT + 1)
	rel.adjust("kevin", 0, -10)
	var sup := rel.supporters()
	s["world"].free()
	if not sup.has("jean_pierre"):
		return "un service rendu convainc Jean-Pierre : %s" % str(sup)
	return "" if sup.has("kevin") else "Kévin, passé pour, le reste : %s" % str(sup)


## Trois arguments, dont le bon, toujours les mêmes pour un habitant ; « Qu'est-ce qui vous ferait changer d'avis ? »
## reste proposé. Un mauvais argument ne fâche pas (ni ton ni effet).
func test_trois_arguments_dont_le_bon() -> String:
	var conv: Conversations = ConversationsScript.new()
	var t: Dictionary = conv.topics.get("commun_convaincre", {})
	conv.free()
	if t.is_empty() or not t.get("arguments", false):
		return "le sujet « commun_convaincre » manque"
	var choices: Array = t["choix"]
	for c: Dictionary in choices:
		if c.has("argument") and (str(c.get("ton", "")) != "argumente" or c.has("effets")):
			return "un argument ne fâche pas : « %s » doit avoir le ton « argumente », sans effets" % c["texte"]
	var shown: Array[int] = ConversationsScript.argument_choices(choices, "economie", "gerard")
	var again: Array[int] = ConversationsScript.argument_choices(choices, "economie", "gerard")
	var args := shown.filter(func(i: int) -> bool: return (choices[i] as Dictionary).has("argument"))
	if args.size() != 3 or shown != again:
		return "trois arguments, toujours les mêmes : %s / %s" % [str(shown), str(again)]
	if not args.any(func(i: int) -> bool: return str(choices[i]["argument"]) == "economie"):
		return "le bon argument (economie) n'est pas proposé à Gérard"
	return "" if shown.size() == 4 else "« Qu'est-ce qui vous ferait changer d'avis ? » reste proposé"


## Chaque habitant a un souci (sa fiche) et le dit ; son argument existe dans le sujet (ou aucun : un service).
func test_chaque_habitant_a_son_souci() -> String:
	var conv: Conversations = ConversationsScript.new()
	var known := {}
	for c: Dictionary in (conv.topics.get("commun_convaincre", {}) as Dictionary).get("choix", []):
		if c.has("argument"):
			known[str(c["argument"])] = true
	conv.free()
	var convincible := 0
	for h: Dictionary in Residents.all():
		if str(h.get("souci", "")) == "" or str(h.get("souci_dit", "")) == "":
			return "%s n'a pas de souci" % h["id"]
		var a := str(h.get("argument", ""))
		if a != "" and not known.has(a):
			return "%s : argument « %s » inconnu" % [h["id"], a]
		if a != "":
			convincible += 1
			if str(h.get("convaincu_dit", "")) == "":
				return "%s ne dit rien quand on le convainc" % h["id"]
	return "" if convincible >= 8 else "trop peu d'habitants à convaincre par un argument (%d)" % convincible


## L'annonce (pure).
func test_l_annonce() -> String:
	var a: String = RelationsScript.announcement("Gérard Pinçon", true, 3, 5)
	var b: String = RelationsScript.announcement("Bernard Maillet", false, 2, 5)
	var c: String = RelationsScript.announcement("Nadia Fibre", true, 1, 0)
	if a != "Gérard Pinçon est pour le projet ! (3 sur 5)" or b != "Bernard Maillet retire son soutien… (2 sur 5)":
		return "%s / %s" % [a, b]
	return "" if c == "Nadia Fibre est pour le projet !" else c
