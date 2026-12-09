class_name BodyMotion
extends RefCounted
## L'élan d'un corps (ticket #296, docs/systemes/12-personnages-vivants.md) : des ressorts amortis qui tirent de la
## position et de l'orientation du personnage dans le monde le mouvement secondaire de son buste.
## Pur calcul : on lui donne la pose de l'image, il rend le tangage, le roulis et le tassement (testé).
## Le personnage regarde vers +Z dans son repère ; tangage > 0 : penché en avant ; roulis > 0 : la tête part vers -X.

const DATA := "res://data/mouvement.json"
const MAX_STEP := 1.0 / 30.0  ## pas d'intégration le plus long (une image lente se découpe)
const TELEPORT := 1.5  ## (m) un saut de position plus grand en une image : on repart de zéro (téléportation)
const VELOCITY_SMOOTH := 18.0  ## lissage de la vitesse mesurée (une position reçue du réseau arrive par à-coups)

static var _data: Dictionary = {}

var pitch := 0.0  ## (rad) buste penché en avant
var roll := 0.0  ## (rad) buste incliné sur le côté
var squash := 0.0  ## (part de hauteur, ≥ 0) le corps tassé, le bassin qui descend

var _pitch_v := 0.0
var _roll_v := 0.0
var _squash_v := 0.0
var _velocity := Vector3.ZERO  ## vitesse lissée, dans le monde
var _last_pos := Vector3.ZERO
var _started := false
var _sway := 0.0  ## (rad) l'oscillation de qui titube sous sa pile
var _sway_time := 0.0


## Les réglages : une section de data/mouvement.json (« ressorts », « demarches »).
static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f == null:
			Log.error("personnages", "Réglages du mouvement introuvables : %s" % DATA)
			return {"ressorts": {}, "demarches": {"normale": {}}}
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		_data = parsed if parsed is Dictionary else {"ressorts": {}, "demarches": {"normale": {}}}
	return _data


## Un réglage des ressorts, avec sa valeur de repli.
static func tuning(section: String, key: String, fallback: float) -> float:
	var s: Dictionary = data().get("ressorts", {}).get(section, {})
	return float(s.get(key, fallback))


## La démarche d'un caractère (cadence, foulée, bras…), complétée par la démarche normale.
static func gait(name: String) -> Dictionary:
	var all: Dictionary = data().get("demarches", {})
	var g: Dictionary = (all.get("normale", {}) as Dictionary).duplicate()
	if name != "" and name != "normale":
		if not all.has(name):
			Log.warn("personnages", "Démarche inconnue : « %s »" % name)
		g.merge(all.get(name, {}), true)
	return g


## Un pas de ressort amorti (Euler semi-implicite) : rend [position, vitesse].
static func spring(x: float, v: float, target: float, stiffness: float, damping: float, dt: float) -> Vector2:
	v += (stiffness * (target - x) - damping * v) * dt
	x += v * dt
	return Vector2(x, v)


## Avance d'une image. `pose` : le personnage dans le monde ; `carry` : feuilles de la pile qu'il porte ;
## `walking` : part de marche (0 à 1).
func step(delta: float, pose: Transform3D, carry := 0, walking := 0.0) -> void:
	if delta <= 0.0:
		return
	if not _started or pose.origin.distance_to(_last_pos) > TELEPORT:
		_started = true
		_last_pos = pose.origin
		_velocity = Vector3.ZERO
		return
	var measured := (pose.origin - _last_pos) / delta
	_last_pos = pose.origin
	var left := delta
	while left > 0.0:
		var dt := minf(left, MAX_STEP)
		left -= dt
		_integrate(dt, measured, pose.basis, carry, walking)


func _integrate(dt: float, measured: Vector3, basis: Basis, carry: int, walking: float) -> void:
	var before := _velocity
	_velocity = _velocity.lerp(measured, 1.0 - exp(-VELOCITY_SMOOTH * dt))
	var accel := (_velocity - before) / dt
	var local := basis.orthonormalized().inverse() * accel  # dans le repère du personnage
	var flat := Vector2(_velocity.x, _velocity.z).length()
	# le tangage : on part en avant en accélérant, l'inertie pousse en avant au freinage (puis le ressort rebondit)
	var gain := tuning("tangage", "par_acceleration", 0.03) if local.z > 0.0 else tuning("tangage", "par_freinage", 0.03)
	var lean_max := tuning("tangage", "max", 0.3)
	var target_pitch := clampf(absf(local.z) * gain, 0.0, lean_max)
	# la pile : on se cambre en arrière, d'autant plus qu'elle est haute
	if carry > 0:
		target_pitch -= minf(carry * tuning("pile", "cambre_par_feuille", 0.015), tuning("pile", "cambre_max", 0.18))
	var p := spring(pitch, _pitch_v, target_pitch, tuning("tangage", "raideur", 120.0), tuning("tangage", "amorti", 9.0), dt)
	pitch = clampf(p.x, -lean_max, lean_max)
	_pitch_v = p.y
	# le roulis : vers l'intérieur du virage (l'accélération de côté), plus fort en allant vite
	var bank_max := tuning("roulis", "max", 0.22)
	var target_roll := clampf(-local.x * tuning("roulis", "par_virage", 0.05), -bank_max, bank_max)
	var heavy := maxi(0, carry - int(tuning("pile", "titube_des", 6)))
	_sway_time += dt * (2.0 + flat)
	var sway_amp := minf(heavy * tuning("pile", "titube_par_feuille", 0.012), tuning("pile", "titube_max", 0.12))
	_sway = sin(_sway_time * 2.3) * sway_amp * clampf(walking, 0.0, 1.0)
	var r := spring(roll, _roll_v, target_roll, tuning("roulis", "raideur", 90.0), tuning("roulis", "amorti", 10.0), dt)
	roll = clampf(r.x, -bank_max, bank_max)
	_roll_v = r.y
	# le tassement : un coup à l'arrêt (on freine) et à la réception (la vitesse vers le bas s'annule)
	var squash_max := tuning("tassement", "max", 0.1)
	var braking := maxf(0.0, -local.z - tuning("tassement", "freinage_des", 6.0))  # un vrai coup de frein, pas un ralenti
	var landing := maxf(0.0, accel.y) if before.y < -1.5 else 0.0
	_squash_v += (braking * tuning("tassement", "a_l_arret", 0.02) + landing * tuning("tassement", "a_la_reception", 0.01)) * dt
	var s := spring(squash, _squash_v, 0.0, tuning("tassement", "raideur", 260.0), tuning("tassement", "amorti", 14.0), dt)
	squash = clampf(s.x, 0.0, squash_max)
	_squash_v = s.y if s.x >= 0.0 else maxf(s.y, 0.0)


## Le roulis à montrer : l'élan du virage, plus l'oscillation de qui titube sous sa pile.
func total_roll() -> float:
	return roll + _sway


## La vitesse lissée du corps (m/s, dans le monde).
func velocity() -> Vector3:
	return _velocity
