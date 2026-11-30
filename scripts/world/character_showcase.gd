class_name CharacterShowcase
extends Node3D
## MAQUETTE à valider : vitrine des personnages (`--vitrine-perso=VUE`), pour comparer les niveaux de détail
## (PersonDetails). Vues :
##   groupe     l'équipe et deux PNJ, au niveau `--perso=N`, avec plusieurs expressions ;
##   gros-plan  le maire et la secrétaire générale à chaque niveau (actuel, 1, 2, 3) ;
##   marche     de profil, au niveau N : la marche décomposée (5 instants) et « porter une pile » ;
##   proportions  actuel, niveau 3, niveau 3 « grand », à côté d'une table (0,74 m) et d'un mur de maison (1,6 m) ;
##   anim       l'équipe qui marche sur place, actuel à gauche, niveau N à droite : une image par pas de temps
##              dans `--images=DOSSIER` (pour en faire une animation).
## Avec `--screenshot=chemin.png` : capture puis quitte.

const LEVEL_NAMES := ["Actuel", "Niveau 1", "Niveau 2", "Niveau 3"]
const ANIM_FRAMES := 24

var view := "groupe"
var level := 3
var shot := ""
var images := ""
var tall := false  ## --grand : proportions « grand » pour les niveaux 1 à 3
var _walkers: Array = []  ## [modèle, décalage de phase]
var _frame := 0
var _camera: Camera3D


func _init(args: Dictionary) -> void:
	name = "VitrinePerso"
	view = str(args.get("vitrine-perso", "groupe"))
	level = int(args.get("perso", 3))
	shot = str(args.get("screenshot", ""))
	tall = args.has("grand")
	images = str(args.get("images", ""))


func _ready() -> void:
	var ground := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(40, 0.2, 40)
	ground.mesh = mesh
	ground.position.y = -0.1
	ground.material_override = Painted.material(Palette.STONE)
	add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	match view:
		"gros-plan": _close_up()
		"marche": _walk_sheet()
		"anim": _anim()
		"proportions": _proportions()
		_: _group()


func _person(role: String, lvl: int, pos: Vector3, yaw := 0.0, expression := "content") -> PersonModel:
	PersonModel.default_detail = lvl
	PersonModel.default_tall = tall
	var m := PersonModel.new()
	if role.begins_with("pnj"):
		_npc(m, role)
	else:
		m.apply_role(role)
	m.expression = expression
	m.position = pos
	m.rotation.y = yaw
	add_child(m)
	return m


## Deux habitants (tenue libre) : une voisine et un conseiller à lunettes.
func _npc(m: PersonModel, kind: String) -> void:
	if kind == "pnj1":
		m.body_color = Palette.ROOF
		m.pants_color = Palette.WINDOW
		m.hair_color = Color("8a5a3a")
		m.hair_style = "bob"
		m.skin_color = Palette.SKINS[2]
	else:
		m.body_color = Palette.LEAVES[2]
		m.pants_color = Palette.METAL
		m.hair_color = Palette.MAYOR_HAIR
		m.hair_style = "short"
		m.glasses = true
		m.skin_color = Palette.SKINS[1]


func _label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Fonts.title()
	l.font_size = 48
	l.pixel_size = 0.004
	l.modulate = Palette.INK
	l.outline_size = 0
	l.position = pos
	add_child(l)


func _group() -> void:
	var cast := [["maire", "content"], ["secretaire", "content"], ["agent", "fier"], ["adjoint", "content"],
		["pnj1", "enerve"], ["pnj2", "panique"]]
	for i in cast.size():
		_person(cast[i][0], level, Vector3((i - 2.5) * 0.85, 0, 0), 0.0, cast[i][1])
	_look(Vector3(0.0, 1.2, 4.2), Vector3(0, 0.55, 0))


func _close_up() -> void:
	for lvl in 4:
		var x := (lvl - 1.5) * 1.75
		_person("maire", lvl, Vector3(x - 0.38, 0, 0), 0.12)
		_person("secretaire", lvl, Vector3(x + 0.38, 0, 0), -0.12)
		_label(LEVEL_NAMES[lvl], Vector3(x, 1.35, 0))
	_look(Vector3(0.0, 1.15, 5.6), Vector3(0, 0.6, 0))


## Une rangée, au niveau `--perso=N` : la marche décomposée (5 instants), puis « porter une pile ».
func _walk_sheet() -> void:
	for i in 5:
		var m := _person("agent", level, Vector3((i - 3) * 1.1, 0, 0), PI / 2.0)
		_walkers.append([m, i * PI / 4.0, 1.0])
	var c := _person("secretaire", level, Vector3(2.75, 0, 0), PI / 2.0)
	c.hold = 2
	_stack(c)
	_camera.fov = 27.0
	_look(Vector3(-0.3, 1.2, 8.0), Vector3(-0.3, 0.5, 0))


func _anim() -> void:
	var roles := ["maire", "secretaire", "agent", "adjoint"]
	var cam := Vector3(0.0, 2.6, 6.4)
	for side in 2:
		var lvl := 0 if side == 0 else level
		for i in 4:
			var pos := Vector3((side * 2 - 1) * 2.2 + (i % 2 - 0.5) * 1.1, 0, (i / 2) * 1.3 - 0.7)
			var yaw := atan2(cam.x - pos.x, cam.z - pos.z) + 0.5  # de trois quarts, vers la caméra
			var m := _person(roles[i], lvl, pos, yaw)
			_walkers.append([m, i * 0.8, 1.0])
		_label(LEVEL_NAMES[lvl], Vector3((side * 2 - 1) * 2.2, 1.6, -1.2))
	_look(cam, Vector3(0, 0.45, 0))


func _proportions() -> void:
	var variants := [[0, false, "Actuel"], [3, false, "Niveau 3"], [3, true, "Niveau 3, grand"]]
	for v in 3:
		var x := (v - 1) * 2.3
		tall = variants[v][1]
		_person("maire", variants[v][0], Vector3(x - 0.45, 0, 0.2), 0.15)
		_person("agent", variants[v][0], Vector3(x + 0.35, 0, 0.2), -0.15, "fier")
		_prop_box(Vector3(0.7, 0.74, 0.5), Vector3(x + 0.05, 0.37, -0.6), Palette.WOOD)  # une table du village
		_label(str(variants[v][2]), Vector3(x, 2.05, -1.0))
	_prop_box(Vector3(8.0, 1.6, 0.3), Vector3(0, 0.8, -1.6), Palette.WALL)  # le mur d'une maison du village
	_prop_box(Vector3(0.6, 1.25, 0.05), Vector3(-1.2, 0.625, -1.43), Palette.WOOD_DARK)  # sa porte
	_prop_box(Vector3(0.6, 1.25, 0.05), Vector3(2.4, 0.625, -1.43), Palette.WOOD_DARK)
	_look(Vector3(0.0, 1.5, 6.5), Vector3(0, 0.8, 0))


func _prop_box(size: Vector3, pos: Vector3, color: Color) -> void:
	var b := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	b.mesh = mesh
	b.material_override = Painted.material(color)
	b.position = pos
	add_child(b)


## Une pile de dossiers dans les bras (visuel seulement).
func _stack(m: PersonModel) -> void:
	for k in 3:
		var b := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.34, 0.05, 0.26)
		b.mesh = mesh
		b.material_override = Painted.material(Palette.FOLDERS[k])
		b.position = Vector3(0, 0.52 + k * 0.055, 0.32)
		b.rotation.y = (k - 1) * 0.08
		m.add_child(b)


func _look(from: Vector3, at: Vector3) -> void:
	_camera.position = from
	_camera.look_at(at)


func _process(_delta: float) -> void:
	_frame += 1
	for w: Array in _walkers:
		var m: PersonModel = w[0]
		var phase: float = w[1] + (_frame * 0.45 if view == "anim" else 0.0)
		m.animate_walk(phase, w[2])
	if view == "anim" and images != "":
		if _frame > 3 and _frame <= ANIM_FRAMES + 3:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(images.path_join("%02d.png" % (_frame - 4)))
		elif _frame > ANIM_FRAMES + 3:
			get_tree().quit()
	elif shot != "" and _frame == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		Log.info("outils", "Capture enregistrée : " + shot)
		get_tree().quit()
