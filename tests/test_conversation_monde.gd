extends RefCounted
## La conversation dans le monde (ticket #349, scripts/ui/dialogue_focus.gd) : rien ne couvre le jeu ; les réponses
## arrivent en bulles du joueur, à côté de sa tête, dans l'écran, sans chevaucher la bulle de l'habitant.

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


## Dans le monde : ni voile, ni portrait, ni bulle de l'écran ; la bulle de l'habitant reste la sienne. En grand :
## comme avant.
func test_rien_ne_couvre_le_jeu() -> String:
	var npc: Node3D = PM.new()
	tree.root.add_child(npc)
	var dlg: CanvasLayer = DialogueScript.new()
	tree.root.add_child(dlg)
	await tree.process_frame
	var f: DialogueFocus = DialogueFocus.current()
	var msg := ""
	for style: String in [F.WORLD, F.BIG]:
		F.forced_style = style
		DialogueScript.say(npc, "Bonjour.", "Gérard · retraité")
		await tree.process_frame
		f.open_choices(npc, ["Bonjour !", "Au revoir"], ["", ""], func(_k: int) -> void: pass)
		await tree.process_frame
		var covered: bool = f._dim.visible or f._frame.visible or f.bubble.visible
		if style == F.WORLD and covered:
			msg = "dans le monde, le voile, le portrait ou la bulle de l'écran est là"
		elif style == F.WORLD and f.talk_bubble() != dlg.bubble_of(npc):
			msg = "dans le monde, l'habitant doit parler dans sa propre bulle"
		elif style == F.BIG and not (f._dim.visible and f._frame.visible):
			msg = "en grand, le voile et le portrait doivent être là"
		f.pick(-1)
		await tree.process_frame
		if msg != "":
			break
	F.forced_style = ""
	dlg.queue_free()
	npc.queue_free()
	await tree.process_frame
	return msg
