@icon("res://addons/gms/icons/clock.svg")
extends Node
class_name GMSNetTime

## Singleton to ensure only one instance of this class is holding the time referenced by other nodes.
static var instance: GMSNetTime

const MIN_CLOCK_SPEED: float = 0.95
const MAX_CLOCK_SPEED: float = 1.05
## The max amount of times the actual latency can be of avg latency before sync packet is dropped.
const MAX_SYNC_LIFE: float = 2.0
const AVG_RTT_SAMPLES: int = 15

## Emitted when the timer is stopped
signal stopped
## Emitted when the timer is started
signal started

## Rate in which client requests network tick sync (in seconds).
@export var sync_rate: float = 0.5
## When the difference in the server and client's tick is larger than this value, the client will immediately snap to the server's tick.
@export var max_tick_divergence_tolerance: int = 10
## When the difference in the server and client's tick is smaller than this value, the client will ignore the sync.
@export var min_tick_divergence_tolerance: int = 2

## Represents current tick on the server, which is the source of truth
var server_tick: int = 0
## Represents the client's estimated tick on the client [br]
## This is a float so that interpolating can happen in between ticks (because the interpolation tick is just network_tick - delay)
var network_tick: float = 0
## Represents the raw Round Trip Time from the client to the server and back to the client (in seconds)
var raw_rtt: float = 0.0
## Represents the average RTT (secs) with a EMA
var average_rtt: float = -1.0
## Whether the clock has synchronized with the server at least once
var clock_synchronized: bool:
	get(): return true if multiplayer.is_server() else _clock_synchronized

var tick_rate: int:
	get(): return Engine.physics_ticks_per_second

var _sync_timer: float = 0.0
var _correction_timer: float = 0.0
var _tick_rate_clock_speed: float = 1.0
var _clock_synchronized: bool = false

func _start() -> void:
	set_physics_process(true)
	set_process(true)

	started.emit()

func _stop() -> void:
	set_physics_process(false)
	set_process(false)
	
	_sync_timer = 0.0
	_correction_timer = 0.0
	_tick_rate_clock_speed = 1.0
	_clock_synchronized = false
	
	server_tick = 0
	network_tick = 0
	raw_rtt = 0.0
	average_rtt = -1.0

	stopped.emit()

func _enter_tree() -> void:
	if instance != null:
		push_warning("Only one instance of GMSNetTime is allowed in the scene tree at a time!")
		queue_free()
		return

	instance = self

func _ready() -> void:
	set_physics_process(false)
	set_process(false)

	process_physics_priority = -100 # Make sures that NetTime increments tick before all other physics processed in Godot
	process_priority = -100

	# TODO: If GMSConnection is ever changed, this will break
	GMSConnection.instance.server_created.connect(_start)
	GMSConnection.instance.stopped.connect(_stop)
	
	multiplayer.connected_to_server.connect(_start)

func _exit_tree() -> void:
	if instance == self:
		instance = null

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		server_tick += 1 # Tick rate is synced to physics process
		network_tick = server_tick
	else:
		network_tick += delta * tick_rate * _tick_rate_clock_speed
	
func _process(delta: float) -> void:
	if not multiplayer.is_server():
		_increment_sync(delta)
		_adjust_clock_rate(delta)

func _adjust_clock_rate(delta: float) -> void:
	if _correction_timer > 0:
		_correction_timer -= delta
		if _correction_timer <= 0:
			_correction_timer = 0.0
			_tick_rate_clock_speed = 1.0

func _increment_sync(delta: float) -> void:
	_sync_timer += delta
	if _sync_timer >= sync_rate:
		_sync_timer -= sync_rate
		_sync()

func _sync_tick(tick: int, latency: float) -> void:
	var average_latency: float = average_rtt * 0.5

	var est_server_tick: float = tick + (latency * tick_rate)
	# print("Current: ", network_tick, " Server Sent: ", tick, " Server Est: ", est_server_tick)
		
	if not _clock_synchronized:
		_clock_synchronized = true
		network_tick = est_server_tick
	elif not latency > average_latency * MAX_SYNC_LIFE:
		var clock_error: float = est_server_tick - network_tick
		if absf(clock_error) >= max_tick_divergence_tolerance:
			network_tick = est_server_tick
			_tick_rate_clock_speed = 1.0
			_correction_timer = 0.0
		elif not absf(clock_error) <= min_tick_divergence_tolerance:
			_sync_clock(clock_error)

func _sync_clock(clock_error: float) -> void:
	_correction_timer = 2.0
	_tick_rate_clock_speed = clampf(1.0 + (clock_error / (_correction_timer * tick_rate)), MIN_CLOCK_SPEED, MAX_CLOCK_SPEED)

func _sync() -> void:
	_sync_remote.rpc_id(MultiplayerPeer.TARGET_PEER_SERVER, Time.get_ticks_usec())

func _update_rtt_average() -> void:
	if average_rtt == -1.0:
		average_rtt = raw_rtt
	else:
		const ALPHA: float = 2.0 / (AVG_RTT_SAMPLES + 1)
		average_rtt = (ALPHA * raw_rtt) + ((1.0 - ALPHA) * average_rtt)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _sync_remote(time_sent: int, tick: int = 0) -> void:
	if multiplayer.is_server():
		_sync_remote.rpc_id(multiplayer.get_remote_sender_id(), time_sent, server_tick)
	elif multiplayer.get_remote_sender_id() == MultiplayerPeer.TARGET_PEER_SERVER:
		raw_rtt = float(Time.get_ticks_usec() - time_sent) / 1000000 # convert usec to sec
		_sync_tick(tick, raw_rtt * 0.5)
		_update_rtt_average()