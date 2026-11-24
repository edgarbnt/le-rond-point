class_name PersonModel
extends Node3D
## Personnage cubique (joueurs et PNJ). Les pivots des jambes et des bras
## sont exposés pour l'animation.

@export var body_color := Color("2d55a5")
@export var skin_color := Color("f2c8a4")
@export var hair_color := Color("5a3f2c")
@export var pants_color := Color("3c4660")
@export var sash := false  ## écharpe tricolore du maire
@export var helmet := false
@export var vest := false

var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var _body: Node3D


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	for s: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(s * 0.08, 0.26, 0.0)
		_body.add_child(leg)
		_part(Vector3(0.11, 0.26, 0.11), Vector3(0, -0.13, 0), pants_color, leg)
		legs.append(leg)
	_part(Vector3(0.36, 0.4, 0.23), Vector3(0, 0.46, 0), body_color)
	_part(Vector3(0.27, 0.27, 0.25), Vector3(0, 0.8, 0), skin_color)
	_part(Vector3(0.28, 0.08, 0.26), Vector3(0, 0.96, -0.01), hair_color)
	for x: float in [-0.06, 0.06]:
		_part(Vector3(0.035, 0.05, 0.01), Vector3(x, 0.82, 0.126), Color("2a2118"))
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.23, 0.63, 0.0)
		_body.add_child(arm)
		_part(Vector3(0.09, 0.32, 0.09), Vector3(0, -0.15, 0), body_color, arm)
		_part(Vector3(0.08, 0.07, 0.08), Vector3(0, -0.33, 0), skin_color, arm)
		arms.append(arm)
	if sash:
		var band := Node3D.new()
		band.position = Vector3(0, 0.46, 0.12)
		band.rotation.z = 0.6
		_body.add_child(band)
		var cols := [Palette.BLUE, Palette.WHITE, Palette.RED]
		for i in 3:
			_part(Vector3(0.045, 0.5, 0.02), Vector3((i - 1) * 0.045, 0, 0), cols[i], band)
	if helmet:
		_part(Vector3(0.31, 0.1, 0.29), Vector3(0, 1.0, 0), Palette.YELLOW)
	if vest:
		_part(Vector3(0.37, 0.2, 0.24), Vector3(0, 0.5, 0), Palette.ORANGE)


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
	var swing := sin(phase) * amount * 0.7
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	arms[0].rotation.x = -swing
	arms[1].rotation.x = swing
	_body.position.y = absf(sin(phase)) * 0.04 * amount
