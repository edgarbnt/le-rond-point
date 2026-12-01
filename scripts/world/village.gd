class_name Village
extends Node3D
## Construit Bourg-les-Dossiers par le code (repris du prototype web
## prototypes/web/rond-point-proto.html). Tout est cubique, peint, et
## les obstacles ont leur collision.

const WALL_H := 2.4
const HOUSE_H := 2.3  ## murs des maisons (ticket #116 : à l'échelle des personnages de 1,4 m)
const LAMP_H := 2.4
const ROAD_W := 2.8  ## largeur des routes (1,8 avant le ticket #116)
const ROAD_Z := 3.0  ## axe de la RD 12
const ROAD_X := 7.0  ## axe de la VC 3
const TREE_SCALE := 1.35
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
var house_mailboxes: Array[Vector3] = []  ## dessus des boîtes aux lettres des maisons (tracts, ticket #78)
var election_boards: Array[Vector3] = []  ## pied des panneaux électoraux devant la mairie (affiches, ticket #78)
var computer: Node3D  ## l'écran de l'ordinateur de la mairie (la plateforme de la préfecture « parle » par là)
var npcs := {}  ## rôle -> PersonModel (secretaire, maire, entrepreneur, conseil_0..3)
var all_npcs: Array[PersonModel] = []  ## tous les PNJ, dans l'ordre de création (le même sur tous les ordinateurs)
var _rng := RandomNumberGenerator.new()
var _tween: Tween


func _init() -> void:
	name = "Village"  # même chemin sur tous les ordinateurs (messages réseau des PNJ renversés)


func _ready() -> void:
	add_to_group("village")
	_rng.seed = 5
	cutaway = _group("Murs de la mairie")
	roof = _group("Toit de la mairie")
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


func _solid(size: Vector3, pos: Vector3, rot_y := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)


## Le rôle d'un PNJ (« calculo », « maire »…), ou "" pour un habitant sans rôle.
func role_of(index: int) -> String:
	if index < 0 or index >= all_npcs.size():
		return ""
	for role: String in npcs:
		if npcs[role] == all_npcs[index]:
			return role
	return ""


## Un joueur qui court a renversé le PNJ n° `index` (ticket #30) : il tombe chez tout le monde, panique, puis râle.
@rpc("any_peer", "call_local", "reliable")
func npc_bumped(index: int, direction: Vector3) -> void:
	if index < 0 or index >= all_npcs.size():
		return
	var npc := all_npcs[index]
	if npc.is_tumbling():
		return
	if multiplayer.is_server() and Relations.current() != null:  # il s'en souviendra (ticket #124)
		var runner := multiplayer.get_remote_sender_id()
		Relations.current().record_npc(runner if runner != 0 else multiplayer.get_unique_id(), index, "bouscule")
	var before := npc.expression
	npc.tumble(direction, Bump.DOWN_TIME, true)
	npc.set_expression("panique")
	get_tree().create_timer(Bump.DOWN_TIME).timeout.connect(func() -> void:
		if is_instance_valid(npc):
			npc.set_expression("enerve")
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				if is_instance_valid(npc):
					npc.set_expression(before)))


## Surface sur laquelle se posent les objets (calque des objets seulement) : les joueurs ne la sentent pas,
## les chemises ne s'enfoncent pas dans un plancher ou une route qui dépassent un peu du sol.
func prop_floor(size: Vector3, pos: Vector3) -> void:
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
	if not extra.get("marche", false):  # un habitant qui se déplace (ticket #129) n'a pas d'obstacle fixe
		_solid(Vector3(0.45, PersonModel.HEIGHT, 0.45), pos + Vector3(0, PersonModel.HEIGHT / 2.0, 0))
	if role != "":
		npcs[role] = p
	return p


# ---------------------------------------------------------------- sol et routes

func _build_ground() -> void:
	cylinder(GROUND_RADIUS, GROUND_RADIUS + 0.3, 0.6, 56, Vector3(0, -0.3, 0), Palette.GROUND).add_to_group(Ambiance.GROUP_GROUND)
	cylinder(GROUND_RADIUS + 0.6, GROUND_RADIUS + 0.6, 0.25, 56, Vector3(0.1, -0.62, -0.1), Palette.GROUND_EDGE)
	_solid(Vector3(64, 1, 64), Vector3(0, -0.5, 0))
	for i in 56:  # bord du monde invisible
		var a := TAU * i / 56.0
		_solid(Vector3(3.4, 3, 0.4), Vector3(sin(a), 0, cos(a)) * WORLD_RADIUS + Vector3(0, 1.5, 0), a)


func _build_roads() -> void:
	var road_len := 2.0 * GROUND_RADIUS
	box(Vector3(road_len, 0.05, ROAD_W), Vector3(0, 0.025, ROAD_Z), Palette.ROAD)
	box(Vector3(ROAD_W, 0.05, road_len), Vector3(ROAD_X, 0.026, 0), Palette.ROAD)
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
	box(Vector3(10, 0.04, 5.4), Vector3(0, 0.02, -1.6), Palette.STONE)  # place de la mairie
	prop_floor(Vector3(10, 0.04, 5.4), Vector3(0, 0.02, -1.6))


# ---------------------------------------------------------------- mairie

func _wall(x0: float, z0: float, x1: float, z1: float, color := Palette.WALL) -> void:
	var t := 0.16
	var size := Vector3(maxf(absf(x1 - x0), t), WALL_H, maxf(absf(z1 - z0), t))
	var pos := Vector3((x0 + x1) / 2.0, WALL_H / 2.0, (z0 + z1) / 2.0)
	Shapes.cbox(cutaway, size, pos, color, 0.05)  # visuel B : arêtes biseautées (ticket #153)
	_solid(size, pos)


func _build_mairie() -> void:
	var x0 := MAIRIE_MIN.x
	var x1 := MAIRIE_MAX.x
	var z0 := MAIRIE_MIN.z
	var z1 := MAIRIE_MAX.z
	# le plancher affleure le sol (son dessus à 2 mm) : les meubles et les personnages sont posés dessus (ticket #167)
	var floor_m := box(Vector3(7, 0.06, 5), Vector3(0, -0.028, -6.5), Palette.FLOOR_WOOD)
	floor_m.name = "Plancher"
	DecorCheck.embed(floor_m, "Murs", 0.07)
	prop_floor(Vector3(7, 0.06, 5), Vector3(0, -0.028, -6.5))
	DecorCheck.weld(cutaway)  # les murs de la mairie : un seul objet (ils se rejoignent aux angles)
	_wall(x0, z1, -0.75, z1)
	_wall(0.75, z1, x1, z1)
	_wall(x0, z0, x1, z0)
	_wall(x0, z0, x0, z1)
	_wall(x1, z0, x1, z1)
	_wall(-1.3, z0, -1.3, -6.3, Palette.WALL_INNER)
	_wall(1.3, z0, 1.3, -7.45, Palette.WALL_INNER)  # (s'arrête avant le meuble du courrier, ticket #167)
	for wx: float in [-2.7, -1.8, 1.8, 2.7]:  # fenêtres en arche (visuel B, ticket #153)
		HouseStyle.arched_window(facade, wx, 1.15, z1 + 0.08)  # contre la face du mur (0,16 m d'épaisseur)
	var face := z1 + 0.08  # la face avant du mur (0,16 m d'épaisseur) : tout s'y accroche (ticket #167)
	var gap := 0.004
	for s: float in [-1.0, 1.0]:  # l'encadrement de pierre de la porte, devant le mur, et l'imposte en demi-cercle
		Shapes.cbox(facade, Vector3(0.22, WALL_H - 0.2, 0.12), Vector3(s * 0.86, (WALL_H - 0.2) / 2.0, face + 0.06 + gap), Palette.STONE, 0.03).name = "Pilier%d" % (s + 1)
	Shapes.node(Shapes.half_disc(0.75, 0.06, 18), Vector3(0, WALL_H - 0.2 - 0.75, z1), Palette.WINDOW, facade).name = "Imposte"
	for s: float in [-1.0, 1.0]:  # le soubassement, de part et d'autre de la porte
		var from := 0.97 + gap
		var plinth_w := 3.5 - from
		Shapes.cbox(facade, Vector3(plinth_w, 0.35, 0.06), Vector3(s * (from + plinth_w / 2.0), 0.175, face + 0.03 + gap), Palette.STONE, 0.015).name = "Soubassement%d" % (s + 1)
	Shapes.cbox(roof, Vector3(7.16, 0.12, 5.16), Vector3(0, WALL_H + 0.06 + gap, -6.5), Palette.WALL_INNER, 0.04).name = "Corniche"
	# le linteau de pierre, posé sur les piliers, et la plaque « MAIRIE » dessus
	var lintel_z := face + 0.06 + gap
	Shapes.cbox(facade, Vector3(1.94, 0.2, 0.12), Vector3(0, WALL_H - 0.2 + gap + 0.1, lintel_z), Palette.STONE, 0.03).name = "Linteau"
	var plaque_z := lintel_z + 0.06 + gap + 0.015
	Shapes.cbox(facade, Vector3(1.3, 0.16, 0.03), Vector3(0, WALL_H - 0.1 + gap, plaque_z), Palette.WALL_INNER, 0.01).name = "Plaque"
	label("M A I R I E", Vector3(0, WALL_H - 0.1 + gap, plaque_z + 0.02), 34, Color("3b2a20"), facade)
	box(Vector3(1.49, 0.1, 0.5), Vector3(0, 0.05, -3.65), Palette.STONE).name = "Seuil"  # entre les piliers
	var tiles := Node3D.new()  # le toit à tuiles rondes (visuel B, ticket #153)
	tiles.position = Vector3(0, 0, -6.5)
	roof.add_child(tiles)
	var roof_base := WALL_H + 0.12 + 2.0 * gap  # le toit sur la corniche
	HouseStyle.gables(tiles, 7.0, 5.0, roof_base, 1.5, Palette.WALL)
	HouseStyle.roof(tiles, 7.0, 5.0, roof_base, 1.5)
	var pediment := prism(Vector3(2.3, 0.75, 0.35), Vector3(0, roof_base + 0.01, -3.9), Palette.ROOF_DARK, roof)  # le fronton, sur le toit
	pediment.name = "Fronton"
	DecorCheck.embed(pediment, "Toit", 0.4)
	var clock := cylinder(0.18, 0.18, 0.04, 16, Vector3(0, roof_base + 0.29, -3.9 + 0.175 + 0.02 + gap), Palette.PAPER, roof)
	clock.rotation.x = PI / 2.0
	clock.name = "Horloge"
	var mast := Node3D.new()  # le mât et le drapeau, plantés dans le faîtage : un objet
	mast.name = "Drapeau"
	roof.add_child(mast)
	DecorCheck.weld(mast)
	DecorCheck.embed(mast, "Toit", 0.3)
	var pole := cylinder(0.025, 0.025, 1.1, 6, Vector3(0, roof_base + 1.5 + 0.5, -5.6), Color("e9e4da"), mast)
	DecorCheck.embed(pole, "Toit", 0.3)
	var flag := [Palette.BLUE, Palette.WHITE, Palette.RED]
	for i in 3:
		box(Vector3(0.16, 0.3, 0.02), Vector3(0.1 + i * 0.16, roof_base + 1.5 + 0.85, -5.6), flag[i], false, mast)
	for px: float in [-1.6, 1.6]:  # jardinières fleuries (les fleurs à moitié dans la terre)
		var planter := Shapes.cbox(self, Vector3(0.8, 0.35, 0.35), Vector3(px, 0.175 + gap, -3.55), Palette.WOOD, 0.05)
		planter.name = "Jardiniere%d" % int(px > 0)
		_solid(Vector3(0.8, 0.35, 0.35), Vector3(px, 0.18, -3.55))
		for i in 4:
			var fl := Shapes.sphere(self, 0.08, Vector3(px - 0.27 + i * 0.18, 0.35 + gap, -3.55), Palette.RED if i % 2 else Palette.YELLOW)
			DecorCheck.embed(fl, "Jardiniere", 0.09)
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
	_tween.tween_property(cutaway, "scale:y", 0.3 if inside else 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	if inside:
		roof.visible = false
		facade.visible = false
	else:
		_tween.tween_callback(func() -> void:
			roof.visible = true
			facade.visible = true)
	for l in room_labels:
		l.visible = inside
	get_tree().call_group("camera_rig", "set_indoor", inside)


func _build_interior() -> void:
	# secrétariat
	var gap := 0.004  # chaque meuble est posé, sans traverser son voisin (ticket #167)
	box(Vector3(2.1, 0.95, 0.42), Vector3(0, 0.475, -6.85), Palette.WOOD, true)
	box(Vector3(2.2, 0.05, 0.5), Vector3(0, 0.975 + gap, -6.85), Color("e3cda5"))
	prop_floor(Vector3(2.2, 0.05, 0.5), Vector3(0, 0.975 + gap, -6.85))  # les chemises (data/objets.json) se posent sur le comptoir
	box(Vector3(0.4, 0.3, 0.3), Vector3(0.62, 1.15 + 2.0 * gap, -6.95), Palette.METAL)
	_build_mail_trays()
	# ordinateur (plateforme de la préfecture)
	box(Vector3(0.55, 0.75, 0.85), Vector3(-0.97, 0.375, -5.2), Palette.WOOD, true)
	prop_floor(Vector3(0.55, 0.02, 0.85), Vector3(-0.97, 0.74, -5.2))  # un document posé ici est déposé en ligne (Mail)
	var screen_y := 0.75 + 0.17 + gap  # l'écran posé sur le bureau, la dalle contre sa face avant
	box(Vector3(0.06, 0.34, 0.5), Vector3(-1.1, screen_y, -5.2), Color("2a2f3a"))
	computer = box(Vector3(0.03, 0.28, 0.44), Vector3(-1.07 + 0.015 + gap, screen_y, -5.2), Color("8fc4e8"))
	# salle du conseil
	box(Vector3(0.95, 0.72, 2.0), Vector3(-2.4, 0.36, -7.25), Palette.WOOD, true)
	# les conseillers assis autour de la table : data/habitants.json (Gérard, Monique, Nadia, un conseiller)
	var marianne := Node3D.new()  # Marianne sur son socle : un objet
	marianne.name = "Marianne"
	add_child(marianne)
	DecorCheck.weld(marianne)
	box(Vector3(0.4, 0.9, 0.4), Vector3(-3.05, 0.45, -8.6), Color("e9e1d2"), true, marianne)
	box(Vector3(0.3, 0.3, 0.2), Vector3(-3.05, 1.05, -8.6), Palette.WHITE, false, marianne)
	box(Vector3(0.2, 0.24, 0.2), Vector3(-3.05, 1.32, -8.6), Palette.WHITE, false, marianne)
	box(Vector3(0.26, 0.06, 0.22), Vector3(-3.05, 1.455, -8.61), Palette.ROOF, false, marianne)
	# bureau du maire
	box(Vector3(1.3, 0.75, 0.6), Vector3(2.4, 0.375, -7.45), Palette.WOOD_DARK, true)
	npc("maire", Vector3(2.4, 0, -8.15), 0.0, Color("2f3a5c"), Color("c9c2b8"), {"sash": true, "pants": Color("2f3a5c"), "hair_style": "sides"})
	var flag_node := Node3D.new()  # le drapeau du bureau, sur sa hampe, loin du mur : un objet
	flag_node.name = "Drapeau du maire"
	add_child(flag_node)
	DecorCheck.weld(flag_node)
	cylinder(0.02, 0.02, 1.5, 6, Vector3(2.85, 0.75 + gap, -8.6), Color("d6c9a8"), flag_node)
	var flag := [Palette.BLUE, Palette.WHITE, Palette.RED]
	for i in 3:
		box(Vector3(0.14, 0.32, 0.02), Vector3(2.94 + i * 0.14, 1.3, -8.6), flag[i], false, flag_node)
	for info: Array in [["SECRÉTARIAT", Vector3(0, 1.9, -7.4)], ["SALLE DU CONSEIL", Vector3(-2.4, 1.9, -8.2)],
			["BUREAU DU MAIRE", Vector3(2.4, 1.9, -8.4)], ["ORDINATEUR", Vector3(-1.0, 1.5, -5.2)], ["COURRIER", Vector3(1.35, 1.35, -6.9)]]:
		var l := label(info[0], info[1], 40, Color.WHITE)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_size = 14
		l.outline_modulate = Color("2d55a5")
		l.visible = false
		room_labels.append(l)


## La salle des fêtes, au bord de la RD 12 (fiche 01) : le bureau de vote du dimanche. Un préau ouvert vers la route
## (murs bas, pas de toit : on voit dedans d'en haut). La table, l'urne et les isoloirs ; positions lues par le Scrutin.
const VOTE_TABLE := Vector3(3.0, 0, 6.1)
const BALLOT_BOX := Vector3(3.6, 0.78, 6.1)


func _build_salle_des_fetes() -> void:
	var c := Vector3(3.0, 0, 6.6)
	box(Vector3(4.2, 0.04, 2.8), c + Vector3(0, 0.02, 0), Palette.STONE)
	prop_floor(Vector3(4.2, 0.04, 2.8), c + Vector3(0, 0.02, 0))
	for w: Array in [[Vector3(4.2, 1.1, 0.16), Vector3(0, 0.55, 1.4)], [Vector3(0.16, 1.1, 2.8), Vector3(-2.1, 0.55, 0)],
			[Vector3(0.16, 1.1, 2.8), Vector3(2.1, 0.55, 0)]]:
		box(w[0], c + w[1], Palette.WALL, true)
	for x: float in [-2.0, 2.0]:  # le fronton : « SALLE DES FÊTES » au-dessus de l'entrée
		cylinder(0.08, 0.1, 2.5, 10, c + Vector3(x, 1.25, -1.35), Palette.WOOD_DARK)  # poteaux ronds (visuel B)
		_solid(Vector3(0.18, 2.5, 0.18), c + Vector3(x, 1.25, -1.35))
	box(Vector3(4.2, 0.36, 0.08), c + Vector3(0, 2.55, -1.35), Palette.WOOD_DARK)
	label("SALLE DES FÊTES", c + Vector3(0, 2.55, -1.4), 30, Palette.PAPER).rotation.y = PI  # lisible depuis la route
	box(Vector3(1.3, 0.8, 0.04), Vector3(1.55, 1.05, 5.6), Palette.WHITE)  # le tableau du dépouillement, sur un chevalet
	for x: float in [1.0, 2.1]:
		box(Vector3(0.05, 1.45, 0.05), Vector3(x, 0.72, 5.63), Palette.WOOD_DARK)
	box(Vector3(1.6, 0.74, 0.6), VOTE_TABLE + Vector3(0, 0.37, 0), Palette.WOOD, true)  # la table du bureau de vote
	prop_floor(Vector3(1.6, 0.02, 0.6), VOTE_TABLE + Vector3(0, 0.75, 0))
	box(Vector3(0.36, 0.42, 0.36), BALLOT_BOX + Vector3(0, 0.21, 0), Color("cfe3f2"))  # l'urne transparente
	box(Vector3(0.38, 0.03, 0.38), BALLOT_BOX + Vector3(0, 0.43, 0), Palette.METAL)
	for x: float in [1.6, 2.4]:  # isoloirs : un cadre et un rideau
		box(Vector3(0.7, 1.9, 0.05), Vector3(x, 0.95, 7.75), Palette.METAL)
		box(Vector3(0.68, 1.45, 0.03), Vector3(x, 1.02, 7.3), Palette.RED)


## Les panneaux électoraux officiels devant la mairie (fiche 01) : on y colle les affiches de campagne.
func _build_election_boards() -> void:
	for x: float in [3.7, 4.9]:
		var at := Vector3(x, 0, -3.5)
		for dx: float in [-0.45, 0.45]:
			box(Vector3(0.06, 1.8, 0.06), at + Vector3(dx * 1.15, 0.9, 0), Palette.METAL)
		box(Vector3(1.15, 0.9, 0.04), at + Vector3(0, 1.3, 0), Palette.WHITE, true)
		label("ÉLECTIONS MUNICIPALES", at + Vector3(0, 1.82, 0.03), 15, Palette.BLUE, null, Fonts.text_bold())
		election_boards.append(at)


## Le meuble du courrier, au bout du comptoir (ticket #62) : bannette « départ » (devant) et « arrivée » (derrière).
## Positions lues par le courrier (Mail.TRAYS).
func _build_mail_trays() -> void:
	box(Vector3(0.42, 0.8, 0.92), Vector3(1.35, 0.4, -6.9), Palette.WOOD_DARK, true)
	prop_floor(Vector3(0.42, 0.02, 0.92), Vector3(1.35, 0.81, -6.9))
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
	box(Vector3(1.1, 0.25, 1.1), Vector3(-3.6, 0.125, -2.2), Color("cfc6b6"), true)  # monument aux morts
	box(Vector3(0.7, 0.5, 0.7), Vector3(-3.6, 0.5, -2.2), Color("d9d1c2"))
	var obelisk := cylinder(0.16, 0.28, 2.2, 4, Vector3(-3.6, 1.85, -2.2), Color("e3dccf"))
	obelisk.rotation.y = PI / 4.0
	_bench(Vector3(3.4, 0, -1.2), 0.0)
	_bench(Vector3(-1.7, 0, 0.6), PI)
	_build_calculo()
	npc("", Vector3(2.6, 0, -0.2), -2.4, Palette.ROOF, Color("c9c2b8"), {"hair_style": "bun"})
	npc("", Vector3(3.3, 0, 0.1), -1.9, Color("6aa36f"))
	npc("", Vector3(-8.6, 0, 4.6), 0.6, Color("d9a441"), Color("8a6a4c"), {"hair_style": "bob"})  # électeurs (fiche 01)
	npc("", Vector3(4.6, 0, 9.0), -2.0, Color("9b6fa8"), Color("2f2a26"))
	_build_residents()  # les habitants nommés (data/habitants.json, ticket #123)
	_build_election_boards()
	_build_salle_des_fetes()
	box(Vector3(0.4, 0.7, 0.32), Vector3(-5.6, 0.35, 1.5), Palette.YELLOW, true)  # boîte aux lettres (on pose dessus)
	box(Vector3(0.22, 0.03, 0.02), Vector3(-5.6, 0.52, 1.67), Palette.INK)  # la fente
	prop_floor(Vector3(0.4, 0.02, 0.32), Vector3(-5.6, 0.69, 1.5))  # une chemise posée dessus part au courrier
	for lx: Array in [[-13.0, 1.8], [-8.0, 4.2], [-3.0, 1.8], [2.0, 4.2], [12.0, 1.8], [5.7, -4.0], [8.3, 9.0]]:
		_lamp(Vector3(lx[0], 0, lx[1]))


## M. Calculo, du bureau d'études « Calculo & Associés », et sa camionnette garée sur la place (fiche 02).
func _build_calculo() -> void:
	var van := Node3D.new()
	van.name = "Camionnette"
	van.position = Vector3(-3.9, 0, 0.05)
	van.scale = Vector3.ONE * VAN_SCALE  # à l'échelle des personnages (ticket #116)
	add_child(van)
	VehicleStyle.van(van)  # visuel B : caisse arrondie, capot, phares, pare-chocs, roues à jante (ticket #154)
	Shapes.cbox(van, Vector3(1.4, 0.1, 0.02), Vector3(-0.2, 0.42, 0.495), Palette.BLUE, 0.005)  # bande bleue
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
		options["marche"] = h.has("emploi_du_temps") or h.has("week_end")
		var p := npc(str(h["pnj"]), Vector3(float(at[0]), 0, float(at[1])), float(h["lieu"].get("angle", 0.0)),
			Color(str(a.get("corps", "2d55a5"))), Color(str(a.get("cheveux", "5a3f2c"))), options)
		p.set_meta("habitant", h["id"])
		if h.has("parle"):
			p.add_child(TalkZone.new(str(h["parle"]["replique"]), float(h["parle"].get("rayon", 2.0))))


## Un arbre du visuel B (ticket #155) : un tronc qui s'affine, une branche, un houppier en volumes ronds (le
## feuillage suit les saisons : groupe Ambiance.GROUP_LEAVES, nuance gardée).
func _tree_shape(pos: Vector3, s: float, c: Color, shade: float, rot: float) -> void:
	var g := Node3D.new()  # un arbre : un seul objet (le feuillage se chevauche), rien ne doit flotter (DecorCheck)
	g.name = "Arbre"
	add_child(g)
	DecorCheck.weld(g)
	Shapes.cylinder(g, 0.1, 0.17, 1.4, pos + Vector3(0, 0.7, 0), Palette.TRUNK, 8)
	var branch := Shapes.cbox(g, Vector3(0.5, 0.1, 0.1), pos + Vector3(sin(rot) * 0.15, 1.15, cos(rot) * 0.15), Palette.TRUNK, 0.03)
	branch.rotation = Vector3(0, rot, 0.5)
	var blobs := [[Vector3(0, 0.95 + 0.5 * s, 0), 0.6], [Vector3(0.4, 0.95 + 0.32 * s, 0.15), 0.42],
		[Vector3(-0.36, 0.95 + 0.38 * s, -0.12), 0.44], [Vector3(0.05, 0.95 + 0.9 * s, -0.08), 0.4],
		[Vector3(-0.15, 0.95 + 0.25 * s, 0.38), 0.36]]
	for i in blobs.size():
		var off: Vector3 = (blobs[i][0] as Vector3).rotated(Vector3.UP, rot)
		var leaf := Shapes.sphere(g, float(blobs[i][1]) * s, pos + Vector3(off.x * s, off.y, off.z * s), c, Vector3(1, 0.85, 1))
		leaf.set_meta("nuance", shade + (0.06 if i % 2 else 0.0))
		leaf.add_to_group(Ambiance.GROUP_LEAVES)


func _bench(pos: Vector3, rot_y: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	add_child(g)
	g.name = "Banc"
	DecorCheck.weld(g)  # un banc : un seul objet ; rien ne doit flotter
	for a: float in [-0.46, 0.46]:  # les traverses sous l'assise, sur les pieds
		Shapes.cbox(g, Vector3(0.06, 0.04, 0.34), Vector3(a, 0.315, 0), Palette.METAL, 0.01)
	for k in 3:  # visuel B (ticket #155) : l'assise et le dossier en lattes, les pieds en fonte
		Shapes.cbox(g, Vector3(1.1, 0.05, 0.09), Vector3(0, 0.36, -0.1 + k * 0.1), Palette.WOOD, 0.015)
	for k in 2:
		Shapes.cbox(g, Vector3(1.1, 0.08, 0.04), Vector3(0, 0.53 + k * 0.13, -0.18 - k * 0.03), Palette.WOOD, 0.015).rotation.x = -0.2
	for a: float in [-0.46, 0.46]:
		for z: float in [-1.0, 1.0]:
			Shapes.cbox(g, Vector3(0.05, 0.4, 0.05), Vector3(a, 0.18, z * 0.1), Palette.METAL, 0.015).rotation.x = z * 0.35
		Shapes.cbox(g, Vector3(0.05, 0.4, 0.05), Vector3(a, 0.53, -0.18), Palette.METAL, 0.015).rotation.x = -0.2
		Shapes.cylinder(g, 0.03, 0.03, 0.34, Vector3(a, 0.58, 0.0), Palette.METAL, 10, Vector3(PI / 2.0, 0, 0))
	_solid(Vector3(1.1, 0.7, 0.4), pos + Vector3(0, 0.35, 0), rot_y)


func _lamp(pos: Vector3) -> void:
	var g := Node3D.new()  # un lampadaire : un seul objet ; rien ne doit flotter (DecorCheck)
	g.name = "Lampadaire"
	add_child(g)
	DecorCheck.weld(g)
	# visuel B (ticket #155) : un socle, un fût rond avec ses anneaux, une lanterne coiffée
	Shapes.cylinder(g, 0.12, 0.14, 0.3, pos + Vector3(0, 0.15, 0), Palette.METAL, 12)
	Shapes.cylinder(g, 0.04, 0.06, LAMP_H, pos + Vector3(0, LAMP_H / 2.0 + 0.1, 0), Palette.METAL, 12)
	for k in 3:
		Shapes.cylinder(g, 0.07, 0.07, 0.04, pos + Vector3(0, 0.5 + k * 0.7, 0), Palette.METAL.lightened(0.15), 12)
	Shapes.cylinder(g, 0.16, 0.08, 0.32, pos + Vector3(0, LAMP_H + 0.3, 0), Palette.METAL, 6)
	Shapes.cylinder(g, 0.12, 0.12, 0.2, pos + Vector3(0, LAMP_H + 0.12, 0), Color("ffe6a3"), 6)
	Shapes.cylinder(g, 0.0, 0.2, 0.16, pos + Vector3(0, LAMP_H + 0.54, 0), Palette.METAL, 6)
	Shapes.sphere(g, 0.05, pos + Vector3(0, LAMP_H + 0.66, 0), Palette.METAL)
	_solid(Vector3(0.15, LAMP_H, 0.15), pos + Vector3(0, LAMP_H / 2.0, 0))


func _build_nature() -> void:
	for t: Array in [[-6.5, -3], [-8, -1], [-7.2, 5.5], [-11, 0], [-4.5, 7.5], [4.8, -6.5], [5.2, -9.5], [12.5, -5],
			[13.5, 6.5], [-13, -6], [0.8, 12.3], [4, 13], [11, 12], [-10.5, 12], [14.5, 0]]:
		var pos := Vector3(t[0], 0, t[1])
		var s := (0.8 + _rng.randf() * 0.5) * TREE_SCALE
		var i := _rng.randi() % Palette.LEAVES.size()
		var c: Color = Palette.LEAVES[i]
		var shade: float = [0.0, 0.1, -0.08][i]  # nuance gardée quand la saison recolore le feuillage
		var low_rot := _rng.randf() * 1.5
		_rng.randf()  # (le tirage de l'ancien houppier du haut : le même hasard partout, mêmes arbres qu'avant)
		_tree_shape(pos, s, c, shade, low_rot)
		# fleurs ou fruits de saison : quelques petits cubes posés sur le feuillage (cachés par défaut)
		for k in 3:
			var a := low_rot + k * TAU / 3.0 + 0.4
			var dot := box(Vector3(0.12, 0.12, 0.12), pos + Vector3(sin(a) * 0.5 * s, 0.95 + (0.62 + 0.25 * k) * s, cos(a) * 0.5 * s),
				Palette.WHITE, false, null, a)
			dot.visible = false
			dot.add_to_group(Ambiance.GROUP_ACCENT)
		# branches nues (novembre), cachées par défaut
		var branches := Node3D.new()
		branches.position = pos + Vector3(0, 1.0, 0)
		branches.rotation.y = low_rot
		branches.visible = false
		branches.add_to_group(Ambiance.GROUP_BRANCHES)
		add_child(branches)
		box(Vector3(0.1, 0.8 * s, 0.1), Vector3(0, 0.4 * s, 0), Palette.TRUNK, false, branches)
		for b: Array in [[-0.5, 0.0], [0.55, 0.3], [0.45, -0.4]]:
			var arm := box(Vector3(0.07, 0.55 * s, 0.07), Vector3(sin(b[0]) * 0.18 * s, 0.35 * s, b[1] * 0.2 * s), Palette.TRUNK, false, branches)
			arm.rotation = Vector3(b[1] * 0.8, 0, -b[0])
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
		HouseStyle.build(house, w, d, h[3], house_mailboxes.size())
		_solid(Vector3(w, HOUSE_H, d), pos + Vector3(0, HOUSE_H / 2.0, 0))
		# boîte aux lettres devant la maison, à côté de la porte (ticket #78) : un tract posé dessus est distribué
		var mb := pos + Vector3(0.75, 0, d / 2.0 + 0.45)
		box(Vector3(0.05, 0.6, 0.05), mb + Vector3(0, 0.3, 0), Palette.WOOD_DARK)
		box(Vector3(0.34, 0.22, 0.26), mb + Vector3(0, 0.71, 0), Palette.YELLOW, true)
		prop_floor(Vector3(0.34, 0.02, 0.26), mb + Vector3(0, 0.81, 0))
		house_mailboxes.append(mb + Vector3(0, 0.82, 0))


func _build_crossroads() -> void:
	for i in 8:  # cônes autour du futur giratoire
		var a := TAU * i / 8.0
		var p := Vector3(ROAD_X + cos(a) * 2.2, 0, ROAD_Z + sin(a) * 2.2)
		box(Vector3(0.3, 0.04, 0.3), p + Vector3(0, 0.07, 0), Color("2a2118"))
		cylinder(0.03, 0.16, 0.5, 12, p + Vector3(0, 0.33, 0), Palette.ORANGE)  # cône arrondi, bande blanche (visuel B)
		cylinder(0.085, 0.1, 0.08, 12, p + Vector3(0, 0.36, 0), Palette.WHITE)
	var sign := Node3D.new()
	sign.position = Vector3(10.6, 0, 7.4)
	sign.rotation.y = -0.5
	add_child(sign)
	for x: float in [-0.5, 0.5]:
		cylinder(0.035, 0.035, 2.1, 4, Vector3(x, 1.05, 0), Color("a07e58"), sign)
	box(Vector3(1.2, 0.7, 0.05), Vector3(0, 1.75, 0), Palette.PAPER, false, sign)
	box(Vector3(1.2, 0.12, 0.052), Vector3(0, 2.04, 0), Palette.BLUE, false, sign)
	label("COMMUNE DE BOURG-LES-DOSSIERS", Vector3(0, 2.04, 0.03), 13, Color.WHITE, sign)
	label("PROJET DE GIRATOIRE", Vector3(0, 1.91, 0.03), 22, Palette.BLUE, sign)
	label("Maître d'ouvrage : la Commune\nCarrefour RD 12 / VC 3\nMontant estimé : 1 240 000 € TTC\nFinancement : en attente",
		Vector3(0, 1.68, 0.03), 13, Color("2a2118"), sign, Fonts.text())
	_solid(Vector3(1.2, 2.1, 0.3), Vector3(10.6, 1.05, 7.4), -0.5)
	for s: Array in [[ROAD_X - ROAD_W / 2.0 - 0.2, ROAD_Z - ROAD_W / 2.0 - 0.2, PI], [ROAD_X + ROAD_W / 2.0 + 0.2, ROAD_Z + ROAD_W / 2.0 + 0.2, 0.0]]:
		var g := Node3D.new()
		g.position = Vector3(s[0], 0, s[1])
		g.rotation.y = s[2]
		add_child(g)
		cylinder(0.03, 0.03, 1.7, 4, Vector3(0, 0.85, 0), Color("c9c2b8"), g)
		var plate := cylinder(0.25, 0.25, 0.03, 8, Vector3(0, 1.8, 0.04), Color("c8372d"), g)
		plate.name = "PlaqueStop"
		# d'abord tourner l'octogone sur son axe, ensuite le redresser face à la route
		plate.basis = Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI / 8.0)
		label("STOP", Vector3(0, 1.8, 0.07), 30, Color.WHITE, g, Fonts.title()).name = "TexteStop"
		_solid(Vector3(0.12, 1.8, 0.12), Vector3(s[0], 0.9, s[1]))


func _build_cabane() -> void:
	box(Vector3(2.6, 2.1, 1.3), Vector3(10.8, 1.05, -1.6), Color("ece6da"), true)
	box(Vector3(2.62, 0.18, 1.32), Vector3(10.8, 1.9, -1.6), Palette.BLUE)
	var shed := Node3D.new()  # un petit toit de tuiles (visuel B)
	shed.position = Vector3(10.8, 0, -1.6)
	add_child(shed)
	HouseStyle.roof(shed, 2.6, 1.3, 2.1, 0.5)
	box(Vector3(0.5, 0.45, 0.04), Vector3(11.6, 1.3, -0.94), Palette.WINDOW)
	box(Vector3(1.5, 0.28, 0.02), Vector3(10.3, 1.3, -0.94), Palette.BLUE)
	label("TP DUBÉTON & FILS", Vector3(10.3, 1.3, -0.92), 30, Color.WHITE)
	cylinder(0.0, 0.7, 0.6, 6, Vector3(13.1, 0.3, -1.4), Color("d9c08a"))  # tas de sable
	_solid(Vector3(1, 0.6, 1), Vector3(13.1, 0.3, -1.4))
	box(Vector3(0.9, 0.15, 0.9), Vector3(12.8, 0.08, 0.2), Color("b98856"), true)
	box(Vector3(0.9, 0.15, 0.9), Vector3(12.8, 0.24, 0.2), Color("b98856"), false, null, 0.2)


# ---------------------------------------------------------------- nouveaux lieux (ticket #130, fiche 12)

var buildings := {}  ## nom -> Building (église, boulangerie, café-tabac)


## L'église et son clocher au nord, la boulangerie à l'ouest et le café-tabac à l'est, au bord de la RD 12 ; des
## chemins de pierre jusqu'aux portes. Tout est visitable (vue en coupe), à l'échelle des personnages.
func _build_new_places() -> void:
	# l'église, porte vers le village (au sud)
	var church := _building("Eglise", Vector3(-11.0, 0, -17.5), 0.0, Vector2(5.5, 7.5), 3.4, Color("e6dccb"), Palette.ROOF_DARK, "")
	for row in 5:  # les bancs, de part et d'autre de l'allée
		for s: float in [-1.0, 1.0]:
			box(Vector3(1.8, 0.45, 0.4), Vector3(s * 1.5, 0.225, -1.6 + row * 1.1), Palette.WOOD_DARK, false, church.inside)
	box(Vector3(1.6, 0.9, 0.8), Vector3(0, 0.45, -3.0), Palette.STONE, false, church.inside)  # l'autel
	var gap := HouseStyle.GAP  # chaque pièce posée sur son support (ticket #167)
	box(Vector3(1.9, 0.06, 1.0), Vector3(0, 0.93 + gap, -3.0), Palette.WHITE, false, church.inside)
	for x: float in [-1.0, 1.0]:  # deux cierges, sur la nappe
		cylinder(0.04, 0.04, 0.3, 6, Vector3(x * 0.6, 0.96 + 2.0 * gap + 0.15, -3.0), Palette.PAPER, church.inside)
	_solid(Vector3(1.6, 0.9, 0.8), Vector3(-11.0, 0.45, -20.5))
	_church_tower(Vector3(-15.75, 0, -14.6))  # le clocher, à côté de la façade, hors de l'avancée du toit
	var church_face := -17.5 + 3.75 + Building.WALL_T / 2.0
	_path(Vector3(-11.0, 0, church_face), -9.0)  # le chemin jusqu'au village
	# la boulangerie, porte vers la RD 12
	var bakery := _building("Boulangerie", Vector3(-17.0, 0, 7.0), PI, Vector2(5.0, 4.0), 2.6, Color("f3e2c4"), Palette.ROOF, "BOULANGERIE")
	box(Vector3(3.0, 0.95, 0.6), Vector3(0, 0.475, 0.2), Palette.WOOD, false, bakery.inside)  # le comptoir
	box(Vector3(3.0, 0.05, 0.65), Vector3(0, 0.975 + gap, 0.2), Color("e3cda5"), false, bakery.inside)
	for i in 6:  # baguettes et pains sur le comptoir
		var bread := box(Vector3(0.5 if i % 2 == 0 else 0.22, 0.08, 0.1 if i % 2 == 0 else 0.22), Vector3(-1.2 + i * 0.48, 1.0 + 2.0 * gap + 0.04, 0.2),
			Color("d9a441"), false, bakery.inside)
		bread.rotation.y = 0.3 * (i % 3)
	var shelf := box(Vector3(4.2, 1.6, 0.35), Vector3(0, 0.8, -1.7), Palette.WOOD_DARK, false, bakery.inside)  # l'étagère du fond
	shelf.name = "Etagere"
	for i in 8:  # les baguettes debout, plantées dans la panière du haut de l'étagère
		var stick := box(Vector3(0.12, 0.6, 0.12), Vector3(-1.75 + i * 0.5, 1.6 + 0.24, -1.7), Color("d9a441"), false, bakery.inside)
		stick.rotation.z = 0.25
		DecorCheck.embed(stick, "Etagere", 0.12)
	_solid_local(bakery, Vector3(3.0, 0.95, 0.6), Vector3(0, 0.475, 0.2))
	_path(Vector3(-17.0, 0, 7.0 - 2.0 - Building.WALL_T / 2.0), 3.9)
	# le café-tabac, porte vers la RD 12, et sa terrasse
	var cafe := _building("Cafe", Vector3(17.0, 0, 7.2), PI, Vector2(5.5, 4.2), 2.6, Color("dfe8d0"), Palette.ROOF, "CAFÉ · TABAC")
	box(Vector3(0.5, 1.05, 3.0), Vector3(-2.0, 0.525, -0.2), Palette.WOOD_DARK, false, cafe.inside)  # le zinc
	box(Vector3(0.6, 0.05, 3.1), Vector3(-2.0, 1.075 + gap, -0.2), Palette.METAL.lightened(0.4), false, cafe.inside)
	_solid_local(cafe, Vector3(0.5, 1.05, 3.0), Vector3(-2.0, 0.525, -0.2))
	for t: Vector2 in [Vector2(0.6, -0.8), Vector2(1.6, 0.8)]:  # deux tables dedans
		_cafe_table(Vector3(t.x, 0, t.y), cafe.inside)
	var cafe_face := 7.2 - 2.1 - Building.WALL_T / 2.0  # la façade du café regarde vers -z
	var tabac := Node3D.new()  # la carotte du tabac (losange rouge), contre la façade, au-dessus d'une fenêtre
	tabac.name = "Carotte"
	tabac.position = Vector3(18.71, 2.2, cafe_face - gap - 0.03)
	add_child(tabac)
	box(Vector3(0.36, 0.36, 0.06), Vector3.ZERO, Palette.RED, false, tabac).rotation.z = PI / 4.0
	for t: Vector2 in [Vector2(15.4, 4.5), Vector2(18.6, 4.5)]:  # la terrasse, au bord de la route
		_cafe_table(Vector3(t.x, 0, t.y), self)
	_path(Vector3(17.0, 0, cafe_face), 4.4)
	_build_departement()
	for tr: Array in [[-20.5, -10.0], [-17.0, -19.0], [-2.5, -21.0], [20.0, -6.0], [12.0, -19.0], [-21.0, 15.0], [20.5, 14.0],
			[2.0, 21.5], [-9.0, 21.0], [14.0, 19.5]]:  # quelques arbres de plus autour
		_extra_tree(Vector3(tr[0], 0, tr[1]))


## La Maison du Département, tout au bout de la RD 12 vers l'ouest (ticket #104, fiche 02) : le bureau de Mme Bitumier,
## son règlement de voirie de 400 pages, et un panneau de giratoire au mur (elle adore les ronds-points).
const DEPARTEMENT := Vector3(-22.0, 0, -1.6)


func _build_departement() -> void:
	var gap := HouseStyle.GAP
	var b := _building("MaisonDuDepartement", DEPARTEMENT, 0.0, Vector2(5.0, 3.6), 2.8, Color("d8e2ec"), Palette.ROOF_DARK,
		"MAISON DU DÉPARTEMENT")
	var desk := box(Vector3(1.6, 0.75, 0.6), Vector3(0, 0.375, -0.4), Palette.WOOD_DARK, false, b.inside)  # le bureau
	desk.name = "Bureau"
	_solid_local(b, Vector3(1.6, 0.75, 0.6), Vector3(0, 0.375, -0.4))
	var rules := box(Vector3(0.14, 0.34, 0.3), Vector3(0.5, 0.75 + gap + 0.17, -0.45), Palette.BLUE, false, b.inside)
	rules.name = "Reglement de voirie"  # 400 pages
	box(Vector3(0.3, 0.02, 0.22), Vector3(-0.3, 0.75 + gap + 0.01, -0.35), Palette.PAPER, false, b.inside)  # un formulaire
	var back := -1.8 + Building.WALL_T / 2.0  # la face intérieure du mur du fond
	var sign_node := Node3D.new()  # le panneau de giratoire, accroché au mur du fond : un objet
	sign_node.name = "Panneau giratoire"
	sign_node.position = Vector3(0, 1.75, back + gap)
	b.inside.add_child(sign_node)
	DecorCheck.weld(sign_node)
	var disc := cylinder(0.32, 0.32, 0.03, 20, Vector3(0, 0, 0.015), Palette.BLUE, sign_node)
	disc.rotation.x = PI / 2.0
	for i in 3:  # les trois flèches blanches du giratoire, peintes sur le disque
		var arrow := box(Vector3(0.05, 0.16, 0.012), Vector3(sin(i * TAU / 3.0) * 0.15, cos(i * TAU / 3.0) * 0.15, 0.036), Palette.WHITE, false, sign_node)
		arrow.rotation.z = -i * TAU / 3.0 + PI / 2.0
	npc("bitumier", DEPARTEMENT + Vector3(0, 0, -1.15), 0.0, Color("6d5f8a"), Color("b8b0a6"), {"hair_style": "bun", "glasses": true})
	_path(Vector3(DEPARTEMENT.x, 0, DEPARTEMENT.z + 1.8 + Building.WALL_T / 2.0), 1.6)  # jusqu'à la RD 12


func _building(n: String, at: Vector3, yaw: float, footprint: Vector2, h: float, wall: Color, roof_c: Color, sign: String) -> Building:
	var b := Building.new(n, at, yaw, footprint, h)
	b.village = self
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


## Un chemin de pierre posé sur le sol, de la porte (`door` : le pied de la façade) jusqu'à z = `to_z`.
func _path(door: Vector3, to_z: float) -> void:
	var gap := HouseStyle.GAP
	var from_z := door.z + gap * signf(to_z - door.z)
	var p := box(Vector3(1.36, 0.04, absf(to_z - from_z)), Vector3(door.x, 0.02, (from_z + to_z) / 2.0), Palette.STONE)
	p.name = "Chemin"


## Le clocher (un objet : la tour, ses cordons et sa flèche), sa porte et son abat-son en arche, son horloge.
func _church_tower(at: Vector3) -> void:
	var gap := HouseStyle.GAP
	var tw := Node3D.new()
	tw.name = "Clocher"
	tw.position = at
	add_child(tw)
	DecorCheck.weld(tw)
	box(Vector3(2.2, 7.0, 2.2), Vector3(0, 3.5, 0), Color("e6dccb"), false, tw)
	_solid(Vector3(2.2, 7.0, 2.2), at + Vector3(0, 3.5, 0))
	for y: float in [3.0, 6.6]:  # les cordons de pierre
		box(Vector3(2.36, 0.14, 2.36), Vector3(0, y, 0), Palette.STONE, false, tw)
	cylinder(0.0, 1.7, 2.4, 4, Vector3(0, 7.0 + gap + 1.2, 0), Palette.ROOF_DARK, tw).rotation.y = PI / 4.0  # la flèche
	var face := at.z + 1.1 + gap
	for part: Array in [["Porte du clocher", 0.0, Vector3(1.0, 1.5, 0.06), 0.5, Palette.WOOD_DARK],
			["Abat-son", 4.75, Vector3(0.7, 0.7, 0.06), 0.35, Palette.INK]]:
		var g := Node3D.new()  # une ouverture en arche (un objet : le vantail, son arche et l'arc de pierre)
		g.name = str(part[0])
		g.position = Vector3(at.x, float(part[1]), face)
		add_child(g)
		DecorCheck.weld(g)
		var sz: Vector3 = part[2]
		var r: float = part[3]
		box(sz, Vector3(0, sz.y / 2.0, 0.03), part[4], false, g)
		Shapes.node(Shapes.half_disc(r, 0.06, 14), Vector3(0, sz.y, 0.03), part[4], g)
		Shapes.node(Shapes.half_disc(r + 0.12, 0.04, 14), Vector3(0, sz.y, 0.02), Palette.STONE, g)
	var clock := cylinder(0.18, 0.18, 0.04, 16, Vector3(at.x, 4.4, face + 0.02), Palette.PAPER)  # l'horloge
	clock.rotation.x = PI / 2.0
	clock.name = "Horloge du clocher"


func _cafe_table(at: Vector3, parent: Node3D) -> void:
	var t := Node3D.new()  # une table (pied et plateau : un objet) et deux chaises
	t.name = "Table"
	parent.add_child(t)
	DecorCheck.weld(t)
	cylinder(0.04, 0.06, 0.72, 6, at + Vector3(0, 0.36, 0), Palette.METAL, t)
	cylinder(0.38, 0.38, 0.04, 10, at + Vector3(0, 0.74, 0), Palette.WHITE, t)
	for s: float in [-1.0, 1.0]:  # deux chaises, de part et d'autre (le long de la route, en terrasse)
		box(Vector3(0.36, 0.42, 0.36), at + Vector3(s * 0.62, 0.21, 0), Palette.BLUE, false, parent)


func _extra_tree(pos: Vector3) -> void:
	var s := (0.9 + _rng.randf() * 0.4) * TREE_SCALE
	var c: Color = Palette.LEAVES[_rng.randi() % Palette.LEAVES.size()]
	var r := _rng.randf()
	_rng.randf()
	_tree_shape(pos, s, c, 0.0, r * 3.0)
	_solid(Vector3(0.4, 2.2, 0.4), pos + Vector3(0, 1.1, 0))
