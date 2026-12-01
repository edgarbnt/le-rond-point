class_name Building
extends Node3D
## Un bâtiment visitable du village (ticket #130) : murs avec une porte, toit, enseigne, et vue en coupe quand le
## joueur local entre (les murs s'abaissent, le toit disparaît, la caméra monte), comme la mairie.
## L'intérieur (comptoir, bancs…) est construit par le village dans `inside` ; ce qui doit disparaître avec le toit va
## dans `roof`. Repère local : la porte est sur la face avant (+z), centrée.

const WALL_T := 0.16

var size := Vector2(5, 4)  ## largeur (x), profondeur (z)
var height := 2.6
var door_width := 1.4
var wall_color := Palette.WALL
var roof_color := Palette.ROOF
var sign_text := ""
var shutters := Color.TRANSPARENT  ## couleur des volets (transparent : pas de volets)
const ROOF_H := 1.3
var walls: Node3D  ## abaissés quand on est dedans
var roof: Node3D  ## caché quand on est dedans
var inside: Node3D  ## l'intérieur (toujours visible)
var village: Village
var _tween: Tween


func _init(building_name: String, at: Vector3, yaw: float, footprint: Vector2, wall_h := 2.6) -> void:
	name = building_name
	position = at
	rotation.y = yaw
	size = footprint
	height = wall_h


## Construit les murs, le toit et l'enseigne (à appeler une fois dans l'arbre, avec `village` renseigné).
func build() -> void:
	walls = _child("Murs")
	roof = _child("Toit")
	inside = _child("Interieur")
	var hw := size.x / 2.0
	var hd := size.y / 2.0
	var gap := HouseStyle.GAP
	# construit par accroche (ticket #167) : le plancher affleure le sol, les murs forment un objet soudé, chaque
	# pièce est posée contre la face extérieure des murs ou sur le dessus de son support (contrôle : DecorCheck)
	var floor_m := village.box(Vector3(size.x, 0.06, size.y), Vector3(0, -0.028, 0), Palette.FLOOR_WOOD, false, inside)
	floor_m.name = "Plancher"
	DecorCheck.embed(floor_m, "Maconnerie", 0.07)
	var masonry := Node3D.new()
	masonry.name = "Maconnerie"
	walls.add_child(masonry)
	DecorCheck.weld(masonry)
	_wall(masonry, Vector2(-hw, -hd), Vector2(hw, -hd))  # fond
	_wall(masonry, Vector2(-hw, -hd), Vector2(-hw, hd))
	_wall(masonry, Vector2(hw, -hd), Vector2(hw, hd))
	_wall(masonry, Vector2(-hw, hd), Vector2(-door_width / 2.0, hd))  # façade, de part et d'autre de la porte
	_wall(masonry, Vector2(door_width / 2.0, hd), Vector2(hw, hd))
	var face := hd + WALL_T / 2.0  # la face extérieure de la façade
	var outer := Vector2(size.x + WALL_T, size.y + WALL_T)  # l'emprise extérieure des murs
	# visuel B « formes et courbes » (ticket #153) : encadrement de porte en pierre et linteau devant le mur, corniche,
	# pignons, toit à tuiles rondes, fenêtres en arche, enseigne biseautée sur le linteau, soubassement (sauf la porte)
	var jamb_h := height - 0.45
	var jamb_x := door_width / 2.0 + 0.08
	for s: float in [-1.0, 1.0]:
		Shapes.cbox(walls, Vector3(0.16, jamb_h, 0.12), Vector3(s * jamb_x, jamb_h / 2.0, face + 0.06 + gap), Palette.STONE, 0.03).name = "Piedroit%d" % (s + 1)
	var lintel_h := height - jamb_h - 2.0 * gap
	var lintel := Shapes.cbox(roof, Vector3(door_width + 0.32, lintel_h, 0.12), Vector3(0, jamb_h + gap + lintel_h / 2.0, face + 0.06 + gap), wall_color, 0.03)
	lintel.name = "Linteau"
	HouseStyle._plinth(walls, outer.x, outer.y, jamb_x + 0.08 + gap)
	var top := HouseStyle.cornice(roof, outer.x, outer.y, height)
	HouseStyle.gables(roof, outer.x, outer.y, top, ROOF_H, wall_color)
	HouseStyle.roof(roof, outer.x, outer.y, top, ROOF_H, roof_color, roof_color.darkened(0.15))
	if sign_text != "":
		var sign_z := face + 0.12 + 2.0 * gap + 0.025
		var sign_y := jamb_h + gap + lintel_h / 2.0
		Shapes.cbox(roof, Vector3(maxf(1.4, sign_text.length() * 0.16), 0.3, 0.05), Vector3(0, sign_y, sign_z), Palette.PAPER, 0.015).name = "Enseigne"
		village.label(sign_text, Vector3(0, sign_y, sign_z + 0.03), 30, Palette.INK, roof, Fonts.title())
	for s: float in [-1.0, 1.0]:  # deux fenêtres en arche en façade
		HouseStyle.arched_window(roof, s * (hw * 0.55 + 0.2), 1.3, face, shutters, false)
	var area := Area3D.new()
	area.name = "Dedans"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x - 0.3, 2.0, size.y - 0.3)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 0)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(func(b: Node3D) -> void: if b is Player and (b as Player).is_local(): set_inside(true))
	area.body_exited.connect(func(b: Node3D) -> void: if b is Player and (b as Player).is_local(): set_inside(false))


func _child(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	add_child(g)
	return g


## Un mur entre deux points (repère local), avec sa collision (dans le repère du monde, via le village).
func _wall(parent: Node3D, a: Vector2, b: Vector2) -> void:
	var s := Vector3(maxf(absf(b.x - a.x), WALL_T), height, maxf(absf(b.y - a.y), WALL_T))
	var p := Vector3((a.x + b.x) / 2.0, height / 2.0, (a.y + b.y) / 2.0)
	Shapes.cbox(parent, s, p, wall_color, 0.05)  # visuel B : arêtes biseautées
	village._solid(s, transform * p, rotation.y)  # (le village est à l'origine : marche aussi hors de l'arbre)


## Vue en coupe : murs abaissés, toit caché, caméra plus haute (joueur local seulement).
func set_inside(is_in: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(walls, "scale:y", 0.3 if is_in else 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	if is_in:
		roof.visible = false
	else:
		_tween.tween_callback(func() -> void: roof.visible = true)
	get_tree().call_group("camera_rig", "set_indoor", is_in)
