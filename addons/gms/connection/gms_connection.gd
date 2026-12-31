@icon("res://addons/gms/icons/server.svg")
extends Node
class_name GMSConnection

## A Node to handle [class SceneMultiplayer]'s connecting to reduce boilerplate.

## Singleton to ensure only one instance of this class is managing the [class SceneMultiplayer] at a time.
static var instance: GMSConnection

## This signal is emitted when the connection is stopped, whether on purpose or network error.
signal stopped
## This signal is emitted when a server is created. This is to supplement [class MultiplayerAPI]'s lack of signal for this. For clients, see [class MultiplayerAPI]'s signals.
signal server_created

@export var transport: GMSTransport

@export_group("Debug")
## When enabled and ran in a debug build or in the editor, a warning will be pushed stating wether the session is a SERVER or a CLIENT for easier debugging.
@export var _show_state_with_warning: bool = true

var server_active: bool = false
var client_active: bool = false

var host_active: bool:
	get():
		return server_active and client_active

var active: bool:
	get():
		return server_active or client_active

## Note: To handle if a server fails to start, check if server_active or active is true after calling.
func start_server() -> void:
	if active:
		push_warning("Tried to start server when connection is already active!")
		return

	server_active = true
	_push_debug_warning()
	
	var peer: MultiplayerPeer = transport.create_peer()
	
	var err: Error = transport.start_server()
	if err != OK:
		push_warning("Could not start the server: %s" % error_string(err))
		stop() # Call stop to reset transport state.
		return

	multiplayer.multiplayer_peer = peer
	server_created.emit()

## Note: Use the [class MultiplayerAPI]'s signals (server_disconnected, connection_failed) to get notified when the client's connection fails.
func start_client() -> void:
	if active:
		push_warning("Tried to start client when connection is already active!")
		return

	client_active = true
	_push_debug_warning()

	var peer: MultiplayerPeer = transport.create_peer()

	var err: Error = transport.start_client()
	if err != OK:
		push_warning("Could not start the client: %s" % error_string(err))
		multiplayer.connection_failed.emit() # Emit a connection failed here. This should call stop()
		return

	multiplayer.multiplayer_peer = peer

## Starts a server but the server is also a client
func start_host() -> void:
	if active:
		push_warning("Tried to start host when connection is already active!")
		return

	start_server()
	if !server_active:
		return

	client_active = true
	multiplayer.peer_connected.emit(MultiplayerPeer.TARGET_PEER_SERVER) # Tells the server to add itself as a player

func stop() -> void:
	if host_active:
		multiplayer.peer_disconnected.emit(1) # since we manually called peer_connected earlier when hosting we have to call this to clean up
		
	transport.stop()
	multiplayer.multiplayer_peer = null
	if active: # Make sure this only gets called once even if this function is called multiple times
		stopped.emit()
	server_active = false
	client_active = false

func _push_debug_warning() -> void:
	if OS.is_debug_build() and _show_state_with_warning:
		push_warning("This session is a [%s]" % ("SERVER" if server_active else "CLIENT"))

func _enter_tree() -> void:
	if instance != null:
		push_warning("Only one instance of GMSConnection is allowed in the scene tree at a time!")
		queue_free()
		return

	instance = self

func _ready() -> void:
	multiplayer.connection_failed.connect(_on_client_connection_failed)
	multiplayer.server_disconnected.connect(_on_client_disconnected_from_server)

func _exit_tree() -> void:
	if instance == self:
		instance = null

func _on_client_connection_failed() -> void:
	stop()

func _on_client_disconnected_from_server() -> void:
	stop()
