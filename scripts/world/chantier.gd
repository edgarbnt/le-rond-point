class_name Chantier
extends Node3D
## Le chantier du rond-point (tickets #175, #176), nœud « Chantier » : des phases jouables au carrefour, en coop.
## Données : data/chantier.json. La quête « rond_point » commence chaque phase (action « chantier ») et attend sa fin
## (condition « chantier ») ; la phase s'achève quand toutes ses actions sont faites dans le monde :
##   baliser : poser un cône sur chaque marque orange peinte sur la route ;
##   creuser : passer avec la pelleteuse (l'agent technique) sur chaque zone marquée, le temps de creuser.
## L'hôte fait autorité : il vérifie les actions ; la phase et les actions faites sont synchronisées, et le carrefour
## change de forme à chaque phase sur tous les ordinateurs.

const DATA_PATH := "res://data/chantier.json"
const ROAD_TOP := 0.051  ## le dessus de la chaussée au carrefour (les deux routes s'y croisent)
const CHECK_EVERY := 0.2
const WAITING_CONES := 8  ## avant le chantier : les cônes qui attendent autour du futur giratoire
const WAITING_RADIUS := 2.2

## État synchronisé (écrit par l'hôte).
var phase := -1  ## -1 : pas commencé ; = nombre de phases : fini
var done: Array = []  ## les emplacements faits dans la phase en cours (indices)

var data := {}
var phases: Array = []
var center := Vector2(7.0, 3.0)
var _dig := {}  ## (hôte) emplacement -> secondes de pelleteuse dessus
var _check := 0.0
var _shown := ""  ## l'état dessiné (on ne redessine que s'il change)
var _visual: Node3D


func _init() -> void:
	name = "Chantier"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if d is Dictionary:
		data = d
		phases = (d as Dictionary).get("phases", [])
		var c: Array = (d as Dictionary).get("centre", [7.0, 3.0])
		center = Vector2(float(c[0]), float(c[1]))
	else:
		Log.error("chantier", "Fichier illisible : " + DATA_PATH)
	var cfg := SceneReplicationConfig.new()
	for prop in [":phase", ":done"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.25
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("chantier")
	add_to_group("bug_state")


static func current() -> Chantier:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("chantier") as Chantier if tree != null else null


func started() -> bool:
	return phase >= 0


func finished() -> bool:
	return phase >= phases.size()


func index_of(id: String) -> int:
	for i in phases.size():
		if phases[i]["id"] == id:
			return i
	return -1


func current_phase() -> Dictionary:
	return phases[phase] if phase >= 0 and phase < phases.size() else {}


## Les emplacements d'une phase, en coordonnées du monde (x, z) : un cercle de « nombre » points de « rayon » m
## autour du carrefour (tournés de « decalage » radians), ou les « points » donnés (relatifs au centre).
func spots(index: int) -> Array:
	if index < 0 or index >= phases.size():
		return []
	return spots_of(phases[index], center)


static func spots_of(p: Dictionary, at: Vector2) -> Array:
	var out := []
	if p.has("points"):
		for pt: Array in p["points"]:
			out.append(at + Vector2(float(pt[0]), float(pt[1])))
		return out
	var n := int(p.get("nombre", 0))
	for i in n:
		var a := float(p.get("decalage", 0.0)) + TAU * i / maxf(n, 1)
		out.append(at + Vector2(cos(a), sin(a)) * float(p.get("rayon", 2.0)))
	return out


## L'avancement de la phase : [faits, à faire].
func progress_of(index: int) -> Vector2i:
	if index < phase:
		return Vector2i(spots(index).size(), spots(index).size())
	if index > phase:
		return Vector2i(0, spots(index).size())
	return Vector2i(done.size(), spots(index).size())


# ---------------------------------------------------------------- déroulement (hôte)

## Hôte : la quête commence cette phase (et considère les précédentes comme faites).
func begin(id: String) -> void:
	var i := index_of(id)
	if i < 0 or i <= phase:
		return
	phase = i
	done = []
	_dig = {}
	Log.info("chantier", "Phase : %s" % phases[i].get("titre", id))
	if phases[i]["action"] == "cones":
		_spawn_cones(spots(i).size())


func _spawn_cones(n: int) -> void:
	var props := Props.current()
	if props == null:
		return
	var at: Array = data.get("cones_depart", [9.6, 0.2, 1.2])
	for k in n:  # en rang, au bord de la route, près de la cabane de l'agent
		props.spawn_object("cone", Vector3(float(at[0]) + (k % 4) * 0.4, float(at[1]) + 0.3, float(at[2]) + (k / 4) * 0.4))


## Hôte : un emplacement de la phase en cours est fait. Quand ils le sont tous, la phase suivante attend la quête.
func mark_done(i: int) -> void:
	if done.has(i) or finished() or phase < 0:
		return
	done = done + [i]  # un nouveau tableau : le synchroniseur voit le changement
	Log.info("chantier", "%s : %d/%d" % [current_phase()["id"], done.size(), spots(phase).size()])
	if done.size() >= spots(phase).size():
		var id := str(current_phase()["id"])
		Log.info("chantier", "Phase finie : %s" % id)
		phase += 1
		done = []
		_dig = {}
		if QuestEngine.current() != null:
			QuestEngine.current().notify("chantier_" + id)


func _process(delta: float) -> void:
	var sig := "%d:%s" % [phase, done]
	if sig != _shown:
		_shown = sig
		_redraw()
	_check += delta
	if _check < CHECK_EVERY or not is_multiplayer_authority() or finished() or phase < 0:
		return
	var dt := _check
	_check = 0.0
	var p := current_phase()
	var where := spots(phase)
	match str(p.get("action", "")):
		"cones":
			var props := Props.current()
			if props == null:
				return
			for i in where.size():
				if done.has(i):
					continue
				for o in props.all():
					if o.kind == "cone" and not o.is_carried() \
							and Vector2(o.global_position.x, o.global_position.z).distance_to(where[i]) <= float(p.get("portee", 0.5)):
						mark_done(i)
						break
		"creuser":
			var found: Variant = _driver_position("pelleteuse")
			if found == null:
				return
			var digger: Vector3 = found
			for i in where.size():
				if not done.has(i) and Vector2(digger.x, digger.z).distance_to(where[i]) <= float(p.get("portee", 0.9)):
					_dig[i] = float(_dig.get(i, 0.0)) + dt
					if float(_dig[i]) >= float(p.get("duree", 1.5)):
						mark_done(i)


## La position du conducteur d'un véhicule (null : personne ne le conduit).
func _driver_position(vehicle: String) -> Variant:
	var v := Vehicles.current()
	if v == null or not v.state.has(vehicle):
		return null
	var p := v._player(int(v.state[vehicle]["conducteur"]))
	return p.global_position if p != null else null


# ---------------------------------------------------------------- le carrefour, phase par phase

func _redraw() -> void:
	if _visual != null:
		_visual.queue_free()
	_visual = Node3D.new()
	_visual.name = "Visuel"
	add_child(_visual)
	build_visual(_visual, phase, done)


## Dessine l'état du chantier sous `root` (aussi pour le contrôle du décor) : avant le chantier, les cônes qui
## attendent ; baliser, les marques orange ; creuser et après, la terre retournée.
func build_visual(root: Node3D, at_phase: int, done_list: Array) -> void:
	var c3 := Vector3(center.x, 0, center.y)
	if at_phase < 0:
		for i in WAITING_CONES:
			var a := TAU * i / WAITING_CONES
			var cone := Node3D.new()
			cone.name = "ConeAttente%d" % i
			cone.position = c3 + Vector3(cos(a), 0, sin(a)) * WAITING_RADIUS + Vector3(0, ROAD_TOP, 0)
			root.add_child(cone)
			DecorCheck.weld(cone)
			DecorCheck.anchor(_box(cone, Vector3(0.3, 0.04, 0.3), Vector3(0, 0.02, 0), Palette.INK))  # posé sur la route
			Shapes.cylinder(cone, 0.03, 0.16, 0.5, Vector3(0, 0.29, 0), Palette.ORANGE, 12)
			Shapes.cylinder(cone, 0.085, 0.1, 0.08, Vector3(0, 0.32, 0), Palette.WHITE, 12)
		return
	var i_creuser := index_of("creuser")
	var i_baliser := index_of("baliser")
	if at_phase == i_baliser:
		var marks := spots(i_baliser)
		for i in marks.size():
			if done_list.has(i):
				continue
			var m := _box(root, Vector3(0.34, 0.01, 0.34), Vector3(marks[i].x, ROAD_TOP + 0.005, marks[i].y), Palette.ORANGE)
			m.name = "Marque%d" % i
			DecorCheck.anchor(m)
	if i_creuser >= 0 and at_phase >= i_creuser:
		var zones := spots(i_creuser)
		for i in zones.size():
			var dug := at_phase > i_creuser or done_list.has(i)
			var z := Vector3(zones[i].x, 0, zones[i].y)
			if dug:  # la terre retournée, et un petit tas
				var e := Shapes.cylinder(root, 0.75, 0.75, 0.02, z + Vector3(0, ROAD_TOP + 0.01, 0), Palette.TRUNK, 16)
				e.name = "Terre%d" % i
				DecorCheck.anchor(e)
				var heap := Shapes.cylinder(root, 0.12, 0.3, 0.16, z + Vector3(0.35, ROAD_TOP + 0.02 + 0.08, 0.1), Palette.TRUNK.darkened(0.15), 10)
				heap.name = "Tas%d" % i
			else:  # la zone à creuser : un rond orange peint
				var m := Shapes.cylinder(root, 0.75, 0.75, 0.01, z + Vector3(0, ROAD_TOP + 0.005, 0), Palette.ORANGE.lightened(0.35), 16)
				m.name = "Zone%d" % i
				DecorCheck.anchor(m)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	parent.add_child(m)
	return m


func bug_state() -> Dictionary:
	return {"phase": phase, "faits": done}
