class_name Player
extends CharacterBody3D
## Joueur en 3e personne. Chaque joueur pilote son personnage sur son ordinateur
## (« autorité »), et sa position est envoyée aux autres qui la lissent.

const SPEED := 3.2
const ACCEL := 12.0
const TURN := 12.0
const STACK_BASE := 0.47  ## hauteur du bas de la pile (mains tendues)
const STACK_AHEAD := 0.41  ## centre de la pile devant le corps : son bord arrière passe devant le visage (grosse tête)
const STACK_LEFT := 0.06

var peer_id := 1  ## identifiant réseau du joueur qui contrôle ce personnage
var slot := 0  ## place 0 à 3 : couleur et position de départ
var camera_rig: CameraRig
var model: PersonModel
var forced_input := Vector2.ZERO  ## pour les captures et tests automatiques

# état partagé sur le réseau (écrit par le propriétaire, lu par les autres)
var net_pos := Vector3.ZERO
var net_facing := 0.0
var net_speed := 0.0
var net_expression := FaceArt.DEFAULT
var net_tilt := Vector2.ZERO  ## inclinaison de la pile portée (ticket #29), calculée par le joueur qui la porte

var stack_tilt := Vector2.ZERO  ## inclinaison de la pile affichée (vers où penche le haut, en radians)

var _phase := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	model = PersonModel.new()
	model.apply_role(PersonModel.role_for_slot(slot))  # en attendant le lobby (P7)
	add_child(model)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = PersonModel.HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = PersonModel.HEIGHT / 2.0
	add_child(col)
	net_pos = position
	add_child(Hands.new())  # prendre, porter, poser (ticket #27)
	if is_local():
		_add_marker()
		camera_rig = get_tree().get_first_node_in_group("camera_rig") as CameraRig
		if camera_rig != null and camera_rig.target == null:  # (la vitrine des captures garde la caméra)
			camera_rig.target = self
			camera_rig.snap()
	else:
		_add_name_tag()


## Le synchroniseur doit exister AVANT l'entrée dans l'arbre, et l'autorité réseau
## être fixée dans _enter_tree (avant que le synchroniseur ne s'enregistre).
func _init() -> void:
	_add_sync()


func _enter_tree() -> void:
	set_multiplayer_authority(peer_id)


func is_local() -> bool:
	return is_multiplayer_authority()


## Change l'expression du personnage (joueur local) ; les autres la reçoivent par le réseau.
func set_expression(expression_name: String) -> void:
	model.set_expression(expression_name)
	net_expression = model.expression


## Direction du regard (horizontale), là où le personnage est tourné.
func forward() -> Vector3:
	var yaw := model.rotation.y if model != null else 0.0
	return Vector3(sin(yaw), 0, cos(yaw))


## Où se place un objet porté : l'outil dans la main droite (index -1), les documents empilés dans les bras.
## Calculé sur chaque ordinateur à partir du personnage : l'objet suit sans retard réseau.
func carry_transform(kind: String, index: int) -> Transform3D:
	var facing := model.global_basis.orthonormalized()
	if index < 0:
		var hand := model.right_hand().origin
		var b := facing if kind != "stylo" else facing * Basis(Vector3.UP, -PI / 2.0)  # le stylo pointe devant
		return Transform3D(b, hand - Vector3.UP * PropModels.size(kind).y * 0.3)
	# pile : sur les mains tendues, chaque chemise un peu de travers (toujours la même pour une place donnée)
	var h := PropModels.size(kind).y
	var side := STACK_LEFT if model.hold == 3 else 0.0  # main droite prise par un outil : la pile repose sur le bras gauche
	var local := Vector3(sin(index * 1.7) * 0.02 + side, STACK_BASE + index * (h + 0.003), STACK_AHEAD)
	var askew := Basis(Vector3.UP, sin(index * 2.3) * 0.08)
	var at := Transform3D(facing * askew, model.global_transform * local)
	if stack_tilt.length() < 0.001:
		return at
	# la pile penche autour de son pied (les mains) : le haut part vers `stack_tilt`, et les chemises du haut glissent
	var foot := model.global_transform * Vector3(side, STACK_BASE - h / 2.0, STACK_AHEAD)
	var lean := Vector3(stack_tilt.x, 0, stack_tilt.y)
	var bend := Basis(Vector3.UP.cross(lean.normalized()).normalized(), stack_tilt.length())
	var slide := lean * index * 0.012  # chaque chemise glisse un peu plus que celle d'en dessous
	return Transform3D(bend * at.basis, foot + bend * (at.origin - foot) + slide)


## Vitesse de marche (horizontale) : celle du joueur local, ou celle reçue par le réseau pour les autres.
## Sert à l'hôte pour faire pousser les objets par tous les joueurs.
func move_velocity() -> Vector3:
	if is_local():
		return Vector3(velocity.x, 0, velocity.z)
	return Vector3(sin(net_facing), 0, cos(net_facing)) * net_speed


func _unhandled_input(event: InputEvent) -> void:
	if is_local() and event.is_action_pressed("debug_expression"):  # F4 : expression suivante (débogage)
		var list := FaceArt.EXPRESSIONS
		set_expression(list[(list.find(model.expression) + 1) % list.size()])
		Log.info("personnages", "Expression du joueur : %s" % model.expression)


func _add_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop in [":net_pos", ":net_facing", ":net_speed", ":net_expression", ":net_tilt"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		cfg.property_set_spawn(path, false)  # la position de départ vient déjà des données d'apparition
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _add_marker() -> void:
	var marker := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.0
	cone.height = 0.16
	cone.radial_segments = 4
	marker.mesh = cone
	marker.material_override = Painted.material(Palette.MARKER, false)
	marker.position.y = PersonModel.HEIGHT + 0.2
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


func _add_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = "J%d" % (slot + 1)
	tag.font = Fonts.title()
	tag.font_size = 44
	tag.pixel_size = 0.004
	tag.outline_size = 12
	tag.modulate = Color.WHITE
	tag.outline_modulate = Palette.PLAYER_COLORS[slot % Palette.PLAYER_COLORS.size()]
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = PersonModel.HEIGHT + 0.25
	add_child(tag)


func _physics_process(delta: float) -> void:
	if not is_local():
		_follow_network(delta)
		return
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
	_animate(speed, delta)
	net_pos = global_position
	net_facing = model.rotation.y
	net_speed = speed


## Personnage d'un autre joueur : on glisse vers la dernière position reçue.
func _follow_network(delta: float) -> void:
	global_position = global_position.lerp(net_pos, 1.0 - exp(-15.0 * delta))
	stack_tilt = stack_tilt.lerp(net_tilt, 1.0 - exp(-15.0 * delta))
	model.rotation.y = lerp_angle(model.rotation.y, net_facing, 1.0 - exp(-TURN * delta))
	if model.expression != net_expression:
		model.set_expression(net_expression)
	_animate(net_speed, delta)


func _animate(speed: float, delta: float) -> void:
	_phase += speed * delta * 3.4
	model.animate_walk(_phase, clampf(speed / 2.0, 0.0, 1.0))
