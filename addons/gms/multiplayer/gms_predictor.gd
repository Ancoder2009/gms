@icon("res://addons/gms/icons/archive.svg")
@abstract
extends Node
class_name GMSPredictor

## A base class for prediction and reconcilliation
## Predicts [member target] if set or it's parent
## The authority of this node must be set to the client that the inputs comes from!

@export var target: Node3D
@export var transform_synchronizer: GMSTransformSynchronizer3D

## Returns a custom [class GMSInput] that represents input collection for this tick
@abstract func collect_input() -> GMSInput
## Returns a custom [class GMSState] that represents the state for this tick
@abstract func get_state() -> GMSState

var _process_func: Callable
var _input_buffer: Array[GMSInput]
var _last_tick_input_processed: int
var _to_reconcile: GMSState

func _ready() -> void:
	if transform_synchronizer != null:
		if is_multiplayer_authority() and not multiplayer.is_server():
			transform_synchronizer.enabled = false # disable the transform synchronizer on the local client if the local client is not the server because we kinda need the server to update the clients

	if target == null:
		if get_parent() is Node3D:
			target = get_parent()
		else:
			push_warning("No valid target!")
			return
	
	if target.has_method(&"_predictable_process"):
		_process_func = Callable(target, &"_predictable_process")

func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority(): return

	var input: GMSInput = collect_input()
	input.tick = floor(GMSNetTime.instance.network_tick)
	_input_buffer.append(input)

	_step(delta, input)

	if not multiplayer.is_server():
		_send_input(input)
		if _to_reconcile != null: _reconcile()

func _step(delta: float, input: GMSInput) -> void:
	_process_func.call(delta, input)

func _send_input(input: GMSInput) -> void:
	var data: PackedByteArray = PackedByteArray([input.tick]) # Store the tick as the first element of the input data array
	data.append_array(input.pack()) # This is done so that the tick is handled internally only
	_input_remote.rpc_id(MultiplayerPeer.TARGET_PEER_SERVER, data)

func _send_state(state: GMSState) -> void:
	var data: PackedByteArray = PackedByteArray([state.tick]) # Store the tick as the first element of the state data array
	data.append_array(state.pack()) # This is done so that the tick is handled internally only
	_state_remote.rpc_id(get_multiplayer_authority(), data)

func _clean_input_buffer() -> void:
	while not _input_buffer.is_empty() and _input_buffer[1].tick <= _last_tick_input_processed:
		_input_buffer.pop_front()

func _reconcile() -> void:
	var server_state: GMSState = _to_reconcile
	_to_reconcile = null

	_last_tick_input_processed = server_state.tick
	_clean_input_buffer()
	if not _input_buffer.is_empty():
		server_state.apply(target)
		for input: GMSInput in _input_buffer:
			_step(1.0 / GMSNetTime.instance.tick_rate, input)

@rpc("authority", "unreliable", "call_remote")
func _input_remote(data: PackedByteArray) -> void:
	if not multiplayer.is_server(): return

	if data.is_empty(): return
	
	var tick: int = data[0]
	data.remove_at(0)

	var input: GMSInput = collect_input() # This is a bad idea because it executes input collection logic on the server but it makes the api so much cleaner
	if not input.unpack(data):
		push_warning("Unable to unpack input on server!")

	input.tick = tick # Restore the tick from earlier because the tick is not stored in the original packed data
	
	_step(1.0 / GMSNetTime.instance.tick_rate, input)

	var state: GMSState = get_state()
	state.tick = tick
	_send_state(state)

@rpc("any_peer", "unreliable_ordered", "call_remote")
func _state_remote(data: PackedByteArray) -> void:
	if not is_multiplayer_authority(): return
	if multiplayer.get_remote_sender_id() != MultiplayerPeer.TARGET_PEER_SERVER: return

	if data.is_empty(): return

	var tick: int = data[0]
	data.remove_at(0)

	var state: GMSState = get_state() # Same problem as _input_remote
	if not state.unpack(data):
		push_warning("Unable to unpack state on client!")

	state.tick = tick

	_to_reconcile = state
