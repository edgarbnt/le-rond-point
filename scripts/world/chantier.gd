class_name Chantier
extends Node3D
## Le chantier du rond-point (tickets #175, #176), nœud « Chantier » : des phases jouables au carrefour, en coop.
## Données : data/chantier.json. La quête « rond_point » commence chaque phase (action « chantier ») et attend sa fin
## (condition « chantier ») ; la phase s'achève quand toutes ses actions sont faites dans le monde :
##   baliser : poser un cône sur chaque marque orange peinte sur la route ;
##   creuser : passer avec la pelleteuse (l'agent technique) sur chaque zone marquée, le temps de creuser ;
##   bordures : porter les bordures livrées jusqu'aux emplacements autour du futur îlot ;
##   enrobé : passer le rouleau sur tout l'anneau ;
##   centre : poser les jardinières sur l'îlot, puis la fontaine de Monique si elle soutient le projet.
## Le rond-point fini reste dans le monde (sauvegarde : `snapshot`, `restore`).
## L'inauguration (ticket #177) : un ruban barre l'entrée sud du rond-point fini ; le premier joueur qui le traverse
## le coupe (même en courant : c'est une inauguration réussie), fait son discours, et le bilan du chapitre s'affiche.
## L'hôte fait autorité : il vérifie les actions ; la phase et les actions faites sont synchronisées, et le carrefour
## change de forme à chaque phase sur tous les ordinateurs.

const DATA_PATH := "res://data/chantier.json"
const ROAD_TOP := 0.051  ## le dessus de la chaussée au carrefour (les deux routes s'y croisent)
const CHECK_EVERY := 0.2
const WAITING_CONES := 8  ## avant le chantier : les cônes qui attendent autour du futur giratoire
const WAITING_RADIUS := 2.2
const ASPHALT := Color("4a4640")  ## l'enrobé neuf, plus sombre que la vieille route (Palette.ROAD)
const RING_RADIUS := 2.5  ## l'anneau d'enrobé du rond-point
const ISLAND_RADIUS := 1.0  ## l'îlot central
const KERB := Vector3(0.56, 0.14, 0.16)  ## une bordure : longueur, hauteur, épaisseur
const KERB_RING := 12
const RIBBON_Z := 2.75  ## le ruban, en travers de la VC 3, au sud de l'anneau (z = centre + 2,75)
const RIBBON_HALF := 1.1
const REPORT_TIME := 25.0  ## secondes de bilan à l'écran (chacun peut le ranger avant : Entrée, Échap)

## État synchronisé (écrit par l'hôte).
var phase := -1  ## -1 : pas commencé ; = nombre de phases : fini
var done: Array = []  ## les emplacements faits dans la phase en cours (indices)
var fountain := false  ## la fontaine de Monique au centre (ticket #176)
var inaugurated := false  ## le ruban est coupé (ticket #177)
var staged := true  ## l'inauguration se joue en cinématique (data/cinematiques/inauguration.json) ; (tests) sans
var _report_waits := false  ## (hôte) le bilan attend la fin de la scène d'inauguration
var guide := 0  ## le joueur qui guide l'engin à pied (ticket #290 : à deux, ça va plus vite) ; 0 : personne
var report := ""  ## le bilan du chapitre affiché chez tout le monde ("" : rien)
var report_time := REPORT_TIME
var _report_left := 0.0
var _shown_report := ""
var _shown_guide := 0
var _guided_phases := {}  ## (local) les phases où l'on a déjà dit que quelqu'un guide

var data := {}
var phases: Array = []
var center := Vector2(7.0, 3.0)
var _dig := {}  ## (hôte) emplacement -> secondes de pelleteuse dessus
var _begun := {}  ## (hôte) phases commencées (leurs objets livrés)
var _check := 0.0
var _shown := ""  ## l'état dessiné (on ne redessine que s'il change)
var _visual: Node3D
var view := {}  ## (local) l'état montré par une cinématique (l'accéléré, ticket #290) : {phase, faits} ; {} : le vrai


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
	for prop in [":phase", ":done", ":fountain", ":inaugurated", ":report", ":guide"]:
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
	if i < 0 or i < phase or _begun.has(i):
		return
	_begun[i] = true
	if i > phase:
		phase = i
		done = []
		_dig = {}
	Log.info("chantier", "Phase : %s" % phases[i].get("titre", id))
	# entre deux phases (l'ellipse les couvre), les ouvriers ramènent à sa place l'engin qu'on a laissé sur le chantier :
	# un rouleau garé sur l'anneau coinçait les jardinières (essai du chapitre, ticket #286)
	if Vehicles.current() != null:
		Vehicles.current().park_idle(str(phases[i].get("vehicule", "")))
	if phases[i]["action"] == "poser":
		_deliver(str(phases[i]["objet"]), phases[i].get("depart", [center.x + 2.6, 0.2, center.y - 1.8]), spots(i).size())


## Hôte : les objets d'une phase sont livrés en rang, au bord de la route.
func _deliver(kind: String, at: Array, n: int) -> void:
	var props := Props.current()
	if props == null:
		return
	for k in n:
		props.spawn_object(kind, Vector3(float(at[0]) + (k % 4) * 0.45, float(at[1]) + 0.3, float(at[2]) + (k / 4) * 0.45))


## Le chantier fini : la fontaine si l'habitante qui la voulait soutient le projet ; les cônes sont rangés.
func _finish() -> void:
	var who := str((data.get("fontaine", {}) as Dictionary).get("habitant", ""))
	var rel := Relations.current()
	fountain = who != "" and rel != null and rel.stance(who) == "pour"
	var props := Props.current()
	if props != null:
		for o in props.all():
			if o.kind == "cone":
				props.remove_prop(o.prop_id)
	Log.info("chantier", "Le rond-point est fini%s" % (", avec la fontaine" if fountain else ""))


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
		guide = 0
		if finished():
			_finish()
		if QuestEngine.current() != null:
			QuestEngine.current().notify("chantier_" + id)


func _process(delta: float) -> void:
	if report != _shown_report:  # sur tous les ordinateurs : le bilan du chapitre (ticket #177)
		_shown_report = report
		Interface.show_report(report)
	if report != "" and is_multiplayer_authority():
		_report_left -= delta
		if _report_left <= 0.0:
			report = ""
	if finished() and not inaugurated and is_multiplayer_authority():
		_check_ribbon()
	if _report_waits and is_multiplayer_authority() and (Cutscenes.current() == null or Cutscenes.current().playing == ""):
		_show_report()
	if guide != _shown_guide:  # sur tous les ordinateurs : on dit qui guide, une fois par phase
		_shown_guide = guide
		if guide != 0 and not _guided_phases.has(phase):
			_guided_phases[phase] = true
			Notifications.push("%s guide l'engin : à deux, ça va deux fois plus vite." % player_name(guide), 4.0)
	var sig := "%d:%s:%s:%s:%s" % [phase, done, fountain, inaugurated, view]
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
		"poser":
			var props := Props.current()
			if props == null:
				return
			for i in where.size():
				if done.has(i):
					continue
				for o in props.all():
					if o.kind == str(p["objet"]) and not o.is_carried() \
							and Vector2(o.global_position.x, o.global_position.z).distance_to(where[i]) <= float(p.get("portee", 0.5)):
						if p.get("integre", false):  # l'objet devient le décor (la bordure scellée, la jardinière)
							props.remove_prop(o.prop_id)
						mark_done(i)
						break
		"engin":
			var found: Variant = _driver_position(str(p.get("vehicule", "")))
			if found == null:
				return
			var at: Vector3 = found
			var helper := 0
			for i in where.size():
				if not done.has(i) and Vector2(at.x, at.z).distance_to(where[i]) <= float(p.get("portee", 0.9)):
					helper = helper_near(where[i], p, _driver_peer(str(p.get("vehicule", ""))))
					var help: Dictionary = p.get("aide", {})
					_dig[i] = float(_dig.get(i, 0.0)) + dt * (float(help.get("facteur", 1.0)) if helper != 0 else 1.0)
					if float(_dig[i]) >= float(p.get("duree", 1.5)):
						mark_done(i)
			if helper != guide:
				guide = helper


## (Local) L'accéléré d'une phase finie (ticket #290) : le carrefour tel qu'il était pendant cette phase, avec ses
## `count` premiers emplacements faits (`count` < 0 : tous). Le vrai état revient avec `show_live`.
func show_replay(phase_id: String, count: int) -> void:
	var i := index_of(phase_id)
	if i < 0:
		return
	var n := spots(i).size()
	view = {"phase": i, "faits": range(clampi(count if count >= 0 else n, 0, n))}


## (Local) L'inauguration (ticket #291) : le rond-point fini, le ruban encore tendu (la scène le coupe).
func show_ribbon() -> void:
	view = {"phase": phases.size(), "faits": [], "fontaine": fountain, "ruban": true}


func show_live() -> void:
	view = {}


## Le joueur à pied qui guide l'engin sur cet emplacement (à moins de « aide.rayon » m ; 0 : personne).
func helper_near(spot: Vector2, p: Dictionary, driver: int) -> int:
	var help: Dictionary = p.get("aide", {})
	if help.is_empty():
		return 0
	for pl in get_tree().get_nodes_in_group("player"):
		var who := pl as Player
		if who.peer_id != driver and Vector2(who.global_position.x, who.global_position.z).distance_to(spot) \
				<= float(help.get("rayon", 1.6)):
			return who.peer_id
	return 0


func _driver_peer(vehicle: String) -> int:
	var v := Vehicles.current()
	return int(v.state[vehicle]["conducteur"]) if v != null and v.state.has(vehicle) else 0


## Le prénom d'un joueur (son étiquette), « Quelqu'un » sinon.
func player_name(peer: int) -> String:
	for pl in get_tree().get_nodes_in_group("player"):
		if (pl as Player).peer_id == peer:
			var tag := pl.get_node_or_null("Etiquette") as Label3D
			if tag != null and tag.text != "":
				return tag.text
	return "Quelqu'un"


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
	if view.is_empty():
		build_visual(_visual, phase, done, fountain, finished() and not inaugurated)
	else:
		build_visual(_visual, int(view["phase"]), view["faits"], bool(view.get("fontaine", false)),
			bool(view.get("ruban", false)))
	for sign in get_tree().get_nodes_in_group("panneaux_stop"):  # le rond-point fini remplace les STOP
		if sign is StaticBody3D:
			(sign as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED if finished() else Node.PROCESS_MODE_INHERIT
		else:
			(sign as Node3D).visible = not finished()


## Dessine l'état du chantier sous `root` (aussi pour le contrôle du décor), phase par phase : les cônes qui
## attendent, les marques orange, la terre retournée, les bordures, l'enrobé et l'îlot, les jardinières, la fontaine.
func build_visual(root: Node3D, at_phase: int, done_list: Array, with_fountain := false, with_ribbon := false) -> void:
	var c3 := Vector3(center.x, 0, center.y)
	if at_phase < 0:
		for i in WAITING_CONES:
			var a := TAU * i / WAITING_CONES
			_cone(root, "ConeAttente%d" % i, c3 + Vector3(cos(a), 0, sin(a)) * WAITING_RADIUS)
		return
	var ib := index_of("baliser")
	var ic := index_of("creuser")
	var ik := index_of("bordures")
	var ie := index_of("enrobe")
	var ix := index_of("centre")
	if at_phase == ib:
		_marks(root, spots(ib), done_list, 0.34)
	if at_phase >= ic and at_phase <= ie:  # la terre retournée (jusqu'à l'enrobé)
		var zones := spots(ic)
		for i in zones.size():
			var z := Vector3(zones[i].x, 0, zones[i].y)
			if at_phase > ic or done_list.has(i):
				var e := Shapes.cylinder(root, 0.75, 0.75, 0.02, z + Vector3(0, ROAD_TOP + 0.01, 0), Palette.TRUNK, 16)
				e.name = "Terre%d" % i
				DecorCheck.anchor(e)
				if at_phase == ic:  # un petit tas, le temps de creuser
					var heap := _kit(root, "tas_terre", z + Vector3(0.35, ROAD_TOP + 0.02, 0.1))
					heap.name = "Tas%d" % i
					for mi in heap.find_children("*", "MeshInstance3D", true, false):
						DecorCheck.embed(mi, "", 0.05)  # le tas s'enfonce dans la terre retournée
			else:  # la zone à creuser : un rond orange peint
				var m := Shapes.cylinder(root, 0.75, 0.75, 0.01, z + Vector3(0, ROAD_TOP + 0.005, 0), Palette.ORANGE.lightened(0.35), 16)
				m.name = "Zone%d" % i
				DecorCheck.anchor(m)
	if at_phase == ik:  # les bordures posées une à une, les emplacements qui restent
		var slots := spots(ik)
		_marks(root, slots, done_list, 0.3, ROAD_TOP + 0.02)
		for i in done_list:
			_kerb(root, "Bordure%d" % i, slots[i], ROAD_TOP + 0.02)
	if at_phase == ie:  # l'enrobé coulé au rouleau, morceau par morceau ; les bordures, toutes scellées
		_kerb_ring(root, ROAD_TOP + 0.02)
		var slots := spots(ie)
		for i in done_list:
			var patch := Shapes.cylinder(root, 0.45, 0.45, 0.02, Vector3(slots[i].x, ROAD_TOP + 0.03, slots[i].y), ASPHALT, 14)
			patch.name = "Enrobe%d" % i
			DecorCheck.anchor(patch)
	if at_phase > ie:  # le rond-point : l'anneau d'enrobé, l'îlot fleuri et ses bordures
		var ring := Shapes.cylinder(root, RING_RADIUS, RING_RADIUS, 0.02, c3 + Vector3(0, ROAD_TOP + 0.01, 0), ASPHALT, 32)
		ring.name = "Anneau"
		DecorCheck.anchor(ring)
		var top := ROAD_TOP + 0.02
		_kerb_ring(root, top)
		var island := Shapes.cylinder(root, ISLAND_RADIUS, ISLAND_RADIUS, 0.12, c3 + Vector3(0, top + 0.06, 0), Palette.GROUND, 24)
		island.name = "Ilot"
		var slots := spots(ix)
		for i in slots.size():
			if at_phase > ix or done_list.has(i):
				_planter(root, "Jardiniere%d" % i, Vector3(slots[i].x, top + 0.12, slots[i].y))
		if at_phase > ix:
			if with_fountain:
				_fountain(root, c3 + Vector3(0, top + 0.12, 0))
			else:
				_planter(root, "Massif", c3 + Vector3(0, top + 0.12, 0))
		if with_ribbon:
			_ribbon(root, c3 + Vector3(0, 0, RIBBON_Z))


## Le ruban de l'inauguration : deux potelets et un ruban tricolore tendu entre eux, avec un nœud au milieu.
func _ribbon(root: Node3D, at: Vector3) -> void:
	var r := Node3D.new()
	r.name = "Ruban"
	r.position = at + Vector3(0, ROAD_TOP, 0)
	root.add_child(r)
	DecorCheck.weld(r)
	_kit(r, "ruban", Vector3.ZERO)


## Hôte : un joueur traverse le ruban : il le coupe.
func _check_ribbon() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		var pos := (p as Node3D).global_position
		if absf(pos.z - (center.y + RIBBON_Z)) < 0.35 and absf(pos.x - center.x) < RIBBON_HALF:
			cut_ribbon((p as Player).peer_id)
			return


## Hôte : le ruban est coupé par ce joueur : son discours, la fête, le bilan du chapitre.
func cut_ribbon(peer: int) -> void:
	if inaugurated or not finished():
		return
	inaugurated = true
	Log.info("chantier", "Inauguration : le ruban est coupé par le joueur %d" % peer)
	var stats := Stats.current()
	if stats != null:
		stats.add(peer, "rubans_coupes")
	var cs := Cutscenes.current() if staged else null
	if cs != null:  # la foule, le discours, le ruban, la première voiture (ticket #291), puis le bilan
		cs.start("inauguration", inauguration_params())
		_report_waits = true
	else:
		var props := Props.current()
		var player := props._player(peer) if props != null else null
		if player != null:
			Dialogue.say_line(player, "discours_inauguration", "discours", {}, Dialogue.SCENE, "discours")
	if QuestEngine.current() != null:
		QuestEngine.current().notify("ruban_coupe", peer)
	if not _report_waits:
		_show_report()


func _show_report() -> void:
	_report_waits = false
	report = chapter_report()
	_report_left = report_time


## Ce dont la scène d'inauguration a besoin : l'avis de chaque habitant, les rôles présents dans la partie.
func inauguration_params() -> Dictionary:
	var opinions := {}
	var rel := Relations.current()
	for h: Dictionary in Residents.all():
		opinions[str(h["id"])] = rel.stance(str(h["id"])) if rel != null else "neutre"
	var roles := ["maire"]
	var roster := Roster.current()
	if roster != null and not roster.members.is_empty():
		roles = []
		for k: String in roster.members:
			for r: Variant in (roster.members[k] as Dictionary).get("roles", [roster.members[k].get("role", "")]):
				if str(r) != "" and not roles.has(str(r)):
					roles.append(str(r))
	return {"avis": opinions, "roles": roles}


## Le bilan du chapitre (ticket #292) : le rapport d'observations définitives, en JSON (ChapterSummary), affiché
## chez tout le monde par ReportView.
func chapter_report() -> String:
	return JSON.stringify(ChapterSummary.build(game_summary()))


## Ce que le bilan retient de la partie : popularité, budget, fontaine, joueurs (prénom, rôles) et leurs compteurs.
func game_summary() -> Dictionary:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState if is_inside_tree() else null
	var people: Array = []
	var roster := Roster.current()
	var stats := Stats.current()
	if roster != null:
		for k: String in roster.members:
			var m: Dictionary = roster.members[k]
			people.append({"id": k, "prenom": str(m.get("prenom", "?")), "roles": m.get("roles", [m.get("role", "")])})
	elif stats != null:
		for k: String in stats.table:
			people.append({"id": k, "prenom": "Joueur %s" % k, "roles": []})
	return {"popularite": state.popularity if state != null else 50.0, "budget": state.budget if state != null else 0,
		"fontaine": fountain, "joueurs": people, "compteurs": stats.table.duplicate(true) if stats != null else {}}


func _cone(root: Node3D, n: String, at: Vector3) -> void:
	var cone := Node3D.new()
	cone.name = n
	cone.position = at + Vector3(0, ROAD_TOP, 0)
	root.add_child(cone)
	DecorCheck.weld(cone)
	_kit(cone, "cone", Vector3.ZERO)


## Les marques orange peintes sur les emplacements pas encore faits.
func _marks(root: Node3D, where: Array, done_list: Array, s: float, y := ROAD_TOP) -> void:
	for i in where.size():
		if not done_list.has(i):
			var m := _box(root, Vector3(s, 0.01, s), Vector3(where[i].x, y + 0.005, where[i].y), Palette.ORANGE)
			m.name = "Marque%d" % i
			DecorCheck.anchor(m)


## Une bordure de béton, couchée le long du cercle de l'îlot.
func _kerb(root: Node3D, n: String, at: Vector2, y: float) -> void:
	var k := _kit(root, "bordure", Vector3(at.x, y, at.y))
	k.name = n
	k.remove_meta(DecorCheck.META_WELDED)  # (dans l'anneau, les bordures scellées forment un seul objet)
	k.rotation.y = -atan2(at.y - center.y, at.x - center.x) + PI / 2.0


## Toutes les bordures, scellées autour de l'îlot : un seul objet.
func _kerb_ring(root: Node3D, y: float) -> void:
	var ring := Node3D.new()
	ring.name = "Bordures"
	root.add_child(ring)
	DecorCheck.weld(ring)
	for i in KERB_RING:
		var a := TAU * i / KERB_RING
		_kerb(ring, "Bordure%d" % i, center + Vector2(cos(a), sin(a)) * (ISLAND_RADIUS + KERB.z / 2.0), y)


## Une jardinière : un bac de terre cuite, du feuillage, trois fleurs ; un seul objet posé sur l'îlot.
func _planter(root: Node3D, n: String, at: Vector3) -> void:
	var p := Node3D.new()
	p.name = n
	p.position = at
	root.add_child(p)
	DecorCheck.weld(p)
	_kit(p, "massif" if n == "Massif" else "jardiniere_ilot", Vector3.ZERO)


## La fontaine de Monique : un bassin, l'eau, une colonne et une vasque.
func _fountain(root: Node3D, at: Vector3) -> void:
	var f := Node3D.new()
	f.name = "Fontaine"
	f.position = at
	root.add_child(f)
	DecorCheck.weld(f)
	_kit(f, "fontaine", Vector3.ZERO)


## Un modèle du kit Blender (tools/kit/chantier.py), posé sur la route ou l'îlot : ses pièces y tiennent.
static func _kit(parent: Node3D, model: String, pos: Vector3) -> Node3D:
	var m := Models.instance(model)
	m.position = pos
	parent.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		DecorCheck.anchor(mi)
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	parent.add_child(m)
	return m


## Pour la sauvegarde : le chantier où il en est (le rond-point fini reste dans le monde).
func snapshot() -> Dictionary:
	return {"phase": phase, "fontaine": fountain, "inaugure": inaugurated}


func restore(d: Dictionary) -> void:
	if d.is_empty():
		return
	phase = int(d.get("phase", -1))
	fountain = bool(d.get("fontaine", false))
	inaugurated = bool(d.get("inaugure", false))
	done = []


func bug_state() -> Dictionary:
	return {"phase": phase, "faits": done, "fontaine": fountain, "inaugure": inaugurated}
