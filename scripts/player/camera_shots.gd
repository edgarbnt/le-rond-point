class_name CameraShots
extends RefCounted
## La caméra vivante (ticket #347, docs/systemes/15-camera.md) : le calcul pur du cadrage voulu, et du chemin pour y
## aller sans jamais sauter. `CameraRig` lit le contexte du joueur local et applique.
##
## Contexte (`shot(ctx)`) :
##   dedans        vue en coupe d'un bâtiment
##   scene         une petite scène en cours (tendre, se pencher, enfoncer, tamponner, signer)
##   interlocuteur Vector3 : où est l'habitant à qui l'on parle, relatif au joueur (absent : pas de conversation)
##   arrivee       0..1 : l'avancée de l'élargissement d'arrivée dans un lieu (absent : rien) ; lieu : Vector3 relatif
##   vitesse       m/s au sol ; immobile : secondes sans bouger ; direction : Vector3 (horizontal) où l'on va
##   zoom          la molette (ZOOM_MIN à ZOOM_MAX) ; yaw : l'angle choisi par le joueur ; tourne : il le change
## Cadrage : {hauteur, distance, regard (Vector3, relatif au joueur), biais (radians ajoutés au yaw), temps (s)}.

const HEIGHT := 6.0  ## (mètres) par défaut : haut (décision de l'auteur du 08/12) ; 4,4 avant
const DIST := 7.5  ## (mètres) en arrière ; 6,8 avant
const LOOK_Y := 0.8  ## le regard : un peu au-dessus des pieds du joueur
const IN_HEIGHT := 5.8  ## dans un bâtiment (vue en coupe)
const IN_DIST := 5.4
const ZOOM_MIN := 0.7
const ZOOM_MAX := 1.3
const ZOOM_STEP := 0.08
const WALK := 3.2  ## (m/s) Player.SPEED
const RUN := 5.6  ## (m/s) Bump.RUN_SPEED
const IDLE_AFTER := 2.0  ## (s) immobile depuis ce temps : elle se rapproche
const LEAN := 1.0  ## (m) au plus, le regard part vers où l'on va
## la petite scène : un léger rapprochement sur les mains et le visage
const SCENE_DIST := 0.75
const SCENE_HEIGHT := 0.8
## la conversation : plus bas, plus près, de biais (la caméra de côté, un peu du côté du joueur)
const TALK_HEIGHT := 3.4
const TALK_DIST := 4.6
const TALK_SIDE := -0.35  ## cos de l'angle entre (joueur → caméra) et (joueur → habitant) : un peu derrière le joueur
const TALK_MAX_BIAS := 1.3  ## (radians) on ne fait jamais tourner la caméra de plus que ça
## l'arrivée dans un lieu : elle s'élargit
const ARRIVE_TIME := 2.4
const ARRIVE_UP := 2.2
const ARRIVE_BACK := 2.8
## les vitesses les plus fortes d'une transition (au-delà, ça saute)
const MAX_MOVE := 5.0  ## m/s (hauteur, distance)
const MAX_LOOK := 4.0  ## m/s (le point regardé)
const MAX_TURN := 1.4  ## rad/s (le biais)


static func shot(ctx: Dictionary) -> Dictionary:
	var zoom := clampf(float(ctx.get("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)
	if ctx.get("dedans", false):
		return {"hauteur": IN_HEIGHT, "distance": IN_DIST, "regard": Vector3(0, LOOK_Y, 0), "biais": 0.0, "temps": 0.9}
	var h := HEIGHT * zoom
	var d := DIST * zoom
	var look := Vector3(0, LOOK_Y, 0)
	var bias := 0.0
	var time := 0.9
	# l'allure : la course recule, l'immobilité rapproche, le regard part vers où l'on va
	var speed := float(ctx.get("vitesse", 0.0))
	var run := clampf((speed - WALK) / (RUN - WALK), 0.0, 1.0)
	d *= 1.0 + 0.1 * run
	h *= 1.0 + 0.05 * run
	var idle := clampf((float(ctx.get("immobile", 0.0)) - IDLE_AFTER) / 3.0, 0.0, 1.0)
	d *= 1.0 - 0.1 * idle
	h *= 1.0 - 0.08 * idle
	var dir: Vector3 = ctx.get("direction", Vector3.ZERO)
	look += Vector3(dir.x, 0, dir.z).limit_length(1.0) * LEAN * clampf(speed / RUN, 0.0, 1.0)
	# l'arrivée dans un lieu : un élargissement, qui monte puis redescend
	if ctx.has("arrivee"):
		var e := sin(clampf(float(ctx["arrivee"]), 0.0, 1.0) * PI)
		h += ARRIVE_UP * e
		d += ARRIVE_BACK * e
		var place: Vector3 = ctx.get("lieu", Vector3.ZERO)
		look += Vector3(place.x, 0, place.z).limit_length(1.5) * e
		time = 0.6
	# la conversation : plus bas, plus près, de biais, le regard entre les deux
	if ctx.has("interlocuteur"):
		var r: Vector3 = ctx["interlocuteur"]
		r.y = 0.0
		h = TALK_HEIGHT * zoom
		d = maxf(TALK_DIST, r.length() * 1.4 + 3.0) * zoom
		look = r * 0.5 + Vector3(0, 1.0, 0)
		if not ctx.get("tourne", false) and r.length() > 0.1:
			bias = talk_bias(float(ctx.get("yaw", 0.0)), r)
		time = 0.8
	# la petite scène : on se rapproche un peu des mains, sans changer de côté
	if ctx.get("scene", false):
		h *= SCENE_HEIGHT
		d *= SCENE_DIST
		look.y = 0.7
		time = 0.35
	return {"hauteur": h, "distance": d, "regard": look, "biais": bias, "temps": time}


## Le biais de conversation : l'angle à ajouter au yaw du joueur pour voir les deux visages de trois quarts (la
## caméra sur le côté, un peu du côté du joueur) ; le plus petit des deux côtés possibles, borné.
static func talk_bias(yaw: float, r: Vector3) -> float:
	var toward := atan2(r.x, r.z)  # l'angle (même convention que le yaw) de la direction joueur → habitant
	var spread := acos(TALK_SIDE)
	var best := INF
	for side: float in [-1.0, 1.0]:
		var want := toward + side * spread
		var diff := angle_difference(yaw, want)
		if absf(diff) < absf(best):
			best = diff
	return clampf(best, -TALK_MAX_BIAS, TALK_MAX_BIAS)


## Où est la caméra (relatif au joueur) pour ce cadrage et ce yaw ; elle regarde shot["regard"].
static func eye(s: Dictionary, yaw: float) -> Vector3:
	var a := yaw + float(s["biais"])
	return Vector3(sin(a) * float(s["distance"]), float(s["hauteur"]), cos(a) * float(s["distance"]))


## Un pas vers le cadrage voulu : chaque grandeur s'en approche (en `temps` secondes, à 95 %), sans dépasser sa
## vitesse permise. `cur` est modifié et renvoyé.
static func approach(cur: Dictionary, want: Dictionary, delta: float) -> Dictionary:
	var rate := 3.0 / maxf(float(want.get("temps", 0.9)), 0.05)
	var k := 1.0 - exp(-rate * delta)
	for key: String in ["hauteur", "distance"]:
		var step := (float(want[key]) - float(cur[key])) * k
		cur[key] = float(cur[key]) + clampf(step, -MAX_MOVE * delta, MAX_MOVE * delta)
	var look_step: Vector3 = ((want["regard"] as Vector3) - (cur["regard"] as Vector3)) * k
	cur["regard"] = (cur["regard"] as Vector3) + look_step.limit_length(MAX_LOOK * delta)
	var turn := angle_difference(float(cur["biais"]), float(want["biais"])) * k
	cur["biais"] = float(cur["biais"]) + clampf(turn, -MAX_TURN * delta, MAX_TURN * delta)
	cur["temps"] = want.get("temps", 0.9)
	return cur


## Un point (relatif au joueur) est-il bien dans le cadre d'une caméra placée en `eye_pos` qui regarde `look`
## (champ vertical `fov` degrés, écran `aspect`) ? `margin` < 1 : avec de la marge sur les bords.
static func in_frame(eye_pos: Vector3, look: Vector3, point: Vector3, fov := 50.0, aspect := 16.0 / 9.0, margin := 0.85) -> bool:
	var t := Transform3D.IDENTITY.looking_at(look - eye_pos, Vector3.UP)
	var local := t.basis.inverse() * (point - eye_pos)
	if local.z >= -0.01:
		return false
	var half_v := tan(deg_to_rad(fov) / 2.0)
	var half_h := half_v * aspect
	return absf(local.x / -local.z) <= half_h * margin and absf(local.y / -local.z) <= half_v * margin
