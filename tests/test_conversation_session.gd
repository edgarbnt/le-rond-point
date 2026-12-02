extends RefCounted
## Les conversations (ticket #259, docs/systemes/02-conversations.md) : elles ne commencent que sur E, ne se ferment
## et n'avancent jamais sans le joueur ; les remarques en passant ne parlent jamais du rond-point.

const PM := preload("res://scripts/world/person_model.gd")
const DialogueScript := preload("res://scripts/ui/dialogue.gd")
const ConversationsScript := preload("res://scripts/world/conversations.gd")

var tree: SceneTree


func test_les_remarques_en_passant_ne_parlent_pas_du_projet() -> String:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues.json"))
	var lines: Dictionary = d["repliques"]
	for id: String in lines:
		if not (id.begins_with("salut_") or id.begins_with("souvenir_") or id.begins_with("rumeur_")):
			continue
		var entry: Variant = lines[id]
		var texts: Array = entry if entry is Array else (entry as Dictionary).get("lignes", [])
		for t: String in texts:
			var low := t.to_lower()
			for word in ["rond-point", "projet", "conseil municipal", "chantier"]:
				if low.contains(word):
					return "« %s » (%s) se dit en passant : il parle de « %s »" % [t, id, word]
	return ""


func test_l_avis_sur_le_projet_ne_se_dit_plus_en_passant() -> String:
	var src := FileAccess.get_file_as_string("res://scripts/world/relations.gd")
	var greet := src.substr(src.find("func _greet("), 2000)
	greet = greet.substr(0, greet.find("\nfunc ", 10))
	if greet.contains("avis_projet") or greet.contains("don_projet"):
		return "les salutations en passant ne doivent plus dire l'avis sur le projet ni les dons"
	return "" if not ResourceLoader.exists("res://scripts/world/talk_zone.gd") else "TalkZone (parler en passant) doit avoir disparu"


func test_rien_ne_se_ferme_ni_n_avance_sans_le_joueur() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()  # (celui des dialogues)
	DialogueScript.say(npc, "Première ligne.", "Gérard · retraité")
	DialogueScript.say(npc, "Deuxième ligne.", "Gérard · retraité")
	await tree.process_frame
	var picked := [-9]
	f.open_choices(npc, ["Une réponse", ConversationsScript.GOODBYE], ["", ""], func(k: int) -> void: picked[0] = k)
	for i in 60:  # une minute sans rien toucher
		var b: SpeechBubble = dlg.bubble_of(npc)
		if b != null:
			b.finish()
		dlg._process(1.0)
		f._process(1.0)
	var b2: SpeechBubble = dlg.bubble_of(npc)
	var msg := ""
	if not f.is_open():
		msg = "l'écran de conversation s'est fermé tout seul"
	elif b2 == null or b2.text != "Première ligne.":
		msg = "la réplique a avancé sans le joueur (%s)" % (b2.text if b2 != null else "plus de bulle")
	else:
		f.press()  # le joueur appuie : la ligne suivante
		await tree.process_frame
		var b3: SpeechBubble = dlg.bubble_of(npc)
		if b3 == null or b3.text != "Deuxième ligne.":
			msg = "un appui doit passer à la ligne suivante"
		elif picked[0] != -9:
			msg = "aucune réponse ne doit être choisie à la place du joueur"
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg
