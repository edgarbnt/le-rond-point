class_name Interface
extends CanvasLayer
## Interface « papeterie administrative » posée sur le jeu (planche de DA, section 3) :
## éphéméride (date, heure, guichet), fiche cartonnée (budget, popularité), post-it du pense-bête,
## liste des actions possibles en bas à droite (étiquettes Dymo, ticket #258).
##
##   Interface.set_actions(Interactions.to_rows(actions))   (voir player/hands.gd)

var ephemeride: Ephemeride
var notebook: Notebook  ## le carnet (J), ticket #127
var gauge_card: GaugeCard
var post_it: PostIt
var ellipse_card: EllipseCard
var report_view: ReportView  ## le bilan de fin de chapitre (ticket #292)
var secret_post_it: SecretPostIt
var world_pin: WorldPin
var action_list: ActionList  ## la liste des actions possibles (ticket #258)
var arms_indicator: ArmsIndicator
var document_view: DocumentView
## Écran propre (ticket #260, docs/systemes/03-interface.md) : au début d'une partie neuve, rien. Un élément n'apparaît
## que débloqué (par le tuto, quand il l'explique ; tout l'est une fois le tuto fait ou passé), puis seulement quand il
## sert : le pense-bête tant qu'il y a une mission ; l'éphéméride et la fiche (budget, popularité) quelques secondes
## quand elles changent (nouvelle journée, argent dépensé, popularité qui bouge) ou quand le carnet est ouvert.
const HUD_IDS: Array[String] = ["ephemeride", "pense_bete", "fiche", "defi"]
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
const CARD_TOP := 281.0  ## la fiche cartonnée, sous le pense-bête…
const STACK_GAP := 16.0  ## … et jamais dessus quand le pense-bête s'allonge (ticket #253)


## La liste des actions possibles (sur l'interface de cet ordinateur) : voir Interactions.to_rows.
static func set_actions(rows: Array) -> void:
	var ui := _current()
	if ui != null:
		ui.action_list.set_rows(rows)


## Une seule action affichée (captures : --action=…).
static func show_action(text: String, input_action := "interact") -> void:
	set_actions([{"id": "capture", "texte": text, "touche": input_action}])


## Indicateur « Dans les bras » : couleurs des chemises portées, du bas vers le haut (vide : caché).
## `readable` : le document du dessus se lit avec [V] (ticket #204).
static func set_arms(colors: Array, readable := false) -> void:
	var ui := _current()
	if ui != null:
		ui.arms_indicator.readable = readable
		ui.arms_indicator.set_colors(colors, true)


static func hide_action() -> void:
	set_actions([])


## « Dans les bras » cède sa place tant que `reason` le demande (un geste, une cinématique).
static func suppress_arms(reason: String, on: bool) -> void:
	var ui := _current()
	if ui != null:
		ui.arms_indicator.suppress(reason, on)


## Vue rapprochée d'un document (null : la ranger).
static func show_document(doc: Prop) -> void:
	var ui := _current()
	if ui != null:
		ui.arms_indicator.suppress("lecture", doc != null)  # la feuille prend la place de « Dans les bras » (ticket #253)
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
	ephemeride = Ephemeride.new()
	add_child(ephemeride)
	post_it = PostIt.new()
	post_it.process_priority = -1  # il grandit avant que la fiche se règle sur lui (sinon une image de retard)
	add_child(post_it)
	gauge_card = GaugeCard.new()
	add_child(gauge_card)
	action_list = ActionList.new()
	add_child(action_list)
	world_pin = WorldPin.new()  # l'épingle de la carte et du tuto (ticket #274)
	add_child(world_pin)
	arms_indicator = ArmsIndicator.new()
	add_child(arms_indicator)
	document_view = DocumentView.new()
	add_child(document_view)
	# la feuille ouverte : la liste passe à gauche ; « Dans les bras », au centre : la liste s'abrège à côté (l'essai du
	# chapitre les voyait se chevaucher sur un écran de 1152 px, ticket #286)
	action_list.avoid = [document_view, arms_indicator]
	ellipse_card = EllipseCard.new()
	add_child(ellipse_card)
	report_view = ReportView.new()
	add_child(report_view)
	secret_post_it = SecretPostIt.new()
	add_child(secret_post_it)
	world_pin.avoid = [post_it, secret_post_it]  # la flèche du bord ne passe jamais sur un post-it (ticket #286)
	var top := CanvasLayer.new()  # le carnet passe devant les bulles de dialogue
	top.name = "Dessus"
	top.layer = 20
	add_child(top)
	notebook = Notebook.new()
	top.add_child(notebook)
	visibility_changed.connect(_on_visibility_changed)


func _ready() -> void:
	add_to_group("interface")


## Branche l'affichage sur l'état de la partie (mis à jour à chaque changement).
func bind(state: GameState) -> void:
	ephemeride.bind(state)
	gauge_card.bind(state)
	state.changed.connect(func() -> void: _on_state(state))
	_on_state(state)


## Une journée nouvelle, de l'argent, de la popularité : l'éphéméride ou la fiche se montre quelques secondes.
func _on_state(state: GameState) -> void:
	var now := {"date": state.date, "budget": state.budget, "popularite": roundi(state.popularity)}
	if not _seen_state.is_empty():
		if now["date"] != _seen_state["date"]:
			flash("ephemeride")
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
		unlocked[id] = true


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
	if notebook != null and notebook.visible:
		return false  # le carnet ouvert les contient tous (onglets Mission et Mairie, ticket #273)
	match id:
		"pense_bete":
			return not post_it.lines_empty()
		"ephemeride", "fiche":
			return float(_flash.get(id, 0.0)) > 0.0
	return true


func _node_of(id: String) -> CanvasItem:
	match id:
		"ephemeride":
			return ephemeride
		"pense_bete":
			return post_it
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
		if id == "defi":
			secret_post_it.muted = not want  # il attend qu'on puisse le montrer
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
	action_list.visible = not hud_hidden and not (notebook != null and notebook.visible) and not report_view.visible \
		and _report_hold <= 0.0  # carnet ouvert : on lit ; le bilan aussi


## La colonne de droite : la fiche cartonnée descend quand le pense-bête s'allonge (pas de chevauchement).
## Le bilan va suivre (fin de la scène d'inauguration) : l'interface de jeu l'attend.
func hold_for_report() -> void:
	_report_hold = REPORT_HOLD


func _process(delta: float) -> void:
	if _report_hold > 0.0:
		_report_hold = 0.0 if report_view.visible else _report_hold - delta  # (il est là : il la tient lui-même)
	_update_hud(delta)
	# (la fiche se gonfle quand le budget change : ce qui dépasse en haut s'ajoute à l'écart, essai du 04/12)
	var swell := maxf(gauge_card.position.y - _visual_edge(gauge_card, false), 0.0)
	var top := maxf(CARD_TOP, _visual_edge(post_it, true) + STACK_GAP + swell)
	var rest := UiMotion.rest_position(gauge_card)
	if not is_equal_approx(top, rest.y):
		UiMotion.place(gauge_card, Vector2(rest.x, top))  # (même pendant son entrée : UiMotion la remettait en place)


## Le bas (ou le haut) d'un élément tel qu'on le voit : agrandi et penché pendant son entrée (passage d'étape), il dépasse sa
## taille de mise en page ; la fiche se règle sur ce qu'on voit (chevauchement de 28 px, essai du 04/12).
func _visual_edge(c: Control, bottom: bool) -> float:
	var t := c.get_transform()
	var edge := -INF if bottom else INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(c.size.x, 0), Vector2(0, c.size.y), c.size]:
		edge = maxf(edge, (t * corner).y) if bottom else minf(edge, (t * corner).y)
	return edge


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("debug_objective"):  # F7 : étape suivante de la quête (débogage, hôte)
		var quests := QuestEngine.current()
		if quests != null and quests.is_authority() and not quests.quest.is_empty():
			quests.force_next_step()
		else:
			post_it.check_next()


## Le post-it se colle quand l'interface apparaît (il arrive un peu grand et penché, puis se plaque).
func _on_visibility_changed() -> void:
	if not visible and notebook != null:
		notebook.visible = false
	if not visible or not is_inside_tree():
		return
	post_it.scale = Vector2(1.18, 1.18)
	post_it.modulate.a = 0.0
	var rest := post_it.rotation
	post_it.rotation = rest + deg_to_rad(6.0)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(post_it, "scale", Vector2.ONE, 0.35)
	t.tween_property(post_it, "rotation", rest, 0.35)
	t.tween_property(post_it, "modulate:a", 1.0, 0.15)
