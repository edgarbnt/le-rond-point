class_name Hands
extends Node
## Les mains d'un joueur (tickets #27, #28) : prendre (touche d'action), poser (touche « poser »), lancer (maintenir
## la touche « lancer » pour viser, relâcher pour lancer), et ce qui va avec :
## posture des bras selon ce qu'on porte (chez tout le monde), étiquette d'action et indicateur « Dans les bras »
## (seulement pour le joueur de cet ordinateur).
## Les décisions (qui porte quoi) sont prises par l'hôte : voir Props.pick / Props.drop.

var player: Player
var target: Prop  ## objet que le joueur local prendrait en appuyant sur la touche d'action
var aiming := false  ## touche « lancer » maintenue : on charge et on vise
var charge := 0.0  ## durée d'appui (secondes)
var forced_power := -1.0  ## captures et tests : visée figée à cette force (0 à 1), sans touche
var preview: AimPreview
var _label := ""  ## texte de l'étiquette affichée par ces mains (pour ne cacher que la nôtre)
var _colors: Array = []


func _init() -> void:
	name = "Mains"


func _ready() -> void:
	player = get_parent() as Player
	preview = AimPreview.new()
	add_child(preview)


func _physics_process(delta: float) -> void:
	var props := Props.current()
	if props == null or player == null or player.model == null:
		return
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	player.model.hold = (2 if not stack.is_empty() else 0) + (1 if held["outil"] != null else 0)
	if not player.is_local():
		return
	_update_aim(props, held, delta)
	target = props.best_target(player)
	var top: Prop = stack.back() if not stack.is_empty() else held["outil"]
	if (aiming or forced_power >= 0.0) and top != null:
		_show("Lancer " + PropModels.display_name(top.kind, top.family), "throw")
	elif target != null:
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
	if event.is_action_pressed("throw") and _top(props) != null:
		aiming = true
		charge = 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released("throw") and aiming:
		throw_now(ThrowMath.power(charge))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and target != null:
		props.request_pick(target.prop_id)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("drop"):
		props.request_drop()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- lancer (ticket #28)

## Ce qui partirait en premier : l'objet du dessus de la pile, sinon l'outil.
func _top(props: Props) -> Prop:
	var held := props.carried_by(player.peer_id)
	var stack: Array[Prop] = held["pile"]
	return stack.back() if not stack.is_empty() else held["outil"]


## Point de départ et vitesse du lancer, avec l'aide à la visée vers un coéquipier.
func aim(props: Props, force: float) -> Dictionary:
	var top := _top(props)
	if top == null:
		return {}
	var at := player.carry_transform(top.kind, top.carry_index)
	var from := at.origin + player.forward() * Props.THROW_AHEAD + Vector3.UP * 0.05
	var mates := []
	for node in get_tree().get_nodes_in_group("player"):
		if node != player:
			mates.append((node as Node3D).global_position)
	var dir := ThrowMath.assist(player.forward(), player.global_position, mates)
	return {"from": from, "vel": ThrowMath.velocity(dir, force)}


func _update_aim(props: Props, held: Dictionary, delta: float) -> void:
	var has_something: bool = held["outil"] != null or not (held["pile"] as Array).is_empty()
	if aiming:
		charge += delta
	var force := forced_power if forced_power >= 0.0 else ThrowMath.power(charge)
	if (aiming or forced_power >= 0.0) and has_something:
		var a := aim(props, force)
		preview.show_arc(a["from"], a["vel"])
	else:
		aiming = aiming and has_something
		preview.hide_arc()


## Lance l'objet du dessus avec cette force (0 à 1) : la demande part chez l'hôte.
func throw_now(force: float) -> void:
	aiming = false
	preview.hide_arc()
	var props := Props.current()
	if props == null:
		return
	var a := aim(props, force)
	if not a.is_empty():
		props.request_throw(a["vel"])
