class_name Intern
extends Player
## Le stagiaire (ticket #93), en solo seulement. Cadrage : « En solo : un PNJ stagiaire qui aide un peu. »
## Il suit le joueur et porte des objets sur demande : face à lui, « Donner au stagiaire » lui passe le document du
## dessus de la pile ; « Reprendre » le reprend. Il ne fait rien d'autre (il est stagiaire).
## C'est un personnage de joueur conduit par le jeu : il porte une pile exactement comme un joueur.

const INTERN_ID := 1000  ## son « identifiant réseau » (aucun ordinateur ne l'a : il n'existe qu'en solo)
const FOLLOW := 1.3  ## distance à laquelle il suit
const REACH := 1.6
const WALK := 2.6

var leader: Player


func _init() -> void:
	super._init()
	peer_id = INTERN_ID
	name = str(INTERN_ID)
	slot = 3


func _ready() -> void:
	super._ready()
	add_to_group("station")
	var fresh := PersonModel.new()  # chemise blanche, cravate de travers : pas l'un des quatre rôles
	fresh.body_color = Palette.WHITE
	fresh.pants_color = Palette.METAL
	fresh.hair_style = "short"
	fresh.expression = "content"
	model.queue_free()
	model = fresh
	add_child(fresh)
	var tag := get_node_or_null("Etiquette") as Label3D
	if tag != null:
		tag.text = "Stagiaire"


static func current() -> Intern:
	var tree := Engine.get_main_loop() as SceneTree
	for n in tree.get_nodes_in_group("player"):
		if n is Intern:
			return n
	return null


func is_local() -> bool:
	return false  # personne ne le conduit au clavier


## Il suit son chef, à distance, en marchant (et attend s'il est assez près).
func _physics_process(delta: float) -> void:
	if leader == null or not is_instance_valid(leader):
		return
	var to := leader.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var speed := 0.0
	if d > FOLLOW:
		var step := minf(WALK * delta, d - FOLLOW)
		global_position += to / d * step
		speed = WALK
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 0.2)
	if d > 8.0:  # perdu de vue : il court rattraper
		global_position = leader.global_position - to / d * FOLLOW
	model.animate_walk(Time.get_ticks_msec() / 120.0, 1.0 if speed > 0.0 else 0.0)


## Station : face à lui, donner ou reprendre un document.
func prompt_for(player: Player) -> Dictionary:
	if player == self or player.global_position.distance_to(global_position) > REACH:
		return {}
	var props := Props.current()
	if props == null:
		return {}
	var mine: Array[Prop] = props.carried_by(player.peer_id)["pile"]
	var his: Array[Prop] = props.carried_by(peer_id)["pile"]
	if not mine.is_empty():
		return {"texte": "Donner au stagiaire", "action": "donner"}
	if not his.is_empty():
		return {"texte": "Reprendre (stagiaire)", "action": "reprendre"}
	return {}


func request(action: String) -> void:
	act(multiplayer.get_unique_id(), action)


## Le document du dessus passe d'une pile à l'autre.
func act(peer: int, action: String) -> void:
	var props := Props.current()
	if props == null:
		return
	var from := peer if action == "donner" else peer_id
	var to := peer_id if action == "donner" else peer
	var stack: Array[Prop] = props.carried_by(from)["pile"]
	if stack.is_empty():
		return
	var other: Array[Prop] = props.carried_by(to)["pile"]
	var doc: Prop = stack.back()
	doc.hold_by(to, other.back().carry_index + 1 if not other.is_empty() else 0)
	Log.info("objets", "%s : %s %s" % ["Le stagiaire prend" if action == "donner" else "Le stagiaire rend", doc.prop_id,
		"" if action == "donner" else "au joueur"])
