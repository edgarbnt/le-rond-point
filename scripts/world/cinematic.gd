class_name Cinematic
extends Node3D
## La cinématique d'ouverture (ticket #77, fiche 01) : lundi 2 février 2026, 7h52. Quatre amis en covoiturage, bloqués
## au STOP du carrefour RD 12 / VC 3, dans le brouillard. Un tracteur, un camion, un autre tracteur. Le dialogue
## (data/dialogues.json, repris de la fiche) mène au choix des deux candidats et à la vraie règle d'inéligibilité des
## agents (Code électoral, art. L231) ; puis le carton titre et « Six semaines plus tard… ».
##
## Construite par le code, jouée localement sur chaque ordinateur (l'hôte la lance chez tout le monde au début d'une
## partie qui commence à la journée 1), une seule fois. Maintenir la touche d'action la passe ; l'appuyer accélère
## les bulles. Le signal `finished` dit qu'elle est finie (ou passée).

signal finished

const CAR_POS := Vector3(7.7, 0.0, 6.4)  ## au STOP de la VC 3, en venant du nord (vers -z)
const SKIP_HOLD := 1.0  ## secondes de touche d'action maintenue pour passer
const FOG := 0.045  ## brouillard en plus
const LINES := ["voiture_1", "voiture_2", "voiture_3", "voiture_4", "voiture_5", "voiture_6", "voiture_7"]
## Qui dit chaque réplique (place dans la voiture : 0 conducteur, 1 passager, 2 et 3 à l'arrière).
const SPEAKERS := {"voiture_1": 0, "voiture_2": 3, "voiture_3": 1, "voiture_4": 2, "voiture_5": 0, "voiture_6": 2, "voiture_7": 3}

var people: Array[PersonModel] = []  ## maire (conducteur), adjoint, secrétaire, agent
var vehicles: Array[Node3D] = []
var camera: Camera3D
var step := ""  ## étape en cours (tests, captures) : « stop », « dialogue », « titre », « fin »
var line_index := -1
const OPENING_DATE := "2026-02-02"  ## la cinématique, six semaines avant la journée 1 (fiche 01)
const VEHICLE_SCALE := 1.45  ## voitures, tracteurs, camions : à l'échelle des personnages de 1,4 m (ticket #116)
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
	_ambiance = ambiance
	if _ambiance != null:
		_ambiance.extra_fog = FOG
	if from == "titre":
		_run_title()
	else:
		_run(maxi(LINES.find(from), 0))


func _run(first := 0) -> void:
	step = "stop"
	if first == 0:
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		var d := state.story_date(OPENING_DATE) if state != null else OPENING_DATE  # à la date réelle (ticket #117)
		var text := GameState.long_date(d)
		Interface.show_ellipse("%s, 7h52" % (text.left(1).to_upper() + text.substr(1)))  # « Lundi 2 février 2026, 7h52 »
		await _wait(2.6)
		Interface.show_ellipse("")
		_send(0, 0.0)  # un tracteur passe…
		await _wait(1.2)
	for i in range(first, LINES.size()):
		if _done:
			return
		step = "dialogue"
		line_index = i
		_place_camera(SPEAKERS[LINES[i]])
		if LINES[i] == "voiture_4":  # silence : tout le monde se tourne vers la secrétaire
			for p: PersonModel in [people[0], people[1], people[3]]:
				var to := people[2].position - p.position
				p.rotation.y = atan2(to.x, to.z)  # vers la secrétaire, à l'arrière
			await _wait(1.0)
		if LINES[i] == "voiture_5":
			_send(1, 0.0)  # un camion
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
	horn.position = CAR_POS + Vector3(0, 1, 3)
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


## Caméra : derrière la voiture (-1), ou sur la personne qui parle (0 à 3).
func _place_camera(who: int) -> void:
	if who < 0:
		camera.position = CAR_POS + Vector3(-0.5, 2.7, 6.0)
		camera.look_at(Vector3(7.2, 0.7, 2.8))
		return
	var head := people[who].global_position + Vector3(0, 1.2, 0) if people[who].is_inside_tree() else CAR_POS
	var side := -1.0 if who % 2 == 0 else 1.0  # du côté de celui qui parle
	camera.position = CAR_POS + Vector3(side * 2.1, 1.35, -2.4)  # à hauteur de tête, par la vitre
	camera.look_at(head)


# ---------------------------------------------------------------- décor

func _build_car() -> void:
	var car := Node3D.new()
	car.name = "Voiture"
	car.position = CAR_POS
	# l'avant de la voiture (-z) regarde le carrefour
	add_child(car)
	var body := Node3D.new()  # la carrosserie, à l'échelle des personnages (ticket #116)
	body.scale = Vector3.ONE * VEHICLE_SCALE
	car.add_child(body)
	_box(Vector3(1.3, 0.56, 2.3), Vector3(0, 0.33, 0), Palette.BLUE, body)  # caisse
	_box(Vector3(1.2, 0.08, 1.15), Vector3(0, 1.12, 0.1), Palette.BLUE, body)  # toit
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.55, 0.62]:
			_box(Vector3(0.06, 0.52, 0.06), Vector3(x, 0.84, z), Palette.BLUE, body)  # montants
		for z: float in [-0.75, 0.75]:
			_box(Vector3(0.14, 0.36, 0.36), Vector3(x * 1.05, 0.18, z), Color("2a2118"), body)  # roues
	var looks := [  # maire, adjoint, secrétaire, agent (comme dans le lobby)
		{"role": "maire", "seat": Vector3(-0.42, 0.02, -0.25)},
		{"role": "adjoint", "seat": Vector3(0.42, 0.02, -0.25)},
		{"role": "secretaire", "seat": Vector3(-0.42, 0.02, 0.85)},
		{"role": "agent", "seat": Vector3(0.42, 0.02, 0.85)},
	]
	for l: Dictionary in looks:
		var p := PersonModel.new()
		p.apply_role(l["role"])
		p.sitting = true
		p.position = l["seat"]
		p.rotation.y = PI  # face à la route
		car.add_child(p)
		people.append(p)
	people[2].expression = "fier"  # la secrétaire a toujours raison
	for spec: Array in [["tracteur", Color("6aa36f"), 5.0], ["camion", Color("e9e1d2"), 7.0], ["tracteur", Color("d9a441"), 4.5]]:
		var v := Node3D.new()
		v.name = spec[0]
		v.position = Vector3(-16, 0, 2.3)
		v.visible = false
		v.set_meta("vitesse", spec[2])
		v.scale = Vector3.ONE * VEHICLE_SCALE
		add_child(v)
		if spec[0] == "tracteur":
			_box(Vector3(1.1, 0.6, 0.8), Vector3(0, 0.75, 0), spec[1], v)
			_box(Vector3(0.6, 0.6, 0.7), Vector3(-0.3, 1.35, 0), Color("cfe3f2"), v)
			for z: float in [-0.45, 0.45]:
				_box(Vector3(0.8, 0.8, 0.2), Vector3(-0.35, 0.4, z), Color("2a2118"), v)
				_box(Vector3(0.45, 0.45, 0.16), Vector3(0.45, 0.23, z), Color("2a2118"), v)
		else:
			_box(Vector3(2.6, 1.3, 0.95), Vector3(-0.4, 0.95, 0), spec[1], v)
			_box(Vector3(0.8, 0.95, 0.9), Vector3(1.3, 0.75, 0), Palette.RED, v)
			for x: float in [-1.3, 0.0, 1.3]:
				for z: float in [-0.45, 0.45]:
					_box(Vector3(0.4, 0.4, 0.14), Vector3(x, 0.2, z), Color("2a2118"), v)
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
