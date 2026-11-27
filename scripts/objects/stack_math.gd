class_name StackMath
extends RefCounted
## La pile qui vacille (ticket #29), en calcul pur (testé à part).
## « Plus la pile est haute, plus elle penche ; au-delà d'environ 6 documents, elle tombe au moindre virage »
## (docs/roles-et-mecaniques.md, cadrage : environ 6 documents).
##
## La pile est un ressort amorti : les accélérations du porteur (démarrer, freiner, tourner) la font pencher dans l'autre
## sens, d'autant plus qu'elle est haute ; elle oscille puis se redresse. Au-delà d'un angle, elle tombe.
## `tilt` : de combien (radians) et vers où penche le haut de la pile, dans le plan horizontal (x, z du monde).
##
## Réglages (simulés avec la marche du joueur : 3,2 m/s, accélération 12) :
##   3 chemises : tiennent tout, même un demi-tour ;
##   6 chemises : tiennent en ligne droite et dans un virage à 90°, tombent dans un demi-tour ;
##   7 chemises : tombent au moindre virage.

const COMFORT := 6.0  ## nombre de documents de référence (cadrage)
const GAIN := 0.03  ## inclinaison par m/s² d'accélération, pour une pile de 6
const HEIGHT_POWER := 2.0  ## une pile deux fois plus haute penche quatre fois plus
const STIFFNESS := 7.0  ## pulsation du ressort (rad/s) : environ une oscillation par seconde
const DAMPING := 0.35  ## amortissement : la pile oscille deux ou trois fois avant de se calmer
const FALL_ANGLE := 0.62  ## au-delà (environ 35°), la pile tombe


## Combien une pile de `count` documents réagit (1 pour 6 documents).
static func height_factor(count: int) -> float:
	return pow(count / COMFORT, HEIGHT_POWER)


## Un pas de calcul. `state` : {"tilt": Vector2, "speed": Vector2} (modifié sur place).
## `accel` : accélération horizontale du porteur (x, z du monde). Renvoie true si la pile tombe.
static func step(state: Dictionary, accel: Vector2, count: int, delta: float) -> bool:
	var tilt: Vector2 = state.get("tilt", Vector2.ZERO)
	var speed: Vector2 = state.get("speed", Vector2.ZERO)
	if count <= 0:
		state["tilt"] = Vector2.ZERO
		state["speed"] = Vector2.ZERO
		return false
	var target := -accel * GAIN * height_factor(count)  # le haut de la pile part à l'opposé de l'accélération
	var force := (target - tilt) * STIFFNESS * STIFFNESS - speed * 2.0 * DAMPING * STIFFNESS
	speed += force * delta
	tilt += speed * delta
	state["tilt"] = tilt
	state["speed"] = speed
	return tilt.length() > FALL_ANGLE


## Simule un porteur qui marche (comme le joueur) selon des consignes de vitesse : [[temps de début, Vector2], …].
## Renvoie {"falls": bool, "peak": angle maximal}. Sert aux tests et au réglage.
static func simulate(count: int, plan: Array, duration := 2.5, start_velocity := Vector2.ZERO,
		speed := 3.2, accel_rate := 12.0) -> Dictionary:
	var dt := 1.0 / 60.0
	var v := start_velocity
	var state := {}
	var peak := 0.0
	var t := 0.0
	while t < duration:
		var wanted := Vector2.ZERO
		for p: Array in plan:
			if t >= float(p[0]):
				wanted = (p[1] as Vector2) * speed
		var nv := v.lerp(wanted, 1.0 - exp(-accel_rate * dt))
		var falls := step(state, (nv - v) / dt, count, dt)
		v = nv
		peak = maxf(peak, (state["tilt"] as Vector2).length())
		if falls:
			return {"falls": true, "peak": peak}
		t += dt
	return {"falls": false, "peak": peak}
