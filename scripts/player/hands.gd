class_name Hands
extends Node
## Les mains d'un joueur (ticket #27) : prendre (touche d'action), poser (touche « poser »), et ce qui va avec :
## posture des bras selon ce qu'on porte (chez tout le monde), étiquette d'action et indicateur « Dans les bras »
## (seulement pour le joueur de cet ordinateur).
## Les décisions (qui porte quoi) sont prises par l'hôte : voir Props.pick / Props.drop.

var player: Player
var target: Prop  ## objet que le joueur local prendrait en appuyant sur la touche d'action
var _label := ""  ## texte de l'étiquette affichée par ces mains (pour ne cacher que la nôtre)
var _colors: Array = []


func _init() -> void:
	name = "Mains"


func _ready() -> void:
	player = get_parent() as Player


func _physics_process(_delta: float) -> void:
	var props := Props.current()
	if props == null or player == null or player.model == null:
		return
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	player.model.hold = (2 if not stack.is_empty() else 0) + (1 if held["outil"] != null else 0)
	if not player.is_local():
		return
	target = props.best_target(player)
	var top: Prop = stack.back() if not stack.is_empty() else held["outil"]
	if target != null:
		_show("Prendre " + PropModels.display_name(target.kind, target.family), "interact")
	elif top != null:
		_show("Poser " + PropModels.display_name(top.kind, top.family), "drop")
	else:
		_show("", "")
	var colors := []
	for p in stack:
		colors.append(PropModels.family_color(p.family))
	if colors != _colors:
		_colors = colors
		Interface.set_arms(colors)


func _show(text: String, action: String) -> void:
	if text == _label:
		return
	if text == "":
		Interface.hide_action()
	else:
		Interface.show_action(text, action)
	_label = text


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.is_local():
		return
	var props := Props.current()
	if props == null:
		return
	if event.is_action_pressed("interact") and target != null:
		props.request_pick(target.prop_id)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("drop"):
		props.request_drop()
		get_viewport().set_input_as_handled()
