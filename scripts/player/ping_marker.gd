class_name PingMarker
extends Node3D
## Le repère de l'émote « montrer du doigt » (ticket #36) : un post-it jaune collé au sol, avec une flèche peinte qui
## rebondit au-dessus, visible par tous quelques secondes. Style papeterie, comme le point d'arrivée d'un lancer.

const LIFE := 4.0

var _time := 0.0
var _arrow: Node3D


func _init() -> void:
	name = "Repere"
	top_level = true


func _ready() -> void:
	var note := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.015, 0.45)
	note.mesh = box
	note.material_override = Painted.material(Palette.MARKER, false)
	note.rotation.y = 0.25
	note.position.y = 0.01
	add_child(note)
	_arrow = Node3D.new()
	add_child(_arrow)
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.16
	mesh.bottom_radius = 0.0
	mesh.height = 0.3
	mesh.radial_segments = 4
	cone.mesh = mesh
	cone.material_override = Painted.material(Palette.BLUE, false)
	_arrow.add_child(cone)


func _process(delta: float) -> void:
	_time += delta
	_arrow.position.y = 0.6 + absf(sin(_time * 5.0)) * 0.25
	_arrow.rotation.y = _time * 2.0
	if _time >= LIFE:
		queue_free()
