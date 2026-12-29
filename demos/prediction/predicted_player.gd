extends Node3D
class_name PredictedPlayer

@onready var predictor: GMSPredictor = %PlayerPrediction

func _ready() -> void:
	predictor.set_multiplayer_authority(name.to_int())

func _predictable_process(delta: float, input: PlayerPrediction.PlayerInput) -> void:
	var dir: Vector2 = input.direction.normalized()
	var pos: Vector2 = dir * 5 * delta
	position += Vector3(pos.x, pos.y, 0)