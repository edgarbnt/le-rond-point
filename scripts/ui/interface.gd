class_name Interface
extends CanvasLayer
## L'interface posée sur le jeu (docs/systemes/03-interface.md, « Version 2 », ticket #334) : presque rien à l'écran.
## L'ordre de mission (touche A maintenue) dit la mission, l'heure, ses moments et son défi secret ; la fiche cartonnée
## (budget, popularité) passe quand ils changent ; la liste des actions possibles en bas à droite (ticket #258).
## Le pense-bête, l'éphéméride et le post-it du défi secret ne s'affichent plus : ils restent les sources de l'ordre
## de mission (objectifs suivis, date, défi).
##
##   Interface.set_actions(Interactions.to_rows(actions), joueur)   (voir player/hands.gd)

var ephemeride: Ephemeride
var notebook: Notebook  ## le carnet (J), ticket #127
var map_screen: MapScreen  ## la carte du village (M), ticket #366
var gauge_card: GaugeCard
var post_it: PostIt
var ellipse_card: EllipseCard
var report_view: ReportView  ## le bilan de fin de chapitre (ticket #292)
var secret_post_it: SecretPostIt
var destination: Destination
var key_pills: KeyPills  ## l'action voulue, une pastille dans le monde (tickets #335, #382)
var action_list: ActionList  ## les petites actions, en bas à droite (ticket #382)
var document_view: DocumentView
var mission_order: MissionOrder  ## l'ordre de mission, touche A maintenue (ticket #334)
var step_card: StepCard  ## la carte d'étape, à fermer soi-même (ticket #363, docs/systemes/17-clarte.md)
var objective_strip: ObjectiveStrip  ## la ligne d'objectif, en haut à gauche, tant que l'étape dure (ticket #363)
var _lines_seen := {}  ## lignes de l'ordre de mission déjà vues : clé -> faite
var _lines_known := false
var _state: GameState
## Écran propre (ticket #260, docs/systemes/03-interface.md) : au début d'une partie neuve, rien. Un élément n'apparaît
## que débloqué (par le tuto, quand il l'explique ; tout l'est une fois le tuto fait ou passé), puis seulement quand il
## sert : l'ordre de mission tant que A est maintenue ; la fiche (budget, popularité) quelques secondes quand elle
## change (argent dépensé, popularité qui bouge).
const HUD_IDS: Array[String] = ["mission", "fiche", "objectif"]
const FICHE_TOP := 22.0  ## la fiche cartonnée, en haut à droite (le pense-bête n'y est plus)
const FLASH_TIME := 4.0  ## secondes d'affichage d'une jauge qui vient de changer
static var unlocked := {}  ## id -> true (ce joueur, cet ordinateur)
static var _unlock_known := false
var hud_hidden := false  ## cinématique : toute l'interface de jeu se range
## Après la scène d'inauguration, le bilan suit (ticket #292) : l'interface de jeu ne revient pas entre les deux (elle
## revenait quelques images, le temps que le bilan arrive, et le défi secret se recollait sous la feuille : audit
## d'interface du 04/12). Au plus REPORT_HOLD secondes, si aucun bilan n'arrive.
var _report_hold := 0.0
const REPORT_HOLD := 3.0
var _flash := {}  ## id -> secondes restantes
var _shown := {}  ## id -> affiché (pour n'animer qu'au changement)
var _seen_state := {}  ## dernières valeurs vues (journée, budget, popularité)


## Les actions possibles (sur l'interface de cet ordinateur) : l'action voulue en pastille dans le monde, les autres en
## bas à droite (ticket #382) ; voir Interactions.to_rows.
## `player` : le personnage du joueur local (l'action voulue qui porte sur soi se pose au-dessus de sa tête).
static func set_actions(rows: Array, player: Node3D = null) -> void:
	var ui := _current()
	if ui != null:
		if player != null:
			ui.key_pills.player = player
		ui.key_pills.set_rows(rows)  # (elle ne garde que l'action voulue et celles de la feuille ouverte)
		ui.action_list.set_rows(rows)  # (elle garde les autres)


## Une seule action affichée (captures : --action=…).
static func show_action(text: String, input_action := "interact") -> void:
	set_actions([{"id": "capture", "texte": text, "touche": input_action}])


static func hide_action() -> void:
	set_actions([])


## Vue rapprochée d'un document (null : la ranger).
static func show_document(doc: Prop) -> void:
	var ui := _current()
	if ui != null:
		if doc == null:
			ui.document_view.hide_document()
		else:
			ui.document_view.show_document(doc)


## Le mini-jeu en cours sur la feuille ouverte ({} : aucun).
static func set_document_game(game: Dictionary) -> void:
	var ui := _current()
	if ui != null:
		ui.document_view.set_game(game)


## Où est une case du bas sur la feuille (de 0 à 1, de gauche à droite), pour le mini-jeu du tampon.
static func document_box_range(box: String) -> Vector2:
	var ui := _current()
	return ui.document_view.box_range(box) if ui != null else Vector2(0, 1)


static func shown_document() -> Prop:
	var ui := _current()
	return ui.document_view.document if ui != null and ui.document_view.is_shown() else null


## Le carton d'ellipse de fin de journée (ticket #76) ; "" le range.
static func show_ellipse(text: String) -> void:
	var ui := _current()
	if ui != null:
		ui.ellipse_card.set_target(text)


## Le bilan de fin de chapitre (ticket #292) : le JSON de ChapterSummary ; "" le range.
static func show_report(json: String) -> void:
	var ui := _current()
	if ui != null:
		ui.report_view.show_report(json)


## Le défi secret du joueur de cet ordinateur (ticket #37) ; "" le cache.
static func show_secret(text: String, done: bool) -> void:
	var ui := _current()
	if ui != null:
		ui.secret_post_it.show_challenge(text, done)


static func _current() -> Interface:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("interface") as Interface if tree != null else null


func _init() -> void:
	name = "Interface"
	layer = 10
	ephemeride = Ephemeride.new()  # (plus à l'écran : la date et l'heure de l'ordre de mission, ticket #334)
	ephemeride.visible = false
	add_child(ephemeride)
	post_it = PostIt.new()  # (plus à l'écran : il suit la quête pour l'ordre de mission)
	post_it.visible = false
	add_child(post_it)
	gauge_card = GaugeCard.new()
	add_child(gauge_card)
	action_list = ActionList.new()
	add_child(action_list)
	key_pills = KeyPills.new()
	add_child(key_pills)
	add_child(CatchUp.new())  # le repère de 90 s (ticket #336)
	destination = Destination.new()  # la destination de la carte et du tuto (tickets #274, #368)
	add_child(destination)
	document_view = DocumentView.new()
	add_child(document_view)
	objective_strip = ObjectiveStrip.new()
	add_child(objective_strip)
	mission_order = MissionOrder.new()
	add_child(mission_order)
	ellipse_card = EllipseCard.new()
	add_child(ellipse_card)
	report_view = ReportView.new()
	add_child(report_view)
	secret_post_it = SecretPostIt.new()  # (plus à l'écran : le défi est au dos de l'ordre de mission)
	secret_post_it.muted = true
	add_child(secret_post_it)
	var top := CanvasLayer.new()  # le carnet passe devant les bulles de dialogue
	top.name = "Dessus"
	top.layer = 20
	add_child(top)
	notebook = Notebook.new()
	top.add_child(notebook)
	map_screen = MapScreen.new()  # (sous la carte d'étape : elle passe devant)
	top.add_child(map_screen)
	step_card = StepCard.new()  # (devant tout : le jeu attend qu'on l'ait lue)
	top.add_child(step_card)
	visibility_changed.connect(_on_visibility_changed)


func _ready() -> void:
	add_to_group("interface")


## Branche l'affichage sur l'état de la partie (mis à jour à chaque changement).
func bind(state: GameState) -> void:
	_state = state
	ephemeride.bind(state)
	gauge_card.bind(state)
	state.changed.connect(func() -> void: _on_state(state))
	_on_state(state)


## Une journée nouvelle, de l'argent, de la popularité : l'éphéméride ou la fiche se montre quelques secondes.
func _on_state(state: GameState) -> void:
	var now := {"date": state.date, "budget": state.budget, "popularite": roundi(state.popularity)}
	if not _seen_state.is_empty():
		if now["budget"] != _seen_state["budget"] or now["popularite"] != _seen_state["popularite"]:
			flash("fiche")
	_seen_state = now


## Débloque un élément (le tuto l'explique) ; il se montre aussitôt quelques secondes.
static func unlock(id: String) -> void:
	_load_unlocked()
	if unlocked.has(id):
		return
	unlocked[id] = true
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	cfg.set_value("interface", "debloque", unlocked.keys())
	cfg.save(Controls.SETTINGS)
	var ui := _current()
	if ui != null:
		ui.flash(id)
	Log.info("interface", "Débloqué : %s" % id)


static func unlock_all() -> void:
	for id in HUD_IDS:
		unlock(id)


static func is_unlocked(id: String) -> bool:
	_load_unlocked()
	return unlocked.has(id)


## Une partie neuve chez un joueur qui n'a jamais fait le tuto : rien de débloqué. Tuto fait ou passé, ou parties
## automatiques (captures, tests ; sauf --ecran-neuf) : tout.
static func _load_unlocked() -> void:
	if _unlock_known:
		return
	_unlock_known = true
	var args := " ".join(OS.get_cmdline_user_args())
	if args.contains("--ecran-neuf"):
		return  # (essais et captures) une partie neuve, quoi qu'ait retenu cet ordinateur
	if Controls._automated() or Tutorial.already_done():
		for id in HUD_IDS:
			unlocked[id] = true
		return
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	for id: String in cfg.get_value("interface", "debloque", []):
		unlocked["mission" if id == "pense_bete" else id] = true  # (le pense-bête est devenu l'ordre de mission)


## Oublie l'état (tests).
static func reset_unlocked(all := false) -> void:
	unlocked = {}
	_unlock_known = true
	if all:
		for id in HUD_IDS:
			unlocked[id] = true


func flash(id: String) -> void:
	_flash[id] = FLASH_TIME


## Ce qui devrait être à l'écran maintenant (pur sur l'état de l'interface).
func wants(id: String) -> bool:
	if hud_hidden or _report_hold > 0.0 or not is_unlocked(id) or (report_view != null and report_view.visible):
		return false  # (le bilan de fin : on ne lit que lui ; l'interface revient quand il est tout à fait parti, pas
		# pendant qu'il s'en va : le défi secret se recollait sous la feuille, audit d'interface du 04/12)
	if map_screen != null and map_screen.visible:
		return false  # la carte en plein écran : on ne lit qu'elle (elle a sa propre ligne d'étape, ticket #366)
	if notebook != null and notebook.visible:
		return false  # le carnet ouvert les contient tous (onglets Mission et Mairie, ticket #273)
	match id:
		"mission":  # tenue en main tant que la touche est maintenue (pas par-dessus une feuille ouverte)
			return Input.is_action_pressed("mission") and not document_view.is_shown()
		"fiche":
			return float(_flash.get(id, 0.0)) > 0.0
		"objectif":  # tant que l'étape dure, une fois sa carte lue ; rangée quand on lit autre chose
			var focus := DialogueFocus.current()
			var cs := Cutscenes.current()
			return not (step_card.is_open() or step_card.main_pending() or document_view.is_shown()
				or mission_order.is_up() or (focus != null and focus.is_open()) or (cs != null and cs.playing != ""))
	return true


func _node_of(id: String) -> CanvasItem:
	match id:
		"fiche":
			return gauge_card
	return null


func _update_hud(delta: float) -> void:
	for id: String in _flash.keys():
		_flash[id] = float(_flash[id]) - delta
		if float(_flash[id]) <= 0.0:
			_flash.erase(id)
	for id in HUD_IDS:
		var want := wants(id)
		if id == "mission":
			mission_order.held = want  # (elle monte et descend toute seule)
			continue
		if id == "objectif":
			objective_strip.wanted = want  # (elle entre et sort toute seule)
			continue
		var c := _node_of(id)
		if c == null or bool(_shown.get(id, not want)) == want and c.visible == want:
			_shown[id] = want
			continue
		_shown[id] = want
		if want:
			UiMotion.enter(c)
		else:
			UiMotion.leave(c)
	key_pills.visible = not hud_hidden and not (notebook != null and notebook.visible) and not MapScreen.is_open() and not report_view.visible \
		and _report_hold <= 0.0 and not step_card.is_open()  # carnet ou carte d'étape ouverts : on lit ; le bilan aussi


## La colonne de droite : la fiche cartonnée descend quand le pense-bête s'allonge (pas de chevauchement).
## Le bilan va suivre (fin de la scène d'inauguration) : l'interface de jeu l'attend.
func hold_for_report() -> void:
	_report_hold = REPORT_HOLD


func _process(delta: float) -> void:
	if _report_hold > 0.0:
		_report_hold = 0.0 if report_view.visible else _report_hold - delta  # (il est là : il la tient lui-même)
	_update_hud(delta)
	var content := mission_content()
	mission_order.set_content(content)
	_notice_changes(content)
	var rest := UiMotion.rest_position(gauge_card)
	if not is_equal_approx(FICHE_TOP, rest.y):
		UiMotion.place(gauge_card, Vector2(rest.x, FICHE_TOP))


## L'ordre de mission a changé : le personnage jette un œil à son papier ; une ligne faite reçoit son coup de tampon
## (on l'entend). Les nouvelles lignes ne s'annoncent plus en bandeau : la carte d'étape et la ligne d'objectif les
## disent (ticket #363). Pendant une cinématique, on attend la fin.
func _notice_changes(content: Dictionary) -> void:
	if hud_hidden or not is_unlocked("mission"):
		return
	var lines := {}
	for key: String in ["mission", "moments"]:
		for o: Dictionary in content.get(key, []):
			lines[key + ":" + line_key(str(o["texte"]))] = bool(o["fait"])
	if _lines_known:
		var glance := false
		for k: String in lines:
			if not _lines_seen.has(k) and not lines[k]:
				glance = true
			elif _lines_seen.has(k) and lines[k] and not _lines_seen[k]:
				Audio.play("tamponner")  # la ligne faite : le coup de tampon sur l'ordre de mission
				glance = true
		if glance:
			_glance()
	_lines_seen = lines
	_lines_known = true


## Une ligne sans son avancement (« Convoquer le conseil (3/9) » est la même ligne que « … (4/9) »).
static func line_key(text: String) -> String:
	var re := RegEx.create_from_string("\\s*\\(\\d+/\\d+\\)\\s*$")
	return re.sub(text, "")


## Le personnage de ce joueur jette un œil à son ordre de mission (sans s'arrêter).
func _glance() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local() and (p as Player).model != null and (p as Player).model.gesture == "":
			(p as Player).model.play_gesture("regarder_papier")


## Ce que porte l'ordre de mission de ce joueur (voir MissionOrder.content).
func mission_content() -> Dictionary:
	var objectives := []  # la mission du jour : les objectifs de l'étape en cours
	var quests := QuestEngine.current()
	if quests != null and not quests.quest.is_empty():
		objectives = quests.objectives()
	else:  # (captures et tests sans quête : ce qu'on a écrit sur le pense-bête)
		for o: Dictionary in post_it.objectives:
			objectives.append({"texte": o["text"], "fait": o["done"]})
	var moments := []
	var side := SideQuests.current()
	if side != null:
		var roles := SideQuests.my_roles()
		for id: String in side.discovered:
			if side.retired.has(id) or not SideQuests.is_moments(side.defs.get(id, {})):
				continue
			moments.append_array(SideQuests.entry_for(side.defs[id], side.states.get(id, {}), roles)["objectifs"])
	var who := {"roles": SideQuests.my_roles()}
	var roster := Roster.current()
	if roster != null and is_inside_tree():
		var me := roster.member(multiplayer.get_unique_id())
		who["prenom"] = str(me.get("prenom", ""))
		if me.is_empty():
			who["roles"] = SideQuests.my_roles()
	var when := {}
	if _state != null:
		when = {"jour": "%s %s" % [_state.weekday_name().capitalize(), ephemeride.day_text + " " + _state.month_name()],
			"heure": Ambiance.format_hour(_state.hour), "guichet": ephemeride.counter_text}
	var secret := {"texte": secret_post_it.text, "fait": secret_post_it.done} if secret_post_it._active else {}
	var heard: Array = quests.memo if quests != null else []
	return MissionOrder.content(objectives, moments, who, when, secret, heard, KeyPills.known(key_pills != null and key_pills.using_gamepad))


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("debug_objective"):  # F7 : étape suivante de la quête (débogage, hôte)
		var quests := QuestEngine.current()
		if quests != null and quests.is_authority() and not quests.quest.is_empty():
			quests.force_next_step()
		else:
			post_it.check_next()


## L'interface rangée (cinématique, menu) : le carnet se ferme.
func _on_visibility_changed() -> void:
	if not visible and notebook != null:
		notebook.visible = false
	if not visible and map_screen != null and map_screen.visible:
		map_screen.close()

