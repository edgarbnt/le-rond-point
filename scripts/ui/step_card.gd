class_name StepCard
extends Control
## La carte d'étape (docs/systemes/17-clarte.md, partie 1, ticket #363) : quand une étape de la mission commence, une
## grande carte cartonnée se pose au centre de l'écran et dit, en clair, l'étape, pourquoi, et ce qu'il faut faire
## (avec un verbe et un nombre). Le joueur la ferme lui-même (E, Entrée, clic) : il l'a donc lue. La touche ne répond
## qu'après ARM secondes, pour qu'un appui sur E destiné à autre chose ne la ferme pas sans qu'on l'ait vue.
## Une quête d'habitant découverte a sa carte aussi (« Nouvelle quête »). Une carte à la fois ; les suivantes attendent.
##
## Elle attend son tour : rien d'autre au centre de l'écran (conversation, cinématique, carton, feuille, carnet), et
## l'objectif débloqué (le tuto le montre après la secrétaire). En solo, le jeu se met en pause derrière elle ; en
## coop, il continue, mais le personnage s'arrête (Player). Effet local : chaque joueur ferme la sienne.
##
##   StepCard.content(quete, index, avancement)   le contenu d'une carte d'étape (pur : les tests le lisent)
##   StepCard.current().is_open()

const MAIN := "etape"
const SIDE := "quete"
const WIDTH := 600.0
const PAD := Vector2(42, 34)
const PAPER := Color("f3ead6")
const PAPER_EDGE := Color("dccdac")
const INK := Color("2b2a26")
const MUTED := Color("5f5446")
const BLUE_INK := Color("1d4fa0")
const STAMP := Color("b9412c")
const FLAG := [Color("2d55a5"), Color("f6f1e6"), Color("d8402f")]  ## le liseré de la mairie, en haut de la carte
const VEIL := Color(0.07, 0.06, 0.05, 0.5)
const TILT := -1.2  ## degrés : posée un peu de travers
const ENTER := 0.32  ## (s) elle glisse d'en bas et se pose
const LEAVE := 0.22
const ARM := 0.8  ## (s) la touche ne répond pas avant
const STAMP_AT := 0.34  ## (s) le coup de tampon, une fois posée
const STAMP_TIME := 0.18
const RESUME_GRACE := 2.0  ## (s) les quêtes déjà découvertes à la reprise d'une partie ne s'annoncent pas
const TITLE_SIZE := 30
const WHY_SIZE := 18
const LINE_SIZE := 19

## Les cartes s'ouvrent-elles ? Oui en jeu ; non dans les parties automatiques (captures, tests, parties scriptées),
## sauf --cartes-etape et le joueur virtuel (Playtest), qui les lit et les ferme comme un joueur.
## (-1 : selon la partie ; 0 ou 1 : imposé, tests et joueur virtuel)
static var enabled_override := -1
## En solo, le jeu attend derrière la carte (pas dans les parties automatiques : rien ne la fermerait). -1 : selon la
## partie ; 0 ou 1 : imposé (tests).
static var pause_override := -1


static func enabled() -> bool:
	if enabled_override >= 0:
		return enabled_override == 1
	return not Controls._automated() or " ".join(OS.get_cmdline_user_args()).contains("--cartes-etape")


static func pause_solo() -> bool:
	return pause_override == 1 if pause_override >= 0 else not Controls._automated()

var queue: Array[Dictionary] = []  ## les cartes qui attendent leur tour
var data := {}  ## la carte affichée ({} : aucune)
var closed_at := -100000  ## (ms) dernière fermeture
var _t := 0.0  ## depuis l'ouverture
var _leave_t := -1.0  ## depuis le début de la sortie (-1 : elle ne sort pas)
var _stamped := false
var _shown_main := -1  ## l'étape de la mission dont la carte est déjà partie dans la file
var _main_quest := ""
var _announced := {}  ## quêtes d'habitants déjà annoncées
var _born := 0.0  ## (s) depuis l'arrivée (les quêtes découvertes avant RESUME_GRACE sont celles d'une partie reprise)
var _paused := false


func _init() -> void:
	name = "CarteEtape"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS  # (le jeu en pause derrière elle, en solo)
	visible = false
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'elle soit fermée
	add_to_group(InputMode.GROUP_MODAL)  # le curseur revient, la caméra ne tourne pas
	UiAudit.mark(self, UiAudit.VEIL)  # un voile : ce qui est dessous passe à l'arrière-plan


func _ready() -> void:
	add_to_group("carte_etape")


static func current() -> StepCard:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("carte_etape") as StepCard if tree != null else null


## Une carte est-elle ouverte (ou en train d'entrer, ou de sortir) ?
func is_open() -> bool:
	return not data.is_empty()


## La carte de l'étape en cours attend-elle encore d'être lue ? (La ligne d'objectif attend avec elle.)
func main_pending() -> bool:
	if str(data.get("sorte", "")) == MAIN:
		return true
	for d in queue:
		if str(d.get("sorte", "")) == MAIN:
			return true
	return false


## Bloque-t-elle le personnage ? (Ouverte : on lit, on ne marche pas.)
static func blocks() -> bool:
	var c := current()
	return c != null and c.is_open()


# ---------------------------------------------------------------- le contenu (pur)

## Le contenu de la carte d'une étape de la mission (pur) : {sorte, surtitre, titre, pourquoi, objectifs: [{texte,
## compte}], touche, cle}. `progress` : l'avancement affiché des objectifs ({objectif: "0/3"}).
static func content(quest: Dictionary, index: int, progress := {}) -> Dictionary:
	var steps: Array = quest.get("etapes", [])
	if index < 0 or index >= steps.size():
		return {}
	var s: Dictionary = steps[index]
	var label := str(quest.get("titre", "")).to_upper()
	var over := "ÉTAPE %d SUR %d" % [index + 1, steps.size()]
	return {"sorte": MAIN, "surtitre": over + (" · " + label if label != "" else ""), "titre": str(s.get("titre", "")),
		"pourquoi": str(s.get("pourquoi", "")), "objectifs": objective_rows(s, progress), "touche": "C'est parti",
		"tampon": "MAIRIE", "cle": "%s:%s" % [quest.get("id", ""), s.get("id", index)]}


## La carte d'une quête d'habitant qui vient d'être découverte (pur) : son titre, pourquoi (« pourquoi » de la quête,
## sinon le titre de sa première étape), les objectifs de sa première étape. `who` : qui la confie ("" : personne).
static func side_content(q: Dictionary, who := "") -> Dictionary:
	var steps: Array = q.get("etapes", [])
	var first: Dictionary = steps[0] if not steps.is_empty() else {}
	var why := str(q.get("pourquoi", first.get("pourquoi", first.get("titre", ""))))
	var roles := SideQuests.my_roles()
	var rows := []
	for o: Dictionary in first.get("objectifs", []):
		if SideQuests.objective_shown(o, roles):
			rows.append({"texte": str(o["texte"]), "compte": count_text(o, {})})
	return {"sorte": SIDE, "surtitre": "NOUVELLE QUÊTE" + (" · " + who.to_upper() if who != "" else ""),
		"titre": str(q.get("titre", "")), "pourquoi": why, "objectifs": rows, "touche": "Je m'en occupe",
		"tampon": "QUÊTE", "cle": "quete:%s" % q.get("id", "")}


## Les objectifs d'une étape, prêts à lire (pur) : [{texte, compte}] (« 0/3 » quand l'objectif compte).
static func objective_rows(step: Dictionary, progress := {}) -> Array:
	var rows := []
	for o: Dictionary in step.get("objectifs", []):
		rows.append({"texte": str(o["texte"]), "compte": count_text(o, progress)})
	return rows


## L'avancement d'un objectif (pur) : celui qu'affiche le moteur de quêtes, sinon « 0/N » s'il compte, sinon "".
static func count_text(o: Dictionary, progress: Dictionary) -> String:
	var shown := str(progress.get(o.get("id", ""), ""))
	if shown != "":
		return shown
	var n := int((o.get("condition", {}) as Dictionary).get("nombre", 1))
	return "0/%d" % n if n > 1 else ""


# ---------------------------------------------------------------- la file et le tour

func _process(delta: float) -> void:
	_born += delta
	_collect()
	if data.is_empty():
		if not queue.is_empty() and can_show():
			_open(queue.pop_front())
		return
	_t += delta
	if not _stamped and _t >= STAMP_AT:
		_stamped = true
		Audio.play("tamponner")
	if _leave_t >= 0.0:
		_leave_t += delta
		if _leave_t >= LEAVE:
			_finish()
	queue_redraw()


## Les cartes à venir : l'étape de la mission qui commence, les quêtes d'habitants découvertes.
func _collect() -> void:
	if not enabled():
		return
	var quests := QuestEngine.current()
	if quests != null and not quests.quest.is_empty() and not quests.is_finished() and quests.step_index >= 0:
		if quests.quest_id != _main_quest or quests.step_index != _shown_main:
			_main_quest = quests.quest_id
			_shown_main = quests.step_index
			queue = queue.filter(func(d: Dictionary) -> bool: return str(d.get("sorte", "")) != MAIN)  # (l'étape
			# d'avant, pas encore lue, est déjà dépassée : seule la nouvelle compte)
			var c := content(quests.quest, quests.step_index, quests.progress)
			if not c.is_empty():
				queue.push_front(c)  # l'étape passe avant les quêtes d'habitants
	var side := SideQuests.current()
	if side == null:
		return
	for id: String in side.discovered:
		if _announced.has(id):
			continue
		_announced[id] = true
		var q: Dictionary = side.defs.get(id, {})
		if q.is_empty() or SideQuests.is_moments(q) or _born < RESUME_GRACE:
			continue  # (les moments : sur l'ordre de mission ; une partie reprise : elles sont déjà connues)
		queue.append(side_content(q, _giver_of(q)))


## Qui confie la quête (le nom de l'habitant qui la fait découvrir en parlant), ou "".
static func _giver_of(q: Dictionary) -> String:
	var how: Dictionary = q.get("decouverte", {})
	var who := str(how.get("habitant", ""))
	var r := Residents.by_id(who) if who != "" else {}
	return str(r.get("nom", "")) if not r.is_empty() else ""


## Est-ce son tour ? Rien d'autre au centre de l'écran, et l'objectif débloqué (pur sur l'état du jeu).
func can_show() -> bool:
	if not enabled() or not Interface.is_unlocked("objectif"):
		return false
	var cs := Cutscenes.current()
	if cs != null and cs.playing != "":
		return false
	var focus := DialogueFocus.current()
	if focus != null and (focus.is_open() or Time.get_ticks_msec() - focus.closed_at < 600):
		return false
	var ui := get_tree().get_first_node_in_group("interface") as Interface if is_inside_tree() else null
	if ui != null and (ui.hud_hidden or not ui.visible or ui.notebook.visible or ui.document_view.is_shown()
			or ui.report_view.visible or ui.ellipse_card.visible):
		return false
	return true


func _open(d: Dictionary) -> void:
	data = d
	_t = 0.0
	_leave_t = -1.0
	_stamped = false
	visible = true
	Audio.play("papier")
	if pause_solo() and is_inside_tree() and multiplayer.get_peers().is_empty() and not get_tree().paused:
		get_tree().paused = true  # en solo, le jeu attend
		_paused = true
	Log.info("interface", "Carte d'étape : %s · %s" % [d.get("surtitre", ""), d.get("titre", "")])
	queue_redraw()


## Depuis quand est-elle ouverte (secondes) ?
func open_time() -> float:
	return _t if is_open() else 0.0


## Peut-on la fermer maintenant ? (Elle est là depuis ARM secondes.)
func armed() -> bool:
	return is_open() and _leave_t < 0.0 and _t >= ARM


## Le joueur la ferme (E, Entrée, clic). Vrai si elle se ferme.
func close() -> bool:
	if not armed():
		return false
	_leave_t = 0.0
	Audio.play("ui_sortie")
	if _paused:
		get_tree().paused = false
		_paused = false
	Log.info("interface", "Carte d'étape fermée : %s" % data.get("titre", ""))
	return true


func _finish() -> void:
	data = {}
	_leave_t = -1.0
	visible = false
	closed_at = Time.get_ticks_msec()


func _input(event: InputEvent) -> void:
	if data.is_empty() or _leave_t >= 0.0:
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		close()  # (trop tôt : l'appui est avalé, la carte reste)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _paused and get_tree() != null:
		get_tree().paused = false


# ---------------------------------------------------------------- le dessin

## Le rectangle de la carte posée (repère de l'écran, sans l'inclinaison), sur la taille de l'écran et le contenu.
func card_rect() -> Rect2:
	var h := _layout()["hauteur"] as float
	var screen := get_viewport_rect().size
	return Rect2(Vector2((screen.x - WIDTH) / 2.0, (screen.y - h) / 2.0 - 10.0), Vector2(WIDTH, h))


func _para(font: Font, text: String, font_size: int, width: float) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = width
	p.add_string(text, font, font_size)
	return p


func _layout() -> Dictionary:
	var inner := WIDTH - 2.0 * PAD.x
	var title := _para(Fonts.typewriter(), str(data.get("titre", "")), TITLE_SIZE, inner)
	var why := _para(Fonts.text(), str(data.get("pourquoi", "")), WHY_SIZE, inner)
	var rows: Array = []
	for o: Dictionary in data.get("objectifs", []):
		var count_w := Fonts.mono_bold().get_string_size(str(o.get("compte", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		rows.append([_para(Fonts.typewriter(), str(o["texte"]), LINE_SIZE, inner - 30.0 - count_w - 16.0), str(o.get("compte", ""))])
	var y := PAD.y + 10.0 + 18.0 + 10.0  # le liseré, le surtitre
	var title_y := y
	y += title.get_size().y + 10.0
	var why_y := y
	y += (why.get_size().y + 18.0) if str(data.get("pourquoi", "")) != "" else 4.0
	var rule_y := y
	y += 20.0
	var rows_y := y
	for r: Array in rows:
		y += (r[0] as TextParagraph).get_size().y + 10.0
	y += 18.0
	var foot_y := y
	y += 38.0 + PAD.y - 6.0
	return {"titre": title, "pourquoi": why, "lignes": rows, "titre_y": title_y, "pourquoi_y": why_y, "filet_y": rule_y,
		"lignes_y": rows_y, "pied_y": foot_y, "hauteur": y}


func _draw() -> void:
	if data.is_empty():
		return
	var k_in := UiMotion.ease_out_back(clampf(_t / ENTER, 0.0, 1.0))
	var k_out := UiMotion.ease_in(clampf(_leave_t / LEAVE, 0.0, 1.0)) if _leave_t >= 0.0 else 0.0
	var a := clampf(_t / (ENTER * 0.6), 0.0, 1.0) * (1.0 - k_out)
	var screen := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, screen), Color(VEIL, VEIL.a * a))
	var lay := _layout()
	var r := card_rect()
	var lift := (1.0 - k_in) * 60.0 + k_out * 40.0  # d'en bas en arrivant ; elle redescend en partant
	var center := r.get_center() + Vector2(0, lift)
	var base := Transform2D(deg_to_rad(TILT), Vector2.ONE * (0.96 + 0.04 * k_in), 0.0, center)
	draw_set_transform_matrix(base)
	var o := -r.size / 2.0
	draw_rect(Rect2(o + Vector2(7, 9), r.size), Color(0, 0, 0, 0.28 * a))  # l'ombre portée
	draw_rect(Rect2(o, r.size), Color(PAPER, a))
	draw_rect(Rect2(o, r.size), Color(PAPER_EDGE, a), false, 2.0)
	var band := r.size.x / 3.0
	for i in 3:
		draw_rect(Rect2(o + Vector2(band * i, 0), Vector2(band, 7)), Color(FLAG[i], a))
	var x := o.x + PAD.x
	draw_string(Fonts.mono_bold(), Vector2(x, o.y + PAD.y + 18.0), str(data.get("surtitre", "")), HORIZONTAL_ALIGNMENT_LEFT,
		r.size.x - 2.0 * PAD.x - 90.0, 13, Color(BLUE_INK, a))
	(lay["titre"] as TextParagraph).draw(get_canvas_item(), Vector2(x, o.y + float(lay["titre_y"])), Color(INK, a))
	if str(data.get("pourquoi", "")) != "":
		(lay["pourquoi"] as TextParagraph).draw(get_canvas_item(), Vector2(x, o.y + float(lay["pourquoi_y"])), Color(MUTED, a))
	var ry := o.y + float(lay["filet_y"])
	var dash := x
	while dash < o.x + r.size.x - PAD.x:  # le filet pointillé
		draw_line(Vector2(dash, ry), Vector2(minf(dash + 7.0, o.x + r.size.x - PAD.x), ry), Color(PAPER_EDGE.darkened(0.15), a), 1.5)
		dash += 12.0
	var y := o.y + float(lay["lignes_y"])
	for row: Array in lay["lignes"]:
		var p := row[0] as TextParagraph
		draw_string(Fonts.text_bold(), Vector2(x, y + LINE_SIZE + 1.0), "▸", HORIZONTAL_ALIGNMENT_LEFT, -1, LINE_SIZE, Color(STAMP, a))
		p.draw(get_canvas_item(), Vector2(x + 26.0, y), Color(INK, a))
		if str(row[1]) != "":
			var cw := Fonts.mono_bold().get_string_size(str(row[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(Fonts.mono_bold(), Vector2(o.x + r.size.x - PAD.x - cw, y + LINE_SIZE + 1.0), str(row[1]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(BLUE_INK, a))
		y += p.get_size().y + 10.0
	_draw_key(Vector2(o.x + r.size.x - PAD.x, o.y + float(lay["pied_y"])), a)
	_draw_stamp(base, Vector2(o.x + r.size.x - PAD.x - 34.0, o.y + PAD.y + 40.0), a)
	draw_set_transform(Vector2.ZERO)


## La touche pour fermer, à droite du pied : pâle tant qu'elle ne répond pas, puis elle respire.
func _draw_key(right: Vector2, a: float) -> void:
	var ready := clampf(_t / ARM, 0.0, 1.0)
	var ka := a * (0.35 + 0.65 * ready)
	var label := str(data.get("touche", "C'est parti"))
	var key := KeyPills.key_name("interact", false)
	var font := Fonts.heading()
	var size := 19
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var kw := maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14.0, 30.0)
	var pill := Rect2(Vector2(right.x - (kw + tw + 34.0), right.y), Vector2(kw + tw + 34.0, 38.0))
	var breathe := 1.0 + (0.03 * sin(_t * 4.0) if ready >= 1.0 else 0.0)
	var c := pill.get_center()
	pill = Rect2(c - pill.size * breathe / 2.0, pill.size * breathe)
	_round_rect(pill, Color(KeyPill.INK, 0.92 * ka), 19.0)
	var cap := Rect2(pill.position + Vector2(5, 4), Vector2(kw, 30))
	_round_rect(Rect2(cap.position + Vector2(0, 2), cap.size), Color(KeyPill.CAP_EDGE, ka), 6.0)
	_round_rect(cap, Color(KeyPill.CAP, ka), 6.0)
	draw_string(font, Vector2(cap.position.x + (kw - font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) / 2.0,
		cap.position.y + 22.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(KeyPill.INK, ka))
	draw_string(font, Vector2(cap.end.x + 12.0, pill.position.y + 26.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
		Color(KeyPill.TEXT, ka))


## Le coup de tampon (« MAIRIE », « QUÊTE ») en haut à droite : il tombe un peu après la carte, gros puis à sa taille.
func _draw_stamp(base: Transform2D, at: Vector2, a: float) -> void:
	if _t < STAMP_AT:
		return
	var k := clampf((_t - STAMP_AT) / STAMP_TIME, 0.0, 1.0)
	var s := lerpf(1.6, 1.0, UiMotion.ease_out(k))
	var sa := a * k * 0.82
	var xf := Transform2D(deg_to_rad(14.0), Vector2.ONE * s, 0.0, at)
	draw_set_transform_matrix(base * xf)
	draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 40, Color(STAMP, sa), 3.0)
	draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 40, Color(STAMP, sa), 1.5)
	var word := str(data.get("tampon", "MAIRIE"))
	var w := Fonts.mono_bold().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(Fonts.mono_bold(), Vector2(-w / 2.0, 4.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(STAMP, sa))
	draw_string(Fonts.mono_bold(), Vector2(-11.0, -10.0), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(STAMP, sa))
	draw_string(Fonts.mono_bold(), Vector2(-8.0, 19.0), "VU", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(STAMP, sa))


func _round_rect(r: Rect2, color: Color, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	draw_style_box(box, r)
