class_name Spinner
extends Node3D
## Turns slowly around Y with a gentle bob (the crib mobile, D-028).

@export var speed: float = 0.45
@export var bob_m: float = 0.008

var _t: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	_base_y = position.y


func _process(delta: float) -> void:
	_t += delta
	rotation.y = fmod(rotation.y + speed * delta, TAU)
	position.y = _base_y + sin(_t * 1.7) * bob_m
