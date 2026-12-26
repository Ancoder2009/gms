extends Node
class_name GMSTransformSynchronizer3D

## Synchronizes and interpolates the local transform of a 3D Node.
## Synchronizes [member target] if set or it's parent

enum SyncSettings {
    POSITION = 1 << 0,
    ROTATION = 1 << 1,
    SCALE = 1 << 2
}

class Snapshot extends RefCounted:
    var first: bool = false
    var teleport: bool = false

    var tick: int

    var position: Vector3
    var rotation: Quaternion
    var scale: Vector3

    func _init(_tick: int = 0, _position: Vector3 = Vector3.ZERO, _rotation: Quaternion = Quaternion.IDENTITY, _scale: Vector3 = Vector3.ONE, _teleport: bool = false) -> void:
        teleport = _teleport

        tick = _tick
        
        position = _position
        rotation = _rotation
        scale = _scale

    func lerp(to: Snapshot, weight: float) -> Snapshot:
        var snapshot: Snapshot = Snapshot.new()
        
        snapshot.position = position.lerp(to.position, weight)
        snapshot.rotation = rotation.slerp(to.rotation, weight)
        snapshot.scale = scale.lerp(to.scale, weight)
        
        return snapshot

    func apply(sync_settings: int, target: Node3D) -> void:
        if sync_settings & SyncSettings.POSITION:
            target.position = position
        if sync_settings & SyncSettings.ROTATION:
            target.quaternion = rotation
        if sync_settings & SyncSettings.SCALE:
            target.scale = scale

    func pack(sync_settings: int) -> PackedByteArray:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        
        buffer.put_u64(tick)

        if sync_settings & SyncSettings.POSITION:
            buffer.put_float(position.x)
            buffer.put_float(position.y)
            buffer.put_float(position.z)
        if sync_settings & SyncSettings.ROTATION:
            buffer.put_float(rotation.x)
            buffer.put_float(rotation.y)
            buffer.put_float(rotation.z)
            buffer.put_float(rotation.w)
        if sync_settings & SyncSettings.SCALE:
            buffer.put_float(scale.x)
            buffer.put_float(scale.y)
            buffer.put_float(scale.z)

        buffer.put_u8(teleport)

        return buffer.data_array

    ## Unpacks data into the Snapshot and returns true if the operation was succesful
    func unpack(sync_settings: int, data: PackedByteArray) -> bool:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        buffer.data_array = data

        var required_size: int = 8 # sizeof(uint64) == 8

        if buffer.get_size() < required_size:
            push_warning("Buffer too short!")
            return false

        tick = buffer.get_u64()

        if sync_settings & SyncSettings.POSITION:
            required_size += 12 # sizeof(Vector3) == (sizeof(float) == 4) * 3
            if buffer.get_size() < required_size: return false
            
            position = Vector3(buffer.get_float(), buffer.get_float(), buffer.get_float())

        if sync_settings & SyncSettings.ROTATION:
            required_size += 16 # sizeof(Quaternion) == (sizeof(float) == 4) * 4
            if buffer.get_size() < required_size: return false
            
            rotation = Quaternion(buffer.get_float(), buffer.get_float(), buffer.get_float(), buffer.get_float())

        if sync_settings & SyncSettings.SCALE:
            required_size += 12 # sizeof(Vector3) == (sizeof(float) == 4) * 3
            if buffer.get_size() < required_size: return false
            
            scale = Vector3(buffer.get_float(), buffer.get_float(), buffer.get_float())

        required_size += 1 # bool represented as u8
        if buffer.get_size() < required_size: return false

        teleport = bool(buffer.get_u8())

        return true

const AVG_SNAPSHOT_AGE_SAMPLES: int = 15
const MAX_DELAY_CORRECTION_TICKS: int = 3 # amount of delay ticks that can be corrected per second

@export var enabled: bool = true:
    set(value):
        if value == enabled: return
        enabled = value
        if is_node_ready(): _enable_changed()

@export var target: Node3D
@export_group("Sync Settings")
## Must be indepedently synchronized on each client. It is not synced.
@export_flags("Position", "Rotation", "Scale") var sync_settings: int = SyncSettings.POSITION | SyncSettings.ROTATION | SyncSettings.SCALE
## Ticks per sync
@export_custom(PROPERTY_HINT_NONE, "suffix:ticks") var sync_rate: float = 3

var _snapshot_buffer: Array[Snapshot] = []
var _first_snapshot_recieved: bool = false
var _sync_timer: float = 0.0
var _snapshot_age_average: float = -1.0
var _target_sync_delay: float:
    get():
        return sync_rate + (_snapshot_age_average * 2.0) # Multiplier to prevent running out of snapshots
var _sync_delay: float = _target_sync_delay

var _interpolation_tick: float:
    get():
        return GMSNetTime.instance.network_tick - _sync_delay
var _teleport: bool = false

# Mark the next sync snapshot as a teleport causing all clients to immediately snap the object to that snapshot upon processing it
# Automatically resets the target's physics interpolation
func teleport() -> void:
    if multiplayer.multiplayer_peer != null and enabled:
        _teleport = true
        target.reset_physics_interpolation()

func _ready() -> void:
    process_physics_priority = 100 # Run after all nodes have finished processing movement/physics
    
    GMSNetTime.instance.stopped.connect(_reset)
    _enable_changed()

func _reset() -> void:
    _snapshot_buffer.clear()
    _sync_timer = 0.0
    _first_snapshot_recieved = false
    _teleport = false
    _snapshot_age_average = -1.0

func _enable_changed() -> void:
    _reset()

    set_physics_process(enabled)
    if enabled:
        if target == null:
            if get_parent() is Node3D:
                target = get_parent()
            else:
                push_warning("No valid target! Disabling.")
                enabled = false
        
        if sync_settings == 0:
            push_warning("Sync Settings is set to sync nothing. Disabling!")
            enabled = false

func _physics_process(delta: float) -> void:
    if multiplayer.multiplayer_peer == null or not GMSNetTime.instance.clock_synchronized: return

    if is_multiplayer_authority():
        var sync_time: float = sync_rate / GMSNetTime.instance.tick_rate
        
        _sync_timer += delta
        if _sync_timer >= sync_time:
            _sync_timer -= sync_time
            _sync()
    else:
        _sync_delay = move_toward(_sync_delay, _target_sync_delay, delta * MAX_DELAY_CORRECTION_TICKS)
        _interpolate()

func _interpolate() -> void:
    if not _snapshot_buffer.is_empty(): # First snapshot handling, before clean buffer so even if it is outdated, we are still updated to the position
        if _snapshot_buffer[0].first:
            _snapshot_buffer[0].first = false
            _snapshot_buffer[0].apply(sync_settings, target)
            target.reset_physics_interpolation()

    _clean_buffer()

    if _snapshot_buffer.size() == 1:
        _snapshot_buffer[0].apply(sync_settings, target)
    elif _snapshot_buffer.size() > 1 and _snapshot_buffer[0].tick <= _interpolation_tick:
        var a: Snapshot = _snapshot_buffer[0]
        var b: Snapshot = _snapshot_buffer[1]
        var weight: float = (_interpolation_tick - a.tick) / (b.tick - a.tick)

        if a.teleport: # current snapshot is a teleport, teleport to it and mark it as a normal snapshot
            a.apply(sync_settings, target)
            target.reset_physics_interpolation()
            a.teleport = false
        elif b.teleport: # if the next snapshot is a teleport, we stay at the current snapshot
            a.apply(sync_settings, target)
        else: # if none are teleports, we interpolate as normal
            a.lerp(b, weight).apply(sync_settings, target)

func _clean_buffer() -> void:
    while _snapshot_buffer.size() > 1 and _snapshot_buffer[1].tick <= _interpolation_tick:
        if _snapshot_buffer[0].teleport: # If it's a teleport, we skip and wait for _interpolate() to perform the teleport and mark it as not a teleport
            break
        _snapshot_buffer.pop_front()

func _sync() -> void:
     # floor because network_time is a float and we can discard the decimal since the sync happens at the end of a tick, we would be sending a snapshot of that tick
    var snapshot: Snapshot = Snapshot.new(floori(GMSNetTime.instance.network_tick), target.position, target.quaternion, target.scale, _teleport)
    if _teleport:
        _teleport = false
        _sync_remote_reliable.rpc(snapshot.pack(sync_settings))
    else:
        _sync_remote.rpc(snapshot.pack(sync_settings))

func _update_snapshot_age_average(snapshot: Snapshot) -> void:
    var snapshot_age: float = maxf(0.0, GMSNetTime.instance.network_tick - snapshot.tick)
    if _snapshot_age_average == -1.0:
        _snapshot_age_average = snapshot_age
    else:
        const ALPHA: float = 2.0 / (AVG_SNAPSHOT_AGE_SAMPLES + 1)
        _snapshot_age_average = (ALPHA * snapshot_age) + ((1.0 - ALPHA) * snapshot_age)

func _process_snapshot_data(data: PackedByteArray) -> void:
    var snapshot: Snapshot = Snapshot.new()
    if not snapshot.unpack(sync_settings, data):
        push_warning("Snapshot unpack failed! Sync Settings mismatch.") # Hopefully this never happens.
        return
    
    var index: int = _snapshot_buffer.bsearch_custom(snapshot, func(a: Snapshot, b: Snapshot) -> bool: return a.tick < b.tick)
    
    if index < _snapshot_buffer.size() and _snapshot_buffer[index].tick == snapshot.tick: # there is already a snapshot with this exact tick so we discard this snapshot
        return

    _snapshot_buffer.insert(index, snapshot)

    if index == _snapshot_buffer.size() - 1: # If this is the newest snapshot
        _update_snapshot_age_average(snapshot)

    if not _first_snapshot_recieved:
        _first_snapshot_recieved = true
        snapshot.first = true


@rpc("authority", "call_remote", "unreliable")
func _sync_remote(data: PackedByteArray) -> void:
    if not enabled: return
    _process_snapshot_data(data)

@rpc("authority", "call_remote", "reliable")
func _sync_remote_reliable(data: PackedByteArray) -> void: # used for important snapshots like teleports
    if not enabled: return
    _process_snapshot_data(data)