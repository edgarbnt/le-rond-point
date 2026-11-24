class_name MoveMath
extends RefCounted
## Calculs de déplacement purs (testables sans scène).


## Convertit l'entrée (x = droite, y = avant) en direction monde,
## relative à l'angle de la caméra (yaw = 0 : la caméra regarde vers -Z).
static func camera_relative(input: Vector2, yaw: float) -> Vector3:
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return (right * input.x + forward * input.y).limit_length(1.0)
