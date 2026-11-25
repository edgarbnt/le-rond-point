class_name Props
extends Node3D
## Tous les objets manipulables du village (nœud « Objets »), créés par l'hôte à partir de data/objets.json
## et répliqués chez les clients par un MultiplayerSpawner (y compris chez un joueur qui rejoint en cours de partie).

const DATA_PATH := "res://data/objets.json"

var spawner: MultiplayerSpawner


func _init() -> void:
	name = "Objets"


func _ready() -> void:
	add_to_group("bug_state")
	spawner = MultiplayerSpawner.new()
	spawner.name = "ObjetSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(self)
	spawner.spawn_function = make_prop


## Hôte : crée les objets de départ (une seule fois par partie).
func spawn_all() -> void:
	if not is_multiplayer_authority():
		return
	if count() > 0:
		return
	var list := load_data()
	for d: Dictionary in list:
		spawner.spawn(d)
	Log.info("objets", "%d objets posés dans le village" % list.size())


## Les objets de départ : [{id, type, famille, position: [x, y, z], angle}] (angle en degrés autour de la verticale).
static func load_data(path := DATA_PATH) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not (d as Dictionary).get("objets") is Array:
		Log.error("objets", "Fichier illisible : " + path)
		return []
	return d["objets"]


## Appelée sur TOUS les ordinateurs avec les mêmes données : l'objet existe partout.
static func make_prop(data: Variant) -> Node:
	var d: Dictionary = data
	var p := Prop.new()
	var pos: Array = d.get("position", [0, 0, 0])
	var start := Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("angle", 0.0)))),
		Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
	p.setup(str(d.get("id", "objet")), str(d.get("type", "chemise")), str(d.get("famille", PropModels.DEFAULT_FAMILY)), start)
	return p


func count() -> int:
	return all().size()


func all() -> Array[Prop]:
	var out: Array[Prop] = []
	for c in get_children():
		if c is Prop:
			out.append(c)
	return out


func find(id: String) -> Prop:
	return get_node_or_null(id) as Prop


## Débogage et tests réseau : l'hôte donne un coup à un objet.
func kick(id: String, impulse: Vector3) -> void:
	var p := find(id)
	if p == null or not p.is_authority():
		return
	p.apply_central_impulse(impulse)
	Log.info("objets", "Coup donné à %s : %s" % [id, impulse])


## Pour l'affichage F3.
func describe() -> String:
	if count() == 0:
		return "aucun"
	return "%d · autorité : %s" % [count(), "ici (hôte)" if is_multiplayer_authority() else "l'hôte"]


## Pour les rapports de bug (F8).
func bug_state() -> Dictionary:
	var list := []
	for p in all():
		list.append(p.describe())
	return {"objets": list}
