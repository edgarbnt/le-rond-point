class_name TargetMarker
extends Node3D
## La cible de l'action principale, montrée dans le monde (docs/systemes/01-interactions.md, ticket #258) : un petit
## chevron jaune qui flotte au-dessus d'elle, et le prénom d'une personne. On sait toujours à quoi s'applique « [E] ».
## Effet local (joueur de cet ordinateur seulement).

const COLOR := Color("ffd54a")
const BOB := 0.05  ## amplitude du flottement (mètres)
const LIFT := 0.32  ## au-dessus du haut de la cible

var target: Node3D = null
var _chevron: MeshInstance3D
var _name: Label3D
var _t := 0.0
var _top := 1.0
var _shown := 0.0  ## 0 → 1 : apparition en douceur


func _init() -> void:
	name = "MarqueurCible"
	top_level = true
	_chevron = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.09
	cone.bottom_radius = 0.0
	cone.height = 0.16
	cone.radial_segments = 4  # un losange : le chevron du papier
	_chevron.mesh = cone
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = COLOR
	m.no_depth_test = true  # visible même derrière une haie
	m.render_priority = 2
	_chevron.material_override = m
	_chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chevron)
	_name = Label3D.new()
	_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name.no_depth_test = true
	_name.font = Fonts.heading()  # le lettrage condensé des panneaux
	_name.font_size = 44
	_name.pixel_size = 0.004
	_name.outline_size = 12
	_name.modulate = Color.WHITE
	_name.outline_modulate = Color(0.1, 0.1, 0.12, 0.9)
	_name.position = Vector3(0, 0.22, 0)
	add_child(_name)
	visible = false


## Montre cette cible (null : rien). `person_name` : affiché au-dessus d'une personne.
func show_target(node: Node3D, person_name := "") -> void:
	if node != target:
		_shown = 0.0
		if node != null:
			_top = top_of(node)
	target = node
	_name.text = person_name
	_name.visible = person_name != ""


## Le haut d'une cible (repère du monde) : le haut de ses maillages, ou 1 m.
static func top_of(node: Node3D) -> float:
	if node is Marker3D:  # un point d'accroche déclaré (la selle d'un véhicule, #369) : c'est lui, le haut
		return node.global_position.y
	var top := -INF
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.is_visible_in_tree():
			top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
	return top if top > -INF else node.global_position.y + 1.0


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		visible = false
		return
	_t += delta
	_shown = minf(_shown + delta / UiMotion.ENTER_TIME, 1.0)
	visible = true
	var s := UiMotion.ease_out_back(_shown)
	global_position = Vector3(target.global_position.x, _top + LIFT + sin(_t * 3.2) * BOB, target.global_position.z)
	_chevron.rotation.y = _t * 1.4
	_chevron.scale = Vector3.ONE * maxf(s, 0.01)
	_name.modulate.a = clampf(_shown, 0.0, 1.0)
