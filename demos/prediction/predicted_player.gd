extends Node3D
class_name PredictedPlayer

@onready var predictor: GMSPredictor = %PlayerPrediction

func _ready() -> void:
	predictor.set_multiplayer_authority(name.to_int())