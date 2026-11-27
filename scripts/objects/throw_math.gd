class_name ThrowMath
extends RefCounted
## Calculs du lancer (ticket #28), sans dépendance au jeu : testés à part.
## On maintient la touche « lancer » pour charger (force selon la durée, plafonnée), on relâche pour lancer.
## Une légère aide à la visée tourne le lancer vers un coéquipier proche de l'axe, de quelques degrés au plus.

const CHARGE_TIME := 0.9  ## secondes pour atteindre la force maximale
const MIN_SPEED := 3.0  ## m/s : une petite passe
const MAX_SPEED := 8.5  ## m/s : la force plafonnée (environ 7 m de portée)
const ANGLE := deg_to_rad(28.0)  ## angle de lancer au-dessus de l'horizontale
const ASSIST_CONE := deg_to_rad(22.0)  ## un coéquipier dans ce cône devant soi attire le lancer
const ASSIST_MAX := deg_to_rad(6.0)  ## l'aide ne tourne jamais le lancer de plus de 6°
const ASSIST_RANGE := 9.0


## Force de 0 à 1 selon la durée d'appui (plafonnée à 1).
static func power(hold_time: float) -> float:
	return clampf(hold_time / CHARGE_TIME, 0.0, 1.0)


## Vitesse de lancer pour une direction (horizontale) et une force de 0 à 1.
static func velocity(direction: Vector3, force: float) -> Vector3:
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	var speed := lerpf(MIN_SPEED, MAX_SPEED, clampf(force, 0.0, 1.0))
	return flat * cos(ANGLE) * speed + Vector3.UP * sin(ANGLE) * speed


## Aide à la visée : la direction tournée vers le coéquipier le mieux aligné (dans le cône, à portée),
## d'au plus ASSIST_MAX. Sans coéquipier dans le cône, la direction ne change pas.
static func assist(direction: Vector3, from: Vector3, mates: Array) -> Vector3:
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	var best_angle := ASSIST_CONE
	var best_dir := Vector3.ZERO
	for m: Vector3 in mates:
		var to := Vector3(m.x - from.x, 0, m.z - from.z)
		if to.length() < 0.5 or to.length() > ASSIST_RANGE:
			continue
		var a := flat.angle_to(to.normalized())
		if a < best_angle:
			best_angle = a
			best_dir = to.normalized()
	if best_dir == Vector3.ZERO:
		return flat
	var turn := minf(best_angle, ASSIST_MAX)
	var side := signf(flat.cross(best_dir).y)
	return flat.rotated(Vector3.UP, turn * side)


## Points de la trajectoire (sans frottement, comme la physique de l'hôte), toutes les `step` secondes.
static func arc(origin: Vector3, vel: Vector3, gravity: float, step := 0.05, count := 40) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in count:
		var t := i * step
		pts.append(origin + vel * t + Vector3.DOWN * 0.5 * gravity * t * t)
	return pts
