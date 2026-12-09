class_name Player
extends CharacterBody3D
## Joueur en 3e personne. Chaque joueur pilote son personnage sur son ordinateur
## (« autorité »), et sa position est envoyée aux autres qui la lissent.

const SPEED := 3.2
const ACCEL := 12.0
const TURN := 12.0
## La pile repose par son bord arrière sur les mains tendues (bras courts, grosse tête : ticket #312) et passe devant
## le visage sans le traverser (test_proportions, test_carry).
const STACK_BASE := 0.66  ## hauteur du bas de la pile : la hauteur des mains, bras tendus
const STACK_AHEAD := 0.45  ## centre de la pile devant le corps : son bord arrière sur les mains, devant le visage
const STACK_LEFT := 0.06

var peer_id := 1  ## identifiant réseau du joueur qui contrôle ce personnage
var slot := 0  ## place 0 à 3 : couleur et position de départ
var camera_rig: CameraRig
var model: PersonModel
var forced_input := Vector2.ZERO  ## pour les captures et tests automatiques
var frozen := false  ## pendant une cinématique : le joueur ne bouge pas (ticket #77)
var forced_run := false  ## captures et tests : courir sans touche
var down_time := 0.0  ## (joueur local) temps restant au sol après une bousculade (ticket #30)
var tumbles := 0  ## nombre de chutes vues sur cet ordinateur (tests)
var _bump_cooldown := {}  ## identifiant réseau -> temps avant de pouvoir le rebousculer
var _expression_before := ""
var _angry_time := 0.0
var _paddle_timer := 0.0

# état partagé sur le réseau (écrit par le propriétaire, lu par les autres)
var net_pos := Vector3.ZERO
var net_facing := 0.0
var net_speed := 0.0
var speed_factor := 1.0  ## (local) une charge lourde ralentit (ticket #207)
var net_expression := FaceArt.DEFAULT
var net_tilt := Vector2.ZERO  ## inclinaison de la pile portée (ticket #29), calculée par le joueur qui la porte
var net_emote := 0  ## compteur d'émotes (ticket #36) : quand il change, les autres la jouent
var net_emote_name := ""
var net_ping := Vector3.ZERO  ## où montre le doigt (émote « montrer »)
var emotes_seen := 0  ## émotes jouées sur cet ordinateur (tests)
var net_sitting := false  ## assis sur une chaise à roulettes (ticket #35)
var net_tumble := 0  ## compteur de chutes (ticket #30) : quand il change, les autres jouent la chute
var net_tumble_dir := Vector3.ZERO  ## direction de la dernière chute ; longueur 1 : chute, 0,5 : trébuche

var _look := []  ## (rôle, couleur, coiffure) appliqués
var stack_tilt := Vector2.ZERO  ## inclinaison de la pile affichée (vers où penche le haut, en radians)

var _phase := 0.0
var _last_y := 0.0  ## (ticket #252) pour voir qu'on retombe d'une chute
var _fall_time := 0.0  ## temps passé à tomber vite
var landings := 0  ## atterrissages vus sur cet ordinateur (tests)
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	model = PersonModel.new()
	model.apply_role(PersonModel.role_for_slot(slot))  # sans lobby : le rôle de la place
	add_child(model)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = PersonModel.HEIGHT
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = PersonModel.HEIGHT / 2.0
	add_child(col)
	net_pos = position
	_last_y = position.y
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


# ---------------------------------------------------------------- émotes (ticket #36)

const EMOTE_MOODS := {"applaudir": "fier", "raler": "enerve"}
const PING_RANGE := 12.0

## Joueur local : joue une émote, chez lui et chez les autres. Même au sol ou assis.
func emote(emote_name: String) -> void:
	if not PersonModel.EMOTES.has(emote_name):
		return
	var ping := Vector3.ZERO
	if emote_name == "montrer":
		ping = _pointed_spot()
	net_emote_name = emote_name
	net_ping = ping
	net_emote += 1
	emotes_seen = net_emote
	_show_emote(emote_name, ping)
	if EMOTE_MOODS.has(emote_name):
		if _angry_time <= 0.0:
			_expression_before = model.expression
		set_expression(EMOTE_MOODS[emote_name])
		_angry_time = PersonModel.EMOTE_TIME
	if Stats.current() != null:
		Stats.current().report_emote(emote_name)


## Sur chaque ordinateur : l'animation, le repère au bout du doigt, le klaxon.
func _show_emote(emote_name: String, ping: Vector3) -> void:
	model.play_emote(emote_name)
	if emote_name == "montrer" and ping != Vector3.ZERO:
		var marker := PingMarker.new()
		var scene := get_tree().current_scene
		if scene != null:
			scene.add_child(marker)
		else:
			add_child(marker)
		marker.global_position = ping
	elif emote_name == "klaxon":
		var horn := get_node_or_null("Klaxon") as AudioStreamPlayer3D
		if horn == null:
			horn = AudioStreamPlayer3D.new()
			horn.name = "Klaxon"
			horn.stream = Sounds.honk()
			horn.position.y = 1.0
			add_child(horn)
		horn.play()


## Le point que montre le doigt : là où le regard tombe sur le sol ou un mur, à 12 m au plus.
func _pointed_spot() -> Vector3:
	var from := global_position + Vector3.UP * 0.9
	var to := from + forward() * PING_RANGE + Vector3.DOWN * 2.5
	var q := PhysicsRayQueryParameters3D.create(from, to, Prop.LAYER_WORLD | Prop.LAYER_PROPS)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else global_position + forward() * 4.0


# ---------------------------------------------------------------- chaise à roulettes (ticket #35)

## Assis sur une chaise : on suit l'assise (la chaise est poussée par l'hôte), on se pousse avec les pieds.
## Renvoie false si on n'est pas assis (déplacement normal).
func _ride_chair(input: Vector2, yaw: float, delta: float) -> bool:
	var props := Props.current()
	var chair := props.chair_of(peer_id) if props != null else null
	var driving := Vehicles.current() != null and Vehicles.current().driven_by(peer_id) != ""  # assis au volant (#131)
	model.sitting = (chair != null or driving) and not is_down()
	net_sitting = model.sitting
	if chair == null or not model.sitting:
		return false
	var seat := chair.seat_transform()
	var before := global_position
	global_position = seat.origin
	velocity = (global_position - before) / maxf(delta, 0.0001)  # pour la pile qui vacille (ticket #29)
	velocity.y = 0.0
	model.rotation.y = seat.basis.get_euler().y
	_paddle_timer -= delta
	if input.length() > 0.1 and _paddle_timer <= 0.0:
		_paddle_timer = 0.15
		var dir := MoveMath.camera_relative(input, yaw)
		props.request_paddle(Vector2(dir.x, dir.z))
	_animate(0.0, delta)
	net_pos = global_position
	net_facing = model.rotation.y
	net_speed = 0.0
	return true


# ---------------------------------------------------------------- courir et bousculer (ticket #30)

func is_down() -> bool:
	return down_time > 0.0


## Joueur local qui court : renverse les autres joueurs et les PNJ qu'il percute (une fois par seconde chacun).
func _check_bumps(delta: float) -> void:
	for id: Variant in _bump_cooldown.keys():
		_bump_cooldown[id] = float(_bump_cooldown[id]) - delta
		if float(_bump_cooldown[id]) <= 0.0:
			_bump_cooldown.erase(id)
	if is_down():
		return
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < Bump.MIN_SPEED:
		return
	for node in get_tree().get_nodes_in_group("player"):
		var other := node as Player
		if other == null or other == self or _bump_cooldown.has(other.peer_id):
			continue
		if Bump.hits(global_position, v, other.global_position):
			bump(other, Bump.push_direction(global_position, v, other.global_position))
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	for i in village.all_npcs.size():
		var npc: PersonModel = village.all_npcs[i]
		var key := "pnj_%d" % i
		if not _bump_cooldown.has(key) and not npc.is_tumbling() and Bump.hits(global_position, v, npc.global_position):
			_bump_cooldown[key] = Bump.COOLDOWN
			village.npc_bumped.rpc(i, Bump.push_direction(global_position, v, npc.global_position))
			if Stats.current() != null:
				Stats.current().report_bump(-1)
			stumble(v.normalized())


## Se faufiler (essai du chapitre, 04/12) : un habitant revenu à sa place autour de la table du conseil enfermait
## le joueur entre lui et la table. Qui pousse contre un habitant qui se déplace (sans courir) pendant SQUEEZE_TIME
## passe à côté de lui : son corps ne le retient plus, jusqu'à ce qu'il s'en soit écarté. Jamais coincé par un
## habitant. Pas un habitant qui reste à sa place (il ne peut enfermer personne : la grille des chemins le connaît),
## ni, avant SQUEEZE_TALK_TIME, celui à qui l'on peut parler (on marchait vers Brigitte pour lui parler, on entrait
## dedans : essai du 04/12) ; passé ce temps, lui aussi (entré dans le coin derrière Gérard pendant que les conseillers étaient
## debout, on y restait enfermé une fois Gérard rassis : on lui faisait face, CI du 04/12).
const SQUEEZE_TIME := 1.5
const SQUEEZE_TALK_TIME := 3.75
const SQUEEZE_CLEAR := 0.75  ## à cette distance (à plat) de l'habitant, son corps compte de nouveau
var _squeeze_push := {}  ## corps d'habitant -> temps passé à pousser contre lui
var _squeezing: Array[Node3D] = []
var _make_way_push := {}  ## n° d'habitant -> temps passé à pousser contre lui, avant qu'il s'écarte (ticket #299)
const MAKE_WAY_AGAIN := 2.5  ## (s) s'il n'a pas pu s'écarter, on redemande au bout de ce temps
const MAKE_WAY_REACH := 0.62  ## (m) à cette distance (à plat), on est contre lui


## L'habitant à qui la liste des actions propose de parler (ou null).
func _talk_target() -> Node:
	var hands := get_node_or_null("Mains") as Hands
	var village := get_tree().get_first_node_in_group("village") as Village
	if hands == null or village == null or hands.talk_to < 0 or hands.talk_to >= village.all_npcs.size():
		return null
	return village.all_npcs[hands.talk_to]


func _squeeze_past(want: Vector3, delta: float) -> void:
	for b: Node3D in _squeezing.duplicate():
		if not is_instance_valid(b):
			_squeezing.erase(b)
		elif Vector2(b.global_position.x - global_position.x, b.global_position.z - global_position.z).length() > SQUEEZE_CLEAR:
			remove_collision_exception_with(b)
			_squeezing.erase(b)
	var pushed := {}
	if want.length() > 0.1:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			var b := c.get_collider() as Node3D
			if b == null or not (b is AnimatableBody3D) or not b.is_in_group("obstacle_pnj") or _squeezing.has(b):
				continue
			if want.normalized().dot(-c.get_normal()) > 0.4:
				pushed[b] = float(_squeeze_push.get(b, 0.0)) + delta
	_squeeze_push = pushed
	var talk := _talk_target()
	_ask_make_way(want, talk, delta)
	for b: Node3D in pushed:
		if float(pushed[b]) >= (SQUEEZE_TALK_TIME if b.get_parent() == talk else SQUEEZE_TIME):
			add_collision_exception_with(b)
			_squeezing.append(b)
			_squeeze_push.erase(b)
			Log.info("joueurs", "Le joueur %d se faufile à côté d'un habitant" % peer_id)


## « Pardon ! » (ticket #299) : on pousse contre un habitant (il est juste devant soi, on avance à peine) ; au bout
## d'un moment, on lui demande de s'écarter. Par la distance et non par les contacts du moteur physique : coincé dans
## un angle entre la table du conseil et un habitant, la vitesse tombe à zéro et le moteur ne signale plus de contact.
func _ask_make_way(want: Vector3, talk: Node, delta: float) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	var asking := {}
	var flat := Vector3(velocity.x, 0, velocity.z)
	if village != null and want.length() > 0.1 and flat.length() < want.length() * 0.5 and Mischief.current() != null:
		var dir := Vector3(want.x, 0, want.z).normalized()
		for i in village.all_npcs.size():
			var npc := village.all_npcs[i]
			var to := Vector3(npc.global_position.x - global_position.x, 0, npc.global_position.z - global_position.z)
			if to.length() > MAKE_WAY_REACH or absf(npc.global_position.y - global_position.y) > 0.8:
				continue
			if to.length() > 0.01 and dir.dot(to.normalized()) < 0.5:
				continue
			asking[i] = float(_make_way_push.get(i, 0.0)) + delta
			var wait := float(Mischief.value("pardon", "pousser_parler" if npc == talk else "pousser", 0.7))
			if float(asking[i]) >= wait:
				Mischief.current().request_make_way(i, want)
				asking[i] = -MAKE_WAY_AGAIN  # (on redemande plus tard s'il n'a pas pu)
	_make_way_push = asking


## Renverse ce joueur (c'est lui qui tombe, sur son ordinateur : il fait autorité sur son personnage). On trébuche.
func bump(other: Player, direction: Vector3) -> void:
	_bump_cooldown[other.peer_id] = Bump.COOLDOWN
	Log.info("joueurs", "Le joueur %d bouscule le joueur %d" % [peer_id, other.peer_id])
	if Stats.current() != null:
		Stats.current().report_bump(other.peer_id)
	if other.is_local():
		other.knock_down(direction)
	else:
		other.rpc_knock_down.rpc_id(other.peer_id, direction)
	stumble(Vector3(velocity.x, 0, velocity.z).normalized())


@rpc("any_peer", "call_remote", "reliable")
func rpc_knock_down(direction: Vector3) -> void:
	if is_local():
		knock_down(direction)


## Un collègue vient de tamponner ce joueur (ticket #31) : il s'énerve un instant (chez lui, il fait autorité).
func stamped_by(_stamper: int) -> void:
	if not is_local() or is_down():
		return
	if _angry_time <= 0.0:
		_expression_before = model.expression
	set_expression("enerve")
	_angry_time = 1.5


## Joueur local : il tombe en poupée de chiffon et lâche tout ce qu'il porte.
func knock_down(direction: Vector3) -> void:
	if is_down():
		return
	var d := Vector3(direction.x, 0, direction.z).normalized()
	down_time = Bump.DOWN_TIME
	velocity = d * Bump.KNOCKBACK
	_start_tumble(d, true)
	if _angry_time <= 0.0:
		_expression_before = model.expression
	set_expression("panique")
	var props := Props.current()
	if props != null:
		props.request_scatter(Vector2(d.x, d.z))
		if props.chair_of(peer_id) != null:  # renversé sur sa chaise : on en tombe
			props.request_stand()
	Log.info("joueurs", "Le joueur %d tombe" % peer_id)


## Le coureur trébuche un peu (il garde ce qu'il porte).
func stumble(direction: Vector3) -> void:
	if is_down():
		return
	down_time = Bump.STUMBLE_TIME
	velocity *= 0.35
	_start_tumble(direction, false)


func _start_tumble(direction: Vector3, full: bool) -> void:
	model.tumble(direction, Bump.DOWN_TIME if full else Bump.STUMBLE_TIME, full)
	net_tumble_dir = direction.normalized() * (1.0 if full else 0.5)
	net_tumble += 1
	tumbles = net_tumble
	_tumble_feel(full)


## Le choc d'une bousculade (ticket #252), sur chaque ordinateur : un nuage de poussière aux pieds ; le joueur de cet
## ordinateur, lui, le sent (secousse, micro-arrêt).
func _tumble_feel(full: bool) -> void:
	Feel.burst("poussiere", global_position + Vector3.UP * 0.1)
	Audio.play("chute", global_position)
	if full:
		Feel.burst("etincelles", global_position + Vector3.UP * 0.9)
	if is_local():
		Feel.shake(Feel.SHAKE_STRONG if full else Feel.SHAKE_MEDIUM)
		Feel.hitstop(Feel.HITSTOP * (1.4 if full else 1.0))


## Retomber d'une chute (d'un bureau, d'un muret) : le personnage s'écrase un instant et soulève un peu de poussière.
## Vu sur chaque ordinateur, à partir de la position (la sienne ou celle reçue).
func _check_landing(delta: float) -> void:
	var vy := (global_position.y - _last_y) / maxf(delta, 0.0001)
	_last_y = global_position.y
	if vy < -2.2:
		_fall_time += delta
		return
	if _fall_time > 0.22 and vy > -0.5:
		landings += 1
		Feel.squash(model, Vector3.UP, clampf(_fall_time * 0.5, 0.12, 0.3))
		Feel.burst("poussiere", global_position + Vector3.UP * 0.05)
		Audio.play("atterrir", global_position)
		if is_local():
			Feel.shake(Feel.SHAKE_LIGHT)
	if vy > -0.5:
		_fall_time = 0.0


## On se relève : énervé un moment après une vraie chute.
func _get_up() -> void:
	down_time = 0.0
	if model.expression == "panique":
		set_expression("enerve")
		_angry_time = 1.5


func _update_mood(delta: float) -> void:
	if _angry_time <= 0.0:
		return
	_angry_time -= delta
	if _angry_time <= 0.0 and (model.expression == "enerve" or model.expression == "fier"):
		set_expression(_expression_before if _expression_before != "" else FaceArt.DEFAULT)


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
	var body := model.global_transform * model.body_frame()  # la pile suit le buste : penché, cambré, titubant
	facing = body.basis.orthonormalized()
	var at := Transform3D(facing * askew, body * local)
	if stack_tilt.length() < 0.001:
		return at
	# la pile penche autour de son pied (les mains) : le haut part vers `stack_tilt`, et les chemises du haut glissent
	var foot := body * Vector3(side, STACK_BASE - h / 2.0, STACK_AHEAD)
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
	if is_local():
		for e: String in PersonModel.EMOTES:
			if event.is_action_pressed("emote_" + e):
				emote(e)
				get_viewport().set_input_as_handled()
				return
	if is_local() and event.is_action_pressed("debug_expression"):  # F4 : expression suivante (débogage)
		var list := FaceArt.EXPRESSIONS
		set_expression(list[(list.find(model.expression) + 1) % list.size()])
		Log.info("personnages", "Expression du joueur : %s" % model.expression)


func _add_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop in [":net_pos", ":net_facing", ":net_speed", ":net_expression", ":net_tilt", ":net_tumble_dir", ":net_tumble", ":net_sitting", ":net_emote_name", ":net_ping", ":net_emote"]:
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
	tag.name = "Etiquette"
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


## L'apparence choisie au lobby (ticket #90) : rôle, couleur, coiffure. Le personnage est refait.
func apply_look(m: Dictionary) -> void:
	var tag := get_node_or_null("Etiquette") as Label3D
	if tag != null and str(m.get("prenom", "")) != "" and tag.text != str(m["prenom"]):
		tag.text = str(m["prenom"])  # le prénom au-dessus de la tête
	var extra: Array = (m.get("roles", []) as Array).filter(func(r: String) -> bool: return r != str(m.get("role", "")))
	var look := [str(m.get("role", "")), int(m.get("couleur", 0)), int(m.get("coiffure", -1)), extra]
	if _look.is_empty():
		_look = [PersonModel.role_for_slot(slot), 0, -1, []]
	if look == _look:
		return  # rien ne change : on ne refait pas le personnage (ses marques de tampon restent)
	_look = look
	var fresh := PersonModel.new()
	fresh.apply_role(str(look[0]))
	fresh.extra_roles = look[3]  # les attributs des rôles cumulés (ticket #91)
	if look[1] > 0:
		fresh.body_color = Color(Roster.COLORS[look[1]])
	if look[2] >= 0:
		fresh.hair_style = PersonModel.HAIR_STYLES[look[2]]
	fresh.rotation = model.rotation
	fresh.expression = model.expression
	var old := model
	model = fresh
	add_child(fresh)
	for pair: Array in [[old.mark_anchor(), fresh.mark_anchor()], [old.forehead_anchor(), fresh.forehead_anchor()]]:
		for mark in (pair[0] as Node).get_children():  # les marques de tampon suivent le nouveau corps (et le front)
			if mark is StampMark:
				var t: Transform3D = (mark as Node3D).transform
				mark.reparent(pair[1], false)
				(mark as Node3D).transform = t
	old.queue_free()


func _process(_delta: float) -> void:
	var roster := Roster.current()
	if roster != null and not roster.member(peer_id).is_empty():
		apply_look(roster.member(peer_id))


func _physics_process(delta: float) -> void:
	if not is_local():
		_follow_network(delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if forced_input != Vector2.ZERO:
		input = forced_input
	var hands := get_node_or_null("Mains") as Hands
	var talking := DialogueFocus.current() != null and DialogueFocus.current().is_open()  # en conversation (#259)
	var ui := get_tree().get_first_node_in_group("interface") as Interface if is_local() else null
	talking = talking or (ui != null and ui.notebook != null and ui.notebook.visible)  # on ne marche pas en lisant (#273)
	talking = talking or StepCard.blocks()  # ni pendant la carte d'étape (ticket #363)
	talking = talking or MapScreen.is_open()  # ni en lisant la carte (ticket #366)
	if frozen or talking or (hands != null and hands.in_game()):
		input = Vector2.ZERO  # pendant un mini-jeu, les flèches servent à choisir (ticket #60)
	var yaw: float = camera_rig.yaw if camera_rig != null else 0.0
	if _ride_chair(input, yaw, delta):
		return
	var running := forced_run or Input.is_action_pressed("run")
	var drive := Vehicles.current().speed_of(peer_id) if Vehicles.current() != null else 0.0  # au volant (ticket #131)
	var target := MoveMath.camera_relative(input, yaw) * (drive if drive > 0.0 else (Bump.RUN_SPEED if running else SPEED) * speed_factor)
	if down_time > 0.0:  # au sol : on ne se commande plus, on glisse sur son élan
		down_time -= delta
		target = Vector3.ZERO
		if down_time <= 0.0:
			_get_up()
	_update_mood(delta)
	var k := 1.0 - exp(-(ACCEL if down_time <= 0.0 else 2.5) * delta)
	velocity.x = lerpf(velocity.x, target.x, k)
	velocity.z = lerpf(velocity.z, target.z, k)
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	_squeeze_past(target, delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	var focus := DialogueFocus.current()
	if speed > 0.2 and down_time <= 0.0:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-TURN * delta))
	elif focus != null and focus.is_open() and down_time <= 0.0:  # en conversation : face à l'habitant (ticket #349)
		var to := Schedules.facing(global_position, focus.speaker.global_position)
		model.rotation.y = lerp_angle(model.rotation.y, to, 1.0 - exp(-TURN * delta))
	_animate(speed, delta)
	_footsteps(speed, delta)
	_check_landing(delta)
	_check_bumps(delta)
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
	model.sitting = net_sitting
	if net_emote != emotes_seen:  # il a fait une émote chez lui : on la joue ici aussi
		emotes_seen = net_emote
		_show_emote(net_emote_name, net_ping)
	if net_tumble != tumbles:  # il est tombé chez lui : on joue la chute ici aussi
		tumbles = net_tumble
		var full := net_tumble_dir.length() > 0.75
		model.tumble(net_tumble_dir, Bump.DOWN_TIME if full else Bump.STUMBLE_TIME, full)
		_tumble_feel(full)
	_check_landing(delta)
	_animate(net_speed, delta)


func _animate(speed: float, delta: float) -> void:
	_phase += speed * delta * 3.4
	var lift := Vehicles.current().seat_lift(peer_id) if Vehicles.current() != null else 0.0
	model.position.y = lift  # assis sur la selle ou le siège (ticket #131)
	model.animate_walk(_phase, 0.0 if lift > 0.0 else clampf(speed / 2.0, 0.0, 1.0))


# ---------------------------------------------------------------- les pas (ticket #281)

var _stride := 0.0
const STEP_LENGTH := 0.62  ## mètres entre deux pas


func _footsteps(speed: float, delta: float) -> void:
	if not is_on_floor() or speed < 0.4:
		_stride = STEP_LENGTH * 0.6
		return
	_stride += speed * delta
	if _stride >= STEP_LENGTH:
		_stride = 0.0
		Audio.play(step_sound(global_position), global_position)


## Le son d'un pas selon le sol (pur) : plancher dans la mairie, route ou place pavée, sinon l'herbe.
static func step_sound(at: Vector3) -> String:
	if at.x > Village.MAIRIE_MIN.x and at.x < Village.MAIRIE_MAX.x and at.z > Village.MAIRIE_MIN.z and at.z < Village.MAIRIE_MAX.z:
		return "pas_bois"
	var half := Village.ROAD_W / 2.0
	if absf(at.z - Village.ROAD_Z) < half or absf(at.x - Village.ROAD_X) < half or Rect2(-5, -4.3, 10, 5.4).has_point(Vector2(at.x, at.z)):
		return "pas_route"
	return "pas_herbe"
