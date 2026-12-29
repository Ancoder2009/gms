extends GMSPredictor
class_name PlayerPrediction

class PlayerInput extends GMSInput:
    var direction: Vector2

    func _init(_direction: Vector2) -> void:
        direction = _direction

    func pack() -> PackedByteArray:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        buffer.put_float(direction.x)
        buffer.put_float(direction.y)
        return buffer.data_array

    func unpack(data: PackedByteArray) -> bool:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        buffer.data_array = data
        if buffer.get_size() < 8: # A vec2 is equal to two floats 4 bytes each
            return false
        
        direction.x = buffer.get_float()
        direction.y = buffer.get_float()

        return true

class PlayerState extends GMSState:
    var position: Vector3
    
    func _init(_position: Vector3) -> void:
        position = _position

    func apply(_target: Node) -> void: ## if only generics existed
        assert(_target is Node3D, "Target is not a Node3D!")
        var target: Node3D = _target
        
        target.position = position

    func pack() -> PackedByteArray:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        buffer.put_float(position.x)
        buffer.put_float(position.y)
        buffer.put_float(position.z)
        return buffer.data_array

    func unpack(data: PackedByteArray) -> bool:
        var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
        buffer.data_array = data
        if buffer.get_size() < 12: # A vec3 is equal to three floats 4 bytes each
            return false
        
        position.x = buffer.get_float()
        position.y = buffer.get_float()
        position.z = buffer.get_float()

        return true

func collect_input() -> GMSInput:
    return PlayerInput.new(Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up"))

func get_state() -> GMSState:
    return PlayerState.new(target.position)