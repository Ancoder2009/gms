extends Control

@onready var gms_connection: GMSConnection = %GMSConnection
@onready var connection_label: Label = %ConnectionLabel
@onready var server_button: Button = %Server
@onready var host_button: Button = %Host
@onready var client_button: Button = %Client
@onready var stop_button: Button = %Stop
@onready var peer_template: Label = %PeerTemplate
@onready var peers: Control = %Peers

# TODO: Fix client connection to nothing bug

func _ready() -> void:
	_debug_auto_start()

	server_button.pressed.connect(gms_connection.start_server)
	host_button.pressed.connect(gms_connection.start_host)
	client_button.pressed.connect(gms_connection.start_client)

	stop_button.pressed.connect(gms_connection.stop)

	multiplayer.server_disconnected.connect(_on_server_disconnected) # This is not emitted when the client willingly (stop button pressed) disconnects from server.
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.connected_to_server.connect(_on_connected_to_server)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	gms_connection.stopped.connect(_reset_peer_list)

func _process(_delta: float) -> void:
	# Don't do this every frame because it isn't good. But this is only a demo so it'll be fine... I think
	server_button.disabled = gms_connection.active
	host_button.disabled = gms_connection.active
	client_button.disabled = gms_connection.active
	
	stop_button.disabled = not gms_connection.active

	if not gms_connection.active:
		connection_label.text = "Inactive"
	elif gms_connection.host_active:
		connection_label.text = "Host Active"
	elif gms_connection.server_active:
		connection_label.text = "Server Active"
	elif gms_connection.client_active:
		connection_label.text = "Client Active"

## Auto starts a server, host, or client based on feature flags that can be set in "Debug > Customize Run Instances"
func _debug_auto_start() -> void:
	if not OS.is_debug_build(): return

	if OS.has_feature("debug_run_server"):
		gms_connection.start_server()
	
	if OS.has_feature("debug_run_client"):
		gms_connection.start_client()

	if OS.has_feature("debug_run_host"):
		gms_connection.start_host()

func _reset_peer_list() -> void:
	for child: Node in peers.get_children():
		if child != peer_template:
			child.queue_free()

func _on_server_disconnected() -> void:
	print("Client disconnected from server!")

func _on_connection_failed() -> void:
	print("Client failed to connect to server!")

func _on_connected_to_server() -> void:
	print("Client connected to server!")

func _on_peer_connected(id: int) -> void:
	print("Peer with an ID of %d has joined." % id)
	var peer: Label = peer_template.duplicate()
	peer.name = str(id)
	peer.text = str(id)
	peers.add_child(peer)
	peer.show()

func _on_peer_disconnected(id: int) -> void:
	print("Peer with an ID of %d has left." % id)
	var peer: Label = peers.get_node_or_null(str(id))
	print(peer)
	if peer != null:
		peer.queue_free()
