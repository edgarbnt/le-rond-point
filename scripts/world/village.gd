class_name Village
extends Node3D
## Construit Bourg-les-Dossiers par le code (repris du prototype web
## prototypes/web/rond-point-proto.html). Tout est cubique, peint, et
## les obstacles ont leur collision.

const WALL_H := 2.4
const HOUSE_H := 4.0  ## murs des maisons : un étage, comme les maisons de ville du Nord (ticket #318)
const LAMP_H := 2.4
const CHURCH_STEP := 0.7  ## le parvis de l'église, devant sa porte (tools/kit/batiments.py : eglise_murs)
const SHOP_STEP := 0.4  ## la marche devant la boulangerie et le café (idem)
const ROAD_W := 3.6  ## largeur des routes (1,8 avant le ticket #116, 2,8 avant le #233 : une voiture par voie)
const ROAD_Z := 3.0  ## axe de la RD 12
const ROAD_X := 7.0  ## axe de la VC 3
const LAMP_NEAR_Z := ROAD_Z - ROAD_W / 2.0 - 0.45  ## les lampadaires de la RD 12, côté place…
const LAMP_FAR_Z := ROAD_Z + ROAD_W / 2.0 + 0.45  ## … et côté maisons
const TREE_SCALE := 1.35
const TREE_MODEL := 0.78  ## les arbres du kit (2,9 m) à la taille des anciens
const HOUSE_SCALE := 1.35  ## emprise des maisons (largeur, profondeur)
const VAN_SCALE := 1.6
const MAIRIE_MIN := Vector3(-3.5, 0, -9.0)
const MAIRIE_MAX := Vector3(3.5, 0, -4.0)
const WORLD_RADIUS := 26.0  ## (16,3 avant le ticket #130 : le village s'est agrandi)
const GROUND_RADIUS := 26.8

var cutaway: Node3D  ## murs de la mairie, abaissés quand on entre
var roof: Node3D
var facade: Node3D
var room_labels: Array[Label3D] = []
var _inside_local := false
const ROOM_LABEL_REACH := 2.5  ## (mètres) un nom de pièce se lit à cette distance
var house_mailboxes: Array[Vector3] = []  ## dessus des boîtes aux lettres des maisons (tracts, ticket #78)
var mailbox_models: Array[Node3D] = []  ## les boîtes aux lettres elles-mêmes (elles sautent quand on y glisse un tract)
var notice_boards: Array[Vector3] = []  ## pied des panneaux d'affichage devant la mairie
var computer: Node3D  ## l'écran de l'ordinateur de la mairie (la plateforme en ligne « parle » par là)
var closed_sign: Node3D  ## le chevalet « FERMÉ » du guichet (ticket #199)
var npcs := {}  ## rôle -> PersonModel (secretaire, maire, entrepreneur, conseil_0..3)
var all_npcs: Array[PersonModel] = []  ## tous les PNJ, dans l'ordre de création (le même sur tous les ordinateurs)
var _rng := RandomNumberGenerator.new()
var _tween: Tween
var _roof_y := 0.0  ## la hauteur de repos du toit de la mairie
var grand_place: GrandPlace  ## fanions, pigeons, vélo, affiches de la place (ticket #317)


func _init() -> void:
	name = "Village"  # même chemin sur tous les ordinateurs (messages réseau des PNJ renversés)


func _ready() -> void:
	add_to_group("village")
	_rng.seed = 5
	cutaway = _group("Murs de la mairie")
	roof = _group("Toit de la mairie")
	_roof_y = roof.position.y
	facade = _group("Façade de la mairie")
	_build_ground()
	_build_roads()
	_build_mairie()
	_build_interior()
	_build_place()
	_build_nature()
	_build_houses()
	_build_crossroads()
	_build_cabane()
	_build_new_places()
	for n: Node3D in [roof, facade]:  # le toit et la façade de la mairie s'effacent s'ils cachent le joueur (ticket #274)
		n.add_to_group(CameraRig.GROUP_OCCLUDER)
	for b: Node3D in buildings.values():  # église, boulangerie, café : pareil
		b.add_to_group(CameraRig.GROUP_OCCLUDER)
	var grass := Grass.new()  # l'herbe au vent, là où rien ne couvre le sol (ticket #251)
	add_child(grass)
	grass.grow(self, [Rect2(MAIRIE_MIN.x - 0.3, MAIRIE_MIN.z - 0.3, MAIRIE_MAX.x - MAIRIE_MIN.x + 0.6, MAIRIE_MAX.z - MAIRIE_MIN.z + 0.6)])


# ---------------------------------------------------------------- outils

func _group(label: String) -> Node3D:
	var n := Node3D.new()
	n.name = label
	add_child(n)
	return n


## Un bloc peint. Visuel B (ticket #153) : arêtes biseautées, sauf pour ce qui est très fin (marquages, plaques).
func box(size: Vector3, pos: Vector3, color: Color, solid := false, parent: Node3D = null, rot_y := 0.0) -> MeshInstance3D:
	var thin := minf(size.x, minf(size.y, size.z))
	var mesh: Mesh
	if thin >= 0.08:
		mesh = Shapes.chamfer_box(size, clampf(thin * 0.18, 0.02, 0.08))
	else:
		var bm := BoxMesh.new()
		bm.size = size
		mesh = bm
	var mi := _mesh(mesh, pos, color, parent, rot_y)
	if solid:
		_solid(size, pos, rot_y)
	return mi


func prism(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	return _mesh(mesh, pos + Vector3(0, size.y / 2.0, 0), color, parent)


func cylinder(top: float, bottom: float, height: float, segments: int, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return _mesh(mesh, pos, color, parent)


func _mesh(mesh: Mesh, pos: Vector3, color: Color, parent: Node3D, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Painted.material(color)
	mi.position = pos
	mi.rotation.y = rot_y
	(parent if parent != null else self).add_child(mi)
	return mi


func _solid(size: Vector3, pos: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body


## Le rôle d'un PNJ (« calculo », « maire »…), ou "" pour un habitant sans rôle.
func role_of(index: int) -> String:
	if index < 0 or index >= all_npcs.size():
		return ""
	for role: String in npcs:
		if npcs[role] == all_npcs[index]:
			return role
	return ""


## Un joueur qui court a renversé le PNJ n° `index` (ticket #30) : il tombe chez tout le monde, panique, puis râle.
## Relevé, il s'époussette et le dit (les bêtises en chaîne, ticket #299, data/betises.json). `by` : qui l'a renversé,
## quand ce n'est pas celui qui envoie (une chaise lancée : l'hôte l'envoie pour son passager).
@rpc("any_peer", "call_local", "reliable")
func npc_bumped(index: int, direction: Vector3, by := 0) -> void:
	if index < 0 or index >= all_npcs.size():
		return
	var npc := all_npcs[index]
	if npc.is_tumbling():
		return
	if multiplayer.is_server() and Relations.current() != null:  # il s'en souviendra (ticket #124)
		var runner := by if by != 0 else multiplayer.get_remote_sender_id()
		Relations.current().record_npc(runner if runner != 0 else multiplayer.get_unique_id(), index, "bouscule")
	npc.tumble(direction, Bump.DOWN_TIME, true)
	npc.after_tumble = str(Mischief.value("habitant_bouscule", "geste", ""))
	if multiplayer.is_server() and Mischief.current() != null:
		Mischief.current().npc_bumped(index)
	Feel.burst("poussiere", npc.global_position + Vector3.UP * 0.1)  # le choc (ticket #252)
	Audio.play("bousculer", npc.global_position)
	Feel.burst("etincelles", npc.global_position + Vector3.UP * 0.9)
	npc.face_react("bouscule")  # étonné, puis fâché, puis l'humeur du moment (data/visages.json, ticket #297)


# ---------------------------------------------------------------- les visages qui réagissent (ticket #297)

const MOOD_EVERY := 1.0  ## (s) l'humeur des habitants envers le joueur local est relue à ce rythme
var _mood_clock := 0.0
var _watching_throws := false


## Le visage d'un habitant réagit, chez tout le monde (l'hôte l'envoie).
@rpc("authority", "call_local", "reliable")
func npc_face(index: int, event_name: String) -> void:
	if index >= 0 and index < all_npcs.size():
		all_npcs[index].face_react(event_name)


## Hôte : quelque chose arrive à cet habitant (un événement des relations, data/visages.json).
func face_event(resident: String, event_name: String) -> void:
	if not multiplayer.is_server() or FaceReactions.sequence(event_name).is_empty():
		return
	for i in all_npcs.size():
		if str(all_npcs[i].get_meta("habitant", "")) == resident:
			npc_face.rpc(i, event_name)


## Hôte : un dossier lancé fâche les habitants qui voient la scène.
func _on_thrown(peer: int, id: String) -> void:
	var props := Props.current()
	var p := props.find(id) if props != null else null
	var thrower := props._player(peer) if props != null else null
	if p == null or not p.is_document() or thrower == null:
		return
	for i in all_npcs.size():
		if all_npcs[i].global_position.distance_to(thrower.global_position) < Relations.WITNESS_REACH:
			npc_face.rpc(i, "dossier_jete")


## L'humeur de chaque habitant envers le joueur local se lit sur son visage au repos (un habitant fâché reste méfiant).
func _update_moods(delta: float) -> void:
	_mood_clock += delta
	if _mood_clock < MOOD_EVERY:
		return
	_mood_clock = 0.0
	if multiplayer.is_server() and not _watching_throws and Props.current() != null:
		Props.current().thrown.connect(_on_thrown)
		_watching_throws = true
	var rel := Relations.current()
	if rel == null:
		return
	var place := rel.place_of(multiplayer.get_unique_id())
	for npc in all_npcs:
		var id := str(npc.get_meta("habitant", ""))
		if id == "":
			continue
		var mood := Relations.mood(int(rel.get_relation(id, place).get("s", rel.start["sympathie"])))
		npc.reactions.mood_face = FaceReactions.mood_for(mood, npc.reactions.rest)


var surfaces: Array[AABB] = []  ## les surfaces de pose (prop_floor), pour poser les objets de départ


## Surface sur laquelle se posent les objets (calque des objets seulement) : les joueurs ne la sentent pas,
## les chemises ne s'enfoncent pas dans un plancher ou une route qui dépassent un peu du sol. Gardée dans `surfaces`
## (son dessus) : les objets de départ se posent dessus (Props.spawn_all, ticket #312).
func prop_floor(size: Vector3, pos: Vector3) -> void:
	surfaces.append(AABB(pos - size / 2.0, size))
	var body := StaticBody3D.new()
	body.name = "SolDesObjets"
	body.collision_layer = Prop.LAYER_PROPS
	body.collision_mask = 0
	# même dessus que la surface visible, mais une dalle épaisse : un objet qui retombe vite ne la traverse pas
	var top := pos.y + size.y / 2.0
	var depth := top + 0.5
	body.position = Vector3(pos.x, top - depth / 2.0, pos.z)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, depth, size.z)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)


## Le dessus de la plus haute surface de pose en (x, z) (0 : le sol), sous `below` : on cherche la table sous
## l'objet, pas l'étagère au-dessus.
func surface_top(x: float, z: float, below := INF) -> float:
	var best := 0.0
	for a: AABB in surfaces:
		var top := a.end.y
		if x >= a.position.x and x <= a.end.x and z >= a.position.z and z <= a.end.z and top < below:
			best = maxf(best, top)
	return best


## Un meuble à plateau (table, bureau, comptoir, meuble bas) : sa collision, son modèle du kit et sa surface de pose,
## tous au dessus `top`, une cote de Proportions (ticket #312). `footprint` : l'emprise (x, z) du corps ; `plateau` :
## celle du plateau, s'il déborde. Rangé dans le groupe GROUP_FURNITURE (meta « plateau »), que les tests vérifient.
const GROUP_FURNITURE := "meubles"


func _desk(model: String, at: Vector3, footprint: Vector2, top: float, plateau := Vector2.ZERO) -> Node3D:
	var surface := plateau if plateau != Vector2.ZERO else footprint
	_solid(Vector3(footprint.x, top, footprint.y), at + Vector3(0, top / 2.0, 0))
	var m := _furniture(model, at)
	prop_floor(Vector3(surface.x, 0.02, surface.y), at + Vector3(0, top - 0.01, 0))
	_mark_furniture(m, top)
	return m


func _mark_furniture(n: Node3D, top: float, kind := "plateau") -> void:
	n.set_meta(kind, top)
	n.add_to_group(GROUP_FURNITURE)
	if kind == "plateau" and n is MeshInstance3D:  # une boîte (comptoir, autel…) : son dessus compte comme surface de pose
		var a: AABB = n.global_transform * (n as MeshInstance3D).get_aabb()
		surfaces.append(AABB(Vector3(a.position.x, top - 0.02, a.position.z), Vector3(a.size.x, 0.02, a.size.z)))


## Texte posé dans le décor. Par défaut en Barlow Condensed (enseignes, panneaux).
func label(text: String, pos: Vector3, size := 48, color := Color("2a2118"), parent: Node3D = null, font: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font if font != null else Fonts.heading()
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	(parent if parent != null else self).add_child(l)
	return l


func npc(role: String, pos: Vector3, rot_y: float, body: Color, hair := Color("5a3f2c"), extra := {}) -> PersonModel:
	var p := PersonModel.new()
	if extra.has("role"):
		p.apply_role(extra["role"])
	if PersonRig.exists(role):  # (le maire du village, quand personne ne le joue : son apparence de la fabrique)
		p.look = role
	p.body_color = body
	p.hair_color = hair
	p.hair_style = extra.get("hair_style", p.hair_style)
	p.expression = extra.get("expression", p.expression)
	p.sash = extra.get("sash", false)
	p.helmet = extra.get("helmet", false)
	p.vest = extra.get("vest", false)
	p.glasses = extra.get("glasses", false)
	if extra.has("pants"):
		p.pants_color = extra["pants"]
	p.position = pos
	p.rotation.y = rot_y
	add_child(p)
	all_npcs.append(p)
	var obstacle: Node3D
	if not extra.get("marche", false):  # un habitant qui se déplace (ticket #129) n'a pas d'obstacle fixe
		obstacle = _solid(Vector3(0.45, PersonModel.HEIGHT, 0.45), pos + Vector3(0, PersonModel.HEIGHT / 2.0, 0))
		obstacle.add_to_group("obstacle_pnj")
		p.set_meta("obstacle", obstacle)  # (il le suit quand il s'écarte ou va ramasser un dossier, ticket #299)
	else:
		obstacle = _walker_body(p)
	obstacle.set_meta("pnj", all_npcs.size() - 1)  # qui on pousse, qui la chaise renverse (ticket #299)
	if role != "":
		npcs[role] = p
	return p


## Un habitant qui marche a un corps qui le suit : on le bouscule, on ne le traverse plus (le joueur entrait dans
## M. Calculo et ne pouvait plus lui donner le projet, film du joueur virtuel du 03/12). La grille des chemins
## (NavGrid, recalculée toutes les 10 s) le compte là où il se tient ; le plan du carnet, non.
func _walker_body(p: PersonModel) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "Corps"
	body.sync_to_physics = false  # (il suit son habitant, déplacé par les horaires)
	body.add_to_group("obstacle_pnj")
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = PersonModel.HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = PersonModel.HEIGHT / 2.0
	body.add_child(col)
	p.add_child(body)
	return body



# ---------------------------------------------------------------- sol et routes

func _build_ground() -> void:
	cylinder(GROUND_RADIUS, GROUND_RADIUS + 0.3, 0.6, 56, Vector3(0, -0.3, 0), Palette.GROUND).add_to_group(Ambiance.GROUP_GROUND)
	cylinder(GROUND_RADIUS + 0.6, GROUND_RADIUS + 0.6, 0.25, 56, Vector3(0.1, -0.62, -0.1), Palette.GROUND_EDGE)
	var country := Countryside.new()  # les champs jusqu'à l'horizon (ticket #318)
	country.village_radius = GROUND_RADIUS
	country.road_z = ROAD_Z
	country.road_x = ROAD_X
	country.road_w = ROAD_W
	add_child(country)
	_solid(Vector3(64, 1, 64), Vector3(0, -0.5, 0))
	for i in 56:  # bord du monde invisible
		var a := TAU * i / 56.0
		_solid(Vector3(3.4, 3, 0.4), Vector3(sin(a), 0, cos(a)) * WORLD_RADIUS + Vector3(0, 1.5, 0), a)


func _build_roads() -> void:
	var road_len := 2.0 * GROUND_RADIUS
	for r: MeshInstance3D in [box(Vector3(road_len, 0.05, ROAD_W), Vector3(0, 0.025, ROAD_Z), Palette.ROAD),
			box(Vector3(ROAD_W, 0.05, road_len), Vector3(ROAD_X, Proportions.ROAD_CROSS_TOP - 0.025, 0), Palette.ROAD)]:
		# (au croisement, la route nord-sud passe 4 mm sous la RD 12 : deux enrobés au même niveau scintillaient, #387)
		r.material_override = Matters.material("enrobe", Countryside.ASPHALT, true)  # l'enrobé, comme dans les champs (#318)
	prop_floor(Vector3(road_len, 0.05, ROAD_W), Vector3(0, 0.025, ROAD_Z))
	prop_floor(Vector3(ROAD_W, 0.05, road_len), Vector3(ROAD_X, 0.025, 0))
	var t := -GROUND_RADIUS + 1.0
	while t < GROUND_RADIUS - 1.0:  # pointillés : on les interrompt au carrefour
		if absf(t - ROAD_X) > ROAD_W * 0.8:
			box(Vector3(0.9, 0.055, 0.1), Vector3(t, 0.03, ROAD_Z), Palette.ROAD_LINE)
		if absf(t - ROAD_Z) > ROAD_W * 0.8:
			box(Vector3(0.1, 0.055, 0.9), Vector3(ROAD_X, 0.03, t), Palette.ROAD_LINE)
		t += 1.8
	for dx: float in [-0.5, -0.17, 0.17, 0.5]:  # passage piéton devant la place
		box(Vector3(0.18, 0.056, ROAD_W - 0.4), Vector3(dx, 0.03, ROAD_Z), Palette.ROAD_LINE)
	GrandPlace.pave(box(Vector3(10, 0.04, 5.4), Vector3(0, 0.02, -1.6), Palette.STONE))  # la Grand-Place, pavée (#317)
	prop_floor(Vector3(10, 0.04, 5.4), Vector3(0, 0.02, -1.6))


# ---------------------------------------------------------------- mairie

func _wall(x0: float, z0: float, x1: float, z1: float, _color := Palette.WALL) -> void:
	var t := 0.16
	var size := Vector3(maxf(absf(x1 - x0), t), WALL_H, maxf(absf(z1 - z0), t))
	var pos := Vector3((x0 + x1) / 2.0, WALL_H / 2.0, (z0 + z1) / 2.0)
	_solid(size, pos)  # (le visuel : le kit Blender, mairie_murs, ticket #214)


func _build_mairie() -> void:
	var x0 := MAIRIE_MIN.x
	var x1 := MAIRIE_MAX.x
	var z0 := MAIRIE_MIN.z
	var z1 := MAIRIE_MAX.z
	# le plancher affleure le sol (son dessus à Proportions.FLOOR_TOP : 6 mm, assez pour ne pas scintiller avec l'herbe,
	# ticket #387) : les meubles et les personnages sont posés dessus (ticket #167)
	var floor_m := box(Vector3(7, 0.06, 5), Vector3(0, Proportions.FLOOR_TOP - 0.03, -6.5), Palette.FLOOR_WOOD)
	floor_m.name = "Plancher"
	DecorCheck.floor_of(DecorCheck.embed(floor_m, "Murs", 0.07))
	prop_floor(Vector3(7, 0.06, 5), Vector3(0, Proportions.FLOOR_TOP - 0.03, -6.5))
	DecorCheck.weld(cutaway)  # les murs de la mairie : un seul objet (ils se rejoignent aux angles)
	_wall(x0, z1, -Proportions.DOUBLE_DOOR_WIDTH / 2.0, z1)  # la porte à deux battants
	_wall(Proportions.DOUBLE_DOOR_WIDTH / 2.0, z1, x1, z1)
	_wall(x0, z0, x1, z0)
	_wall(x0, z0, x0, z1)
	_wall(x1, z0, x1, z1)
	_wall(-1.3, z0, -1.3, -6.3, Palette.WALL_INNER)
	_wall(1.3, z0, 1.3, -7.45, Palette.WALL_INNER)  # (s'arrête avant le meuble du courrier, ticket #167)
	# le kit Blender (ticket #214) : les murs (abaissés quand on entre), la façade et le toit (cachés)
	cutaway.add_child(Models.instance("mairie_murs"))
	var front := Models.instance("mairie_facade")
	for m in front.find_children("*", "MeshInstance3D", true, false):
		DecorCheck.embed(m, "Kit_mairie", 0.26)  # la façade est plaquée dans le mur (son fond y entre) et sous le toit
	front.position.z += 0.01  # (son fond ne doit pas affleurer la face intérieure du mur : scintillement)
	facade.add_child(front)
	var roof_kit := Models.instance("mairie_toit")
	for m in roof_kit.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("beffroi"):  # le beffroi (ticket #317) : planté dans le toit exprès, son pied sous les
			# ardoises ; hors du contrôle du décor (son enveloppe a des milliers de points : des minutes de calcul pour
			# une traversée voulue). Le test test_grand_place vérifie qu'il est là et qu'il domine la place.
			m.set_meta("decor_ignore", true)
		else:
			DecorCheck.embed(m, "_murs", 0.1)  # le toit repose sur les murs, un peu enfoncé
	roof.add_child(roof_kit)
	var gap := 0.004
	var plaque_z := (z1 + 0.08) + 0.06 + gap + 0.06 + gap + 0.015  # « M A I R I E », devant la plaque du modèle
	label("M A I R I E", Vector3(0, WALL_H - 0.1 + gap, plaque_z + 0.02), 34, Color("3b2a20"), facade)
	for px: float in [-1.6, 1.6]:  # les jardinières fleuries de l'entrée
		var planter := Models.instance("jardiniere_mairie")
		planter.name = "Jardiniere%d" % int(px > 0)
		planter.position = Vector3(px, 0.004, -3.55)
		add_child(planter)
		_solid(Vector3(0.8, 0.35, 0.35), Vector3(px, 0.18, -3.55))
	# zone intérieure : vue en coupe quand le joueur entre
	var area := Area3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.8, 2.0, 4.9)
	var col := CollisionShape3D.new()
	col.shape = shape
	area.add_child(col)
	area.position = Vector3(0, 1, -6.5)
	add_child(area)
	# seul le joueur de CET ordinateur déclenche la vue en coupe
	area.body_entered.connect(func(b: Node3D) -> void: if b is Player and (b as Player).is_local(): set_inside(true))
	area.body_exited.connect(func(b: Node3D) -> void: if b is Player and (b as Player).is_local(): set_inside(false))


func set_inside(inside: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(cutaway, "scale:y", 0.3 if inside else 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	# le toit se soulève pendant que les murs s'abaissent, au lieu de disparaître d'un coup (ticket #279)
	if inside:
		facade.visible = false
		_tween.tween_property(roof, "position:y", _roof_y + 3.0, 0.3).set_trans(Tween.TRANS_SINE)
		_tween.chain().tween_callback(func() -> void: roof.visible = false)
	else:
		roof.visible = true
		_tween.tween_property(roof, "position:y", _roof_y, 0.45).set_trans(Tween.TRANS_SINE)
		_tween.chain().tween_callback(func() -> void: facade.visible = true)
	_inside_local = inside
	for l in room_labels:
		l.visible = inside
		l.modulate.a = 0.0  # chaque nom de pièce apparaît quand on s'en approche (_process)
		l.outline_modulate.a = 0.0
	get_tree().call_group("camera_rig", "set_indoor", inside)


## Dans la mairie : le nom d'une pièce ne se lit que près d'elle (en fondu), pas tous à la fois (ticket #269 : le film
## du joueur virtuel montrait cinq étiquettes, les bulles et la liste des actions en même temps).
func _process(delta: float) -> void:
	_update_moods(delta)
	if not _inside_local:
		return
	var me: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			me = p
	if me == null:
		return
	for l in room_labels:
		var near := Vector2(l.global_position.x - me.global_position.x, l.global_position.z - me.global_position.z).length() < ROOM_LABEL_REACH
		var a := move_toward(l.modulate.a, 1.0 if near else 0.0, delta / UiMotion.ENTER_TIME)
		l.modulate.a = a
		l.outline_modulate.a = a


## Le chevalet « FERMÉ » posé sur le comptoir, hors des horaires du guichet (ticket #199) : la mairie reste ouverte,
## mais il n'y a personne au secrétariat. set_counter_closed() l'affiche.
func _closed_sign(gap: float) -> void:
	closed_sign = Node3D.new()
	closed_sign.name = "ChevaletFerme"
	closed_sign.position = Vector3(-0.05, Proportions.COUNTER_TOP + 2.0 * gap, -6.78)
	closed_sign.visible = false
	add_child(closed_sign)
	var board := box(Vector3(0.5, 0.26, 0.03), Vector3(0, 0.14, 0), Palette.WHITE, false, closed_sign)
	board.rotation.x = -0.18
	box(Vector3(0.5, 0.05, 0.03), Vector3(0, 0.255, -0.02), Palette.RED, false, closed_sign).rotation.x = -0.18
	var l := label("FERMÉ", Vector3(0, 0.12, 0.03), 56, Palette.RED, closed_sign)
	l.rotation.x = -0.18
	var l2 := label("Revenez demain, 8h30", Vector3(0, 0.05, 0.035), 16, Palette.INK, closed_sign, Fonts.text())
	l2.rotation.x = -0.18


func set_counter_closed(closed: bool) -> void:
	if closed_sign != null:
		closed_sign.visible = closed


func _build_interior() -> void:
	# secrétariat
	var gap := 0.004  # chaque meuble est posé, sans traverser son voisin (ticket #167)
	# le comptoir laisse un passage à gauche (77 cm) : on peut passer derrière, côté secrétaire (ticket #178)
	# le comptoir, son plateau, le tamponnier (kit Blender) ; les chemises (data/objets.json) se posent sur le plateau,
	# les tampons sur la plaque du tamponnier
	_desk("comptoir_mairie", Vector3(0.3, 0, -6.85), Vector2(1.5, 0.42), Proportions.COUNTER_TOP, Vector2(1.6, 0.5))
	prop_floor(Vector3(0.4, 0.06, 0.3), Vector3(0.62, Proportions.COUNTER_TOP + 0.03, -6.95))
	_closed_sign(gap)
	_build_mail_trays()
	# ordinateur (la plateforme en ligne), contre la façade : à -5,2, il ne laissait que 67 cm pour entrer dans la salle
	# du conseil (essai du chapitre, 04/12)
	_desk("bureau_ordinateur", Vector3(-0.97, 0, -4.7), Vector2(0.55, 0.85), Proportions.TABLE_TOP)  # un document posé ici est déposé en ligne (Mail)
	var screen_y := Proportions.TABLE_TOP + 0.17 + 0.02  # (au-dessus du clavier : sur son petit pied)  # l'écran posé sur le bureau, la dalle contre sa face avant
	box(Vector3(0.06, 0.34, 0.5), Vector3(-1.1, screen_y, -4.7), Color("2a2f3a"))
	computer = box(Vector3(0.03, 0.28, 0.44), Vector3(-1.07 + 0.015 + gap, screen_y, -4.7), Color("8fc4e8"))
	# salle du conseil
	_desk("table_conseil", Vector3(-2.4, 0, -7.25), Vector2(0.8, 1.8), Proportions.TABLE_TOP)  # on en fait le tour (ticket #178)
	# les conseillers assis autour de la table : data/habitants.json (Gérard, Monique, Nadia, un conseiller)
	_solid(Vector3(0.4, 0.9, 0.4), Vector3(-3.05, 0.45, -8.6))
	_furniture("marianne", Vector3(-3.05, 0, -8.6)).name = "Marianne"  # Marianne sur sa colonne
	# bureau du maire
	# on passe derrière (#178), par la droite : 90 cm entre le bureau et le mur (à 2,4, il n'en restait que 54 : le
	# joueur virtuel s'y faufilait puis restait enfermé derrière, la grille des chemins n'y voyant aucune sortie, 316 s
	# à « financer », ticket #372) ; à gauche, contre le meuble du courrier, pas de passage
	_desk("bureau_maire", Vector3(2.05, 0, -7.45), Vector2(0.95, 0.6), Proportions.TABLE_TOP)
	npc("maire", Vector3(2.05, 0, -8.15), 0.0, Color("2f3a5c"), Color("c9c2b8"), {"sash": true, "pants": Color("2f3a5c"), "hair_style": "sides"})
	_furniture("drapeau_bureau", Vector3(2.85, 0, -8.6)).name = "Drapeau du maire"  # sur sa hampe, loin du mur
	for info: Array in [["SECRÉTARIAT", Vector3(0, 1.9, -7.4)], ["SALLE DU CONSEIL", Vector3(-2.4, 1.9, -8.2)],
			["BUREAU DU MAIRE", Vector3(2.05, 1.9, -8.4)], ["ORDINATEUR", Vector3(-1.0, 1.5, -4.7)], ["COURRIER", Vector3(1.35, 1.35, -6.9)]]:
		var l := label(info[0], info[1], 30, Color.WHITE)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_size = 14
		l.outline_modulate = Color("2d55a5")
		l.visible = false
		room_labels.append(l)


## Un meuble du kit Blender (tools/kit/interieurs.py), posé au sol ; sa collision est déclarée à part (_solid).
func _furniture(model: String, at: Vector3) -> Node3D:
	var m := Models.instance(model)
	m.position = at
	add_child(m)
	return m


## La salle des fêtes, au bord de la RD 12 : un préau ouvert vers la route (murs bas, pas de toit : on voit dedans
## d'en haut), une grande table et un tableau d'affichage. (L'urne et les isoloirs de l'élection sont retirés.)
const HALL_TABLE := Vector3(3.0, 0, 6.1)  ## la grande table de la salle des fêtes


func _build_salle_des_fetes() -> void:
	var c := Vector3(3.0, 0, 6.6)
	var hall := Models.instance("salle_des_fetes")  # le préau (kit Blender, ticket #214)
	hall.position = c
	add_child(hall)
	hall.add_to_group(CameraRig.GROUP_OCCLUDER)  # il disparaît quand il cache le joueur (ticket #243)
	hall.set_meta("boite", AABB(c + Vector3(-2.3, 0, -1.6), Vector3(4.6, 2.9, 3.2)))
	prop_floor(Vector3(4.2, 0.04, 2.8), c + Vector3(0, 0.02, 0))
	for w: Array in [[Vector3(4.2, 1.1, 0.16), Vector3(0, 0.55, 1.4)], [Vector3(0.16, 1.1, 2.8), Vector3(-2.1, 0.55, 0)],
			[Vector3(0.16, 1.1, 2.8), Vector3(2.1, 0.55, 0)]]:
		_solid(w[0], c + w[1])
	for x: float in [-2.0, 2.0]:
		_solid(Vector3(0.18, 2.5, 0.18), c + Vector3(x, 1.25, -1.35))
	label("SALLE DES FÊTES", c + Vector3(0, 2.55, -1.4), 30, Palette.PAPER).rotation.y = PI  # lisible depuis la route
	var easel := Node3D.new()  # un tableau d'affichage, sur un chevalet (il s'efface aussi devant la caméra)
	easel.name = "Chevalet"
	add_child(easel)
	easel.add_to_group(CameraRig.GROUP_OCCLUDER)
	box(Vector3(1.3, 0.8, 0.04), Vector3(1.55, 1.05, 5.6), Palette.WHITE, false, easel)
	for x: float in [1.0, 2.1]:
		box(Vector3(0.05, 1.45, 0.05), Vector3(x, 0.72, 5.63), Palette.WOOD_DARK, false, easel)
	var hall_table := box(Vector3(1.6, Proportions.TABLE_TOP, 0.6), HALL_TABLE + Vector3(0, Proportions.TABLE_TOP / 2.0, 0), Palette.WOOD, true)  # la grande table
	prop_floor(Vector3(1.6, 0.02, 0.6), HALL_TABLE + Vector3(0, Proportions.TABLE_TOP - 0.01, 0))
	_mark_furniture(hall_table, Proportions.TABLE_TOP)


## Les panneaux d'affichage devant la mairie : on y colle des affiches (le projet, la fête…).
func _build_notice_boards() -> void:
	for x: float in [2.9, 4.1]:  # (au bord de la VC 3, pas dessus : #400)
		var at := Vector3(x, 0, -3.5)
		var board := Models.instance("panneau_affichage")  # (kit Blender, ticket #214)
		board.position = at
		add_child(board)
		_solid(Vector3(1.15, 0.9, 0.06), at + Vector3(0, 1.3, 0))
		label("AFFICHAGE MUNICIPAL", at + Vector3(0, 1.82, 0.03), 15, Palette.BLUE, null, Fonts.text_bold())
		notice_boards.append(at)


## Le meuble du courrier, au bout du comptoir (ticket #62) : bannette « départ » (devant) et « arrivée » (derrière).
## Positions lues par le courrier (Mail.TRAYS).
func _build_mail_trays() -> void:
	var cabinet := box(Vector3(0.42, Proportions.CABINET_TOP, 0.92), Vector3(1.35, Proportions.CABINET_TOP / 2.0, -6.9), Palette.WOOD_DARK, true)
	prop_floor(Vector3(0.42, 0.02, 0.92), Vector3(1.35, Proportions.CABINET_TOP - 0.01, -6.9))
	_mark_furniture(cabinet, Proportions.CABINET_TOP)
	for t: Array in [["DÉPART", Mail.TRAYS["depart"]], ["ARRIVÉE", Mail.TRAYS["arrivee"]]]:
		var at: Vector3 = t[1]
		var tray := Node3D.new()
		tray.position = at
		add_child(tray)
		DecorCheck.weld(tray)  # une bannette : un objet (fond et rebords)
		box(Vector3(0.4, 0.015, 0.42), Vector3(0, 0.0, 0), Palette.WHITE, false, tray)  # posé sur le meuble (dessus à 0,80)
		for side: Array in [[Vector3(0.4, 0.06, 0.015), Vector3(0, 0.03, 0.205)], [Vector3(0.4, 0.06, 0.015), Vector3(0, 0.03, -0.205)],
				[Vector3(0.015, 0.06, 0.42), Vector3(0.2, 0.03, 0)], [Vector3(0.015, 0.06, 0.42), Vector3(-0.2, 0.03, 0)]]:
			box(side[0], side[1], Palette.WHITE, false, tray)
		var l := label(t[0], Vector3(0.21, 0.035, 0), 20, Palette.INK, tray, Fonts.text())
		l.rotation.y = PI / 2.0


# ---------------------------------------------------------------- place et décor

func _build_place() -> void:
	var monument := Models.instance("monument")  # le monument aux morts (kit Blender, ticket #214)
	monument.position = Vector3(-3.6, 0, -2.2)
	add_child(monument)
	_solid(Vector3(1.2, 0.3, 1.2), Vector3(-3.6, 0.15, -2.2))
	_solid(Vector3(0.7, 3.0, 0.7), Vector3(-3.6, 1.5, -2.2))
	_bench(Vector3(3.4, 0, -1.2), 0.0)
	_bench(Vector3(-1.7, 0, 0.6), PI)
	_build_calculo()
	# (les quatre « électeurs » immobiles de l'ancienne campagne sont partis : ils encombraient la place de « Parler à »
	# sans rien à dire, retour de l'auteur du 03/12, ticket #279)
	_build_residents()  # les habitants nommés (data/habitants.json, ticket #123)
	_build_notice_boards()
	_build_salle_des_fetes()
	var post := Models.instance("boite_poste")  # la boîte aux lettres de la place (kit Blender) : on pose dessus
	post.position = Vector3(Mail.MAILBOX.x, 0, Mail.MAILBOX.z)
	add_child(post)
	_solid(Vector3(0.4, Proportions.CABINET_TOP, 0.32), Vector3(Mail.MAILBOX.x, Proportions.CABINET_TOP / 2.0, Mail.MAILBOX.z))
	prop_floor(Vector3(0.4, 0.02, 0.32), Vector3(Mail.MAILBOX.x, Proportions.CABINET_TOP - 0.01, Mail.MAILBOX.z))  # une chemise posée dessus part au courrier
	_mark_furniture(post, Proportions.CABINET_TOP)
	# au bord des routes, sur le trottoir (ticket #400 : la RD 12 élargie à 3,6 m, #233, les avait mis sur la chaussée,
	# et les voitures passaient à travers) ; tests/test_routes_libres.gd le vérifie
	for lx: Array in [[-13.0, LAMP_NEAR_Z], [-8.0, LAMP_FAR_Z], [-3.0, LAMP_NEAR_Z], [2.0, LAMP_FAR_Z], [12.0, LAMP_NEAR_Z],
			[ROAD_X - ROAD_W / 2.0 - 0.45, -4.0], [ROAD_X + ROAD_W / 2.0 + 0.45, 9.0]]:
		_lamp(Vector3(lx[0], 0, lx[1]))
	_lamp(GrandPlace.NEW_LAMP)
	grand_place = GrandPlace.new()  # fanions, pigeons, vélo, affiches (ticket #317)
	add_child(grand_place)
	grand_place.build(self)


## M. Calculo, du bureau d'études « Calculo & Associés », et sa camionnette garée sur la place (fiche 02).
func _build_calculo() -> void:
	var van := Node3D.new()
	van.name = "Camionnette"
	van.position = Vector3(-6.4, 0, 0.05)  # (loin du banc, avec un passage : elle le traversait puis le frôlait,
	# retours de l'auteur du 03/12)
	van.scale = Vector3.ONE * VAN_SCALE  # à l'échelle des personnages (ticket #116)
	add_child(van)
	VehicleStyle.van(van)  # visuel B : caisse arrondie, capot, phares, pare-chocs, roues à jante (ticket #154)
	label("CALCULO & ASSOCIÉS", Vector3(-0.2, 0.8, 0.5), 26, Palette.BLUE, van)
	label("bureau d'études", Vector3(-0.2, 0.68, 0.5), 18, Palette.INK, van, Fonts.text())
	_solid(Vector3(2.1, 1.0, 1.0) * VAN_SCALE, van.position + Vector3(0.1 * VAN_SCALE, 0.5 * VAN_SCALE, 0))
	# M. Calculo lui-même : data/habitants.json


## Les habitants nommés (data/habitants.json, ticket #123) : apparence, place, zone de parole. Toujours dans le même
## ordre, sur tous les ordinateurs (l'index dans all_npcs sert au réseau).
func _build_residents() -> void:
	for h: Dictionary in Residents.all():
		var a: Dictionary = h.get("apparence", {})
		var at: Array = h["lieu"]["position"]
		var options := Residents.look_options(h)
		options["marche"] = Schedules.moves(h)
		var p := npc(str(h["pnj"]), Vector3(float(at[0]), 0, float(at[1])), float(h["lieu"].get("angle", 0.0)),
			Color(str(a.get("corps", "2d55a5"))), Color(str(a.get("cheveux", "5a3f2c"))), options)
		p.set_meta("habitant", h["id"])
		# (« parle » : sa réplique ouvre ses conversations, sur E ; plus en passant, ticket #259)


## Un arbre du visuel B (ticket #155) : un tronc qui s'affine, une branche, un houppier en volumes ronds (le
## feuillage suit les saisons : groupe Ambiance.GROUP_LEAVES, nuance gardée).
func _tree_shape(pos: Vector3, s: float, _c: Color, _shade: float, rot: float) -> void:
	# le kit Blender (ticket #214) : un des trois arbres, toujours le même à cet endroit ; feuillage recoloré selon la
	# saison (nuances gardées), branches nues de novembre et fleurs de saison dans le modèle
	var kinds := ["arbre_rond", "arbre_rond", "arbre_elance", "arbre_fruitier"]
	var g := Models.instance(kinds[absi(int(pos.x * 7.0 + pos.z * 13.0)) % kinds.size()])
	g.name = "Arbre"
	g.position = pos
	g.rotation.y = rot
	g.scale = Vector3.ONE * s * TREE_MODEL
	add_child(g)
	g.add_to_group(CameraRig.GROUP_OCCLUDER)  # un arbre qui cache le joueur disparaît (ticket #243)


func _bench(pos: Vector3, rot_y: float) -> void:
	var g := Models.instance("banc")  # le kit Blender (ticket #214)
	g.name = "Banc"
	g.position = pos
	g.rotation.y = rot_y + PI  # (le modèle regarde +z ; le banc d'avant : le dossier vers -z)
	add_child(g)
	_solid(Vector3(1.1, Proportions.SEAT, 0.4), pos + Vector3(0, Proportions.SEAT / 2.0, 0), rot_y)  # l'assise : on y pose des feuilles (#279)
	_mark_furniture(g, Proportions.SEAT, "assise")


func _lamp(pos: Vector3) -> void:
	var g := Models.instance("lampadaire")  # le kit Blender (ticket #214) : la lanterne s'allume la nuit
	g.name = "Lampadaire"
	g.position = pos
	add_child(g)
	_solid(Vector3(0.15, LAMP_H, 0.15), pos + Vector3(0, LAMP_H / 2.0, 0))
	var light := OmniLight3D.new()  # allumé la nuit par l'ambiance (ticket #199)
	light.name = "Lumiere"
	light.position = pos + Vector3(0, LAMP_H + 0.05, 0)
	light.light_color = Ambiance.LAMP_GLOW
	light.omni_range = 6.0
	light.omni_attenuation = 1.2
	light.set_meta("energie", 2.5)
	light.visible = false
	light.add_to_group(Ambiance.GROUP_NIGHT_LIGHT)
	add_child(light)


func _build_nature() -> void:
	for t: Array in [[-6.5, -3], [-8, -1], [-7.2, 5.5], [-11, 0], [-4.5, 7.5], [4.4, -6.5], [4.4, -9.5], [12.5, -5],
			[13.5, 6.5], [-13, -6], [0.8, 12.3], [4, 13], [11, 12], [-10.5, 12], [14.5, 0]]:
		var pos := Vector3(t[0], 0, t[1])
		var s := (0.8 + _rng.randf() * 0.5) * TREE_SCALE
		var i := _rng.randi() % Palette.LEAVES.size()
		var c: Color = Palette.LEAVES[i]
		var shade: float = [0.0, 0.1, -0.08][i]  # nuance gardée quand la saison recolore le feuillage
		var low_rot := _rng.randf() * 1.5
		_rng.randf()  # (le tirage de l'ancien houppier du haut : le même hasard partout, mêmes arbres qu'avant)
		_tree_shape(pos, s, c, shade, low_rot)  # (fleurs de saison et branches nues : dans le modèle)
		_solid(Vector3(0.4, 2.2, 0.4), pos + Vector3(0, 1.1, 0))


func _build_houses() -> void:
	for h: Array in [[-10, -7, 2.6, Color("f3e2c4")], [-12.5, 7.5, 2.4, Color("e8d6e6")], [-3.0, 10.6, 2.8, Color("dfe8d0")],
			[12.5, 9.8, 2.4, Color("f5ead4")], [-6.5, -11, 2.4, Color("d8e2ec")], [1.5, -12, 2.6, Color("f3e2c4")]]:
		var pos := Vector3(h[0], 0, h[1])
		var w: float = h[2] * HOUSE_SCALE
		var d := 2.0 * HOUSE_SCALE
		# à l'échelle des personnages (1,4 m, ticket #116), dans le visuel B « formes et courbes » (ticket #152)
		var house := Node3D.new()
		house.name = "Maison%d" % house_mailboxes.size()
		house.position = pos
		add_child(house)
		var house_kit := Models.instance("maison_%d" % house_mailboxes.size())  # le kit Blender (ticket #214)
		house_kit.add_to_group(CameraRig.GROUP_OCCLUDER)  # une maison qui cache le joueur disparaît (ticket #243)
		house.add_child(house_kit)
		_solid(Vector3(w, HOUSE_H, d), pos + Vector3(0, HOUSE_H / 2.0, 0))
		# boîte aux lettres devant la maison, à côté de la porte (ticket #78) : un tract posé dessus est distribué
		var mb := pos + Vector3(0.75, 0, d / 2.0 + 0.45)
		var mbox := Models.instance("boite_maison")  # (kit Blender, ticket #214)
		mbox.position = mb
		add_child(mbox)
		mailbox_models.append(mbox)
		_solid(Vector3(0.34, 0.22, 0.26), mb + Vector3(0, Proportions.CABINET_TOP - 0.11, 0))
		prop_floor(Vector3(0.34, 0.02, 0.26), mb + Vector3(0, Proportions.CABINET_TOP - 0.01, 0))
		house_mailboxes.append(mb + Vector3(0, Proportions.CABINET_TOP, 0))
		_mark_furniture(mbox, Proportions.CABINET_TOP)


func _build_crossroads() -> void:
	# les cônes autour du futur giratoire : dessinés par le chantier (scripts/world/chantier.gd, ticket #175)
	var sign := Node3D.new()
	sign.position = Vector3(10.6, 0, 7.4)
	sign.rotation.y = -0.5
	add_child(sign)
	sign.add_child(Models.instance("panneau_projet"))  # (kit Blender, ticket #214) : les textes devant
	label("COMMUNE DE BOURG-LES-DOSSIERS", Vector3(0, 2.04, 0.03), 13, Color.WHITE, sign)
	label("PROJET DE GIRATOIRE", Vector3(0, 1.91, 0.03), 22, Palette.BLUE, sign)
	label("Carrefour RD 12 / VC 3\nCoût : 285 000 €\nFinancement : à trouver !\nOuverture : un jour, promis",
		Vector3(0, 1.68, 0.03), 13, Color("2a2118"), sign, Fonts.text())
	_solid(Vector3(1.2, 2.1, 0.3), Vector3(10.6, 1.05, 7.4), -0.5)
	for s: Array in [[ROAD_X - ROAD_W / 2.0 - 0.2, ROAD_Z - ROAD_W / 2.0 - 0.2, PI], [ROAD_X + ROAD_W / 2.0 + 0.2, ROAD_Z + ROAD_W / 2.0 + 0.2, 0.0]]:
		var g := Node3D.new()
		g.name = "PanneauStop"
		g.position = Vector3(s[0], 0, s[1])
		g.rotation.y = s[2]
		g.add_to_group("panneaux_stop")  # le rond-point fini les remplace (Chantier, ticket #176)
		add_child(g)
		g.add_child(Models.instance("panneau_stop"))  # (kit Blender, ticket #214)
		label("STOP", Vector3(0, 1.8, 0.07), 30, Color.WHITE, g, Fonts.title()).name = "TexteStop"
		_solid(Vector3(0.12, 1.8, 0.12), Vector3(s[0], 0.9, s[1])).add_to_group("panneaux_stop")


func _build_cabane() -> void:
	var shed := Models.instance("cabane")  # la cabane, son sable, ses palettes (kit Blender, ticket #214)
	shed.position = Vector3(10.8, 0, -1.6)
	add_child(shed)
	_solid(Vector3(2.6, 2.1, 1.3), Vector3(10.8, 1.05, -1.6))
	label("TP DUBÉTON & FILS", Vector3(11.35, 1.75, -0.92), 26, Color.WHITE)
	_solid(Vector3(1, 0.6, 1), Vector3(13.1, 0.3, -1.4))
	_solid(Vector3(0.9, 0.3, 0.9), Vector3(12.8, 0.15, 0.2))


# ---------------------------------------------------------------- nouveaux lieux (ticket #130, fiche 12)

var buildings := {}  ## nom -> Building (église, boulangerie, café-tabac)


## L'église et son clocher au nord, la boulangerie à l'ouest et le café-tabac à l'est, au bord de la RD 12 ; des
## chemins de pierre jusqu'aux portes. Tout est visitable (vue en coupe), à l'échelle des personnages.
func _build_new_places() -> void:
	# l'église, porte vers le village (au sud)
	var church := _building("Eglise", Vector3(-11.0, 0, -17.5), 0.0, Vector2(5.5, 7.5), 3.4, Color("e6dccb"), Palette.ROOF_DARK, "", true)
	for row in 5:  # les bancs, de part et d'autre de l'allée
		for s: float in [-1.0, 1.0]:
			_mark_furniture(box(Vector3(1.8, Proportions.SEAT, 0.4), Vector3(s * 1.5, Proportions.SEAT / 2.0, -1.6 + row * 1.1),
				Palette.WOOD_DARK, false, church.inside), Proportions.SEAT, "assise")
	var altar_top := Proportions.COUNTER_TOP + 0.06  # l'autel et sa nappe
	_mark_furniture(box(Vector3(1.6, Proportions.COUNTER_TOP, 0.8), Vector3(0, Proportions.COUNTER_TOP / 2.0, -3.0), Palette.STONE, false,
		church.inside), Proportions.COUNTER_TOP)
	var gap := HouseStyle.GAP  # chaque pièce posée sur son support (ticket #167)
	box(Vector3(1.9, 0.06, 1.0), Vector3(0, Proportions.COUNTER_TOP + 0.03 + gap, -3.0), Palette.WHITE, false, church.inside)
	for x: float in [-1.0, 1.0]:  # deux cierges, sur la nappe
		cylinder(0.04, 0.04, 0.3, 6, Vector3(x * 0.6, altar_top + 2.0 * gap + 0.15, -3.0), Palette.PAPER, church.inside)
	_solid(Vector3(1.6, Proportions.COUNTER_TOP, 0.8), Vector3(-11.0, Proportions.COUNTER_TOP / 2.0, -20.5))
	_church_tower(Vector3(-15.75, 0, -14.6))  # le clocher, à côté de la façade, hors de l'avancée du toit
	var church_face := -17.5 + 3.75 + Building.WALL_T / 2.0
	_path(Vector3(-11.0, 0, church_face), -9.0, 1.2, CHURCH_STEP)  # (entre les deux battants ouverts) le chemin jusqu'au village
	# la boulangerie, porte vers la RD 12
	var bakery := _building("Boulangerie", Vector3(-17.0, 0, 7.0), PI, Vector2(5.0, 4.0), 2.6, Color("f3e2c4"), Palette.ROOF, "BOULANGERIE")
	var counter := Proportions.COUNTER_TOP - 0.05  # le comptoir, sous son plateau
	_mark_furniture(box(Vector3(3.0, counter, 0.6), Vector3(0, counter / 2.0, 0.2), Palette.WOOD, false, bakery.inside), Proportions.COUNTER_TOP)
	box(Vector3(3.0, 0.05, 0.65), Vector3(0, Proportions.COUNTER_TOP - 0.025 + gap, 0.2), Color("e3cda5"), false, bakery.inside)
	for i in 6:  # baguettes et pains sur le comptoir
		var bread := box(Vector3(0.5 if i % 2 == 0 else 0.22, 0.08, 0.1 if i % 2 == 0 else 0.22), Vector3(-1.2 + i * 0.48, Proportions.COUNTER_TOP + 2.0 * gap + 0.04, 0.2),
			Color("d9a441"), false, bakery.inside)
		bread.rotation.y = 0.3 * (i % 3)
	var shelf := box(Vector3(4.2, 1.6, 0.35), Vector3(0, 0.8, -1.7), Palette.WOOD_DARK, false, bakery.inside)  # l'étagère du fond
	shelf.name = "Etagere"
	for i in 8:  # les baguettes debout, plantées dans la panière du haut de l'étagère
		var stick := box(Vector3(0.12, 0.6, 0.12), Vector3(-1.75 + i * 0.5, 1.6 + 0.24, -1.7), Color("d9a441"), false, bakery.inside)
		stick.rotation.z = 0.25
		DecorCheck.embed(stick, "Etagere", 0.12)
	_solid_local(bakery, Vector3(3.0, Proportions.COUNTER_TOP, 0.6), Vector3(0, Proportions.COUNTER_TOP / 2.0, 0.2))
	_path(Vector3(-17.0, 0, 7.0 - 2.0 - Building.WALL_T / 2.0), 3.9, Proportions.DOOR_WIDTH - 0.04, SHOP_STEP)
	# le café-tabac, porte vers la RD 12, et sa terrasse
	var cafe := _building("Cafe", Vector3(17.0, 0, 7.2), PI, Vector2(5.5, 4.2), 2.6, Color("dfe8d0"), Palette.ROOF, "CAFÉ · TABAC")
	var bar := Proportions.COUNTER_TOP - 0.05  # le zinc, sous son plateau
	_mark_furniture(box(Vector3(0.5, bar, 3.0), Vector3(-2.0, bar / 2.0, -0.2), Palette.WOOD_DARK, false, cafe.inside), Proportions.COUNTER_TOP)
	box(Vector3(0.6, 0.05, 3.1), Vector3(-2.0, Proportions.COUNTER_TOP - 0.025 + gap, -0.2), Palette.METAL.lightened(0.4), false, cafe.inside)
	_solid_local(cafe, Vector3(0.5, Proportions.COUNTER_TOP, 3.0), Vector3(-2.0, Proportions.COUNTER_TOP / 2.0, -0.2))
	for t: Vector2 in [Vector2(0.6, -0.8), Vector2(1.6, 0.8)]:  # deux tables dedans
		_cafe_table(Vector3(t.x, 0, t.y), cafe.inside)
	var cafe_face := 7.2 - 2.1 - Building.WALL_T / 2.0  # la façade du café regarde vers -z
	var tabac := Node3D.new()  # la carotte du tabac (losange rouge), contre la façade, au-dessus d'une fenêtre
	tabac.name = "Carotte"
	tabac.position = Vector3(18.71, 2.3, cafe_face - gap - 0.03)  # (entre le store et le bord du toit)
	add_child(tabac)
	var carrot := box(Vector3(0.36, 0.36, 0.06), Vector3.ZERO, Palette.RED, false, tabac)
	carrot.rotation.z = PI / 4.0
	DecorCheck.embed(carrot, "_murs", 0.07)  # plaquée contre la façade (ses fenêtres en relief)
	for t: Vector2 in [Vector2(15.4, 4.35), Vector2(18.6, 4.35)]:  # la terrasse, au bord de la route
		_cafe_table(Vector3(t.x, 0, t.y), self)
	_path(Vector3(17.0, 0, cafe_face), 4.4, Proportions.DOOR_WIDTH - 0.04, SHOP_STEP)
	for tr: Array in [[-20.5, -10.0], [-17.0, -19.0], [-2.5, -21.0], [20.0, -6.0], [12.0, -19.0], [-21.0, 15.0], [20.5, 14.0],
			[2.0, 21.5], [-9.0, 21.0], [14.0, 19.5]]:  # quelques arbres de plus autour
		_extra_tree(Vector3(tr[0], 0, tr[1]))


func _building(n: String, at: Vector3, yaw: float, footprint: Vector2, h: float, wall: Color, roof_c: Color, sign: String,
		double_door := false) -> Building:
	var b := Building.new(n, at, yaw, footprint, h)
	b.village = self
	b.door_width = Proportions.DOUBLE_DOOR_WIDTH if double_door else Proportions.DOOR_WIDTH  # (comme le kit)
	b.wall_color = wall
	b.roof_color = roof_c
	b.sign_text = sign
	add_child(b)
	b.build()
	buildings[n] = b
	return b


## Une collision dans le repère d'un bâtiment.
func _solid_local(b: Building, size: Vector3, local: Vector3) -> void:
	_solid(size, b.transform * local, b.rotation.y)


## Un chemin de pierre posé sur le sol, de la porte (`door` : le pied de la façade) jusqu'à z = `to_z`. `step` : la
## profondeur de la marche de pierre bleue devant la porte (kit, #318) : le chemin part de son bord, pas dessous.
func _path(door: Vector3, to_z: float, width := Proportions.DOOR_WIDTH - 0.04, step := 0.0) -> void:  # (entre les piédroits)
	var gap := HouseStyle.GAP
	var from_z := door.z + (gap + step) * signf(to_z - door.z)
	var p := box(Vector3(width, 0.04, absf(to_z - from_z)), Vector3(door.x, 0.02, (from_z + to_z) / 2.0), Palette.STONE)
	p.name = "Chemin"


## Le clocher (un objet : la tour, ses cordons et sa flèche), sa porte et son abat-son en arche, son horloge.
func _church_tower(at: Vector3) -> void:
	var tw := Models.instance("clocher")  # le clocher, sa porte, son abat-son, son horloge (kit Blender, ticket #214)
	tw.name = "Clocher"
	tw.position = at
	add_child(tw)
	_solid(Vector3(2.2, 7.0, 2.2), at + Vector3(0, 3.5, 0))


func _cafe_table(at: Vector3, parent: Node3D) -> void:
	var t := Node3D.new()  # une table (pied et plateau : un objet) et deux chaises
	t.name = "Table"
	parent.add_child(t)
	DecorCheck.weld(t)
	var tm := Models.instance("table_cafe")  # (kit Blender, ticket #214)
	tm.position = at
	t.add_child(tm)
	for s: float in [-1.0, 1.0]:  # deux chaises, de part et d'autre (le long de la route, en terrasse), tournées vers la table
		var ch := Models.instance("chaise_cafe")
		ch.position = at + Vector3(s * 0.62, 0, 0)
		ch.rotation.y = -s * PI / 2.0
		parent.add_child(ch)


func _extra_tree(pos: Vector3) -> void:
	var s := (0.9 + _rng.randf() * 0.4) * TREE_SCALE
	var c: Color = Palette.LEAVES[_rng.randi() % Palette.LEAVES.size()]
	var r := _rng.randf()
	_rng.randf()
	_tree_shape(pos, s, c, 0.0, r * 3.0)
	_solid(Vector3(0.4, 2.2, 0.4), pos + Vector3(0, 1.1, 0))
