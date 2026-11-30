class_name Interface
extends CanvasLayer
## Interface « papeterie administrative » posée sur le jeu (planche de DA, section 3) :
## éphéméride (date, heure, guichet), fiche cartonnée (budget, popularité), post-it du pense-bête,
## étiquette Dymo de l'action possible.
##
##   Interface.show_action("Remettre le plan de situation")   puis   Interface.hide_action()

var ephemeride: Ephemeride
var notebook: Notebook  ## le carnet (J), ticket #127
var gauge_card: GaugeCard
var post_it: PostIt
var truth_card: TruthCard
var ellipse_card: EllipseCard
var secret_post_it: SecretPostIt
var action_label: ActionLabel
var arms_indicator: ArmsIndicator
var document_view: DocumentView


## Affiche l'étiquette d'action (sur l'interface de cet ordinateur), avec la touche de l'action d'entrée.
static func show_action(text: String, input_action := "interact") -> void:
	var ui := _current()
	if ui != null:
		ui.action_label.show_action(text, input_action)


## Indicateur « Dans les bras » : couleurs des chemises portées, du bas vers le haut (vide : caché).
static func set_arms(colors: Array) -> void:
	var ui := _current()
	if ui != null:
		ui.arms_indicator.set_colors(colors)


static func hide_action() -> void:
	var ui := _current()
	if ui != null:
		ui.action_label.hide_action()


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
	return ui.document_view.document if ui != null and ui.document_view.visible else null


## « C'est vrai ? » (ticket #63) : ouvre la fiche avec les règles de ce contexte, ou passe à la suivante, ou la range.
## Renvoie true si la fiche vient de s'ouvrir.
static func toggle_truth(ids: Array) -> bool:
	var ui := _current()
	if ui == null:
		return false
	if ui.truth_card.visible:
		ui.truth_card.next()
		return false
	ui.truth_card.open(ids)
	return true


## Le carton d'ellipse de fin de journée (ticket #76) ; "" le range.
static func show_ellipse(text: String) -> void:
	var ui := _current()
	if ui != null:
		ui.ellipse_card.set_target(text)


## Le défi secret du joueur de cet ordinateur (ticket #37) ; "" le cache.
static func show_secret(text: String, done: bool) -> void:
	var ui := _current()
	if ui != null:
		ui.secret_post_it.show_challenge(text, done)


static func truth_card_node() -> TruthCard:
	var ui := _current()
	return ui.truth_card if ui != null else null


static func _current() -> Interface:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("interface") as Interface if tree != null else null


func _init() -> void:
	name = "Interface"
	layer = 10
	ephemeride = Ephemeride.new()
	add_child(ephemeride)
	post_it = PostIt.new()
	add_child(post_it)
	gauge_card = GaugeCard.new()
	add_child(gauge_card)
	action_label = ActionLabel.new()
	add_child(action_label)
	arms_indicator = ArmsIndicator.new()
	add_child(arms_indicator)
	document_view = DocumentView.new()
	add_child(document_view)
	truth_card = TruthCard.new()
	add_child(truth_card)
	ellipse_card = EllipseCard.new()
	add_child(ellipse_card)
	secret_post_it = SecretPostIt.new()
	add_child(secret_post_it)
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
