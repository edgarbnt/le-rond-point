class_name CharacterShowcase
extends Node3D
## Vitrine des personnages (`--vitrine-perso=VUE`), hors du village, pour juger leur dessin et leurs mouvements
## (née de la maquette #114). Vues :
##   groupe     l'équipe et deux habitants, avec plusieurs expressions ;
##   gros-plan  le maire et la secrétaire générale de près ;
##   marche     de profil : la marche décomposée (5 instants) et « porter une pile » ;
##   anim       l'équipe qui marche sur place : une image par pas de temps dans `--images=DOSSIER`.
## Avec `--screenshot=chemin.png` : capture puis quitte.

const ANIM_FRAMES := 24

var view := "groupe"
var shot := ""
var images := ""
var _walkers: Array = []  ## [modèle, décalage de phase]
var _frame := 0
var _camera: Camera3D


func _init(args: Dictionary) -> void:
	name = "VitrinePerso"
	view = str(args.get("vitrine-perso", "groupe"))
	shot = str(args.get("screenshot", ""))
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
		_: _group()


func _person(role: String, pos: Vector3, yaw := 0.0, expression := "content") -> PersonModel:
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


func _group() -> void:
	var cast := [["maire", "content"], ["secretaire", "content"], ["agent", "fier"], ["adjoint", "content"],
		["pnj1", "enerve"], ["pnj2", "panique"]]
	for i in cast.size():
		_person(cast[i][0], Vector3((i - 2.5) * 0.85, 0, 0), 0.0, cast[i][1])
	_look(Vector3(0.0, 1.3, 4.6), Vector3(0, 0.7, 0))


func _close_up() -> void:
	_person("maire", Vector3(-0.38, 0, 0), 0.15)
	_person("secretaire", Vector3(0.38, 0, 0), -0.15)
	_camera.fov = 30.0
	_look(Vector3(0.0, 1.2, 3.4), Vector3(0, 0.8, 0))


func _walk_sheet() -> void:
	for i in 5:
		var m := _person("agent", Vector3((i - 3) * 1.1, 0, 0), PI / 2.0)
		_walkers.append([m, i * PI / 4.0])
	var c := _person("secretaire", Vector3(2.75, 0, 0), PI / 2.0)
	c.hold = 2
	_stack(c)
	_camera.fov = 27.0
	_look(Vector3(-0.3, 1.2, 8.0), Vector3(-0.3, 0.6, 0))


func _anim() -> void:
	var roles := ["maire", "secretaire", "agent", "adjoint"]
	var cam := Vector3(0.0, 2.4, 5.2)
	for i in 4:
		var pos := Vector3((i % 2 - 0.5) * 1.3, 0, (i / 2) * 1.3 - 0.7)
		var m := _person(roles[i], pos, atan2(cam.x - pos.x, cam.z - pos.z) + 0.5)
		_walkers.append([m, i * 0.8])
	_look(cam, Vector3(0, 0.6, 0))


## Une pile de dossiers dans les bras (visuel seulement, à la hauteur de Player.STACK_BASE).
func _stack(m: PersonModel) -> void:
	for k in 3:
		var b := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.34, 0.05, 0.26)
		b.mesh = mesh
		b.material_override = Painted.material(Palette.FOLDERS[k])
		b.position = Vector3(0, Player.STACK_BASE + 0.025 + k * 0.055, Player.STACK_AHEAD)
		b.rotation.y = (k - 1) * 0.08
		m.add_child(b)


func _look(from: Vector3, at: Vector3) -> void:
	_camera.position = from
	_camera.look_at(at)


func _process(_delta: float) -> void:
	_frame += 1
	for w: Array in _walkers:
		var m: PersonModel = w[0]
		m.animate_walk(float(w[1]) + (_frame * 0.45 if view == "anim" else 0.0), 1.0)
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
