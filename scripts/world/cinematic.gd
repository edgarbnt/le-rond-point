class_name Cinematic
extends Node3D
## La cinématique d'ouverture (ticket #77, fiche 01) : lundi 2 février 2026, 7h52. Quatre amis en covoiturage, bloqués
## au STOP du carrefour RD 12 / VC 3, dans le brouillard. Un tracteur, un camion, un autre tracteur. Le dialogue
## (data/dialogues.json) mène à l'idée : s'occuper soi-même de la mairie (deux élus, la secrétaire qui y travaille déjà,
## l'agent qui conduira les engins), sans aucune règle réelle ; puis le carton titre et « Six semaines plus tard… ».
##
## Construite par le code, jouée localement sur chaque ordinateur (l'hôte la lance chez tout le monde au début d'une
## partie qui commence à la journée 1), une seule fois. Maintenir la touche d'action la passe ; l'appuyer accélère
## les bulles. Le signal `finished` dit qu'elle est finie (ou passée).

signal finished

const STOP_Z := 6.4  ## le STOP de la VC 3 (on vient du nord, vers -z)
const ROAD_X := Village.ROAD_X + Village.ROAD_W / 4.0  ## la voie de droite de la VC 3 (on descend vers le sud)
const QUEUE_GAP := 3.6  ## d'une voiture à l'autre dans la file
const QUEUE := 5  ## voitures devant la leur (tickets #218, #233 : on voit le bouchon)
const SOUTH_QUEUE := 4  ## et la file d'en face, de l'autre côté du carrefour (vers le nord)
const SOUTH_STOP_Z := Village.ROAD_Z - Village.ROAD_W / 2.0 - 1.9  ## la tête de la file d'en face
const CAR_POS := Vector3(ROAD_X, 0.0, STOP_Z + QUEUE * QUEUE_GAP)  ## leur voiture, au bout de la file
const ARRIVE_FROM := 30.0  ## d'où arrive leur voiture (z)
const QUEUE_COLORS := [Color("c8553d"), Color("e9e1d2"), Color("6aa36f"), Color("d9a441")]
const SHOTS := ["large", "arrivee", "stop", "file"]  ## les plans d'ouverture (ticket #218)
const SKIP_HOLD := 1.0  ## secondes de touche d'action maintenue pour passer
const FOG := 0.012  ## un peu de brume du matin : on doit voir la file (ticket #218)
const LINES := ["voiture_1", "voiture_2", "voiture_3", "voiture_4", "voiture_5", "voiture_6", "voiture_7"]
## Qui dit chaque réplique (place dans la voiture : 0 conducteur, 1 passager, 2 et 3 à l'arrière).
const SPEAKERS := {"voiture_1": 0, "voiture_2": 3, "voiture_3": 1, "voiture_4": 2, "voiture_5": 0, "voiture_6": 2, "voiture_7": 3}

var people: Array[PersonModel] = []  ## maire (conducteur), adjoint, secrétaire, agent
var vehicles: Array[Node3D] = []
var car: Node3D  ## leur voiture
var queue_cars: Array[Node3D] = []  ## la file devant eux (puis celle d'en face)
var _follow := false  ## (travelling) la caméra suit leur voiture
var camera: Camera3D
var step := ""  ## étape en cours (tests, captures) : « stop », « dialogue », « titre », « fin »
var line_index := -1
const OPENING_DATE := "2026-02-02"  ## la cinématique, six semaines avant la journée 1 (fiche 01)
const VEHICLE_SCALE := 1.45  ## tracteurs, camions : à l'échelle des personnages de 1,4 m (ticket #116)
const CAR_SCALE := 1.2  ## les voitures : une par voie (ticket #233 ; 1,95 m de large)
var time_scale := 1.0  ## tests : tout va plus vite
var _hold := 0.0
var _done := false
var _previous_camera: Camera3D
var _ambiance: Ambiance
var _title: Control


func _init() -> void:
	name = "Cinematique"


func _ready() -> void:
	_build_car()
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	_place_camera(0)


## Lance la cinématique : caméra, brouillard, carton de date, puis le déroulé.
## `from` : « titre » pour aller droit au carton titre, ou une réplique (« voiture_4 ») (captures).
func play(ambiance: Ambiance = null, from := "") -> void:
	_previous_camera = get_viewport().get_camera_3d()
	camera.current = true
	if Dialogue.current() != null:  # le village se tait : on n'entend que la voiture (ticket #218)
		Dialogue.clear()
		Dialogue.current().muted = true
	_ambiance = ambiance
	if _ambiance != null:
		_ambiance.extra_fog = FOG
	if from == "titre":
		_run_title()
	elif SHOTS.has(from):
		_opening(SHOTS.find(from))
	elif from != "":
		car.position = CAR_POS
		_run(maxi(LINES.find(from), 0))
	else:
		_opening(-1)


## L'ouverture (ticket #218) : on voit le bouchon avant d'entendre qui que ce soit. Plan large de la file au carrefour,
## leur voiture qui arrive et freine au bout, le STOP où rien ne passe (klaxons), la file qui avance d'un mètre.
## `first` : commencer à ce plan (captures) ; -1 : depuis le carton de date.
func _opening(first: int) -> void:
	step = "ouverture"
	if first < 0:
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		var d := state.story_date(OPENING_DATE) if state != null else OPENING_DATE  # à la date réelle (ticket #117)
		var text := GameState.long_date(d)
		_shot_large()  # le carton de date, déjà sur le bouchon (ticket #233)
		Interface.show_ellipse("%s, 7h52" % (text.left(1).to_upper() + text.substr(1)))  # « Lundi 2 février 2026, 7h52 »
		await _wait(2.6)
		Interface.show_ellipse("")
		first = 0
	car.position = Vector3(ROAD_X, 0, ARRIVE_FROM)
	if first <= 0 and not _done:  # 1. plan large, de haut : la file arrêtée jusqu'au STOP, un tracteur qui se traîne
		step = "large"
		_send(0, 0.0)
		_shot_large()
		await _wait(1.8)
		_honk(queue_cars[0].position, "TÛÛÛT !")
		await _wait(1.0)
		_honk(queue_cars[2].position, "Pouêt.")
		await _wait(1.0)
		_honk(queue_cars[QUEUE].position, "TÛT TÛT !")  # en face aussi
		await _wait(1.6)
	if first <= 1 and not _done:  # 2. leur voiture arrive, et freine au bout de la file
		step = "arrivee"
		_follow = true
		var t := create_tween()
		t.tween_property(car, "position", CAR_POS, 3.4 * time_scale).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await _wait(3.8)
		_follow = false
	car.position = CAR_POS
	if first <= 2 and not _done:  # 3. au STOP : rien ne passe ; la voiture de tête klaxonne ; un camion, puis un tracteur
		step = "stop"
		_shot(Vector3(ROAD_X + 1.2, 4.2, STOP_Z + 1.5), Vector3(ROAD_X - 2.5, 0.3, Village.ROAD_Z - 1.0))  # en hauteur, au-dessus du STOP : la voiture de tête, la RD 12
		_send(1, 0.0)
		await _wait(1.0)
		_honk(queue_cars[0].position, "TÛÛÛÛT !")
		await _wait(1.6)
		_send(2, 0.0)
		await _wait(1.4)
	if first <= 3 and not _done:  # 4. de derrière : la file avance d'un mètre… et s'arrête. Eux aussi.
		step = "file"
		_shot(CAR_POS + Vector3(1.6, 2.2, 5.5), Vector3(ROAD_X, 0.6, STOP_Z + 2.0))
		await _wait(0.8)
		var t := create_tween().set_parallel(true)
		for c: Node3D in queue_cars.slice(0, QUEUE) + [car]:
			t.tween_property(c, "position:z", c.position.z - 1.0, 0.7 * time_scale).set_trans(Tween.TRANS_SINE)
		await _wait(1.6)
		_honk(car.position + Vector3(0, 0, 1.5), "…")
		await _wait(1.2)
	if not _done:
		_run(0)


func _run(first := 0) -> void:
	step = "stop"
	for i in range(first, LINES.size()):
		if _done:
			return
		step = "dialogue"
		line_index = i
		_place_camera(SPEAKERS[LINES[i]])
		people[2].expression = "fier" if LINES[i] == "voiture_4" else ""  # fière à sa réplique seulement (ticket #233)
		if LINES[i] == "voiture_4":  # silence : tout le monde se tourne vers la secrétaire
			for p: PersonModel in [people[0], people[1], people[3]]:
				var to := people[2].position - p.position
				p.rotation.y = atan2(to.x, to.z)  # vers la secrétaire, à l'arrière
			await _wait(1.0)
		if LINES[i] == "voiture_5":
			_send(0, 0.0)  # encore un tracteur
		var speaker := people[SPEAKERS[LINES[i]]]
		Dialogue.say_line_local(speaker, LINES[i])
		await _line_done(speaker)
	if _done:
		return
	_send(2, 0.0)  # le tracteur passe enfin ; klaxon derrière eux
	_place_camera(-1)
	await _wait(1.0)
	var horn := AudioStreamPlayer3D.new()
	horn.stream = Sounds.honk()
	horn.position = car.position + Vector3(0, 1, 3)
	add_child(horn)
	horn.play()
	await _wait(1.2)
	_run_title()


func _run_title() -> void:
	step = "titre"
	_show_title()
	await _wait(3.0)
	_hide_title()
	Interface.show_ellipse("Six semaines plus tard…")
	await _wait(2.5)
	finish()


## Fin (ou passée) : on rend la caméra et le brouillard, on range tout.
func finish() -> void:
	if _done:
		return
	_done = true
	step = "fin"
	Interface.show_ellipse("")
	Dialogue.clear()
	if Dialogue.current() != null:
		Dialogue.current().muted = false
	_hide_title()
	if _ambiance != null:
		_ambiance.extra_fog = 0.0
	if _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.current = true
	Log.info("cinematique", "Cinématique finie")
	finished.emit()
	for i in 3:  # les déroulés en attente voient la fin et s'arrêtent, puis on range
		await get_tree().process_frame
	queue_free()


func _process(delta: float) -> void:
	if _done:
		return
	_hold = _hold + delta if Input.is_action_pressed("interact") else 0.0
	if _hold >= SKIP_HOLD:
		Log.info("cinematique", "Cinématique passée")
		finish()
	if _follow:  # le travelling : on suit leur voiture, de côté, un peu en avant
		camera.position = car.position + Vector3(-4.2, 1.9, -1.0)
		camera.look_at(car.position + Vector3(0, 0.7, -2.5))
	for i in vehicles.size():  # les véhicules lancés traversent le carrefour sur la RD 12
		var v := vehicles[i]
		if v.visible:
			v.position.x += float(v.get_meta("vitesse")) * delta
			if v.position.x > 20.0:
				v.visible = false


func _wait(seconds: float) -> void:
	var t := 0.0
	seconds *= time_scale
	while t < seconds and not _done:
		await get_tree().process_frame
		t += get_process_delta_time()


func _line_done(speaker: Node3D) -> void:
	var d := Dialogue.current()
	if d == null:
		await _wait(2.0)
		return
	while not _done and d.bubble_of(speaker) == null:  # la bulle apparaît
		await get_tree().process_frame
	while not _done and d.bubble_of(speaker) != null:  # puis se ferme
		await get_tree().process_frame


func _send(i: int, delay: float) -> void:
	if delay > 0.0:
		await _wait(delay)
	vehicles[i].position.x = -16.0
	vehicles[i].visible = true


func _show_title() -> void:
	_title = Control.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Palette.PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiAudit.mark(bg, UiAudit.VEIL)  # le fond du carton, plein écran, voulu (ticket #253)
	_title.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.add_child(center)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	var sign := RoundaboutSign.new(160.0)
	row.add_child(sign)
	var title := Label.new()
	title.text = "LE\nROND-\nPOINT"
	title.add_theme_font_override("font", Fonts.title())
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_constant_override("line_spacing", -16)
	title.add_theme_color_override("font_color", Palette.INK)
	row.add_child(title)
	center.add_child(row)
	var layer := CanvasLayer.new()
	layer.layer = 15
	layer.add_child(_title)
	add_child(layer)


func _hide_title() -> void:
	if _title != null and is_instance_valid(_title):
		_title.get_parent().queue_free()  # la couche avec le titre
	_title = null


## Le plan large, de haut : les deux files arrêtées au carrefour, jusqu'au bout de la route.
func _shot_large() -> void:
	_shot(Vector3(Village.ROAD_X + 3.5, 5.5, Village.ROAD_Z - 4.5), Vector3(Village.ROAD_X, 0.0, STOP_Z + 9.0))  # au-dessus du carrefour, face à la file


## Un plan fixe : la caméra là, qui regarde ça.
func _shot(at: Vector3, look: Vector3) -> void:
	camera.position = at
	camera.look_at(look)


## Un klaxon, avec son « TÛÛT ! » qui saute au-dessus de la voiture (ticket #218 : on comprend sans lire).
func _honk(at: Vector3, text: String) -> void:
	var horn := AudioStreamPlayer3D.new()
	horn.stream = Sounds.honk()
	horn.position = at + Vector3(0, 1, 0)
	add_child(horn)
	horn.play()
	var l := Label3D.new()
	l.text = text
	l.font = Fonts.title()
	l.font_size = 96
	l.modulate = Palette.RED
	l.outline_size = 20
	l.outline_modulate = Color.WHITE
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = at + Vector3(0, 2.2, 0)
	add_child(l)
	var t := create_tween()
	l.scale = Vector3.ONE * 0.3
	t.tween_property(l, "scale", Vector3.ONE, 0.18 * time_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position:y", l.position.y + 0.6, 1.0 * time_scale)
	t.parallel().tween_property(l, "modulate:a", 0.0, 1.0 * time_scale)
	t.tween_callback(l.queue_free)
	t.tween_callback(horn.queue_free)


## Caméra : derrière la voiture (-1), ou sur la personne qui parle (0 à 3).
func _place_camera(who: int) -> void:
	var cp := car.position if car != null else CAR_POS
	if who < 0:
		camera.position = cp + Vector3(-0.5, 2.7, 6.0)
		camera.look_at(Vector3(ROAD_X - 0.5, 0.7, STOP_Z - 3.6))
		return
	var head := people[who].global_position + Vector3(0, 1.2, 0) if people[who].is_inside_tree() else cp
	var side := -1.0 if who % 2 == 0 else 1.0  # du côté de celui qui parle
	camera.position = cp + Vector3(side * 2.1, 1.35, -2.4)  # à hauteur de tête, par la vitre
	camera.look_at(head)


# ---------------------------------------------------------------- décor

func _build_car() -> void:
	car = Node3D.new()
	car.name = "Voiture"
	car.position = CAR_POS
	# l'avant de la voiture (-z) regarde le carrefour
	add_child(car)
	var body := Node3D.new()  # la carrosserie, à l'échelle des personnages (ticket #116)
	body.scale = Vector3.ONE * CAR_SCALE
	car.add_child(body)
	VehicleStyle.car(body, Palette.BLUE)  # visuel B : carrosserie arrondie, capot, coffre, phares (ticket #154)
	var looks := []  # maire, adjoint, secrétaire, agent (comme dans le lobby), chacun sur son siège (ticket #191)
	var hip := PersonDetails.HIP * PersonModel.SCALE  # les hanches posées sur l'assise
	for k in 4:
		var seat: Vector2 = VehicleStyle.CAR_SEATS[k] * CAR_SCALE
		looks.append({"role": PersonModel.ROLES[k], "seat": Vector3(seat.x, VehicleStyle.CAR_SEAT_TOP * CAR_SCALE - hip, seat.y)})
	for l: Dictionary in looks:
		var p := PersonModel.new()
		p.apply_role(l["role"])
		p.sitting = true
		p.position = l["seat"]
		p.rotation.y = PI  # face à la route
		car.add_child(p)
		people.append(p)
	for k in QUEUE:  # la file : d'autres voitures arrêtées devant eux, jusqu'au STOP
		var q := Node3D.new()
		q.name = "File%d" % k
		q.position = Vector3(ROAD_X, 0, STOP_Z + k * QUEUE_GAP)
		var qb := Node3D.new()
		qb.scale = Vector3.ONE * CAR_SCALE
		q.add_child(qb)
		VehicleStyle.car(qb, QUEUE_COLORS[k % QUEUE_COLORS.size()])
		var driver := PersonModel.new()  # un conducteur, qui s'impatiente
		driver.sitting = true
		driver.expression = ["enerve", "endormi", "", "enerve", "endormi"][k % 5]
		var seat: Vector2 = VehicleStyle.CAR_SEATS[0] * CAR_SCALE
		driver.position = Vector3(seat.x, VehicleStyle.CAR_SEAT_TOP * CAR_SCALE - PersonDetails.HIP * PersonModel.SCALE, seat.y)
		driver.rotation.y = PI
		q.add_child(driver)
		add_child(q)
		queue_cars.append(q)
	for k in SOUTH_QUEUE:  # la file d'en face : elle monte vers le nord, arrêtée à son STOP
		var q := Node3D.new()
		q.name = "FileEnFace%d" % k
		q.position = Vector3(Village.ROAD_X - Village.ROAD_W / 4.0, 0, SOUTH_STOP_Z - k * QUEUE_GAP)
		q.rotation.y = PI
		var qb := Node3D.new()
		qb.scale = Vector3.ONE * CAR_SCALE
		q.add_child(qb)
		VehicleStyle.car(qb, QUEUE_COLORS[(k + 2) % QUEUE_COLORS.size()])
		var driver := PersonModel.new()
		driver.sitting = true
		driver.expression = ["enerve", "endormi", "", "enerve"][k % 4]
		var seat: Vector2 = VehicleStyle.CAR_SEATS[0] * CAR_SCALE
		driver.position = Vector3(seat.x, VehicleStyle.CAR_SEAT_TOP * CAR_SCALE - PersonDetails.HIP * PersonModel.SCALE, seat.y)
		driver.rotation.y = PI
		q.add_child(driver)
		add_child(q)
		queue_cars.append(q)
	for spec: Array in [["tracteur", Color("6aa36f"), 2.2], ["camion", Color("e9e1d2"), 4.0], ["tracteur", Color("d9a441"), 2.6]]:
		var v := Node3D.new()
		v.name = spec[0]
		v.position = Vector3(-16, 0, 2.3)
		v.visible = false
		v.set_meta("vitesse", spec[2])
		v.scale = Vector3.ONE * VEHICLE_SCALE
		add_child(v)
		if spec[0] == "tracteur":  # visuel B (ticket #154)
			VehicleStyle.tractor(v, spec[1])
		else:
			VehicleStyle.truck(v, spec[1])
		vehicles.append(v)


func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.material_override = Painted.material(color)
	m.position = pos
	parent.add_child(m)
	return m
