class_name Player
extends CharacterBody3D
## Joueur contrôlé en 3e personne. Le déplacement est relatif à la caméra.

const SPEED := 3.2
const ACCEL := 12.0
const TURN := 12.0

var camera_rig: CameraRig
var model: PersonModel
var forced_input := Vector2.ZERO  ## pour les captures et tests automatiques
var _phase := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	model = PersonModel.new()
	model.body_color = Palette.PLAYER
	model.hair_color = Color("3b2a20")
	add_child(model)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25
	shape.height = 1.0
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.5
	add_child(col)
	var marker := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.0
	cone.height = 0.16
	cone.radial_segments = 4
	marker.mesh = cone
	marker.material_override = Painted.material(Palette.MARKER, false)
	marker.position.y = 1.2
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if forced_input != Vector2.ZERO:
		input = forced_input
	var yaw: float = camera_rig.yaw if camera_rig != null else 0.0
	var target := MoveMath.camera_relative(input, yaw) * SPEED
	var k := 1.0 - exp(-ACCEL * delta)
	velocity.x = lerpf(velocity.x, target.x, k)
	velocity.z = lerpf(velocity.z, target.z, k)
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.2:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-TURN * delta))
	_phase += speed * delta * 3.4
	model.animate_walk(_phase, clampf(speed / 2.0, 0.0, 1.0))
