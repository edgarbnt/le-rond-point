class_name Photocopier
extends Node3D
## La photocopieuse de la mairie (ticket #102, fiche 02 étape 2) : avec un document en haut de la pile, « Photocopier »
## donne une pile d'exemplaires identiques (cases comprises) : de quoi distribuer les convocations dans les boîtes
## aux lettres des maisons. Une pile de 6 exemplaires, ça vacille.

const POS := Vector3(-2.9, 0, -5.2)  ## dans la mairie, contre le mur, loin de l'ordinateur (pas deux postes au même endroit)
const COPIES := 6  ## une par maison du village (la fiche en prévoit 10 : il y aura plus de maisons)
const REACH := 1.2


func _init() -> void:
	name = "Photocopieuse"


func _ready() -> void:
	add_to_group("station")
	position = POS
	_box(Vector3(0.55, 0.8, 0.5), Vector3(0, 0.4, 0), Color("cfc6b6"))
	_box(Vector3(0.56, 0.06, 0.5), Vector3(0, 0.83, 0), Palette.METAL)
	_box(Vector3(0.4, 0.04, 0.3), Vector3(0.05, 0.62, 0.27), Palette.PAPER)  # le bac de sortie
	_box(Vector3(0.08, 0.04, 0.04), Vector3(-0.18, 0.87, 0.18), Color("6aa36f"))  # le bouton vert


## Station : avec un document en haut de la pile, « Photocopier ».
func prompt_for(player: Player) -> Dictionary:
	if player.global_position.distance_to(global_position) > REACH:
		return {}
	var props := Props.current()
	if props == null:
		return {}
	var stack: Array[Prop] = props.carried_by(player.peer_id)["pile"]
	if stack.is_empty() or not stack.back().is_document():
		return {}
	return {"texte": "Photocopier (%d exemplaires)" % COPIES, "action": "photocopier", "ancre": self}


func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : des copies du document du dessus, mises sur la pile du joueur (l'original reste en dessous).
func act(peer: int, action: String) -> Array[Prop]:
	var copies: Array[Prop] = []
	var props := Props.current()
	if action != "photocopier" or props == null:
		return copies
	var stack: Array[Prop] = props.carried_by(peer)["pile"]
	if stack.is_empty() or not stack.back().is_document():
		return copies
	var original: Prop = stack.back()
	for i in COPIES:
		var c := props.spawn_document(original.doc_type, global_position + Vector3(0, 1.0 + i * 0.05, 0.3), {},
			original.family, {"etat_cases": original.boxes.duplicate(true)})
		if c != null:
			props.pick(peer, c.prop_id, false)
			copies.append(c)
	Log.info("objets", "Joueur %d photocopie %s : %d exemplaires" % [peer, original.prop_id, copies.size()])
	return copies


func _box(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	add_child(m)
