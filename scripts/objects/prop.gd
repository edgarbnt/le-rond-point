class_name Prop
extends RigidBody3D
## Objet physique qu'on peut pousser (et bientôt prendre, porter, lancer) : chemise de couleur, tampon, stylo.
##
## Réseau : l'HÔTE fait autorité. La physique n'est calculée que chez lui ; il publie position et rotation
## (propriétés synchronisées, envoyées seulement quand elles changent). Chez les clients, le corps est figé
## et glisse vers la dernière position reçue.
## Les joueurs ne butent pas sur les objets (calque à part) : ils les poussent en marchant (chez l'hôte).
##
## Porté (ticket #27) : l'hôte décide qui porte l'objet (`carrier`) et où (`carry_index` : -1 = outil dans la main,
## 0, 1, 2… = place dans la pile). Chaque ordinateur colle alors l'objet à la main ou aux bras du personnage : pas de
## position à envoyer tant qu'il est porté, et il suit le personnage sans retard.

const LAYER_PROPS := 2  ## calque des objets (valeur du bit) ; les joueurs et le décor sont sur le calque 1
const LAYER_WORLD := 1
const PUSH_MIN_SPEED := 0.4  ## en dessous, le joueur frôle l'objet sans le pousser
const PUSH_REACH := 0.3  ## rayon du personnage autour de son axe (capsule : 0,27 m)
const PUSH_FACTOR := 1.25  ## l'objet part un peu plus vite que le joueur
const PUSH_LIFT := 0.6  ## petit saut vers le haut (m/s) : l'objet décolle, c'est plus drôle
const PUSH_COOLDOWN := 0.2
const CHAIR_PUSH := 1.6  ## une chaise poussée part plus vite que celui qui la pousse
const CHAIR_CRASH := 2.6  ## m/s : au-delà, un choc fait tomber (le passager contre un mur, le piéton percuté)
const MAX_FLIGHT := 3.0  ## au-delà, un objet lancé n'est plus une passe qu'on peut attraper
const LOST_BELOW := -10.0  ## tombé hors du monde : remis à sa place de départ (bug, pas un jeu)

var prop_id := ""  ## identifiant unique (data/objets.json), nom du nœud
var kind := "chemise"
var family := PropModels.DEFAULT_FAMILY
var doc_type := ""  ## pour une chemise : le document qu'elle contient (data/documents.json), ou "" (ticket #58)
var last_carrier := 0  ## (hôte) le dernier joueur qui l'a porté (qui l'a posé sur la plateforme, ticket #92)
var last_thrower := 0  ## (hôte) le dernier joueur qui l'a lancé (pétanque : à qui va le point, ticket #38)
var letter := {}  ## une lettre de retour (ticket #62) : {expediteur, objet, corps, demande} ; fixée à l'apparition
var boxes := {}  ## (synchronisé, écrit par l'hôte) état des cases du document : {case: {"etat", "par", "valeur"}}
var stamp_kind := "vu"  ## pour un tampon : « vu », « copie », « recu » ou « dateur » (StampMark.TEXTS)
var home := Transform3D.IDENTITY  ## place de départ

# état partagé (écrit par l'hôte, lu par les clients)
var net_pos := Vector3.ZERO
var net_rot := Quaternion.IDENTITY
var carrier := 0  ## identifiant réseau du joueur qui porte l'objet (0 : personne)
var carry_index := -1  ## -1 : outil dans la main ; 0, 1, 2… : place dans la pile (0 en bas)
var rider := 0  ## chaise : identifiant réseau du joueur assis dessus (0 : personne) (ticket #35)
var thrown_by := 0  ## (hôte) joueur qui vient de lancer l'objet, tant qu'il vole (0 sinon)
var flight_time := 0.0  ## (hôte) temps de vol depuis le lancer
var npc_holder: PersonModel = null  ## (hôte) l'habitant qui le porte (il rapporte un dossier jeté, ticket #299)

var model: Node3D
var _push_cooldown := 0.0
var _received := false
var _held := false
var _chair_speed := 0.0  ## (hôte) vitesse de la chaise à l'image d'avant (avant que le choc ne la freine)

signal chair_crashed(chair: Prop, hit: Node, speed: float)  ## (hôte) choc rapide d'une chaise  ## état de collision appliqué (porté ou non)



## Le nom de l'objet pour l'étiquette d'action : celui de son document (« le projet du rond-point », ticket #204),
## sinon celui de son modèle (« la chemise verte »).
func display_name() -> String:
	var n := str(Documents.get_type(doc_type).get("nom", "")) if doc_type != "" else ""
	return n if n != "" else PropModels.display_name(kind, family)

func _init() -> void:
	_add_sync()


func _enter_tree() -> void:
	set_multiplayer_authority(1)  # l'hôte


## À appeler avant l'ajout dans l'arbre.
func setup(id: String, prop_kind: String, prop_family: String, start: Transform3D) -> void:
	prop_id = id
	name = id
	if not PropModels.KINDS.has(prop_kind):
		Log.warn("objets", "Type d'objet inconnu « %s » (%s) : chemise à la place" % [prop_kind, id])
		prop_kind = "chemise"
	if prop_kind == "chemise" and not Palette.FOLDER_FAMILIES.has(prop_family):
		Log.warn("objets", "Famille de chemise inconnue « %s » (%s) : kraft à la place" % [prop_family, id])
		prop_family = PropModels.DEFAULT_FAMILY
	kind = prop_kind
	family = prop_family
	home = start
	transform = start
	net_pos = start.origin
	net_rot = start.basis.get_rotation_quaternion()


func _ready() -> void:
	add_to_group("prop")
	process_physics_priority = 10  # après les joueurs : un objet porté suit la position du personnage de cette image
	collision_layer = LAYER_PROPS
	collision_mask = LAYER_WORLD | LAYER_PROPS
	mass = PropModels.mass(kind)
	continuous_cd = false  # avec Godot Physics, la détection continue enfonçait les chemises dans le sol ; les sols des objets sont épais à la place
	can_sleep = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.1
	physics_material_override = mat
	if kind == "chaise":  # des roulettes : elle glisse, ralentit doucement, et ne se renverse pas
		mat.friction = 0.02
		mat.bounce = 0.25
		linear_damp = 0.45
		angular_damp = 2.0
		axis_lock_angular_x = true
		axis_lock_angular_z = true
		if is_authority():
			contact_monitor = true
			max_contacts_reported = 4
			body_entered.connect(_on_chair_hit)
	var col := CollisionShape3D.new()
	if PropModels.BALLS.has(kind):  # ça roule (pause déjeuner, ticket #38)
		var ball := SphereShape3D.new()
		ball.radius = PropModels.size(kind).x / 2.0
		col.shape = ball
		mat.friction = 0.5
		mat.bounce = {"boulette": 0.3, "ballon": 0.6}.get(kind, 0.05)  # (le ballon de Kévin rebondit, ticket #404)
		angular_damp = 1.5  # sur le gravier, une boule s'arrête vite
		linear_damp = 0.3
	else:
		var shape := BoxShape3D.new()
		shape.size = PropModels.size(kind)
		col.shape = shape
	add_child(col)
	model = PropModels.build(kind, family)
	add_child(model)
	if not is_authority():
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func is_authority() -> bool:
	return is_multiplayer_authority()


func _add_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop in [":net_pos", ":net_rot", ":carrier", ":carry_index", ":rider", ":boxes"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.property_set_spawn(path, true)  # un joueur qui rejoint en cours de partie reçoit la position actuelle
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.delta_interval = 0.05  # 20 envois par seconde au plus, et rien quand l'objet est immobile
	sync.delta_synchronized.connect(func() -> void: _received = true)
	sync.synchronized.connect(func() -> void: _received = true)
	add_child(sync)


func _physics_process(delta: float) -> void:
	if (carrier != 0 or npc_holder != null) != _held:
		_set_held(carrier != 0 or npc_holder != null)
	if carrier != 0:
		_follow_carrier()
		return
	if npc_holder != null and is_authority():
		_follow_npc()
		_publish()
		return
	if is_authority():
		if thrown_by != 0:
			flight_time += delta
			if flight_time > MAX_FLIGHT or (flight_time > 0.3 and linear_velocity.length() < 0.05):
				thrown_by = 0  # il s'est posé (ou a assez volé) : ce n'est plus une passe
		_push_cooldown = maxf(_push_cooldown - delta, 0.0)
		_push_by_players()
		if PropModels.BALLS.has(kind) and not is_flying() and linear_velocity.length() < 0.25:
			# le gravier freine : une boule lente s'arrête (une sphère seule roulerait sans fin)
			linear_velocity *= 0.9
			angular_velocity *= 0.9
		if kind == "chaise":
			_chair_speed = Vector3(linear_velocity.x, 0, linear_velocity.z).length()
		if global_position.y < LOST_BELOW:
			Log.warn("objets", "%s est tombé hors du monde : remis à sa place" % prop_id)
			teleport(home)
		_publish()
	else:
		_follow_network(delta)


## Hôte : la chaise heurte quelque chose. Lent : rien. Rapide : Props décide (passager éjecté, piéton renversé).
func _on_chair_hit(body: Node) -> void:
	if _chair_speed >= CHAIR_CRASH:
		chair_crashed.emit(self, body, _chair_speed)


## Où s'assoit le passager d'une chaise (le bassin sur l'assise), et dans quel sens il regarde.
func seat_transform() -> Transform3D:
	var bottom := global_position.y - PropModels.size(kind).y / 2.0
	var yaw := global_basis.get_euler().y
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(global_position.x, bottom + PropModels.SEAT_HEIGHT - PersonDetails.HIP * PersonModel.SCALE + 0.03, global_position.z))  # les hanches sur l'assise


# ---------------------------------------------------------------- document (ticket #58)

func is_document() -> bool:
	return doc_type != ""


## Les cases encore vides.
func missing_boxes() -> Array:
	var out := []
	for c: Dictionary in Documents.get_type(doc_type).get("cases", []):
		if (boxes.get(c["id"], {}) as Dictionary).get("etat", "vide") == "vide":
			out.append(c["id"])
	return out


## Les cases remplies avec une mauvaise valeur.
func wrong_boxes() -> Array:
	var out := []
	for id: String in boxes:
		if (boxes[id] as Dictionary).get("etat", "vide") == "faux":
			out.append(id)
	return out


func is_complete() -> bool:
	return is_document() and missing_boxes().is_empty()


## Hôte : remplit une case (état parmi Documents.STATES, qui l'a fait, ce qui est écrit).
func fill_box(box_id: String, state: String, by := 0, value := "") -> void:
	if not boxes.has(box_id) or not Documents.STATES.has(state):
		Log.warn("documents", "%s : case « %s » ou état « %s » inconnus" % [prop_id, box_id, state])
		return
	var copy := boxes.duplicate(true)  # un nouveau dictionnaire : le synchroniseur voit le changement
	copy[box_id] = {"etat": state, "par": by, "valeur": value}
	boxes = copy


func is_carried() -> bool:
	return carrier != 0


## Porté : plus de collision ni de physique (sur tous les ordinateurs). Posé : retour à la normale.
func _set_held(held: bool) -> void:
	_held = held
	collision_layer = 0 if held else LAYER_PROPS
	collision_mask = 0 if held else LAYER_WORLD | LAYER_PROPS
	if held:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	elif is_authority():
		freeze = false
		sleeping = false


## Colle l'objet à la main ou aux bras de son porteur (calculé sur chaque ordinateur).
func _follow_carrier() -> void:
	var p := _carrier_node()
	if p != null:
		global_transform = p.carry_transform(kind, carry_index)


func _carrier_node() -> Player:
	for node in get_tree().get_nodes_in_group("player"):
		if node is Player and (node as Player).peer_id == carrier:
			return node
	return null


## Hôte : l'objet est pris par un joueur, à cette place (-1 : main, sinon rang dans la pile).
func hold_by(peer: int, index: int) -> void:
	last_carrier = peer
	carrier = peer
	carry_index = index
	_set_held(true)


## Hôte : un habitant le prend dans sa main droite (ticket #299). Il le suit jusqu'à `release_from_npc`.
func hold_by_npc(npc: PersonModel) -> void:
	npc_holder = npc
	thrown_by = 0
	_set_held(true)


## Hôte : l'habitant le lâche, posé à cet endroit.
func release_from_npc(where: Transform3D) -> void:
	npc_holder = null
	release_at(where)


## Le dossier pend au bout de la main de l'habitant, debout, à plat contre sa jambe.
func _follow_npc() -> void:
	if not is_instance_valid(npc_holder):
		npc_holder = null
		return
	global_transform = npc_hand_transform(npc_holder)


## Où pend un dossier tenu par un habitant : au bout de sa main droite, debout, de face (on voit sa couleur).
static func npc_hand_transform(npc: PersonModel) -> Transform3D:
	var hand := npc.right_hand()
	var yaw := npc.global_basis.get_euler().y
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2.0), hand.origin + Vector3.DOWN * 0.1)


## Hôte : l'objet est posé à cet endroit, immobile.
func release_at(where: Transform3D) -> void:
	carrier = 0
	carry_index = -1
	_set_held(false)
	teleport(where)
	net_pos = where.origin
	net_rot = where.basis.get_rotation_quaternion()


## Hôte : l'objet part de `from` avec cette vitesse (il tourne un peu sur lui-même, c'est plus vivant).
func launch(from: Transform3D, vel: Vector3, peer: int) -> void:
	release_at(from)
	linear_velocity = vel
	angular_velocity = Vector3(randf_range(-2, 2), randf_range(-4, 4), randf_range(-2, 2))
	thrown_by = peer
	last_thrower = peer
	flight_time = 0.0


func is_flying() -> bool:
	return thrown_by != 0


## Hôte : publie la position seulement si elle a changé (sinon rien ne part sur le réseau).
func _publish() -> void:
	var q := global_basis.get_rotation_quaternion()
	if not global_position.is_equal_approx(net_pos):
		net_pos = global_position
	if not q.is_equal_approx(net_rot):
		net_rot = q


## Client : glisse vers la dernière position reçue (saut direct si l'écart est grand).
func _follow_network(delta: float) -> void:
	var k := 1.0 - exp(-18.0 * delta)
	var current := global_transform
	if current.origin.distance_to(net_pos) > 2.0:
		k = 1.0
	var q := current.basis.get_rotation_quaternion().slerp(net_rot, k)
	global_transform = Transform3D(Basis(q), current.origin.lerp(net_pos, k))


## Hôte : les joueurs qui marchent dans l'objet le poussent devant eux.
func _push_by_players() -> void:
	if _push_cooldown > 0.0:
		return
	var reach := PUSH_REACH + maxf(PropModels.size(kind).x, PropModels.size(kind).z) / 2.0
	for node in get_tree().get_nodes_in_group("player"):
		var p := node as Player
		if p == null:
			continue
		if p.peer_id == rider:
			continue  # on ne se pousse pas soi-même en restant assis
		var want := push_velocity(global_position, p.global_position, p.move_velocity(), reach, PersonModel.HEIGHT)
		if want == Vector3.ZERO:
			continue
		if kind == "chaise":  # poussée par un collègue, la chaise file (et ne décolle pas)
			want = Vector3(want.x, 0, want.z).normalized() * Vector2(p.move_velocity().x, p.move_velocity().z).length() * CHAIR_PUSH
		var along := linear_velocity.dot(Vector3(want.x, 0, want.z).normalized())
		if along >= Vector2(want.x, want.z).length():
			continue  # il part déjà assez vite
		apply_central_impulse((want - linear_velocity) * mass)
		_push_cooldown = PUSH_COOLDOWN
		return


## Vitesse donnée à l'objet par un joueur qui marche dedans, ou ZERO s'il ne le pousse pas.
## Pur calcul (testé) : objet devant le joueur, à portée, à hauteur du personnage, joueur assez rapide.
static func push_velocity(prop_pos: Vector3, player_pos: Vector3, player_vel: Vector3, reach: float, height: float) -> Vector3:
	var v := Vector3(player_vel.x, 0, player_vel.z)
	if v.length() < PUSH_MIN_SPEED:
		return Vector3.ZERO
	var d := prop_pos - player_pos
	if d.y < -0.1 or d.y > height:
		return Vector3.ZERO
	var flat := Vector3(d.x, 0, d.z)
	if flat.length() > reach:
		return Vector3.ZERO
	var away := flat.normalized() if flat.length() > 0.001 else v.normalized()
	if away.dot(v.normalized()) < 0.0:
		return Vector3.ZERO  # derrière le joueur
	return v * PUSH_FACTOR + away * 0.5 + Vector3.UP * PUSH_LIFT


## Hôte : remet l'objet à une place, sans vitesse.
func teleport(where: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = where


## L'objet a-t-il reçu au moins une mise à jour de l'hôte ? (tests réseau)
func has_received() -> bool:
	return _received


func describe() -> Dictionary:
	return {"id": prop_id, "type": kind, "famille": family, "position": str(global_position.snapped(Vector3(0.01, 0.01, 0.01))),
		"porteur": carrier, "place": carry_index, "document": doc_type, "cases": boxes}
