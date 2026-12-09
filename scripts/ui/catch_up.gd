class_name CatchUp
extends Node
## Le jeu rattrape, côté écran (docs/systemes/03-interface.md, « Le jeu rattrape », ticket #336) : le repère du palier
## de 90 s (QuestEngine.beacon) se montre dans le monde par l'épingle et sa ligne au sol ; il s'efface au premier
## progrès. Les paliers eux-mêmes sont comptés par l'hôte (QuestEngine).
## (La ligne du moment qui revenait 4 s en haut de l'écran n'est plus : la ligne d'objectif est toujours là, ticket
## #363, docs/systemes/17-clarte.md.)

var _beacon := Vector3.INF  ## le repère que montre l'épingle (pour ne l'effacer que s'il est le nôtre)


func _init() -> void:
	name = "Rattrapage"


func _ready() -> void:
	add_to_group("rattrapage")


static func current() -> CatchUp:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("rattrapage") as CatchUp if tree != null else null


## Le premier objectif qui reste, avec son avancement ; "" s'il n'y a rien à faire (le nom du repère).
static func current_line() -> String:
	var quests := QuestEngine.current()
	if quests == null or quests.quest.is_empty() or quests.is_finished():
		return ""
	for o: Dictionary in quests.objectives():
		if not bool(o.get("fait", false)):
			return str(o["texte"])
	return ""


func _process(_delta: float) -> void:
	_watch_beacon()

## Le repère de 90 s : l'épingle (sa flèche au bord de l'écran, sa ligne au sol) sur la cible la plus proche.
func _watch_beacon() -> void:
	var quests := QuestEngine.current()
	var pin := Destination.current()
	if quests == null or pin == null:
		return
	var b: Vector3 = quests.beacon
	if b == _beacon:
		return
	if b != Vector3.INF:
		pin.pin(b, current_line(), Destination.MISSION)
	elif _beacon != Vector3.INF and pin.target.distance_to(Vector3(_beacon.x, 0, _beacon.z)) < 0.3:
		pin.clear()  # un progrès : le repère s'efface (s'il est encore le nôtre, pas une épingle de la carte)
	_beacon = b
