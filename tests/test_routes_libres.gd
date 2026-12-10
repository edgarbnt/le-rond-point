extends RefCounted
## Les routes libres (ticket #400) : rien de solide sur le passage des voitures et du tracteur. L'auteur, build 0.4.0 :
## « des voitures passent à travers le réverbère et le vélo, sur la route à droite de la mairie ». La route avait été
## élargie (#233) sous des lampadaires posés pour l'ancienne largeur. Ce test fait rouler chaque voie (la file, la
## déviation, l'anneau, le tracteur) et vérifie qu'aucune carrosserie ne recouvre un solide du village.

const VillageScript := preload("res://scripts/world/village.gd")
const CarScript := preload("res://scripts/world/crossroads_traffic.gd")
const CountScript := preload("res://scripts/world/traffic_count.gd")

const MIN_HEIGHT := 0.3  ## (m) un solide plus bas (une bordure, un trottoir) ne gêne pas une carrosserie
const MARGIN := 0.05  ## (m) un frôlement n'est pas une traversée

var tree: SceneTree


## Les coins à plat d'un rectangle tourné : centre, demi-tailles (x, z), cap (rotation autour de y).
static func _corners(c: Vector2, half: Vector2, yaw: float) -> PackedVector2Array:
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var out := PackedVector2Array()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(c + ax * half.x * s.x + az * half.y * s.y)
	return out


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polygons(a, b).is_empty()


## Les solides du village assez hauts pour arrêter une voiture : [{nom, coins}].
static func _solids(root: Node) -> Array:
	var out := []
	for n in root.find_children("*", "StaticBody3D", true, false):
		var body := n as StaticBody3D
		for c in body.get_children():
			var col := c as CollisionShape3D
			if col == null or not (col.shape is BoxShape3D):
				continue
			var size: Vector3 = (col.shape as BoxShape3D).size
			var t := col.global_transform
			if t.origin.y + size.y / 2.0 < MIN_HEIGHT:
				continue
			var yaw := t.basis.get_euler().y
			var what := "%s/%s" % [body.get_parent().name, body.name]
			for k in body.get_parent().get_children():  # (un solide nu : le modèle posé à côté le nomme)
				if k is Node3D and not (k is StaticBody3D) and (k as Node3D).position.distance_to(Vector3(t.origin.x, 0, t.origin.z)) < 0.8:
					what = str(k.name)
			if Vector2(t.origin.x, t.origin.z).length() > VillageScript.WORLD_RADIUS - 1.0:
				continue  # (le bord du monde : les voitures naissent au-delà, hors de vue)
			out.append({"nom": what, "en": Vector2(t.origin.x, t.origin.z), "stop": body.is_in_group("panneaux_stop"),
				"coins": _corners(Vector2(t.origin.x, t.origin.z), Vector2(size.x, size.z) / 2.0, yaw)})
	return out


## Ce que chaque voie traverse : [« voie : solide (x ; z) »], une fois par solide.
static func _hits(solids: Array) -> Array[String]:
	var found := {}
	var lanes := {"file": func(t: float) -> Array: return CarScript.poses(t, 8.0, "file"),
		"déviation": func(t: float) -> Array: return CarScript.poses(t, 8.0, "deviation"),
		"anneau": func(t: float) -> Array: return CarScript.poses(t, 8.0, "fluide")}
	var car_half := CarScript.CAR_HALF - Vector2(MARGIN, MARGIN)
	for lane: String in lanes:
		var t := 0.0
		while t < 60.0:
			for p: Dictionary in (lanes[lane] as Callable).call(t):
				var pos: Vector3 = p["pos"]
				var body := _corners(Vector2(pos.x, pos.z), car_half, float(p.get("yaw", 0.0)))
				for s: Dictionary in solids:
					if lane == "anneau" and bool(s["stop"]):
						continue  # (le rond-point fini a remplacé les STOP : Chantier, ticket #176)
					if _overlap(body, s["coins"]):
						found["%s : %s (%.1f ; %.1f)" % [lane, s["nom"], s["en"].x, s["en"].y]] = true
			t += 0.2
	var tractor_half := Vector2(CountScript.TRACTOR_HALF.x, CountScript.TRACTOR_HALF.y) - Vector2(MARGIN, MARGIN)
	var t2 := 0.0
	while t2 < CountScript.CROSSING:
		var at := CountScript.tractor_at(t2)
		var body := _corners(Vector2(float(at["x"]), CountScript.ROAD_Z), tractor_half, 0.0)
		for s: Dictionary in solids:
			if _overlap(body, s["coins"]):
				found["tracteur : %s (%.1f ; %.1f)" % [s["nom"], s["en"].x, s["en"].y]] = true
		t2 += 0.1
	var out: Array[String] = []
	out.assign(found.keys())
	return out


## Le contrôle lui-même : un lampadaire posé au milieu de la VC 3 est trouvé.
func test_un_lampadaire_sur_la_route_est_trouve() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	var body := StaticBody3D.new()
	body.name = "Lampadaire"
	root.add_child(body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.15, 3.0, 0.15)
	col.shape = box
	body.add_child(col)
	body.global_position = Vector3(CarScript.LANE_X, 1.5, -8.0)
	var hits := _hits(_solids(root))
	root.free()
	return "" if not hits.is_empty() else "un lampadaire au milieu de la voie n'a pas été trouvé"


## Le village : aucune voie ne traverse un solide.
func test_aucune_voiture_ne_traverse_le_decor() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	var hits := _hits(_solids(v))
	v.free()
	if hits.is_empty():
		return ""
	hits.sort()
	return "%d traversée(s) :\n    %s" % [hits.size(), "\n    ".join(hits.slice(0, 15))]
