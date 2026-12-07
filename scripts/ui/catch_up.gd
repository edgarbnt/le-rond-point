class_name CatchUp
extends Node
## Le jeu rattrape, côté écran (docs/systemes/03-interface.md, « Le jeu rattrape », ticket #336). Sur chaque
## ordinateur :
## - la ligne du moment (« Convoquer le conseil (3/9) ») revient 4 s en haut de l'écran quand on a pu perdre le fil :
##   au retour dans la fenêtre après une absence, après un dialogue passé en moins d'une seconde, à la reprise d'une
##   partie ;
## - le repère du palier de 90 s (QuestEngine.beacon) se montre dans le monde par l'épingle et sa ligne au sol ; il
##   s'efface au premier progrès.
## Les paliers eux-mêmes (60, 90, 120 s) sont comptés par l'hôte (QuestEngine).

const AWAY := 20.0  ## (secondes) hors de la fenêtre au moins ce temps : à son retour, la ligne du moment
const QUICK := 1.0  ## (secondes) un dialogue fermé plus vite que cela a été passé : la ligne du moment

var _left_at := -1.0  ## (secondes) quand la fenêtre a perdu la main, ou -1
var _beacon := Vector3.INF  ## le repère que montre l'épingle (pour ne l'effacer que s'il est le nôtre)
var _focus: DialogueFocus = null


func _init() -> void:
	name = "Rattrapage"


func _ready() -> void:
	add_to_group("rattrapage")


static func current() -> CatchUp:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("rattrapage") as CatchUp if tree != null else null


## La ligne du moment : le premier objectif qui reste, avec son avancement ; "" s'il n'y a rien à faire.
static func current_line() -> String:
	var quests := QuestEngine.current()
	if quests == null or quests.quest.is_empty() or quests.is_finished():
		return ""
	for o: Dictionary in quests.objectives():
		if not bool(o.get("fait", false)):
			return str(o["texte"])
	return ""


## Rappelle la ligne du moment (4 s en haut de l'écran). Vrai si elle a été montrée.
func remind(reason: String) -> bool:
	var line := current_line()
	if line == "":
		return false
	Interface.mission_note_add(line, MissionNote.MISSION)
	Log.info("rattrapage", "Ligne du moment (%s) : %s" % [reason, line])
	return true


func _notification(what: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_left_at = now
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _left_at >= 0.0 and now - _left_at >= AWAY:
			remind("retour")
		_left_at = -1.0


func _process(_delta: float) -> void:
	_watch_dialogue()
	_watch_beacon()


## Un dialogue passé trop vite : on se branche une fois sur l'écran de conversation.
func _watch_dialogue() -> void:
	if _focus != null and is_instance_valid(_focus):
		return
	_focus = DialogueFocus.current()
	if _focus != null:
		_focus.closed.connect(func() -> void:
			if _focus.open_time() < QUICK:
				remind("dialogue passé"))


## Le repère de 90 s : l'épingle (sa flèche au bord de l'écran, sa ligne au sol) sur la cible la plus proche.
func _watch_beacon() -> void:
	var quests := QuestEngine.current()
	var pin := WorldPin.current()
	if quests == null or pin == null:
		return
	var b: Vector3 = quests.beacon
	if b == _beacon:
		return
	if b != Vector3.INF:
		pin.pin(b, current_line(), true)
	elif _beacon != Vector3.INF and pin.target.distance_to(Vector3(_beacon.x, 0, _beacon.z)) < 0.3:
		pin.clear()  # un progrès : le repère s'efface (s'il est encore le nôtre, pas une épingle de la carte)
	_beacon = b
