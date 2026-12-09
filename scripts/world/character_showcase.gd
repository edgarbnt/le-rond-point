class_name CharacterShowcase
extends Node3D
## Vitrine des personnages (`--vitrine-perso=VUE`), hors du village, pour juger leur dessin et leurs mouvements
## (née de la maquette #114). Vues :
##   groupe     l'équipe et deux habitants, avec plusieurs expressions ;
##   gros-plan  le maire et la secrétaire générale de près ;
##   marche     de profil : la marche décomposée (5 instants) et « porter une pile » ;
##   anim       l'équipe qui marche sur place : une image par pas de temps dans `--images=DOSSIER`.
##   elan       l'élan du corps (#296) : démarrer, s'arrêter, tourner vite, porter une haute pile, armer un lancer ;
##   demarches  six habitants de profil, chacun avec sa démarche (#296) ;
##   reactions  cinq habitants qui réagissent (#297) : bousculé, le projet donné, un dossier jeté, on le fait attendre,
##              fâché avec le joueur.
##   occupations  cinq habitants occupés (#298) : Gérard balaie, Monique arrose, Calculo mesure, Sylvie charge un sac,
##              Bernard tape au marteau.
##   betises    les bêtises en chaîne (#299) : Calculo rend un dossier jeté en râlant, Gérard s'époussette après sa
##              chute, Kévin a un tampon « VU » sur le front, Monique soupire (une chaise lancée).
##   scenes     les petites scènes (#332) : le maire tend le projet à Sylvie (la feuille passe de main en main), la
##              secrétaire glisse un tract dans une boîte aux lettres, l'adjoint souffle sur son coup de tampon.
## Avec `--screenshot=chemin.png` : capture puis quitte.

const ANIM_FRAMES := 24

var view := "groupe"
var shot := ""
var images := ""
var _walkers: Array = []  ## [modèle, décalage de phase]
var _frame := 0
var _camera: Camera3D
var _pigeons: Pigeons  ## (vue animaux) la volée, menée image par image comme les acteurs
var _actors: Array = []  ## [modèle, ce qu'il fait, point de départ] : mené image par image à 60 i/s (vues elan, demarches)
const ACT_FRAMES := 40  ## la capture des vues mises en mouvement : à cette image


func _init(args: Dictionary) -> void:
	name = "VitrinePerso"
	view = str(args.get("vitrine-perso", "groupe"))
	shot = str(args.get("screenshot", ""))
	images = str(args.get("images", ""))


func _ready() -> void:
	var ground := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(40, 0.2, 40)
	ground.mesh = mesh
	ground.position.y = -0.1
	ground.material_override = Painted.material(Palette.STONE)
	add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	match view:
		"gros-plan": _close_up()
		"marche": _walk_sheet()
		"anim": _anim()
		"elan": _elan()
		"demarches": _gaits()
		"reactions": _reactions()
		"occupations": _occupations()
		"betises": _mischief()
		"animaux": _animals()
		"scenes": _little_scenes()
		_: _group()


func _person(role: String, pos: Vector3, yaw := 0.0, expression := "content") -> PersonModel:
	var m := PersonModel.new()
	if role.begins_with("pnj"):
		_npc(m, role)
	else:
		m.apply_role(role)
	m.expression = expression
	m.position = pos
	m.rotation.y = yaw
	add_child(m)
	return m


## Deux habitants (tenue libre) : une voisine et un conseiller à lunettes.
func _npc(m: PersonModel, kind: String) -> void:
	if kind == "pnj1":
		m.body_color = Palette.ROOF
		m.pants_color = Palette.WINDOW
		m.hair_color = Color("8a5a3a")
		m.hair_style = "bob"
		m.skin_color = Palette.SKINS[2]
	else:
		m.body_color = Palette.LEAVES[2]
		m.pants_color = Palette.METAL
		m.hair_color = Palette.MAYOR_HAIR
		m.hair_style = "short"
		m.glasses = true
		m.skin_color = Palette.SKINS[1]


func _group() -> void:
	var cast := [["maire", "content"], ["secretaire", "content"], ["agent", "fier"], ["adjoint", "content"],
		["pnj1", "enerve"], ["pnj2", "panique"]]
	for i in cast.size():
		_person(cast[i][0], Vector3((i - 2.5) * 0.85, 0, 0), 0.0, cast[i][1])
	_look(Vector3(0.0, 1.3, 4.6), Vector3(0, 0.7, 0))


func _close_up() -> void:
	_person("maire", Vector3(-0.38, 0, 0), 0.15)
	_person("secretaire", Vector3(0.38, 0, 0), -0.15)
	_camera.fov = 30.0
	_look(Vector3(0.0, 1.2, 3.4), Vector3(0, 0.8, 0))


func _walk_sheet() -> void:
	for i in 5:
		var m := _person("agent", Vector3((i - 3) * 1.1, 0, 0), PI / 2.0)
		_walkers.append([m, i * PI / 4.0])
	var c := _person("secretaire", Vector3(2.75, 0, 0), PI / 2.0)
	c.hold = 2
	_stack(c)
	_camera.fov = 27.0
	_look(Vector3(-0.3, 1.2, 8.0), Vector3(-0.3, 0.6, 0))


func _anim() -> void:
	var roles := ["maire", "secretaire", "agent", "adjoint"]
	var cam := Vector3(0.0, 2.4, 5.2)
	for i in 4:
		var pos := Vector3((i % 2 - 0.5) * 1.3, 0, (i / 2) * 1.3 - 0.7)
		var m := _person(roles[i], pos, atan2(cam.x - pos.x, cam.z - pos.z) + 0.5)
		_walkers.append([m, i * 0.8])
	_look(cam, Vector3(0, 0.6, 0))


## L'élan (#296) : chacun fait vraiment son mouvement, la capture le prend au plus fort.
func _elan() -> void:
	var acts := [["demarrer", "agent"], ["s_arreter", "maire"], ["virage", "adjoint"], ["pile", "secretaire"],
		["lancer", "agent"]]
	for i in acts.size():
		var at := Vector3((i - 2.0) * 1.7, 0, 0)
		var m := _person(acts[i][1], at, 0.0, "content")
		m.set_process(false)
		if acts[i][0] == "pile":
			m.hold = 2
			m.carry = 14
			_stack(m, 14)
		_actors.append([m, acts[i][0], at])
	_camera.fov = 33.0
	_look(Vector3(0.8, 1.6, 8.6), Vector3(0, 0.65, 0))


## Six habitants de profil, chacun sa démarche (data/habitants.json, data/mouvement.json).
func _gaits() -> void:
	var ids := ["gerard", "kevin", "calculo", "monique", "dubeton", "jean_pierre"]
	for i in ids.size():
		var m := PersonModel.new()
		m.set_meta("habitant", ids[i])
		m.position = Vector3((i - 2.5) * 1.05, 0, 0)
		m.rotation.y = PI / 2.0
		add_child(m)
		m.set_process(false)
		_actors.append([m, "marcher", m.position])
	_camera.fov = 30.0
	_look(Vector3(0.0, 1.2, 9.0), Vector3(0, 0.7, 0))


## Cinq habitants de face, chacun au moment le plus parlant de sa réaction (data/visages.json).
func _reactions() -> void:
	var cast := [["gerard", "bouscule", 1.4], ["sylvie", "projet_presente", 1.2], ["calculo", "dossier_jete", 1.0],
		["monique", "attente", 0.8], ["kevin", "", 0.3]]
	for i in cast.size():
		var m := PersonModel.new()
		m.set_meta("habitant", cast[i][0])
		m.expression = "neutre"
		m.position = Vector3((i - 2.0) * 0.95, 0, 0)
		m.rotation.y = (i - 2.0) * -0.08
		add_child(m)
		m.set_process(false)
		if cast[i][1] == "":
			m.reactions.mood_face = FaceReactions.mood_for("fache", "neutre")  # fâché avec le joueur : méfiant au repos
		_actors.append([m, "reagir", m.position, cast[i][1], cast[i][2]])
	_camera.fov = 30.0
	_look(Vector3(0.0, 1.35, 6.2), Vector3(0, 0.85, 0))


func _occupations() -> void:
	var cast := [["gerard", "balayer", 0.4], ["monique", "arroser", 1.6], ["calculo", "mesurer", 2.6],
		["sylvie", "charger", 1.9], ["bernard", "marteler", 0.35]]
	for i in cast.size():
		var m := PersonModel.new()
		m.set_meta("habitant", cast[i][0])
		m.position = Vector3((i - 2.0) * 1.15, 0, (absf(i - 2.0)) * -0.25)
		m.rotation.y = (i - 2.0) * -0.25
		add_child(m)
		m.set_process(false)
		m.occupation.wanted = cast[i][1]
		_actors.append([m, "occuper", m.position, cast[i][2]])
	_camera.fov = 32.0
	_look(Vector3(0.0, 1.6, 6.4), Vector3(0, 0.6, 0))


func _mischief() -> void:
	var cast := [["calculo", "rendre"], ["gerard", "epousseter"], ["kevin", "tampon"], ["monique", "soupir"]]
	for i in cast.size():
		var m := PersonModel.new()
		m.set_meta("habitant", cast[i][0])
		m.position = Vector3((i - 1.5) * 1.2, 0, absf(i - 1.5) * -0.2)
		m.rotation.y = (i - 1.5) * -0.2
		add_child(m)
		m.set_process(false)
		var extra: Node3D = null
		match cast[i][1]:
			"rendre":  # il tend le dossier ramassé par terre, fâché
				extra = PropModels.build("chemise", "rouge")
				add_child(extra)
			"tampon":  # « VU » sur le front, jusqu'au soir
				var mark := StampMark.make("VU", Color("c8372d"), 0.15)
				m.forehead_anchor().add_child(mark)
				mark.transform = Transform3D(StampMark.basis_on(Vector3.BACK), PersonModel.FOREHEAD + Vector3.BACK * 0.004)
				mark.scale = Vector3.ONE * PersonModel.FOREHEAD_MARK
		_actors.append([m, "betise", m.position, cast[i][1], extra])
	_camera.fov = 32.0
	_look(Vector3(0.0, 1.45, 6.0), Vector3(0, 0.75, 0))
## Les animaux (#300) : Pompon qui marche, assis, roulé en boule ; derrière, une volée de pigeons qui décolle devant
## un passant qui court.
func _animals() -> void:
	var poses := ["marche", "assis", "dormir"]
	for i in poses.size():
		var c := Prop.new()
		c.setup("chat_%d" % (i + 1), "chat", PropModels.DEFAULT_FAMILY,
			Transform3D(Basis(Vector3.UP, [0.5, 2.4, -0.9][i]), Vector3((i - 1) * 0.55, PropModels.size("chat").y / 2.0, (i % 2) * 0.15)))
		c.freeze = true
		add_child(c)
		c.set_physics_process(false)
		c.set_meta("fige", true)  # (Pompon ne le promène pas : on regarde ses poses)
		var p := Pompon.new()
		p.cat = c
		p.forced_pose = poses[i]
		add_child(p)
	_pigeons = Pigeons.new()
	var runner: Array = []
	_pigeons.scarers = func() -> Array: return runner
	add_child(_pigeons)
	_pigeons.set_process(false)
	for b: Dictionary in _pigeons.birds:
		(b["node"] as Node3D).position = Vector3(randf_range(-0.9, 0.9), Pigeons.GROUND_Y, randf_range(-2.0, -1.2))
	_pigeons.set_meta("runner", runner)
	_actors.append([null, "pigeons"])
	_camera.fov = 34.0
	_look(Vector3(0.0, 0.7, 2.3), Vector3(0, 0.4, -0.6))


var _scenes: LittleScenes


## Trois petites scènes, chacune saisie à son instant parlant (temps de scène, en secondes).
func _little_scenes() -> void:
	_scenes = LittleScenes.new()
	add_child(_scenes)
	_scenes.set_process(false)  # (mené image par image, comme les autres acteurs)
	var mayor := _person("maire", Vector3(-2.2, 0, 0.0), PI / 2.0 - 0.35)  # face à face, de trois quarts
	var sylvie := PersonModel.new()
	sylvie.set_meta("habitant", "sylvie")
	sylvie.position = Vector3(-1.3, 0, 0.0)
	sylvie.rotation.y = -PI / 2.0 + 0.35
	add_child(sylvie)
	_actors.append([mayor, "petite_scene", mayor.position, "donner", {"donneur": mayor, "receveur": sylvie}, 0.78, {}, {}])
	var box := Models.instance("boite_maison")  # de profil : on voit la main entrer dans la fente
	add_child(box)
	box.position = Vector3(0.35, 0, -0.2)
	box.rotation.y = -PI / 2.0 + 0.3
	var front := box.global_basis.z
	var secretary := _person("secretaire", box.position + front * 0.55, Schedules.facing(box.position + front, box.position))
	var slot := box.global_transform * Props.MAILBOX_SLOT
	var places := {"fente": Transform3D(Basis.IDENTITY, slot + Vector3(0, 0, 0.04)),
		"dedans": Transform3D(Basis.IDENTITY, slot + Vector3(0, -0.03, -0.14))}
	_actors.append([secretary, "petite_scene", secretary.position, "glisser", {"posteur": secretary}, 0.62, places,
		{"boite": box}])
	var deputy := _person("adjoint", Vector3(1.75, 0, 0.0), -0.5)
	deputy.hold = 1
	var stamp := PropModels.build("tampon")
	add_child(stamp)
	_actors.append([deputy, "petite_scene", deputy.position, "tamponner", {"tamponneur": deputy}, 1.25, {}, {"outil": stamp}])
	_camera.fov = 34.0
	_look(Vector3(0.0, 1.5, 4.6), Vector3(0, 0.7, -0.1))


## Une image du mouvement de chacun (t : secondes depuis le début ; la capture se fait à ACT_FRAMES).
func _act(a: Array, t: float, dt: float) -> void:
	if a[1] == "pigeons":  # un passant arrive en courant à 24 images de la fin : la volée part
		if t > ACT_FRAMES / 60.0 - 0.4:
			(_pigeons.get_meta("runner") as Array).assign([Vector4(1.6, 0, -1.6, 5.6)])
		_pigeons.step(dt)
		return
	var m: PersonModel = a[0]
	var at: Vector3 = a[2]
	var end := ACT_FRAMES / 60.0
	var speed := 0.0
	match a[1]:
		"demarrer":  # immobile, puis part d'un coup vers la droite de l'image, six images avant la capture
			m.rotation.y = PI / 2.0
			speed = 3.5 if t > end - 0.1 else 0.0
		"s_arreter":  # arrive en courant vers la caméra et s'arrête net, huit images avant la capture
			m.rotation.y = 0.0
			speed = 3.5 if t < end - 0.13 else 0.0
			if t == 0.0:
				m.position = at - Vector3(0, 0, 3.5 * (end - 0.13))
		"virage":  # court en rond, serré, autour de sa place
			speed = 3.5
			if t == 0.0:
				m.position = at - Vector3(3.5 / 4.5, 0, 0)
			m.rotation.y += 4.5 * dt
		"pile":  # marche doucement, de profil, sous sa haute pile
			m.rotation.y = PI / 2.0
			speed = 1.0
			if t == 0.0:
				m.position = at - Vector3(1.0 * end * 0.5, 0, 0)
		"lancer":  # arme son lancer : la capture tombe quand le bras est au plus loin derrière
			m.rotation.y = PI / 2.0 - 0.3
			if absf(t - (end - 0.1)) < dt / 2.0:
				m.play_gesture("lancer")
		"marcher":  # sur place, de profil : la démarche se voit à la pose
			pass
		"occuper":  # l'occupation commence au début ; la capture tombe à son instant parlant (a[3] : temps dans la boucle)
			if t == 0.0:
				for k in int(1.0 / dt):
					m.animate_walk(0.0, 0.0)
					m._process(dt)
				m.occupation.offset = float(a[3]) - m.occupation.time - ACT_FRAMES / 60.0
			m.animate_walk(0.0, 0.0)
			m._process(dt)
			return
		"betise":  # la réaction commence au début ; la capture tombe à son instant parlant
			if t == 0.0:
				match str(a[3]):
					"rendre":
						m.face_react("dossier_jete")
						m.hold = 1
						m.play_gesture("tendre")
						m.gesture_time = -0.3  # (la capture tombe bras tendu)
					"epousseter":
						m.face_react("bouscule")
						m.play_gesture("epousseter")
					"tampon":
						m.face_react("tamponne")
						for k in 40:
							m._process(dt)
					"soupir":
						m.face_react("soupir")
			m._process(dt)
			if a[4] is Node3D:
				(a[4] as Node3D).global_transform = Prop.npc_hand_transform(m)
			return
		"petite_scene":  # la scène part au début ; la capture tombe à son instant parlant (a[5])
			var cast: Dictionary = a[4]
			if t == 0.0:
				var look := {} if a[3] == "tamponner" else {"kind": "chemise", "family": "jaune"}
				if a[3] == "tamponner":
					m.stamp_gesture()
				a.append(_scenes.play(str(a[3]), cast, look, a[6], a[7]))
				var ahead := maxf(float(a[5]) - end, 0.0)
				for k in int(ahead / dt):
					_scene_frame(a, dt)
			_scene_frame(a, dt)
			return
		"reagir":  # l'événement arrive au début, le visage a eu le temps d'en arriver au moment parlant
			if t == 0.0:
				if str(a[3]) != "":
					m.face_react(str(a[3]))
				for k in int(float(a[4]) / dt):
					m._process(dt)
			m._process(dt)
			return
	m.position += m.basis.z * speed * dt
	var phase: float = (t + at.x) * (3.4 * 2.0)
	m.animate_walk(phase, 1.0 if a[1] == "marcher" else clampf(speed / 2.0, 0.0, 1.0))
	m._process(dt)
	if m.has_node("Pile"):
		(m.get_node("Pile") as Node3D).transform = m.body_frame()


func _scene_frame(a: Array, dt: float) -> void:
	var run: Dictionary = a[8]
	if _scenes.runs.has(run):
		_scenes._step(run, dt)
	for c: PersonModel in (a[4] as Dictionary).values():
		c.set_process(false)
		c.animate_walk(0.0, 0.0)
		c._process(dt)
	var tool: Node3D = (a[7] as Dictionary).get("outil", null)
	if tool != null:
		tool.global_transform = (a[0] as PersonModel).right_hand()


## Une pile de dossiers dans les bras (visuel seulement, à la hauteur de Player.STACK_BASE).
func _stack(m: PersonModel, count := 3) -> void:
	var held := Node3D.new()  # suit le buste (voir _process)
	held.name = "Pile"
	m.add_child(held)
	for k in count:
		var b := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.34, 0.05, 0.26)
		b.mesh = mesh
		b.material_override = Painted.material(Palette.FOLDERS[k % Palette.FOLDERS.size()])
		b.position = Vector3(0, Player.STACK_BASE + 0.025 + k * 0.055, Player.STACK_AHEAD)
		b.rotation.y = (k - 1) * 0.08
		held.add_child(b)


func _look(from: Vector3, at: Vector3) -> void:
	_camera.position = from
	_camera.look_at(at)


func _process(_delta: float) -> void:
	if not _actors.is_empty():
		if _frame < ACT_FRAMES:
			for a: Array in _actors:
				_act(a, _frame / 60.0, 1.0 / 60.0)
		_frame += 1
		if shot != "" and _frame == ACT_FRAMES + 2:
			await UiAudit.capture(get_viewport(), shot)
			get_tree().quit()
		return
	_frame += 1
	for w: Array in _walkers:
		var m: PersonModel = w[0]
		m.animate_walk(float(w[1]) + (_frame * 0.45 if view == "anim" else 0.0), 1.0)
	if view == "anim" and images != "":
		if _frame > 3 and _frame <= ANIM_FRAMES + 3:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(images.path_join("%02d.png" % (_frame - 4)))
		elif _frame > ANIM_FRAMES + 3:
			get_tree().quit()
	elif shot != "" and _frame == 30:
		await UiAudit.capture(get_viewport(), shot)
		get_tree().quit()
