class_name Feel
extends RefCounted
## Les sensations : « le jeu répond » (docs/systemes/06-sensations.md, ticket #252). De petites fonctions qu'on appelle
## partout, réglées une fois pour toutes, pour que chaque action du joueur produise un retour qu'on voit :
##
##   Feel.pop(objet.model)                       petit rebond d'échelle (1 → 1,15 → 1 en 0,2 s)
##   Feel.squash(personnage, Vector3.UP)         écrasement à l'atterrissage, à l'impact (puis il reprend sa forme)
##   Feel.shake(0.3)                             secousse de la caméra de CET ordinateur (désactivable : réglages)
##   Feel.burst("poussiere", point)              particules : poussiere, papier, encre, etincelles, coeurs, feuilles,
##                                               questions (le « ? » d'un habitant perplexe)
##   Feel.hitstop(0.05)                          micro-arrêt du temps pour les chocs forts (tampon, bousculade)
##
## Réseau : ces fonctions sont locales. Ceux qui les appellent passent par ce qui est déjà partagé (l'hôte envoie
## l'évènement à tous : Props.play_feel, Stamps._rpc_mark, les compteurs de chute des joueurs) ; la secousse et le
## micro-arrêt ne concernent que le joueur de cet ordinateur.

const POP_TIME := 0.2
const POP_PEAK := 1.15
const POP_PEAK_AT := 0.35  ## part de la durée où le rebond est au plus haut
const SQUASH_TIME := 0.4
const SQUASH_AMOUNT := 0.22
const SHAKE_LIGHT := 0.18  ## un coup de tampon
const SHAKE_MEDIUM := 0.32  ## on trébuche, on se fait tamponner
const SHAKE_STRONG := 0.5  ## on se fait renverser
const HITSTOP := 0.05
const HITSTOP_SCALE := 0.05  ## pendant le micro-arrêt, le temps avance 20 fois moins vite
const POOL := 4  ## émetteurs de particules réutilisés par sorte (plusieurs gerbes en même temps)
const SETTINGS_SECTION := "affichage"
const SETTINGS_SHAKE := "secousses_camera"
## Les sortes de particules (docs/systemes/06-sensations.md) ; « questions » : le point d'interrogation d'un habitant
## à qui on donne un document qui n'est pas pour lui.
const KINDS := ["poussiere", "papier", "encre", "etincelles", "coeurs", "feuilles", "questions"]

static var _shakes_loaded := false
static var _shakes := true
static var _effects: Node3D
static var _hitstop_end := 0  ## (millisecondes) fin du micro-arrêt en cours, 0 : aucun
static var _hitstop_turn := 0  ## numéro du dernier micro-arrêt : seul son minuteur remet le temps en marche
static var _time_scale_before := 1.0
static var _meshes := {}
static var bursts := {}  ## sorte -> nombre de gerbes jouées sur cet ordinateur (tests)
static var last_burst := {}  ## la dernière gerbe : {kind, at} (tests)
static var shakes := 0  ## secousses demandées sur cet ordinateur (tests)
static var hitstops := 0


# ---------------------------------------------------------------- courbes (pures, testées)

## Facteur d'échelle d'un « pop » à l'instant t (secondes) : 1, monte vite à 1,15, redescend en douceur à 1.
static func pop_scale(t: float, peak := POP_PEAK) -> float:
	if t <= 0.0 or t >= POP_TIME:
		return 1.0
	var k := t / POP_TIME
	if k < POP_PEAK_AT:
		var u := k / POP_PEAK_AT
		return 1.0 + (peak - 1.0) * (1.0 - (1.0 - u) * (1.0 - u))  # ça part vite (ease out)
	var v := (k - POP_PEAK_AT) / (1.0 - POP_PEAK_AT)
	return 1.0 + (peak - 1.0) * (1.0 - v * v * (3.0 - 2.0 * v))  # et ça se pose en douceur


## Écrasement à l'instant t : de combien le volume est tassé le long de son axe (positif : tassé, négatif : étiré).
## Un ressort amorti : écrasé tout de suite, un petit rebond étiré, puis la forme de départ.
static func squash_amount(t: float, amount := SQUASH_AMOUNT) -> float:
	if t < 0.0 or t >= SQUASH_TIME:
		return 0.0
	return amount * exp(-t * 9.0) * cos(t * TAU / 0.26)


## Échelle (repère du nœud) d'un écrasement le long de `axis` : tassé sur l'axe, élargi autour (le volume reste à peu
## près le même, comme une balle de mousse).
static func squash_scale(t: float, axis := Vector3.UP, amount := SQUASH_AMOUNT) -> Vector3:
	var s := squash_amount(t, amount)
	var a := axis.abs().normalized() if axis.length() > 0.001 else Vector3.UP
	return Vector3.ONE * (1.0 + s * 0.5) - a * s * 1.5


# ---------------------------------------------------------------- mouvements

## Petit rebond d'échelle d'un nœud (Node3D ou Control). Un deuxième pop pendant le premier repart de l'échelle de
## départ (pas de dérive).
static func pop(node: Node, peak := POP_PEAK) -> void:
	_animate(node, POP_TIME, func(t: float) -> Variant: return pop_scale(t, peak))


## Écrasement d'un nœud le long de `axis` (dans son repère), puis retour à sa forme.
static func squash(node: Node, axis := Vector3.UP, amount := SQUASH_AMOUNT) -> void:
	if node is Control:  # (une interface : on tasse en 2D)
		_animate(node, SQUASH_TIME, func(t: float) -> Variant:
			var s := squash_scale(t, axis, amount)
			return Vector2(s.x, s.y))
	else:
		_animate(node, SQUASH_TIME, func(t: float) -> Variant: return squash_scale(t, axis, amount))


## Joue `factor(t)` (un nombre ou un vecteur d'échelle) sur l'échelle de départ du nœud pendant `duration`.
static func _animate(node: Node, duration: float, factor: Callable) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or not ("scale" in node):
		return
	var old: Variant = (node.get_meta("feel_tween") if node.has_meta("feel_tween") else null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var base: Variant = node.get_meta("feel_base_scale", node.get("scale"))
	node.set_meta("feel_base_scale", base)
	var apply := func(t: float) -> void:
		if is_instance_valid(node):
			node.set("scale", base * factor.call(t))
	var tw := node.create_tween()
	tw.tween_method(apply, 0.0, duration, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.set("scale", base)
			node.remove_meta("feel_base_scale")
			node.remove_meta("feel_tween"))
	node.set_meta("feel_tween", tw)


## Secousse de la caméra du joueur de cet ordinateur (0 à 1 ; elles s'additionnent). Rien si les secousses sont
## désactivées dans les réglages.
static func shake(strength := SHAKE_LIGHT) -> void:
	shakes += 1
	if not shakes_enabled():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var rig := tree.get_first_node_in_group("camera_rig") as CameraRig if tree != null else null
	if rig != null:
		rig.add_shake(strength)


## Micro-arrêt : le temps du jeu presque figé un court instant (temps réel), pour qu'un choc « pèse ».
static func hitstop(seconds := HITSTOP) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or seconds <= 0.0:
		return
	hitstops += 1
	var now := Time.get_ticks_msec()
	if _hitstop_end == 0:  # pas de micro-arrêt en cours : on retient la vitesse normale
		_time_scale_before = Engine.time_scale
	# un micro-arrêt pendant un autre le prolonge : le dernier minuteur remet le temps en marche (et lui seul, pour ne
	# pas le relancer trop tôt). Pas de comparaison à l'horloge : un minuteur peut sonner une image plus tôt qu'elle.
	var left := maxf(float(_hitstop_end - now) / 1000.0, 0.0) if _hitstop_end > 0 else 0.0
	var wait := maxf(seconds, left)
	_hitstop_end = now + int(wait * 1000.0)
	_hitstop_turn += 1
	var turn := _hitstop_turn
	Engine.time_scale = _time_scale_before * HITSTOP_SCALE
	tree.create_timer(wait, true, false, true).timeout.connect(func() -> void:
		if turn == _hitstop_turn:
			_hitstop_end = 0
			Engine.time_scale = _time_scale_before)


# ---------------------------------------------------------------- réglages

## Les secousses de caméra sont-elles voulues ? (user://reglages.cfg, comme le plein écran ; oui par défaut)
static func shakes_enabled() -> bool:
	if not _shakes_loaded:
		_shakes_loaded = true
		var cfg := ConfigFile.new()
		cfg.load(Controls.SETTINGS)
		_shakes = bool(cfg.get_value(SETTINGS_SECTION, SETTINGS_SHAKE, true))
	return _shakes


## Active ou coupe les secousses ; `remember` : retenu pour les prochaines parties.
static func set_shakes_enabled(on: bool, remember := true) -> void:
	_shakes = on
	_shakes_loaded = true
	if remember:
		var cfg := ConfigFile.new()
		cfg.load(Controls.SETTINGS)
		cfg.set_value(SETTINGS_SECTION, SETTINGS_SHAKE, on)
		cfg.save(Controls.SETTINGS)


# ---------------------------------------------------------------- particules

## Une gerbe de particules à cet endroit (repère du monde). `color` : la couleur imposée (l'encre du tampon) ;
## `delay` : un peu plus tard (la poussière quand l'objet touche le sol).
static func burst(kind: String, at: Vector3, color := Color(0, 0, 0, 0), delay := 0.0) -> void:
	if not KINDS.has(kind):
		Log.warn("sensations", "Sorte de particules inconnue : « %s »" % kind)
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	if delay > 0.0:
		tree.create_timer(delay).timeout.connect(func() -> void: burst(kind, at, color))
		return
	bursts[kind] = int(bursts.get(kind, 0)) + 1
	last_burst = {"kind": kind, "at": at}
	var e := _emitter(kind, tree)
	if e == null:
		return
	e.global_position = at
	var r := recipe(kind)
	e.color_initial_ramp = _ramp([color] if color.a > 0.0 else r["couleurs"])
	e.restart()


## La recette d'une sorte de particules : nombre, durée de vie, vitesse, gravité, taille, couleurs (Palette).
static func recipe(kind: String) -> Dictionary:
	match kind:
		"poussiere":  # petits cubes de terre claire qui roulent au ras du sol et s'évanouissent
			return {"nombre": 12, "vie": 0.6, "vitesse": Vector2(0.5, 1.3), "dispersion": 82.0, "gravite": -0.6,
				"amorti": 2.5, "taille": Vector2(0.6, 1.4), "couleurs": [Palette.STONE, Palette.GROUND_EDGE, Palette.BG]}
		"papier":  # des feuillets qui volent et retombent en tournant
			return {"nombre": 8, "vie": 1.1, "vitesse": Vector2(1.4, 2.6), "dispersion": 45.0, "gravite": -3.5,
				"amorti": 1.0, "taille": Vector2(0.7, 1.1), "couleurs": [Palette.PAPER, Palette.WHITE, Palette.FOLDERS[0]],
				"tourne": true}
		"encre":  # l'encre qui gicle du tampon
			return {"nombre": 14, "vie": 0.4, "vitesse": Vector2(1.2, 2.8), "dispersion": 70.0, "gravite": -9.0,
				"amorti": 0.0, "taille": Vector2(0.5, 1.2), "couleurs": [Palette.STAMP_INK]}
		"etincelles":  # un choc : de petits traits jaunes et orange
			return {"nombre": 12, "vie": 0.3, "vitesse": Vector2(2.0, 4.0), "dispersion": 180.0, "gravite": -4.0,
				"amorti": 0.0, "taille": Vector2(0.7, 1.2), "couleurs": [Palette.YELLOW, Palette.ORANGE, Palette.WHITE],
				"aligne": true}
		"coeurs":  # des petits cœurs qui montent au-dessus de l'habitant content
			return {"nombre": 4, "vie": 1.1, "vitesse": Vector2(0.5, 0.9), "dispersion": 30.0, "gravite": 0.5,
				"amorti": 0.8, "taille": Vector2(0.8, 1.2), "couleurs": [Palette.RED, Color("e9a0a9")], "face": true}
		"feuilles":  # des feuilles d'arbre qui tombent en tournoyant
			return {"nombre": 8, "vie": 1.6, "vitesse": Vector2(0.8, 1.8), "dispersion": 60.0, "gravite": -1.5,
				"amorti": 1.2, "taille": Vector2(0.7, 1.2), "couleurs": Palette.LEAVES, "tourne": true}
		"questions":  # « ? » : l'habitant ne comprend pas ce qu'on lui tend
			return {"nombre": 2, "vie": 1.0, "vitesse": Vector2(0.4, 0.7), "dispersion": 25.0, "gravite": 0.4,
				"amorti": 0.8, "taille": Vector2(0.9, 1.1), "couleurs": [Palette.BLUE, Palette.INK], "face": true}
	return {}


## Le nœud qui garde les émetteurs (dans la scène en cours) ; recréé si la scène a changé.
static func _root(tree: SceneTree) -> Node3D:
	if is_instance_valid(_effects) and _effects.is_inside_tree():
		return _effects
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	_effects = Node3D.new()
	_effects.name = "Sensations"
	parent.add_child(_effects)
	return _effects


## Le prochain émetteur libre de cette sorte (chacun à son tour).
static func _emitter(kind: String, tree: SceneTree) -> CPUParticles3D:
	var root := _root(tree)
	var turn := int(root.get_meta("tour_" + kind, 0))
	root.set_meta("tour_" + kind, (turn + 1) % POOL)
	var node_name := "%s_%d" % [kind, turn]
	var e := root.get_node_or_null(node_name) as CPUParticles3D
	if e == null:
		e = make_emitter(kind)
		e.name = node_name
		root.add_child(e)
	return e


## Un émetteur prêt à servir (une gerbe à chaque restart()).
static func make_emitter(kind: String) -> CPUParticles3D:
	var r := recipe(kind)
	var e := CPUParticles3D.new()
	e.emitting = false
	e.one_shot = true
	e.explosiveness = 0.95
	e.amount = int(r["nombre"])
	e.lifetime = float(r["vie"])
	e.local_coords = false  # les particules restent où elles sont nées, même si l'émetteur repart ailleurs
	e.direction = Vector3.UP
	e.spread = float(r["dispersion"])
	e.initial_velocity_min = (r["vitesse"] as Vector2).x
	e.initial_velocity_max = (r["vitesse"] as Vector2).y
	e.gravity = Vector3(0, float(r["gravite"]), 0)
	e.damping_min = float(r["amorti"])
	e.damping_max = float(r["amorti"])
	e.scale_amount_min = (r["taille"] as Vector2).x
	e.scale_amount_max = (r["taille"] as Vector2).y
	e.scale_amount_curve = _grow_shrink()
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.08
	if r.get("tourne", false):
		e.particle_flag_rotate_y = true
		e.angular_velocity_min = -360.0
		e.angular_velocity_max = 360.0
		e.angle_min = 0.0
		e.angle_max = 360.0
	if r.get("aligne", false):
		e.particle_flag_align_y = true
	e.mesh = _mesh(kind)
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.color_initial_ramp = _ramp(r["couleurs"])
	return e


## Les particules naissent petites, grossissent vite, puis rapetissent jusqu'à disparaître (pas de transparence :
## des volumes peints, comme le reste du jeu).
static func _grow_shrink() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(0.12, 1.0))
	c.add_point(Vector2(0.65, 0.9))
	c.add_point(Vector2(1.0, 0.0))
	return c


## Une couleur au hasard parmi celles-ci pour chaque particule (dégradé en marches).
static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var n := maxi(colors.size(), 1)
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in n:
		offsets.append(float(i) / n)
		cols.append(colors[i] if i < colors.size() else Color.WHITE)
	g.offsets = offsets
	g.colors = cols
	return g


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"papier":
			var b := BoxMesh.new()
			b.size = Vector3(0.1, 0.006, 0.13)
			m = b
		"feuilles":
			var b := BoxMesh.new()
			b.size = Vector3(0.09, 0.012, 0.06)
			m = b
		"etincelles":
			var b := BoxMesh.new()
			b.size = Vector3(0.018, 0.09, 0.018)
			m = b
		"encre":
			var b := BoxMesh.new()
			b.size = Vector3.ONE * 0.035
			m = b
		"coeurs":
			m = heart_mesh(0.14)
		"questions":
			var t := TextMesh.new()
			t.text = "?"
			t.font = Fonts.title()
			t.font_size = 48
			t.pixel_size = 0.005
			t.depth = 0.02
			m = t
		_:
			var b := BoxMesh.new()
			b.size = Vector3.ONE * 0.07
			m = b
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true  # la couleur de chaque particule
	mat.roughness = 1.0
	mat.albedo_texture = Painted.texture()  # la même matière peinte que le décor
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 4.0
	if recipe(kind).get("face", false):
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES  # toujours de face
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.surface_set_material(0, mat)
	_meshes[kind] = m
	return m


## Un cœur plat (dans le plan x, y), de cette largeur : la courbe du cœur, en triangles.
static func heart_mesh(width: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	for i in 32:
		var t := TAU * i / 32.0
		pts.append(Vector2(16.0 * pow(sin(t), 3), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)))
	var k := width / 32.0
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for p in pts:
		verts.append(Vector3(p.x * k, p.y * k, 0.0))
		normals.append(Vector3.BACK)
	var idx := Geometry2D.triangulate_polygon(pts)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
