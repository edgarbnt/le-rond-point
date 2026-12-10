class_name Building
extends Node3D
## Un bâtiment visitable du village (ticket #130) : murs avec une porte, toit, enseigne, et vue en coupe quand le
## joueur local entre (les murs s'abaissent, le toit disparaît, la caméra monte), comme la mairie.
## L'intérieur (comptoir, bancs…) est construit par le village dans `inside` ; ce qui doit disparaître avec le toit va
## dans `roof`. Repère local : la porte est sur la face avant (+z), centrée.

const WALL_T := 0.16

var size := Vector2(5, 4)  ## largeur (x), profondeur (z)
var height := 2.6
var door_width := Proportions.DOOR_WIDTH  ## (Proportions : DOUBLE_DOOR_WIDTH pour l'église)
var wall_color := Palette.WALL
var roof_color := Palette.ROOF
var sign_text := ""
const SIGN_GOLD := Color("e2b85a")  ## (ticket #318) la dorure des lettres de l'enseigne
const SIGN_SHADOW := Color("3a2416")
var shutters := Color.TRANSPARENT  ## couleur des volets (transparent : pas de volets)
const ROOF_H := 1.3
var walls: Node3D  ## abaissés quand on est dedans
var roof: Node3D  ## caché quand on est dedans
var inside: Node3D  ## l'intérieur (toujours visible)
var village: Village
var _tween: Tween
var _roof_y := 0.0  ## la hauteur de repos du toit
const ROOF_LIFT := 3.0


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
	_roof_y = roof.position.y
	inside = _child("Interieur")
	var hw := size.x / 2.0
	var hd := size.y / 2.0
	var gap := HouseStyle.GAP
	# construit par accroche (ticket #167) : le plancher affleure le sol, les murs forment un objet soudé, chaque
	# pièce est posée contre la face extérieure des murs ou sur le dessus de son support (contrôle : DecorCheck)
	var floor_m := village.box(Vector3(size.x, 0.06, size.y), Vector3(0, Proportions.FLOOR_TOP - 0.03, 0), Palette.FLOOR_WOOD, false, inside)
	floor_m.name = "Plancher"
	DecorCheck.floor_of(DecorCheck.embed(floor_m, "Maconnerie", 0.07))
	var masonry := Node3D.new()
	masonry.name = "Maconnerie"
	walls.add_child(masonry)
	_wall(masonry, Vector2(-hw, -hd), Vector2(hw, -hd))  # (les collisions ; le visuel : le kit Blender, ticket #214)
	_wall(masonry, Vector2(-hw, -hd), Vector2(-hw, hd))
	_wall(masonry, Vector2(hw, -hd), Vector2(hw, hd))
	_wall(masonry, Vector2(-hw, hd), Vector2(-door_width / 2.0, hd))
	_wall(masonry, Vector2(door_width / 2.0, hd), Vector2(hw, hd))
	var kit := str(name).to_lower()
	walls.add_child(Models.instance(kit + "_murs"))
	var roof_kit := Models.instance(kit + "_toit")
	for m in roof_kit.find_children("*", "MeshInstance3D", true, false):
		DecorCheck.embed(m, "_murs", 0.25)  # le toit repose sur les murs, un peu enfoncé (pignons, sablières ; le toit à
		# 48° de l'église : son pignon entre de 22,5 cm, #318)
	roof.add_child(roof_kit)
	var face := hd + WALL_T / 2.0  # la face extérieure de la façade
	var jamb_h := height - 0.45
	if sign_text != "":  # l'enseigne : des lettres dorées peintes sur le bandeau de bois du modèle (sa face : face + 0,18)
		# (ticket #318 : comme les devantures du Nord ; le panneau clair à l'encre noire cachait le bandeau peint)
		var sign_y := jamb_h + 0.22
		var letters := village.label(sign_text, Vector3(0, sign_y - 0.01, face + 0.18 + gap + 0.006), 46, SIGN_GOLD, roof,
			Fonts.title())
		letters.name = "Enseigne"
		letters.outline_size = 6  # (le liseré sombre du peintre en lettres : elles se lisent de loin)
		letters.outline_modulate = SIGN_SHADOW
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
func _wall(_parent: Node3D, a: Vector2, b: Vector2) -> void:
	var s := Vector3(maxf(absf(b.x - a.x), WALL_T), height, maxf(absf(b.y - a.y), WALL_T))
	var p := Vector3((a.x + b.x) / 2.0, height / 2.0, (a.y + b.y) / 2.0)
	village._solid(s, transform * p, rotation.y)  # (le village est à l'origine : marche aussi hors de l'arbre)


## Vue en coupe : murs abaissés, toit caché, caméra plus haute (joueur local seulement).
func set_inside(is_in: bool) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(walls, "scale:y", 0.3 if is_in else 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	# le toit se soulève en même temps que les murs s'abaissent (et redescend avec eux) : plus de toit qui saute
	# après coup (retour de l'auteur, 03/12, ticket #279)
	if is_in:
		_tween.tween_property(roof, "position:y", _roof_y + ROOF_LIFT, 0.3).set_trans(Tween.TRANS_SINE)
		_tween.chain().tween_callback(func() -> void: roof.visible = false)
	else:
		roof.visible = true
		_tween.tween_property(roof, "position:y", _roof_y, 0.45).set_trans(Tween.TRANS_SINE)
	get_tree().call_group("camera_rig", "set_indoor", is_in)
