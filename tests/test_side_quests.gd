extends RefCounted
## Les quêtes secondaires à découvrir et le carnet (ticket #127).

const SideScript := preload("res://scripts/core/side_quests.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const NotebookScript := preload("res://scripts/ui/notebook.gd")

var tree: SceneTree

const QUEST := {
	"titre": "Le chat sur le toit", "secondaire": true,
	"decouverte": {"type": "evenement", "nom": "miaou"},
	"etapes": [
		{"id": "trouver", "titre": "Trouver le chat", "objectifs": [
			{"id": "echelle", "texte": "Poser l'échelle", "condition": {"type": "evenement", "nom": "echelle_posee"}}]},
		{"id": "rendre", "titre": "Rendre le chat", "objectifs": [
			{"id": "chat", "texte": "Rendre le chat", "condition": {"type": "evenement", "nom": "chat_rendu"}}]},
	],
}


func test_declencheurs() -> String:
	var ctx := {"joueurs": [Vector3(1, 0, 1)], "habitants": {"monique": Vector3(2, 0, 1)}, "heure": 13.2,
		"sympathie": {"kevin": 45}, "evenement": "miaou", "parle_a": "monique"}
	var near := ctx.duplicate()
	near.erase("parle_a")
	if SideScript.triggered({"type": "parler", "habitant": "monique"}, near):
		return "passer à côté de Monique ne suffit pas : il faut lui parler (ticket #269)"
	var checks := [
		[{"type": "parler", "habitant": "monique"}, true],
		[{"type": "parler", "habitant": "gerard"}, false],
		[{"type": "lieu", "position": [1, 1.5], "rayon": 1.0, "heure_min": 13.1, "heure_max": 13.4}, true],
		[{"type": "lieu", "position": [1, 1.5], "rayon": 1.0, "heure_min": 14.0}, false],
		[{"type": "relation", "habitant": "kevin", "sympathie": 40}, true],
		[{"type": "relation", "habitant": "kevin", "sympathie": 60}, false],
		[{"type": "evenement", "nom": "miaou"}, true],
		[{"type": "evenement", "nom": "ouaf"}, false],
		[{}, false],
	]
	for c: Array in checks:
		if SideScript.triggered(c[0], ctx) != c[1]:
			return "%s : attendu %s" % [c[0], c[1]]
	return ""


func test_decouverte_et_avancement() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	side.register("chat_test", QUEST)
	var msg := ""
	main.notify("miaou")  # l'événement fait découvrir la quête
	if not side.discovered.has("chat_test"):
		msg = "la quête n'est pas découverte"
	else:
		main.notify("echelle_posee")  # la quête principale transmet aux quêtes secondaires
		side._refresh_states()
		if int(side.states["chat_test"]["etape"]) != 1:
			msg = "étape %s (attendu 1)" % side.states["chat_test"]["etape"]
		else:
			main.notify("chat_rendu")
			side._refresh_states()
			var e: Dictionary = side.entries()[0]
			if not e["finie"] or e["titre"] != "Le chat sur le toit":
				msg = "carnet : %s" % e
	var saved: Dictionary = side.snapshot()
	side.free()
	main.free()
	if msg == "" and saved["decouvertes"] != ["chat_test"]:
		msg = "sauvegarde : %s" % saved
	return msg


func test_les_quetes_secondaires_ne_remplacent_pas_la_principale() -> String:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	side.register("chat_test", QUEST)
	side.discover("chat_test")
	var current: Node = QuestScript.current()
	var ok: bool = current == main
	side.free()
	main.free()
	return "" if ok else "QuestEngine.current() doit rester la quête principale"


func test_objectifs_du_carnet() -> String:
	var e: Dictionary = SideScript.entry_for(QUEST, {"etape": 0, "faits": ["echelle"], "progression": {}})
	if e["objectifs"].size() != 1 or not e["objectifs"][0]["fait"] or e["finie"]:
		return str(e)
	return ""


func test_le_carnet_se_dessine() -> String:
	var n: Control = NotebookScript.new()
	tree.root.add_child(n)
	n.quests = [{"titre": "Le chat sur le toit", "objectifs": [{"texte": "Poser l'échelle", "fait": true}], "finie": false}]
	n.residents = [{"nom": "Monique Clocher", "metier": "présidente du comité des fêtes", "humeur": "ami"}]
	n.visible = true
	n.queue_redraw()
	await tree.process_frame
	n.free()
	return ""
