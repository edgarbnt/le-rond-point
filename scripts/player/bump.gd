class_name Bump
extends RefCounted
## Courir et bousculer (ticket #30), en calcul pur (testé à part).
## « Un joueur qui court percute quelqu'un → chute en poupée de chiffon (~2 s), tout ce qu'il porte s'éparpille »
## (docs/roles-et-mecaniques.md). Décision de l'auteur (25/11/2026) : on peut courir, et on ne bouscule qu'en courant.

const RUN_SPEED := 5.6  ## m/s en courant (3,2 en marchant)
const MIN_SPEED := 4.3  ## en dessous, on frôle sans renverser : il faut vraiment courir
const REACH := 0.62  ## distance entre les deux personnages au moment du choc (deux capsules de 0,27 m + marge)
const FACING := 0.5  ## il faut foncer vers l'autre (cosinus de l'angle : 60° au plus)
const DOWN_TIME := 2.0  ## secondes au sol en poupée de chiffon, relevé compris
const STUMBLE_TIME := 0.6  ## le coureur trébuche, moins longtemps
const KNOCKBACK := 3.2  ## vitesse donnée à celui qui tombe (m/s)
const COOLDOWN := 1.0  ## pas deux bousculades de suite sur le même joueur


## Le coureur (position, vitesse) renverse-t-il celui qui est à `other` ?
static func hits(runner_pos: Vector3, runner_vel: Vector3, other_pos: Vector3) -> bool:
	var v := Vector3(runner_vel.x, 0, runner_vel.z)
	if v.length() < MIN_SPEED:
		return false
	var to := Vector3(other_pos.x - runner_pos.x, 0, other_pos.z - runner_pos.z)
	if to.length() > REACH or absf(other_pos.y - runner_pos.y) > 0.8:
		return false
	return to.length() < 0.01 or v.normalized().dot(to.normalized()) >= FACING


## Direction de la chute : dans le sens de la course, un peu de côté selon où l'on a été touché.
static func push_direction(runner_pos: Vector3, runner_vel: Vector3, other_pos: Vector3) -> Vector3:
	var v := Vector3(runner_vel.x, 0, runner_vel.z).normalized()
	var to := Vector3(other_pos.x - runner_pos.x, 0, other_pos.z - runner_pos.z)
	var d := v + (to.normalized() if to.length() > 0.01 else v)
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD
