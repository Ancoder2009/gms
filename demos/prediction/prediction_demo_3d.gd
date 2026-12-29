extends Node3D

@export var player_scene: PackedScene
@export var connection: GMSConnection

@onready var players: Node3D = %Players

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	connection.stopped.connect(_on_stopped)

func _on_stopped() -> void:
	for child: Node in players.get_children():
		child.queue_free()

func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server(): return

	var player: PredictedPlayer = player_scene.instantiate()
	player.name = str(id)
	players.add_child(player)

func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server(): return

	var player: PredictedPlayer = players.get_node_or_null(str(id))
	if player != null:
		player.queue_free()
