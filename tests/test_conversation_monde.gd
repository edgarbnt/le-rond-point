extends RefCounted
## La conversation dans le monde (ticket #349, scripts/ui/dialogue_focus.gd) : rien ne couvre le jeu ; les réponses
## arrivent en bulles du joueur, à côté de sa tête, dans l'écran, sans chevaucher la bulle de l'habitant ; les deux
## personnages se font face ; on choisit aux flèches ou à la souris, sans chiffres (décision de l'auteur du 08/12).

const F := preload("res://scripts/ui/dialogue_focus.gd")
const PM := preload("res://scripts/world/person_model.gd")
const DialogueScript := preload("res://scripts/ui/dialogue.gd")

const SCREEN := Vector2(1280, 720)

var tree: SceneTree


func _sizes(n: int) -> Array:
	var out := []
	for i in n:
		out.append(F.reply_size("Une réponse assez longue pour tenir sur deux lignes, peut-être trois, numéro %d" % i, ""))
	return out


## Où que soient la tête du joueur et la bulle de l'habitant, les réponses tiennent à l'écran et ne la chevauchent pas.
func test_les_reponses_tiennent_et_ne_chevauchent_pas() -> String:
	for n in [2, 4]:
		var sizes := _sizes(n)
		for hx: float in [120.0, 400.0, 640.0, 900.0, 1180.0]:
			for hy: float in [200.0, 380.0, 600.0]:
				var head := Vector2(hx, hy)
				for bubble: Rect2 in [Rect2(hx - 330, hy - 260, 307, 110), Rect2(hx + 40, hy - 240, 307, 150),
						Rect2(80, 60, 307, 120)]:
					var side := 1.0 if bubble.get_center().x < head.x else -1.0
					var rects := F.reply_layout(sizes, head, side, bubble, SCREEN)
					var all := Rect2(rects[0].position, Vector2.ZERO)
					for r: Rect2 in rects:
						all = all.merge(r)
						if r.position.x < 0 or r.position.y < 0 or r.end.x > SCREEN.x or r.end.y > SCREEN.y:
							return "tête %s : une réponse sort de l'écran (%s)" % [str(head), str(r)]
						if r.intersects(bubble):
							return "tête %s, bulle %s : une réponse chevauche la bulle de l'habitant" % [str(head), str(bubble)]
					for i in rects.size() - 1:
						if rects[i].intersects(rects[i + 1]):
							return "deux réponses se chevauchent"
	return ""


## Les réponses sont du côté de la tête opposé à la bulle de l'habitant, tout près d'elle.
func test_les_reponses_sont_a_cote_du_joueur() -> String:
	var head := Vector2(640, 400)
	var rects := F.reply_layout(_sizes(3), head, 1.0, Rect2(300, 150, 307, 110), SCREEN)
	if rects[0].position.x < head.x:
		return "la bulle de l'habitant est à gauche : les réponses doivent être à droite du joueur"
	if rects[0].position.x - head.x > F.REPLY_FROM_HEAD + 1.0:
		return "les réponses sont loin de la tête du joueur"
	var left := F.reply_layout(_sizes(3), head, -1.0, Rect2(700, 150, 307, 110), SCREEN)
	if left[0].end.x > head.x:
		return "la bulle de l'habitant est à droite : les réponses doivent être à gauche"
	return ""


## Rien ne couvre le jeu : ni voile, ni portrait, ni bulle de l'écran ; l'habitant parle dans sa propre bulle.
func test_rien_ne_couvre_le_jeu() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()
	DialogueScript.say(npc, "Bonjour.", "Gérard · retraité")
	await tree.process_frame
	f.open_choices(npc, ["Bonjour !", "Au revoir"], ["", ""], func(_k: int) -> void: pass)
	await tree.process_frame
	var msg := ""
	for c: Node in f.find_children("*", "", true, false):
		if c is ColorRect or c is TextureRect or c is SubViewportContainer or c is SubViewport or c is SpeechBubble:
			msg = "la conversation couvre le jeu (%s)" % c.get_class()
	if msg == "" and f.talk_bubble() != dlg.bubble_of(npc):
		msg = "l'habitant doit parler dans sa propre bulle"
	for c: Node in f.find_children("*", "Label", true, false):
		msg = "un texte flotte à côté de la bulle (%s) : le rappel doit être dans la bulle" % c.name
	f.pick(-1)
	await tree.process_frame
	# le rappel « [E] ou clic : continuer » : dans la bulle de l'habitant, qui lui garde sa ligne (ticket #349)
	DialogueScript.say(npc, "Encore une chose.", "Gérard · retraité")
	DialogueScript.say(npc, "Et une autre.", "Gérard · retraité")
	await tree.process_frame
	dlg.focus(npc)
	await tree.process_frame
	f._process(0.016)
	var tb: SpeechBubble = f.talk_bubble()
	if msg == "" and (tb == null or not tb.prompt_room or not tb.prompt.contains("continuer")):
		msg = "la bulle de l'habitant doit porter le rappel « continuer »"
	f.close()
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg


func _action(f: DialogueFocus, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	f._input(ev)


## On choisit aux flèches (la bulle survolée s'avance), on répond avec Entrée ; les chiffres ne font plus rien.
func test_les_fleches_choisissent_sans_chiffres() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()
	DialogueScript.say(npc, "Bonjour.", "Gérard · retraité")
	await tree.process_frame
	var got := [-2]
	f.open_choices(npc, ["Un", "Deux", "Trois"], ["", "", ""], func(k: int) -> void: got[0] = k)
	if f.talk_bubble() != null:
		f.talk_bubble().finish()
	await tree.process_frame
	var msg := ""
	_action(f, "ui_down")
	_action(f, "ui_down")
	_action(f, "ui_up")
	if f.selected != 1:
		msg = "les flèches ne déplacent pas le choix (%d au lieu de 1)" % f.selected
	for i in 20:
		f._process(0.05)
	if msg == "" and (f._hover[1] < 0.99 or f._hover[0] > 0.01):
		msg = "la réponse choisie ne s'avance pas (survol)"
	var key := InputEventKey.new()
	key.physical_keycode = KEY_3
	key.keycode = KEY_3
	key.pressed = true
	f._input(key)
	if msg == "" and (got[0] != -2 or f.selected != 1):
		msg = "une touche chiffre choisit encore une réponse"
	_action(f, "ui_accept")
	if msg == "" and got[0] != 1:
		msg = "Entrée doit répondre la réponse choisie (reçu %d)" % got[0]
	if msg == "" and (f._gone_pick != 1 or f._gone.is_empty()):
		msg = "la réponse choisie doit s'animer en partant"
	f.close()
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg


## Face à face : l'habitant tenu en conversation s'arrête et se tourne vers le joueur ; relâché, il rattrape sa journée.
func test_face_a_face() -> String:
	var npc: PersonModel = PM.new()
	tree.root.add_child(npc)
	var me := Node3D.new()
	tree.root.add_child(me)
	me.global_position = Vector3(2, 0, 0)
	var s := Schedules.new()
	await tree.process_frame
	Schedules.hold(npc, me)
	for i in 40:
		s._face_talker(npc, 0.05)
	var msg := ""
	var want := Schedules.facing(npc.global_position, me.global_position)
	if absf(angle_difference(npc.rotation.y, want)) > 0.05:
		msg = "l'habitant ne se tourne pas vers le joueur (%.2f au lieu de %.2f)" % [npc.rotation.y, want]
	if msg == "" and absf(angle_difference(Schedules.facing(me.global_position, npc.global_position), want + PI)) > 0.01:
		msg = "les deux angles ne se font pas face"
	Schedules.release(npc)
	if msg == "" and (Schedules.held.has(npc) or not Schedules._late.has(npc)):
		msg = "relâché, il doit reprendre sa journée (en marchant)"
	Schedules._late.erase(npc)
	Schedules._rest.erase(npc)
	s.free()
	me.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg


## Le temps saute pendant qu'on parle (l'ellipse de fin de journée) : on prend congé poliment (« Au revoir », la
## dernière carte, sans vexer), et les réponses s'en vont avant que le carton n'arrive (ils se chevauchaient : essai
## distrait de la PR #354).
func test_l_ellipse_clot_la_conversation_poliment() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()
	DialogueScript.say(npc, "Bonjour.", "Gérard · retraité")
	await tree.process_frame
	var got := [-5]
	f.open_choices(npc, ["Un", "Deux", "Au revoir"], ["", "", ""], func(k: int) -> void: got[0] = k)
	var card := EllipseCard.new()
	tree.root.add_child(card)
	card.set_target("Six mois plus tard…")
	var msg := ""
	if got[0] != 2:
		msg = "l'ellipse doit choisir « Au revoir » (reçu %d)" % got[0]
	elif f.is_open() and not f.choices.is_empty():
		msg = "les réponses restent à l'écran sous le carton d'ellipse"
	f.close()
	card.queue_free()
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg


func test_une_conversation_engagee_pendant_l_ellipse_l_efface() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	var card := EllipseCard.new()
	tree.root.add_child(card)
	await tree.process_frame
	card.set_target("Le lendemain…")  # « Rentrer dormir » : le matin arrive, le carton est à l'écran
	for i in 30:
		card._process(0.05)
	var msg := ""
	if not card.is_shown():
		msg = "le carton du lendemain doit être là"
	var f: DialogueFocus = DialogueFocus.current()
	DialogueScript.say(npc, "Déjà au travail ?", "Bernard · artisan")
	f.open_choices(npc, ["Oui", "Au revoir"], ["", ""], func(_k: int) -> void: pass)
	card._process(0.05)
	if msg == "" and f.choices_ready():
		msg = "les réponses attendent que le carton soit parti (ce qui s'en va tient sa place)"
	for i in 30:
		card._process(0.05)
	if msg == "" and card.is_shown():
		msg = "le carton doit s'effacer : le joueur a repris la main"
	if f.talk_bubble() != null:
		f.talk_bubble().finish()  # (les réponses attendent aussi la fin de la réplique)
	if msg == "" and not f.choices_ready():
		msg = "le carton parti, les réponses arrivent"
	f.close()
	card.queue_free()
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg
