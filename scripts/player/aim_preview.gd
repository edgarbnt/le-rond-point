class_name AimPreview
extends Node3D
## Aperçu de la visée pendant qu'on charge un lancer (ticket #28), affiché seulement chez le joueur qui vise :
## des pointillés à l'encre bleue le long de la trajectoire (lisibles sur la pierre comme sur l'herbe),
## et un post-it jaune collé là où l'objet va tomber.
## La trajectoire s'arrête au premier obstacle (bureau, mur, toit), comme le fera la physique de l'hôte.

const DOTS := 22
const DOT_SIZE := Vector3(0.09, 0.09, 0.09)
const MARK_SIZE := Vector3(0.4, 0.012, 0.4)
const STEP := 0.045  ## secondes entre deux points de calcul

var _dots: Array[MeshInstance3D] = []
var _mark: MeshInstance3D
var landing := Vector3.ZERO  ## point d'impact prévu (tests, captures)


func _init() -> void:
	name = "Visee"
	top_level = true  # coordonnées du monde, quel que soit le personnage


func _ready() -> void:
	for i in DOTS:
		var d := _cube(DOT_SIZE, Palette.BLUE)
		_dots.append(d)
	_mark = _cube(MARK_SIZE, Palette.MARKER)
	visible = false


func _cube(box_size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = Painted.material(color, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Montre la trajectoire d'un objet lancé de `origin` à la vitesse `vel`.
func show_arc(origin: Vector3, vel: Vector3) -> void:
	visible = true
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var pts := ThrowMath.arc(origin, vel, gravity, STEP, 80)
	var space := get_world_3d().direct_space_state
	var end := pts.size() - 1
	landing = pts[end]
	var normal := Vector3.UP
	for i in range(1, pts.size()):
		var q := PhysicsRayQueryParameters3D.create(pts[i - 1], pts[i], Prop.LAYER_WORLD | Prop.LAYER_PROPS)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and not hit["collider"] is Player:
			landing = hit["position"]
			normal = hit["normal"]
			end = i
			break
	# des points régulièrement espacés jusqu'à l'impact (tous les deux pas de calcul)
	for k in _dots.size():
		var i := 1 + k * 2
		_dots[k].visible = i < end
		if i < end:
			_dots[k].global_position = pts[i]
			_dots[k].rotation = Vector3(0.4, k * 0.7, 0.2)  # un peu de travers, comme tracé à la main
	_mark.global_position = landing + normal * 0.01
	_mark.global_basis = Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, 0.2)


func hide_arc() -> void:
	visible = false
