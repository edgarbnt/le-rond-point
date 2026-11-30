class_name PersonDetails
extends RefCounted
## MAQUETTE à valider (personnages plus détaillés) : ce que PersonModel construit en plus selon son niveau de détail
## (`PersonModel.detail`, réglé par `--perso=N`). Même style : volumes cubiques, matière peinte, palette, sans contour.
##   1. Silhouette articulée : cuisse et tibia (genou), bras et avant-bras (coude), mains avec pouce, chaussures,
##      bassin et ceinture, oreilles.
##   2. Vêtements et visage : col, cravate, revers, boutons, poches, poignets, ourlets, semelles ; nez, sourcils
##      (qui suivent l'expression), mèches de cheveux.
##   3. Mouvements lisibles (dans PersonModel) : genoux et coudes qui plient, buste penché et épaules qui tournent
##      en marchant, petit écrasement à chaque pas, respiration, poids qui passe d'une jambe à l'autre, regard qui
##      se promène, bras qui bercent la pile.
## Cotes : celles de la planche (avant PersonModel.SCALE).

const SHOE_DARK := Color("3a2f28")  ## chaussures (brun très foncé, proche de INK)
const SOLE := Color("e9dfcf")  ## semelle claire (le fond de la palette)


const TALL_LEGS := 2.0  ## proportions « grand » : jambes ×2, buste ×1,45, bras ×1,5, tête ×0,85
const TALL_TORSO := 1.45
const TALL_ARMS := 1.5
const TALL_HEAD := 0.85


## Niveau 1 : jambes et bras articulés (remplacent les membres d'un seul bloc), buste, bassin et ceinture.
## Avec `tall`, les longueurs s'allongent et la tête est posée plus haut (m.head_y, m.torso_top).
static func build_limbs(m: PersonModel) -> void:
	var kl := TALL_LEGS if m.tall else 1.0
	var kt := TALL_TORSO if m.tall else 1.0
	var ka := TALL_ARMS if m.tall else 1.0
	var hip := 0.27 * kl
	var thigh := 0.13 * kl
	var shin := hip - thigh - 0.07  # du genou au dessus de la chaussure
	var shoe := Palette.METAL if m.role == "maire" else (Palette.WOOD_DARK if m.role == "agent" else SHOE_DARK)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.11, hip, 0.0)
		m._root.add_child(leg)
		m._part(Vector3(0.17, thigh + 0.01, 0.18), Vector3(0, -thigh / 2.0, 0), m.pants_color, leg)  # cuisse
		var knee := Node3D.new()
		knee.position.y = -thigh
		leg.add_child(knee)
		m._part(Vector3(0.155, shin, 0.165), Vector3(0, -shin / 2.0, 0), m.pants_color, knee)  # tibia
		if m.tall:  # le genou, marqué
			m._part(Vector3(0.165, 0.04, 0.175), Vector3(0, 0.0, 0.0), m.pants_color.darkened(0.08), knee)
		m._part(Vector3(0.18, 0.07, 0.25), Vector3(0, -shin - 0.035, 0.035), shoe, knee)  # chaussure
		if m.detail >= 2:
			m._part(Vector3(0.165, 0.025, 0.172), Vector3(0, -shin + 0.012, 0), m.pants_color.darkened(0.18), knee)  # ourlet
			m._part(Vector3(0.185, 0.02, 0.255), Vector3(0, -shin - 0.068, 0.035), SOLE, knee)  # semelle
			m._part(Vector3(0.1, 0.012, 0.06), Vector3(0, -shin + 0.001, 0.13), shoe.lightened(0.25), knee)  # lacets
		m.legs.append(leg)
		m.knees.append(knee)
	var torso := 0.36 * kt
	m.torso_top = hip + 0.11 + torso
	m.head_y = m.torso_top + 0.29 * (TALL_HEAD if m.tall else 1.0) + (0.04 if m.tall else 0.0)
	m._part(Vector3(0.5 if not m.tall else 0.46, torso, 0.32 if not m.tall else 0.28), Vector3(0, hip + 0.11 + torso / 2.0, 0), m.body_color)  # buste
	m._part(Vector3(0.46 if not m.tall else 0.42, 0.15, 0.3 if not m.tall else 0.27), Vector3(0, hip + 0.05, 0), m.pants_color)  # bassin
	m._part(Vector3(0.47 if not m.tall else 0.43, 0.035, 0.31 if not m.tall else 0.28), Vector3(0, hip + 0.12, 0), Palette.INK.lightened(0.15))  # ceinture
	if m.tall:
		m._part(Vector3(0.14, 0.07, 0.13), Vector3(0, m.torso_top + 0.03, 0), m.skin_color.darkened(0.05))  # cou
	if m.detail >= 2:
		m._part(Vector3(0.07, 0.045, 0.02), Vector3(0, hip + 0.12, 0.16 if not m.tall else 0.145), Palette.YELLOW.darkened(0.15))  # boucle
	var upper := 0.2 * ka
	var fore := 0.15 * ka
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * (0.32 if not m.tall else 0.3), m.torso_top - 0.03, 0.0)
		arm.rotation.z = s * 0.1
		m._body.add_child(arm)
		m._part(Vector3(0.15, 0.08, 0.16), Vector3(0, 0.0, 0), m.body_color, arm)  # épaule
		m._part(Vector3(0.13, upper, 0.14), Vector3(0, -upper / 2.0 + 0.01, 0), m.body_color, arm)  # bras
		var elbow := Node3D.new()
		elbow.position.y = -upper + 0.01
		arm.add_child(elbow)
		m._part(Vector3(0.12, fore, 0.13), Vector3(0, -fore / 2.0 + 0.005, 0), m.body_color, elbow)  # avant-bras
		if m.detail >= 2:
			m._part(Vector3(0.125, 0.03, 0.135), Vector3(0, -fore + 0.015, 0), _cuff(m), elbow)  # poignet
		m._part(Vector3(0.11, 0.1, 0.11), Vector3(0, -fore - 0.05, 0.0), m.skin_color, elbow)  # main
		m._part(Vector3(0.035, 0.06, 0.04), Vector3(-s * 0.045, -fore - 0.04, 0.06), m.skin_color, elbow)  # pouce
		m.arms.append(arm)
		m.elbows.append(elbow)


## Proportions « grand » : les attributs du rôle (gilet, écharpe, badge) suivent le buste allongé.
static func stretch_attributes(m: PersonModel) -> void:
	var shift := m.torso_top - 0.74
	for n: String in ["Gilet", "Echarpe", "Badge"]:
		var node := m._body.find_child(n, false, false) as Node3D
		if node == null:
			continue
		if n == "Gilet":
			node.scale = Vector3(0.92, TALL_TORSO, 0.9)
			node.position.y = m.torso_top - 0.72 * TALL_TORSO
		elif n == "Echarpe":
			node.scale = Vector3(1.0, TALL_TORSO, 0.9)
			node.position = Vector3(0, m.torso_top - 0.27 * TALL_TORSO, 0.15)
		else:
			node.position += Vector3(0, shift, -0.02)


## Niveau 1 : oreilles (sauf sous une coupe au carré).
static func build_head(m: PersonModel) -> void:
	if m.hair_style != "bob":
		for s: float in [-1.0, 1.0]:
			m._part(Vector3(0.05, 0.13, 0.1), Vector3(s * 0.33, -0.03, 0.05), m.skin_color.darkened(0.04), m.head)
	if m.detail < 2:
		return
	m._part(Vector3(0.09, 0.08, 0.06), Vector3(0, -0.05, 0.31), m.skin_color.darkened(0.06), m.head)  # nez
	for s: float in [-1.0, 1.0]:  # sourcils : ils suivent l'expression (PersonModel._brow_pose)
		var b := m._part(Vector3(0.13, 0.03, 0.02), Vector3(s * 0.12, 0.15, 0.3), m.hair_color.darkened(0.2), m.head)
		m.brows.append(b)
	_hair_locks(m)


static func _hair_locks(m: PersonModel) -> void:
	var h := m.hair_color
	match m.hair_style:
		"short":  # trois mèches sur le front
			for i in 3:
				m._part(Vector3(0.14, 0.07, 0.06), Vector3(-0.17 + i * 0.16, 0.22 - (i % 2) * 0.02, 0.27), h, m.head)
		"bob":  # frange
			m._part(Vector3(0.6, 0.08, 0.06), Vector3(0, 0.22, 0.29), h, m.head)
		"bun":  # pince à cheveux
			m._part(Vector3(0.3, 0.045, 0.06), Vector3(0, 0.44, -0.24), Palette.RED, m.head)
		"sides":  # touffes au-dessus des oreilles
			for s: float in [-1.0, 1.0]:
				m._part(Vector3(0.08, 0.1, 0.12), Vector3(s * 0.35, 0.13, 0.0), h, m.head)


## Niveau 2 : le vêtement, selon le rôle (ou une chemise simple pour les PNJ).
static func dress(m: PersonModel) -> void:
	var b := m.body_color
	var start := m._body.get_child_count()
	match m.role:
		"maire":  # costume : chemise blanche, cravate, revers, pochette
			m._part(Vector3(0.16, 0.14, 0.02), Vector3(0, 0.66, 0.165), Palette.WHITE)
			m._part(Vector3(0.06, 0.2, 0.025), Vector3(0, 0.6, 0.17), Palette.RED.darkened(0.1))
			m._part(Vector3(0.075, 0.04, 0.026), Vector3(0, 0.7, 0.171), Palette.RED.darkened(0.25))
			for s: float in [-1.0, 1.0]:
				var lapel := m._part(Vector3(0.06, 0.24, 0.02), Vector3(s * 0.1, 0.6, 0.168), b.lightened(0.12))
				lapel.rotation.z = s * 0.35
			m._part(Vector3(0.08, 0.03, 0.02), Vector3(-0.15, 0.63, 0.17), Palette.WHITE)  # pochette
			_buttons(m, [0.5, 0.44], Palette.INK)
		"adjoint":  # gilet : col de chemise, boutons, poches
			_collar(m, Palette.WHITE)
			_buttons(m, [0.64, 0.56, 0.48, 0.42], Palette.WHITE)
			for s: float in [-1.0, 1.0]:
				m._part(Vector3(0.12, 0.08, 0.02), Vector3(s * 0.13, 0.46, 0.165), b.darkened(0.12))
		"secretaire":  # chemisier : col, poche de poitrine et stylo
			_collar(m, b.lightened(0.3))
			_buttons(m, [0.62, 0.54, 0.46], Palette.WHITE)
			m._part(Vector3(0.12, 0.1, 0.02), Vector3(-0.13, 0.6, 0.165), b.darkened(0.12))
			m._part(Vector3(0.02, 0.08, 0.02), Vector3(-0.11, 0.65, 0.175), Palette.PEN_BLUE)
		"agent":  # tenue de travail : col, mètre à la ceinture, gants
			_collar(m, b.lightened(0.15))
			m._part(Vector3(0.1, 0.1, 0.06), Vector3(0.19, 0.34, 0.15), Palette.YELLOW)  # mètre ruban
			m._part(Vector3(0.12, 0.12, 0.06), Vector3(-0.17, 0.34, 0.15), b.darkened(0.2))  # poche à outils
		_:
			_collar(m, b.lightened(0.25))
			_buttons(m, [0.6, 0.5], b.lightened(0.35))
	if m.tall:  # le buste allongé : les détails du vêtement remontent et s'étalent, contre le buste plus mince
		for i in range(start, m._body.get_child_count()):
			var n := m._body.get_child(i) as Node3D
			n.position.y = m.torso_top - (0.74 - n.position.y) * TALL_TORSO
			n.position.z -= 0.02


static func _collar(m: PersonModel, color: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var c := m._part(Vector3(0.12, 0.05, 0.03), Vector3(s * 0.065, 0.735, 0.165), color)
		c.rotation.z = -s * 0.35


static func _buttons(m: PersonModel, ys: Array, color: Color) -> void:
	for y: float in ys:
		m._part(Vector3(0.035, 0.035, 0.015), Vector3(0, y, 0.168), color)


static func _cuff(m: PersonModel) -> Color:
	return Palette.WHITE if m.role == "maire" else m.body_color.darkened(0.15)
