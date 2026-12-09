class_name PersonModel
extends Node3D
## Personnage cubique (joueurs et PNJ), d'après la planche de DA (prototypes/web/da/rond-point-da.html, section
## « Les personnages »), élancé et détaillé depuis le ticket #115 (maquette #114 validée par l'auteur) :
## membres articulés (genoux, coudes), vêtements et visage détaillés (PersonDetails), mouvements lisibles.
##
## Les cotes sont celles de la planche, puis tout le personnage est réduit de SCALE
## pour rester à l'échelle du village (portes, bureaux).
## Un rôle (`role`) applique une tenue par défaut et un attribut fixe, reconnaissable de loin :
##   maire : écharpe tricolore · adjoint : badge · secretaire : chemise verte · agent : gilet orange + casquette.
## Les pivots des jambes, des genoux, des bras, des coudes et de la tête sont exposés pour l'animation.

## Les grosses têtes (ticket #312, Proportions) : la tête fait Proportions.HEAD_HEIGHT et le personnage
## Proportions.CHARACTER_HEIGHT, cheveux compris ; SCALE et HEAD_SCALE s'en déduisent (le corps garde ses cotes de
## planche, il est seulement plus petit sous une tête plus grosse).
const HEAD_SIZE := Vector3(0.62, 0.58, 0.58)
const _NECK := PersonDetails.TORSO_TOP + 0.04  ## bas de la tête (cotes de la planche)
const _HEAD_SPAN := HEAD_SIZE.y + 0.06  ## de bas de la tête au haut des cheveux (× HEAD_SCALE)
const SCALE := (Proportions.CHARACTER_HEIGHT - Proportions.HEAD_HEIGHT * _HEAD_SPAN / HEAD_SIZE.y) / _NECK
const HEAD_SCALE := Proportions.HEAD_HEIGHT / (HEAD_SIZE.y * SCALE)
const HEAD_Y := _NECK + HEAD_SIZE.y * HEAD_SCALE / 2.0  ## centre de la tête (cotes de la planche)
const HEIGHT := (_NECK + _HEAD_SPAN * HEAD_SCALE) * SCALE  ## hauteur totale avec les cheveux (Proportions)
const ROLES := ["maire", "adjoint", "secretaire", "agent"]
const HAIR_STYLES := ["sides", "bob", "bun", "cap", "short"]
const HOLD_STACK_ARMS := -1.15  ## bras vers l'avant sous la pile…
const HOLD_STACK_ELBOWS := -0.4  ## … et avant-bras qui la bercent
const HOLD_TOOL_ARM := -0.5
const STAMP_GESTURE := 0.3
## Gestes d'interaction (docs/systemes/06-sensations.md) et leur durée : se pencher pour prendre ou poser, tendre le
## bras pour donner, enfoncer une feuille dans une boîte aux lettres, l'élan du lancer.
const GESTURES := {"pencher": 0.5, "tendre": 0.75, "enfoncer": 0.6, "lancer": 0.4,
	"lever_main": 3.4, "lever_deux_mains": 3.4, "hausser": 1.6,  ## (ces trois-là : le vote du conseil, #288)
	"regarder_papier": 1.4,  ## un coup d'œil à son ordre de mission quand il change (ticket #334)
	"epousseter": 1.4}  ## relevé d'une chute, on s'époussette (les bêtises en chaîne, ticket #299)
const EMOTES := ["applaudir", "raler", "montrer", "klaxon"]  ## ticket #36
const EMOTE_TIME := 1.6
const EXTRA_HEIGHT := 0.45  ## nuage ou onomatopée bien au-dessus de la grosse tête

## Nom du nœud créé pour chaque attribut de rôle (utile aux tests et au débogage).
const ATTRIBUTE_NODES := {"maire": "Echarpe", "adjoint": "Badge", "secretaire": "ChemiseVerte", "agent": "Gilet"}

@export var role := ""  ## "" (tenue libre) ou un des ROLES
@export var body_color := Color("2d55a5")
@export var skin_color := Color("f2c8a4")
@export var hair_color := Color("5a3f2c")
@export var pants_color := Color("3c4660")
@export var hair_style := "short"  ## un des HAIR_STYLES
@export var glasses := false
@export var moustache := false
var extra_roles: Array = []  ## rôles cumulés (à 1, 2 ou 3 joueurs, ticket #91) : leurs attributs s'ajoutent
@export var sash := false  ## écharpe tricolore du maire
@export var badge := false  ## badge « Adjoint(e) au maire »
@export var folder := false  ## chemise verte à la main
@export var vest := false  ## gilet orange à bandes
@export var helmet := false  ## casque de chantier

## L'apparence de la fabrique (`data/apparences.json`, modèle `assets/personnages/<look>.glb`, tickets #313, #314) :
## "" : celle du rôle, ou de l'habitant (méta « habitant »). Sans modèle, l'ancien personnage à cubes reste visible.
@export var look := ""
var rig: PersonRig  ## le squelette du modèle de la fabrique, qui suit les pivots de l'animation (null sans modèle)
## Les habitants qui empruntent une apparence (Brigitte tient le rôle de la secrétaire, décision du 07/12/2026).
const LOOK_OF := {"brigitte": "secretaire"}

## Expression du visage, réglée par set_expression() (aussi avant l'entrée dans l'arbre).
@export var expression := FaceArt.DEFAULT
var tumble_time := -1.0  ## temps écoulé dans la chute (-1 : debout) (ticket #30)
var tumble_duration := 0.0
var _tumble_axis := Vector3.RIGHT  ## axe de bascule, dans le repère du personnage
var _tumble_angle := PI / 2.0  ## à plat (chute) ou un peu penché (trébucher)
var emote := ""  ## émote en cours (ticket #36) : applaudir, raler, montrer, klaxon
var emote_time := 0.0  ## temps restant
var _emote_extra: Node3D  ## nuage noir ou onomatopée au-dessus de la tête
var after_tumble := ""  ## le geste qu'il fait une fois relevé de sa chute (« epousseter », ticket #299)
var sitting := false  ## assis sur une chaise à roulettes : jambes à l'horizontale (ticket #35)
var stamp_time := 0.0  ## temps restant du geste « tchac » du tampon (ticket #31)
var gesture := ""  ## geste d'interaction en cours (ticket #252) : pencher, tendre, enfoncer, lancer
var gesture_time := 0.0  ## temps écoulé dans ce geste
var hold := 0  ## ce que porte le personnage : 0 rien, 1 un outil, 2 une pile, 3 une pile et un outil (ticket #27)

static var _face_materials: Dictionary = {}
var knees: Array[Node3D] = []  ## pivots des genoux
var elbows: Array[Node3D] = []  ## pivots des coudes
var brows: Array[MeshInstance3D] = []  ## sourcils
var _lean := 0.0  ## buste penché en marchant
var _twist := 0.0  ## épaules qui tournent en marchant

var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var head: Node3D
var _root: Node3D
var _body: Node3D
var _face: MeshInstance3D
var _z: Label3D
var _time := 0.0
var _walk := 0.0  ## part de marche (0 à 1), pour doser les animations d'expression
var _walk_bob := 0.0
var reactions := FaceReactions.new()  ## le visage qui réagit à ce qui arrive (ticket #297, data/visages.json)
var motion := BodyMotion.new()  ## l'élan du corps (ticket #296) : tangage, roulis, tassement
var gait: Dictionary = BodyMotion.gait("normale")  ## la démarche de son caractère (data/mouvement.json)
var carry := 0  ## feuilles de la pile qu'il porte : plus elle est haute, plus il se cambre et titube
var _shape := Vector3.ONE  ## l'échelle du buste avant le tassement (respiration, pas)
var _shoulder_roll := 0.0  ## le roulis des épaules à chaque pas (démarche « roule »)
var occupation := OccupationPlayer.new()  ## ce qu'il fait de ses mains (ticket #298) : balayer, arroser…


## Tenue par défaut d'un rôle (propositions de la planche ; seuls les attributs sont fixes).
static func role_outfit(role_name: String) -> Dictionary:
	match role_name:
		"maire":
			return {"body": Palette.MAYOR_SUIT, "skin": Palette.SKINS[0], "hair": Palette.MAYOR_HAIR,
				"pants": Palette.MAYOR_SUIT, "hair_style": "sides", "moustache": true}
		"adjoint":
			return {"body": Palette.DEPUTY_CARDIGAN, "skin": Palette.SKINS[1], "hair": Color("3b2a20"),
				"pants": Palette.DEPUTY_PANTS, "hair_style": "bob", "glasses": true}
		"secretaire":
			return {"body": Palette.SECRETARY_BLOUSE, "skin": Palette.SKINS[2], "hair": Color("6b3f2a"),
				"pants": Color("3c4660"), "hair_style": "bun", "glasses": true}
		"agent":
			return {"body": Palette.AGENT_WORKWEAR, "skin": Palette.SKINS[3], "hair": Color("2a1d16"),
				"pants": Palette.AGENT_PANTS, "hair_style": "cap"}
	return {}


## Rôle des joueurs selon leur place, en attendant le lobby (P7) : J1 maire, J2 adjoint(e)…
## Le rôle par défaut d'une place : l'ordre d'arrivée de l'équipe (maire, secrétaire, agent, adjoint, ticket #91).
static func role_for_slot(slot: int) -> String:
	const ARRIVAL := ["maire", "secretaire", "agent", "adjoint"]
	return ARRIVAL[posmod(slot, ARRIVAL.size())]


## Applique la tenue par défaut et l'attribut fixe du rôle. À appeler avant l'entrée dans l'arbre.
func apply_role(role_name: String) -> void:
	role = role_name
	var o := role_outfit(role_name)
	if o.is_empty():
		if role_name != "":
			Log.warn("personnages", "Rôle inconnu : « %s », tenue libre" % role_name)
		return
	body_color = o["body"]
	skin_color = o["skin"]
	hair_color = o["hair"]
	pants_color = o["pants"]
	hair_style = o["hair_style"]
	glasses = o.get("glasses", false)
	moustache = o.get("moustache", false)


func _ready() -> void:
	if not FaceArt.is_known(expression):
		set_expression(expression)  # nom inconnu : avertissement et repli
	_time = randf() * 10.0  # pour que les PNJ ne bougent pas tous en même temps
	# l'attribut fixe du rôle est toujours présent, même si la tenue a été personnalisée
	for r: String in [role] + extra_roles:  # et ceux des rôles cumulés (ticket #91)
		match r:
			"maire": sash = true
			"adjoint": badge = true
			"secretaire": folder = true
			"agent": vest = true
	_root = Node3D.new()
	_root.name = "Modele"
	_root.scale = Vector3.ONE * SCALE
	add_child(_root)
	_body = Node3D.new()
	_root.add_child(_body)
	PersonDetails.build_body(self)
	head = Node3D.new()
	head.name = "Tete"
	head.position.y = HEAD_Y
	head.scale = Vector3.ONE * HEAD_SCALE
	_body.add_child(head)
	_part(HEAD_SIZE, Vector3.ZERO, skin_color, head)
	_build_face()
	_build_hair()
	PersonDetails.build_head(self)
	_build_attributes()
	PersonDetails.stretch_attributes(self)
	PersonDetails.dress(self)
	process_priority = 50  # après ceux qui l'animent (joueur, plannings) : le squelette suit la pose de cette image
	_attach_look.call_deferred()  # (la méta « habitant » est posée juste après l'entrée dans l'arbre)


## L'apparence à montrer : celle demandée, sinon celle de l'habitant, sinon celle du rôle.
func look_id() -> String:
	if look != "":
		return look
	if has_meta("habitant"):
		var id := str(get_meta("habitant"))
		return str(LOOK_OF.get(id, id))
	return role


func _attach_look() -> void:
	if has_meta("habitant"):
		gait = BodyMotion.gait(str(Residents.by_id(str(get_meta("habitant"))).get("demarche", "normale")))
	if rig == null and is_inside_tree():
		rig = PersonRig.attach(self, look_id())
		if rig != null:
			rig.set_face(expression, true)


func _build_face() -> void:
	_face = MeshInstance3D.new()
	_face.name = "Visage"
	var quad := QuadMesh.new()
	quad.size = Vector2(HEAD_SIZE.x, HEAD_SIZE.y)
	_face.mesh = quad
	_face.position.z = HEAD_SIZE.z / 2.0 + 0.003
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_face)
	_z = Label3D.new()
	_z.name = "Zzz"
	_z.text = "Z"
	_z.font_size = 72
	_z.pixel_size = 0.004
	_z.outline_size = 10
	_z.modulate = Palette.BLUE
	_z.outline_modulate = Palette.WHITE
	_z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_z.visible = false
	head.add_child(_z)
	_apply_face()


## Quelque chose arrive à ce personnage (un événement de data/visages.json) : son visage réagit un instant, puis
## revient à l'humeur du moment (ticket #297).
func face_react(event_name: String) -> void:
	var want := reactions.step(0.0, expression) if reactions.react(event_name, expression) else ""
	if want != "" and want != expression:
		set_expression(want)


## Change l'expression du visage (voir FaceArt.EXPRESSIONS). Nom inconnu : repli sur « content ».
## Les visages de la fabrique (#315) en ont davantage : PersonRig.FACE_OF.
func set_expression(expression_name: String) -> void:
	if not FaceArt.is_known(expression_name) and not PersonRig.FACE_OF.has(expression_name):
		Log.warn("personnages", "Expression inconnue : « %s », repli sur « %s »" % [expression_name, FaceArt.DEFAULT])
		expression_name = FaceArt.DEFAULT
	expression = expression_name
	if rig != null:
		rig.set_face(expression_name)
	if _face != null:
		_apply_face()
		head.rotation = Vector3.ZERO
		for i in arms.size():  # la marche reprend la main sur les bras à la prochaine image
			arms[i].rotation = Vector3(0, 0, (i * 2 - 1) * 0.12)


func _apply_face() -> void:
	_z.visible = expression == "endormi"
	if not FaceArt.is_known(expression):  # (une expression de la fabrique seulement : l'ancien visage garde la sienne)
		return
	var key := "%s|%s|%s|%s|%s" % [skin_color.to_html(false), expression, glasses, moustache, hair_color.to_html(false)]
	if not _face_materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = FaceArt.texture(skin_color, expression, glasses, moustache, hair_color)
		m.roughness = 1.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_face_materials[key] = m
	_face.material_override = _face_materials[key]
	_z.visible = expression == "endormi"


func _build_hair() -> void:
	var h := hair_color
	match hair_style:
		"sides":  # côtés et nuque, dessus dégarni coloré
			_part(Vector3(0.64, 0.12, 0.6), Vector3(0, 0.3, -0.02), h, head)
			_part(Vector3(0.06, 0.3, 0.5), Vector3(-0.33, 0.02, -0.04), h, head)
			_part(Vector3(0.06, 0.3, 0.5), Vector3(0.33, 0.02, -0.04), h, head)
			_part(Vector3(0.62, 0.3, 0.06), Vector3(0, 0.03, -0.31), h, head)
		"bob":  # coupe au carré
			_part(Vector3(0.66, 0.16, 0.62), Vector3(0, 0.3, 0), h, head)
			_part(Vector3(0.08, 0.46, 0.56), Vector3(-0.34, -0.02, -0.02), h, head)
			_part(Vector3(0.08, 0.46, 0.56), Vector3(0.34, -0.02, -0.02), h, head)
			_part(Vector3(0.64, 0.46, 0.08), Vector3(0, -0.02, -0.31), h, head)
		"bun":  # chignon
			_part(Vector3(0.64, 0.14, 0.6), Vector3(0, 0.3, -0.01), h, head)
			_part(Vector3(0.62, 0.36, 0.06), Vector3(0, 0.05, -0.31), h, head)
			_part(Vector3(0.24, 0.24, 0.22), Vector3(0, 0.42, -0.24), h, head)
		"cap":  # casquette orange (agent technique)
			var cap := _part(Vector3(0.66, 0.14, 0.62), Vector3(0, 0.33, 0), Palette.ORANGE, head)
			cap.name = "Casquette"
			_part(Vector3(0.5, 0.04, 0.24), Vector3(0, 0.27, 0.38), Palette.ORANGE, head)
		_:  # cheveux courts
			_part(Vector3(0.64, 0.14, 0.6), Vector3(0, 0.3, -0.01), h, head)
			_part(Vector3(0.62, 0.22, 0.06), Vector3(0, 0.12, -0.31), h, head)
	if helmet:
		_part(Vector3(0.68, 0.16, 0.64), Vector3(0, 0.36, 0), Palette.YELLOW, head)
		_part(Vector3(0.74, 0.03, 0.7), Vector3(0, 0.29, 0.02), Palette.YELLOW, head)


func _build_attributes() -> void:
	if vest:
		var v := _group("Gilet", Vector3.ZERO, _body)
		_part(Vector3(0.52, 0.4, 0.34), Vector3(0, 0.52, 0), Palette.ORANGE, v)
		for y: float in [0.42, 0.6]:
			_part(Vector3(0.53, 0.04, 0.35), Vector3(0, y, 0), Palette.VEST_STRIPE, v)
	if badge:
		var b := _group("Badge", Vector3(0.12, 0.62, 0.175), _body)
		_part(Vector3(0.17, 0.13, 0.02), Vector3.ZERO, Palette.WHITE, b)
		_part(Vector3(0.17, 0.04, 0.022), Vector3(0, 0.045, 0.001), Palette.BLUE, b)
		_part(Vector3(0.05, 0.05, 0.023), Vector3(-0.05, -0.02, 0.002), Palette.RED, b)
	if sash:
		var s := _group("Echarpe", Vector3(0, 0.5, 0.17), _body)
		s.rotation.z = 0.62
		var cols := [Palette.BLUE, Palette.WHITE, Palette.RED]
		for i in 3:
			_part(Vector3(0.06, 0.62, 0.02), Vector3((i - 1) * 0.06, 0, 0), cols[i], s)
	if folder:  # tenue dans la main droite, suit le balancement du bras
		var f := _group("ChemiseVerte", Vector3(0.05, -0.32, 0.12), arms[1])
		_part(Vector3(0.05, 0.3, 0.24), Vector3.ZERO, Palette.FOLDER_GREEN, f)
		_part(Vector3(0.04, 0.26, 0.2), Vector3(0, 0.03, 0), Palette.PAPER, f)


## Nœud de l'attribut fixe du rôle (null si le personnage n'a pas de rôle).
func role_attribute() -> Node3D:
	if not ATTRIBUTE_NODES.has(role) or _body == null:
		return null
	return _body.find_child(ATTRIBUTE_NODES[role], true, false) as Node3D


func _group(node_name: String, pos: Vector3, parent: Node3D) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	g.position = pos
	parent.add_child(g)
	return g


func _part(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = Painted.material(color, false)
	mi.position = pos
	(parent if parent != null else _body).add_child(mi)
	return mi


## phase avance avec la distance parcourue ; amount de 0 (arrêt) à 1 (pleine marche).
func animate_walk(phase: float, amount: float) -> void:
	phase *= float(gait.get("cadence", 1.0))
	var swing := sin(phase) * amount * 0.7
	var stride := swing * float(gait.get("foulee", 1.0))
	var arm := swing * float(gait.get("bras", 1.0))
	legs[0].rotation.x = stride
	legs[1].rotation.x = -stride
	arms[0].rotation.x = -arm
	arms[1].rotation.x = arm
	_walk = amount
	_walk_bob = absf(sin(phase)) * 0.05 * amount * float(gait.get("rebond", 1.0))
	_body.position.y = _walk_bob
	_walk_details(phase, amount)
	_apply_hold()


## Une marche qui se lit : le genou plie quand la jambe revient vers l'avant, le coude plie, le buste
## se penche, les épaules tournent à l'inverse des hanches, un petit écrasement quand le pied touche le sol.
func _walk_details(phase: float, amount: float) -> void:
	for i in legs.size():
		var p := phase + i * PI
		knees[i].rotation.x = amount * (0.12 + 0.9 * maxf(0.0, -cos(p))) * float(gait.get("genou", 1.0))  # la jambe revient vers l'avant : le pied se lève
		legs[i].rotation.x += -amount * 0.12  # les cuisses montent un peu plus
	for i in arms.size():
		elbows[i].rotation.x = -amount * (0.35 + 0.35 * maxf(0.0, sin(phase + i * PI))) * float(gait.get("coudes", 1.0))
	_lean = (0.08 + float(gait.get("penche", 0.0))) * amount
	_shoulder_roll = sin(phase) * float(gait.get("epaules", 0.0)) * amount
	_twist = sin(phase) * 0.1 * amount
	_shape = Vector3(1.0 + 0.03 * amount * maxf(0.0, -cos(phase * 2.0)), 1.0 - 0.04 * amount * maxf(0.0, -cos(phase * 2.0)), 1.0)


## Les bras suivent ce qu'on porte : la pile tenue devant soi à deux bras (au bras gauche seul si la main droite
## tient un outil), l'outil un peu levé dans la main droite.
## Appliqué après la marche et les expressions : porter passe avant (on ne lâche pas sa pile en paniquant).
func _apply_hold() -> void:
	if hold == 0:
		return
	if hold >= 2:
		for arm in (arms if hold == 2 else [arms[1]]):
			arm.rotation.x = HOLD_STACK_ARMS
			arm.rotation.z = 0.0
		for i in (range(2) if hold == 2 else [1]):  # les avant-bras bercent la pile, coudes pliés
			elbows[i].rotation.x = HOLD_STACK_ELBOWS
	if hold == 1 or hold == 3:
		arms[0].rotation.x = HOLD_TOOL_ARM
		arms[0].rotation.z = -0.12
		if stamp_time > 0.0:  # « tchac » : le bras se lève puis s'abat devant soi
			var k := 1.0 - stamp_time / STAMP_GESTURE
			arms[0].rotation.x = HOLD_TOOL_ARM - sin(k * PI) * 1.1 - 0.3


## Joue une émote (ticket #36). Les bras s'animent par-dessus ce qu'on fait ; on garde ce qu'on porte.
func play_emote(emote_name: String) -> void:
	if not EMOTES.has(emote_name):
		Log.warn("personnages", "Émote inconnue : « %s »" % emote_name)
		return
	emote = emote_name
	emote_time = EMOTE_TIME
	if _emote_extra != null:  # l'émote d'avant laisse sa place tout de suite
		remove_child(_emote_extra)
		_emote_extra.queue_free()
		_emote_extra = null
	if emote_name == "raler":
		_emote_extra = _cloud()
	elif emote_name == "klaxon":
		_emote_extra = _honk_label()
	if _emote_extra != null:
		_emote_extra.position = Vector3(0, HEIGHT + EXTRA_HEIGHT, 0)
		add_child(_emote_extra)


func _apply_emote(delta: float) -> void:
	if emote_time <= 0.0:
		return
	emote_time -= delta
	var t := EMOTE_TIME - emote_time
	match emote:
		"applaudir":  # les deux mains se tapent devant soi
			for i in arms.size():
				arms[i].rotation = Vector3(-1.2, 0, (-1.0 if i else 1.0) * (0.15 + absf(sin(t * 14.0)) * 0.35))  # vers l'intérieur
		"raler":  # bras croisés, on tape du pied
			for i in arms.size():
				arms[i].rotation = Vector3(-0.9, 0, (-1.0 if i else 1.0) * 0.95)  # les mains se croisent devant
			legs[0].rotation.x = -absf(sin(t * 9.0)) * 0.3
		"montrer":  # le bras droit tendu devant soi
			arms[0].rotation = Vector3(-1.55, 0, -0.1)
		"klaxon":  # la main presse la poire du klaxon, deux fois
			arms[0].rotation = Vector3(-1.0 - absf(sin(t * 8.0)) * 0.4, 0, -0.2)
	if _emote_extra != null:
		_emote_extra.position.y = HEIGHT + EXTRA_HEIGHT + sin(t * 4.0) * 0.04
		if emote == "klaxon":
			_emote_extra.scale = Vector3.ONE * (1.0 + absf(sin(t * 8.0)) * 0.25)
	if emote_time <= 0.0:
		emote = ""
		if _emote_extra != null:
			_emote_extra.queue_free()
			_emote_extra = null


## Petit nuage noir de mauvaise humeur (cubes gris foncé, matière peinte).
func _cloud() -> Node3D:
	var c := Node3D.new()
	c.name = "Nuage"
	for b in [[Vector3(0, 0, 0), 0.22], [Vector3(0.16, -0.03, 0), 0.16], [Vector3(-0.15, -0.02, 0.02), 0.17]]:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * float(b[1])
		mi.mesh = mesh
		mi.material_override = Painted.material(Palette.METAL, false)
		mi.position = b[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(mi)
	return c


## « POUET POUET » peint au-dessus de la tête.
func _honk_label() -> Node3D:
	var l := Label3D.new()
	l.name = "Pouet"
	l.text = "POUET POUET"
	l.font = Fonts.title()
	l.font_size = 56
	l.pixel_size = 0.004
	l.modulate = Palette.YELLOW
	l.outline_size = 14
	l.outline_modulate = Palette.INK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return l


## Le geste du tampon : le bras droit s'abat devant soi.
func stamp_gesture() -> void:
	stamp_time = STAMP_GESTURE


## Joue un geste d'interaction (voir GESTURES), par-dessus la marche et ce qu'on porte.
func play_gesture(gesture_name: String) -> void:
	if not GESTURES.has(gesture_name):
		Log.warn("personnages", "Geste inconnu : « %s »" % gesture_name)
		return
	gesture = gesture_name
	gesture_time = 0.0


## Part du geste à l'instant t d'un geste de durée d : il se prépare vite, tient un instant, puis revient en douceur
## (0 au début et à la fin, 1 au plus fort). Pur calcul (testé).
static func gesture_weight(t: float, d: float) -> float:
	if t <= 0.0 or t >= d or d <= 0.0:
		return 0.0
	var k := t / d
	if k < 0.3:
		var u := k / 0.3
		return 1.0 - (1.0 - u) * (1.0 - u)
	if k < 0.6:
		return 1.0
	var v := (k - 0.6) / 0.4
	return 1.0 - v * v * (3.0 - 2.0 * v)


func _apply_gesture(delta: float) -> void:
	if gesture == "" or _body == null:
		return
	gesture_time += delta
	var d: float = GESTURES[gesture]
	if gesture_time >= d or tumble_time >= 0.0:
		if _paper != null:
			_paper.visible = false
		gesture = ""
		return
	var w := gesture_weight(gesture_time, d)
	var k := gesture_time / d
	var bend := 0.0  ## le buste se penche en avant (autour des hanches)
	match gesture:
		"pencher":  # on se penche, les bras vers ce qu'on prend ou pose (la pile reste dans les bras)
			bend = 0.45 * w
			if hold < 2:
				for i in arms.size():
					if i == 0 and hold % 2 == 1:
						continue  # l'outil reste dans la main droite
					arms[i].rotation.x = lerpf(arms[i].rotation.x, -0.75, w)
					elbows[i].rotation.x = lerpf(elbows[i].rotation.x, -0.15, w)
			for i in knees.size():
				knees[i].rotation.x += 0.22 * w
		"tendre":  # on tend la feuille, bras droit bien droit devant soi
			bend = 0.12 * w
			arms[0].rotation = arms[0].rotation.lerp(Vector3(-1.35, 0, -0.08), w)
			elbows[0].rotation.x = lerpf(elbows[0].rotation.x, 0.0, w)
		"enfoncer":  # le bras pousse la feuille dans la fente : coude plié, puis bras tendu d'un coup
			bend = 0.2 * w
			var push := smoothstep(0.25, 0.55, k)
			arms[0].rotation = arms[0].rotation.lerp(Vector3(-1.0 - 0.35 * push, 0, -0.05), w)
			elbows[0].rotation.x = lerpf(elbows[0].rotation.x, lerpf(-1.0, -0.05, push), w)
		"lever_main":  # le vote à main levée : le bras droit monte bien haut, coude presque droit, et tient
			bend = -0.05 * w
			arms[0].rotation = arms[0].rotation.lerp(Vector3(-0.35, 0, -2.75), w)  # par le côté : la main dépasse de la grosse tête
			elbows[0].rotation.x = lerpf(elbows[0].rotation.x, -0.12, w)
		"lever_deux_mains":  # contre, et fier de l'être : les deux bras au ciel
			bend = -0.1 * w
			for i in arms.size():
				arms[i].rotation = arms[i].rotation.lerp(Vector3(-0.25, 0, (-1.0 if i == 0 else 1.0) * 2.6), w)
				elbows[i].rotation.x = lerpf(elbows[i].rotation.x, -0.1, w)
		"hausser":  # l'abstention : on hausse les épaules, paumes ouvertes
			for i in arms.size():
				arms[i].rotation = arms[i].rotation.lerp(Vector3(-0.35, 0, (-1.0 if i == 0 else 1.0) * 0.55), w)
				elbows[i].rotation.x = lerpf(elbows[i].rotation.x, -1.1, w)
		"regarder_papier":  # la feuille sort de la poche, on baisse les yeux dessus, on la range (le haut du corps seul)
			if hold < 2:  # (bras pris par une pile : la feuille reste en poche, on baisse seulement les yeux)
				arms[0].rotation = arms[0].rotation.lerp(Vector3(-1.05, 0, -0.35), w)
				elbows[0].rotation.x = lerpf(elbows[0].rotation.x, -1.25, w)
			head.rotation.x += 0.32 * w
			_paper_sheet().visible = w > 0.15 and hold < 2
		"epousseter":  # relevé, on s'époussette : les mains tapotent le ventre et les cuisses, tête baissée
			if gesture_time - delta < 0.35 and gesture_time >= 0.35 and is_inside_tree():
				Feel.burst("poussiere", global_position + Vector3.UP * 0.45)
			bend = 0.2 * w
			var pat := sin(gesture_time * 21.0)
			for i in arms.size():
				var ph := pat if i == 0 else -pat
				arms[i].rotation = arms[i].rotation.lerp(Vector3(-0.5 + 0.22 * ph, 0, (0.15 if i == 0 else -0.15)), w)
				elbows[i].rotation.x = lerpf(elbows[i].rotation.x, -0.95 + 0.3 * ph, w)
			head.rotation.x += 0.35 * w
		"lancer":  # on arme (le buste recule et tourne), on lance (le bras fouette), on suit le geste
			var whip := smoothstep(0.25, 0.5, k)
			bend = (-0.16 + 0.42 * whip) * w
			_body.rotation.y += lerpf(0.4, -0.3, whip) * w
			arms[0].rotation = arms[0].rotation.lerp(Vector3(lerpf(0.9, -1.7, whip), 0, -0.1), w)
			elbows[0].rotation.x = lerpf(elbows[0].rotation.x, -0.2, w)
	_body.rotation.x += bend


var _paper: MeshInstance3D  ## l'ordre de mission dans la main (créé au premier coup d'œil)


## La feuille de l'ordre de mission, au bout du bras droit (cachée hors du geste).
func _paper_sheet() -> MeshInstance3D:
	if _paper == null:
		_paper = MeshInstance3D.new()
		_paper.name = "OrdreDeMission"
		var quad := BoxMesh.new()
		quad.size = Vector3(0.21, 0.004, 0.27) * Proportions.PAPER / SCALE
		_paper.mesh = quad
		_paper.material_override = Painted.material(Palette.PAPER)
		_paper.position = Vector3(0, -0.15 * PersonDetails.ARMS - 0.05, 0.08)  # (comme right_hand : repère de la planche)
		_paper.rotation = Vector3(-0.9, 0, 0)
		elbows[0].add_child(_paper)
	return _paper


## Chute en poupée de chiffon (ou simple trébuchement) vers `direction` (horizontale, repère du monde).
## Le personnage bascule autour de ses pieds, la grosse tête rebondit, bras et jambes s'agitent, puis il se relève.
## Purement visuel : le corps de collision du joueur reste debout (pas de personnage coincé dans le sol ou un mur).
func tumble(direction: Vector3, duration: float, full := true) -> void:
	var local := global_basis.orthonormalized().inverse() * Vector3(direction.x, 0, direction.z)
	if local.length() < 0.01:
		local = Vector3.FORWARD
	_tumble_axis = Vector3.UP.cross(local.normalized()).normalized()  # le haut du corps part vers `direction`
	_tumble_angle = PI / 2.0 if full else 0.45
	tumble_duration = duration
	tumble_time = 0.0


func is_tumbling() -> bool:
	return tumble_time >= 0.0


## Angle de bascule à l'instant t d'une chute de durée d (0 debout, `full` à plat) : la chute (avec un petit rebond
## en touchant le sol), le temps au sol, puis le relevé. Pur calcul (testé).
static func tumble_angle(t: float, d: float, full: float) -> float:
	var fall := minf(0.3, d * 0.3)
	var rise := minf(0.5, d * 0.35)
	if t < 0.0 or t >= d:
		return 0.0
	if t < fall:
		var k := t / fall
		return full * k * k  # on tombe de plus en plus vite
	if t < d - rise:
		var bounce := absf(sin((t - fall) * 14.0)) * exp(-(t - fall) * 6.0) * 0.12
		return full * (1.0 - bounce)  # rebond en touchant le sol
	var r := (t - (d - rise)) / rise
	return full * (1.0 - r * r * (3.0 - 2.0 * r))  # on se relève


func _apply_tumble(delta: float) -> void:
	if tumble_time < 0.0 or _root == null:
		return
	tumble_time += delta
	if tumble_time >= tumble_duration:
		tumble_time = -1.0
		_root.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), Vector3.ZERO)
		head.position = Vector3(0, HEAD_Y, 0)
		if after_tumble != "":
			play_gesture(after_tumble)
			after_tumble = ""
		return
	var t := tumble_time
	var fall := minf(0.3, tumble_duration * 0.3)
	if t - delta < fall and t >= fall and _tumble_angle > 1.0 and is_inside_tree():  # il touche le sol (ticket #252)
		Feel.squash(self, Vector3.UP, 0.18)
		Feel.burst("poussiere", global_transform * (Basis(_tumble_axis, PI / 2.0) * Vector3(0, HEIGHT * 0.6, 0)))
	var angle := tumble_angle(t, tumble_duration, _tumble_angle)
	_root.transform = Transform3D(Basis(_tumble_axis, angle).scaled(Vector3.ONE * SCALE), Vector3.ZERO)
	var flail := exp(-t * 1.5)  # bras et jambes s'agitent, de moins en moins
	for i in arms.size():
		arms[i].rotation = Vector3(sin(t * 17.0 + i * 2.0) * 1.3 * flail - 0.4, 0, (1.0 if i else -1.0) * (0.6 + 0.5 * flail))
	for i in legs.size():
		legs[i].rotation.x = sin(t * 13.0 + i * 3.0) * 0.8 * flail
	# la grosse tête rebondit en touchant le sol (planche de DA : « drôle quand ça tombe »)
	head.position = Vector3(0, HEAD_Y + absf(sin(t * 11.0)) * 0.12 * exp(-t * 2.5), 0)


## Là où se collent les marques de tampon (ticket #31) : le corps, qui suit la chute en poupée de chiffon.
## Repère du corps : à l'échelle de la planche (avant SCALE), tête centrée à HEAD_Y.
func mark_anchor() -> Node3D:
	return _body if _body != null else self


## Le front (ticket #299) : un coup de tampon sur un personnage s'y imprime et y reste jusqu'au soir. Repère de la
## tête (`forehead_anchor`), qui suit ses mouvements ; la normale est +z (le personnage regarde vers +z).
const FOREHEAD := Vector3(0, HEAD_SIZE.y * 0.28, HEAD_SIZE.z / 2.0 + 0.02)
const FOREHEAD_MARK := 0.62  ## la marque, plus petite sur le front que sur un dossier


func forehead_anchor() -> Node3D:
	return head if head != null else mark_anchor()


## Main droite (bout du bras droit), dans le repère du monde : là où se tient l'outil.
func right_hand() -> Transform3D:
	if rig != null:
		return rig.right_hand()
	return elbows[0].global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.15 * PersonDetails.ARMS - 0.05, 0.05))


## Main gauche (ticket #298), dans le repère du monde.
func left_hand() -> Transform3D:
	if rig != null:
		return rig.left_hand()
	return elbows[1].global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.15 * PersonDetails.ARMS - 0.05, 0.05))


## Petites animations liées à l'expression (planche : tête penchée et « Z » quand on dort,
## tremblement quand on panique, bras levé quand on est fier).
func _process(delta: float) -> void:
	if head == null:
		return
	_time += delta
	var t := _time
	var still := 1.0 - _walk  # à l'arrêt, l'expression s'exprime pleinement
	var bob := 0.0
	match expression:
		"endormi":
			head.rotation = Vector3(0.18, 0, 0.18) * still
			bob = sin(t * 1.2) * 0.015 * still
			var k := fmod(t * 0.5, 1.0)
			_z.position = Vector3(0.35, 0.5 + k * 0.3, 0)
			_z.modulate.a = 1.0 - k
			_z.outline_modulate.a = 1.0 - k
		"panique":
			head.rotation = Vector3(0, 0, sin(t * 20.0) * 0.06)
			bob = absf(sin(t * 14.0)) * 0.04 * still
			for i in arms.size():
				arms[i].rotation.x = lerpf(sin(t * 16.0 + i * 3.0) * 1.2, arms[i].rotation.x, _walk)
		"fier":  # le poing levé de côté (vu de face, la planche le cachait derrière la tête)
			head.rotation = Vector3(-0.08, 0, 0)
			bob = absf(sin(t * 3.0)) * 0.05 * still
			arms[1].rotation = Vector3(0, 0, 2.5 + sin(t * 6.0) * 0.12)
		"enerve":
			head.rotation = Vector3(0.05, 0, sin(t * 9.0) * 0.03)
			for i in arms.size():
				arms[i].rotation.x = lerpf(-0.3 + sin(t * 8.0 + i) * 0.25, arms[i].rotation.x, _walk)
		_:
			head.rotation = Vector3(0, 0, sin(t * 0.9) * 0.05 * still)
			bob = sin(t * 2.0) * 0.012 * still
	_body.position.y = _walk_bob + bob
	var want := reactions.step(delta, expression)  # le visage qui réagit (ticket #297)
	if want != "" and want != expression:
		set_expression(want)
	_brow_pose()
	_idle_details(t, still)
	stamp_time = maxf(stamp_time - delta, 0.0)
	if sitting:
		for leg in legs:
			leg.rotation.x = -1.45  # jambes tendues devant soi
		for k in knees:  # assis pour de bon : les genoux plient
			k.rotation.x = 1.35
	_apply_hold()
	_apply_occupation(delta)
	_apply_gesture(delta)
	_apply_emote(delta)
	_apply_scene()
	_apply_motion(delta)
	_apply_tumble(delta)
	if rig != null:
		_apply_lips(delta)
		rig.update(delta)
	occupation.place(self)


var _lips_text := ""  ## la réplique que dit la bouche (Lips, #369), "" : elle se tait
var _lips_t := 0.0


## Dit cette réplique : la bouche suit ses syllabes à partir de `since` secondes (la cinématique fixe son temps).
func speak(text: String, since := 0.0) -> void:
	_lips_text = text
	_lips_t = since
	if rig != null:
		rig.set_mouth(Lips.open_at(text, since))


func is_speaking() -> bool:
	return _lips_text != ""


func _apply_lips(delta: float) -> void:
	if _lips_text == "":
		return
	_lips_t += delta
	var open := Lips.open_at(_lips_text, _lips_t)
	if _lips_t >= Lips.duration(_lips_text):
		_lips_text = ""
		open = false
	rig.set_mouth(open)


var scene_pose := {}  ## la pose d'une petite scène (ticket #332, LittleScene.pose_at) : {champ: [valeur, part]}
var scene_weight := 0.0  ## son poids sur le corps (0 : aucune scène)
var scene_time := 0.0  ## (pour « agite » : les mains qui s'agitent)


## Une petite scène (ticket #332) : sa pose passe par-dessus tout le reste du haut du corps (le joueur peut marcher :
## ses jambes restent à lui). Une chute l'emporte.
func _apply_scene() -> void:
	if scene_weight <= 0.0 or scene_pose.is_empty() or tumble_time >= 0.0:
		return
	var w := scene_weight
	var shake := 0.0
	if scene_pose.has("agite"):
		shake = sin(scene_time * 22.0) * float(scene_pose["agite"][0]) * float(scene_pose["agite"][1])
	for i in 2:
		var f: String = ["bras_d", "bras_g"][i]
		if scene_pose.has(f):
			var v: Vector2 = scene_pose[f][0]
			var target := Vector3(v.x + (shake if i == 0 else -shake), 0.0, (-1.0 if i == 0 else 1.0) * v.y)
			arms[i].rotation = arms[i].rotation.lerp(target, w * float(scene_pose[f][1]))
		var c: String = ["coude_d", "coude_g"][i]
		if scene_pose.has(c):
			elbows[i].rotation.x = lerpf(elbows[i].rotation.x, float(scene_pose[c][0]), w * float(scene_pose[c][1]))
	for pair: Array in [["buste", _body, 0], ["tour", _body, 1], ["tete", head, 0], ["tete_y", head, 1]]:
		if scene_pose.has(pair[0]):
			var node: Node3D = pair[1]
			var amount := float(scene_pose[pair[0]][0]) * float(scene_pose[pair[0]][1]) * w
			if int(pair[2]) == 0:
				node.rotation.x += amount
			else:
				node.rotation.y += amount
	if scene_pose.has("genoux"):
		for k in knees:
			k.rotation.x += float(scene_pose["genoux"][0]) * float(scene_pose["genoux"][1]) * w


## L'occupation (ticket #298) : la pose de son activité, par-dessus le repos ; gestes, émotes et chute passent
## devant. Ses bras restent libres quand il marche, porte, est assis ou fait un geste.
func _apply_occupation(delta: float) -> void:
	var free := _walk < 0.05 and tumble_time < 0.0 and gesture == "" and emote_time <= 0.0 and not sitting and hold == 0
	var p := occupation.step(self, delta, free, _walk >= 0.05)
	var w := occupation.weight
	if p.is_empty() or w <= 0.0:
		return
	for i in 2:
		var f: String = ["bras_d", "bras_g"][i]
		if p.has(f):
			var v: Vector2 = p[f]
			var target := Vector3(v.x, 0.0, (-1.0 if i == 0 else 1.0) * v.y)
			arms[i].rotation = Vector3(arms[i].rotation.x, 0.0, 0.0).lerp(target, w)  # (rien d'autre ne remet l'écart à zéro)
		var c: String = ["coude_d", "coude_g"][i]
		if p.has(c):
			elbows[i].rotation.x = lerpf(elbows[i].rotation.x, float(p[c]), w)
	_body.rotation.x += float(p.get("buste", 0.0)) * w
	_body.rotation.y += float(p.get("tour", 0.0)) * w
	head.rotation.x += float(p.get("tete", 0.0)) * w
	head.rotation.y += float(p.get("tete_y", 0.0)) * w
	for k in knees:
		k.rotation.x += float(p.get("genoux", 0.0)) * w


## L'élan (ticket #296) : le buste penche et s'incline autour des hanches, le corps se tasse, les jambes plient
## pour que les pieds restent posés. Appliqué après la marche, les gestes et les émotes, avant le squelette.
func _apply_motion(delta: float) -> void:
	var active := is_inside_tree() and not sitting and tumble_time < 0.0
	if active:
		motion.step(delta, global_transform, carry if hold >= 2 else 0, _walk)
	var q := motion.squash if active else 0.0
	if active:
		_body.rotation.x += motion.pitch
		_body.rotation.z += motion.total_roll()
	_body.scale = _shape * Vector3(1.0 + q * 0.35, 1.0 - q * 0.5, 1.0 + q * 0.35)
	# on plie aux hanches, pas aux pieds : le buste tourne autour de la hauteur des hanches
	var hip := Vector3(0, PersonDetails.HIP, 0)
	var shift := hip - Basis.from_euler(_body.rotation) * hip
	var drop := q * PersonDetails.HIP
	_body.position = Vector3(shift.x, _body.position.y + shift.y - drop, shift.z)
	for i in legs.size():
		legs[i].position.y = PersonDetails.HIP - drop
		if drop > 0.0:
			var bend := leg_fold(-knees[i].position.y, PersonDetails.HIP + knees[i].position.y, drop)
			legs[i].rotation.x -= bend.x
			knees[i].rotation.x += bend.y


## Le repère du buste dans celui du personnage (avec le pas et le tassement : sa base n'est pas orthonormée) : ce que
## tiennent les bras le suit quand on se penche, se cambre ou titube (la pile de documents, ticket #296).
func body_frame() -> Transform3D:
	if _root == null or _body == null:
		return Transform3D.IDENTITY
	return _root.transform * _body.transform * _root.transform.affine_inverse()


## Les angles qui gardent le pied à sa place quand la hanche descend de `drop` (jambe de deux segments, cuisse
## `thigh`, tibia jusqu'au sol `shin`) : [cuisse vers l'avant, genou vers l'arrière]. Pur calcul (testé).
static func leg_fold(thigh: float, shin: float, drop: float) -> Vector2:
	var reach := clampf(thigh + shin - drop, absf(thigh - shin) + 0.001, thigh + shin)
	var a := acos(clampf((thigh * thigh + reach * reach - shin * shin) / (2.0 * thigh * reach), -1.0, 1.0))
	var b := acos(clampf((shin * shin + reach * reach - thigh * thigh) / (2.0 * shin * reach), -1.0, 1.0))
	return Vector2(a, a + b)


## Les sourcils suivent l'expression : froncés en colère, hauts quand on panique, bas quand on dort.
func _brow_pose() -> void:
	var tilt := {"enerve": 0.45, "panique": -0.3, "endormi": 0.0, "fier": -0.15}.get(expression, 0.0) as float
	var lift := {"panique": 0.05, "fier": 0.02, "endormi": -0.03, "enerve": -0.02}.get(expression, 0.0) as float
	for i in brows.size():
		var s := -1.0 if i == 0 else 1.0
		brows[i].rotation.z = -s * tilt
		brows[i].position.y = 0.15 + lift


## À l'arrêt : on respire, le poids passe d'une jambe à l'autre, le regard se promène. En marchant :
## le buste penché et les épaules qui tournent (calculés par _walk_details).
func _idle_details(t: float, still: float) -> void:
	_body.rotation = Vector3(_lean, _twist, sin(t * 0.7) * 0.03 * still + _shoulder_roll)
	head.rotation.y += -_twist * 0.8 + sin(t * 0.37) * 0.25 * smoothstep(0.3, 1.0, absf(sin(t * 0.37))) * still
	var breath := sin(t * 1.6) * 0.015 * still
	if _walk < 0.05:
		_shape = Vector3(1.0 + breath, 1.0 + breath * 0.5, 1.0 + breath)
	if not sitting and _walk < 0.05 and tumble_time < 0.0:
		var shift := sin(t * 0.7)
		knees[0].rotation.x = maxf(0.0, shift) * 0.18 * still  # le genou du côté qui se repose plie un peu
		knees[1].rotation.x = maxf(0.0, -shift) * 0.18 * still
		for e in elbows:
			e.rotation.x = -0.12 * still
	_lean = move_toward(_lean, 0.0, 0.02)
	_twist = move_toward(_twist, 0.0, 0.02)
	_shoulder_roll = move_toward(_shoulder_roll, 0.0, 0.01)
