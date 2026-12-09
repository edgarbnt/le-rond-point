extends RefCounted
## La parole en ordre (ticket #365, docs/systemes/17-clarte.md §3) : chacun son tour dans une conversation ; personne
## ne s'adresse au joueur sans qu'il l'ait voulu ; les bavardages entre habitants restent discrets.

const DL := preload("res://scripts/ui/dialogue.gd")
const FloorScript := preload("res://scripts/world/speech_floor.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const RelationsScript := preload("res://scripts/world/relations.gd")
const ConversationsScript := preload("res://scripts/world/conversations.gd")

var tree: SceneTree


func _setup(count := 2) -> Array:
	var d: CanvasLayer = DL.new()
	tree.root.add_child(d)
	var out: Array = [d]
	for i in count:
		var n := Node3D.new()
		n.name = "Parleur%d" % i
		tree.root.add_child(n)
		n.position = Vector3(i * 1.0, 0, 0)
		out.append(n)
	return out


func _free(nodes: Array) -> void:
	for n: Node in nodes:
		if is_instance_valid(n):
			n.free()


## Les bulles en train de s'écrire.
func _typing(d: Node) -> int:
	var k := 0
	for b: Variant in d._bubbles.values():
		if is_instance_valid(b) and (b as SpeechBubble).is_typing():
			k += 1
	return k


func test_le_temps_de_lecture() -> String:
	var short: float = FloorScript.read_time("Oui.")
	var long: float = FloorScript.read_time("x".repeat(400))
	if absf(short - (0.5 + 0.03 * 4)) > 0.001:
		return "« Oui. » : 0,62 s de lecture, reçu %.2f" % short
	return "" if long == 2.5 else "au plus 2,5 s, reçu %.2f" % long


## Le retour de l'auteur : « les PNJ répondent avant que la réponse ait fini de s'écrire ». Notre réplique, puis la
## sienne : la sienne n'apparaît qu'une fois la nôtre écrite et lue ; jamais deux bulles qui s'écrivent ensemble.
func test_chacun_son_tour() -> String:
	var n := _setup()
	var d: Node = n[0]
	DL.say(n[1], "Vers le rond-point, évidemment.", "Vous", DL.CONVERSATION, "conv:7")
	DL.say(n[2], "Ah. Alors je suis pour le rond-point. Évidemment.", "Un conseiller", DL.CONVERSATION, "conv:7")
	var msg := ""
	if d.bubble_of(n[1]) == null:
		msg = "notre réplique s'affiche tout de suite"
	elif d.bubble_of(n[2]) != null:
		msg = "il répond avant que notre phrase ait commencé de s'écrire"
	var mine: SpeechBubble = d.bubble_of(n[1])
	var t := 0.0
	while msg == "" and t < 6.0:
		if mine.is_typing():
			mine.type_step(1.0 / 60.0)
		d._run_floors(1.0 / 60.0)
		t += 1.0 / 60.0
		if _typing(d) > 1:
			msg = "deux bulles s'écrivent en même temps à %.2f s" % t
		var his: SpeechBubble = d.bubble_of(n[2])
		if his != null:
			if mine.is_typing():
				msg = "il répond pendant que notre phrase s'écrit encore"
			break
	var read: float = FloorScript.read_time(mine.text)
	if msg == "" and d.bubble_of(n[2]) == null:
		msg = "sa réponse n'est jamais venue"
	_free(n)
	if msg == "" and t < read:
		msg = "il répond %.2f s après, avant le temps de lecture (%.2f s)" % [t, read]
	return msg


## E pendant la frappe : la bulle se complète d'un coup ; E encore : la suivante vient aussitôt, sans attendre la lecture.
func test_e_complete_puis_passe() -> String:
	var n := _setup()
	var d: Node = n[0]
	DL.say(n[1], "Une longue phrase que le joueur n'a pas envie d'attendre.", "Vous", DL.CONVERSATION, "conv:1")
	DL.say(n[2], "La suite.", "Kévin", DL.CONVERSATION, "conv:1")
	d.advance()  # la bulle se complète
	var completed: bool = d.bubble_of(n[1]) != null and not (d.bubble_of(n[1]) as SpeechBubble).is_typing()
	var early: bool = d.bubble_of(n[2]) != null
	d.advance()  # la suivante
	d._run_floors(0.0)
	var next_came: bool = d.bubble_of(n[2]) != null
	_free(n)
	if not completed:
		return "E pendant la frappe complète la bulle"
	if early:
		return "la suivante n'arrive pas avant le deuxième appui (ou le temps de lecture)"
	return "" if next_came else "au deuxième E, la suivante vient aussitôt"


## Une seule porte : une réplique qui n'est ni de conversation, ni de scène, ni un bavardage, ni une réaction à un
## geste du joueur est refusée (et journalisée).
func test_une_seule_porte() -> String:
	var n := _setup(1)
	var d: Node = n[0]
	DL.say(n[1], "Bonjour monsieur le maire !", "Kévin", "en_passant")
	var refused: bool = d.bubble_of(n[1]) == null
	DL.say(n[1], "Hé ! Doucement !", "Kévin", DL.REACTION)
	var reaction: bool = d.bubble_of(n[1]) != null
	_free(n)
	if not refused:
		return "« Bonjour monsieur le maire ! » en passant ne doit pas s'afficher"
	return "" if reaction else "une réaction à un geste du joueur s'affiche"


## Les bavardages : deux au plus à l'écran ; muets à moins de 8 m d'une conversation en cours.
func test_les_bavardages_restent_discrets() -> String:
	var n := _setup(5)
	var d: Node = n[0]
	for i in 3:
		(n[i + 1] as Node3D).position = Vector3(20.0 + i * 2.0, 0, 0)
		DL.say(n[i + 1], "Il fait beau, hein.", "Habitant", DL.CHATTER)
	var shown := 0
	for i in 3:
		if d.bubble_of(n[i + 1]) != null:
			shown += 1
	# une conversation au milieu de la place ; un bavardage à 4 m se tait, un autre à 30 m peut parler (s'il reste place)
	DL.clear()
	(n[4] as Node3D).position = Vector3.ZERO
	(n[5] as Node3D).position = Vector3(4, 0, 0)
	DL.say(n[4], "Le rond-point, vous en pensez quoi ?", "Vous", DL.CONVERSATION, "conv:2")
	DL.say(n[5], "Paraît que ça va coûter cher.", "Habitant", DL.CHATTER)
	var near_quiet: bool = d.bubble_of(n[5]) == null
	(n[1] as Node3D).position = Vector3(30, 0, 0)
	DL.say(n[1], "Paraît que ça va coûter cher.", "Habitant", DL.CHATTER)
	var far_speaks: bool = d.bubble_of(n[1]) != null
	_free(n)
	if shown != 2:
		return "%d bavardages à l'écran (deux au plus)" % shown
	if not near_quiet:
		return "un bavardage à 4 m d'une conversation se tait"
	return "" if far_speaks else "un bavardage loin de toute conversation parle"


## Test d'expérience : un joueur passe près de chaque habitant du village, sans rien demander ; aucune bulle ne
## s'affiche (plus de salut, plus de souvenir dit en passant : il le dira quand on lui parlera).
func test_on_passe_pres_de_chacun_sans_qu_il_nous_parle() -> String:
	var world := Node3D.new()
	tree.root.add_child(world)
	var d: CanvasLayer = DL.new()
	world.add_child(d)
	var v: Node3D = VillageScript.new()
	world.add_child(v)
	var rel: Node = RelationsScript.new()
	world.add_child(rel)
	var talks: Node = ConversationsScript.new()
	world.add_child(talks)
	var players := Node3D.new()
	world.add_child(players)
	var me := Player.new()
	me.name = "1"
	me.peer_id = 1
	players.add_child(me)
	for npc: PersonModel in (v as Village).all_npcs:  # des souvenirs à citer : il en aurait parlé en passant, avant
		var id := str(npc.get_meta("habitant", ""))
		if id != "":
			rel.record(1, id, "aide")
	var msg := ""
	for npc: PersonModel in (v as Village).all_npcs:
		if str(npc.get_meta("habitant", "")) == "":
			continue
		me.global_position = npc.global_position + Vector3(1.2, 0, 0)
		await tree.create_timer(0.7).timeout  # 0,7 s près de lui (le salut venait en moins d'une demi-seconde)
		if not (d._bubbles as Dictionary).is_empty():
			var b: SpeechBubble = (d._bubbles as Dictionary).values()[0]
			msg = "« %s » nous parle quand on passe : « %s »" % [npc.get_meta("habitant"), b.text]
			break
	world.queue_free()
	await tree.process_frame
	return msg


## Le souvenir qu'il disait en passant, il le dit quand on lui parle (rien ne se perd).
func test_son_souvenir_quand_on_lui_parle() -> String:
	var d: CanvasLayer = DL.new()  # (les répliques des souvenirs : data/dialogues.json)
	tree.root.add_child(d)
	var rel: Node = RelationsScript.new()
	tree.root.add_child(rel)
	rel.record(1, "kevin", "aide")
	var text: String = rel.greeting_text("kevin", 1)
	var again: String = rel.greeting_text("kevin", 1)
	rel.free()
	d.free()
	if text == "":
		return "un habitant qu'on a aidé s'en souvient quand on lui parle"
	return "" if again == "" else "le même souvenir n'est cité qu'une fois"
