@abstract
extends Node
class_name GMSPredictor

## A base class for prediction and reconcilliation
## Predicts [member target] if set or it's parent
## The authority of this node must be set to the client that the inputs comes from!

@export var target: Node3D
@export var transform_synchronizer: GMSTransformSynchronizer3D

## Returns a custom GMSInput that represents input collection for this tick
@abstract func collect_input() -> GMSInput
@abstract func get_state() -> GMSState

var _process_func: Callable

func _ready() -> void:
    if transform_synchronizer != null and is_multiplayer_authority():
        transform_synchronizer.enabled = false # disable the transform synchronizer on the local client

    if target == null:
        if get_parent() is Node3D:
            target = get_parent()
        else:
            push_warning("No valid target!")
            return
    
    if target.has_method(&"_predictable_process"):
        _process_func = Callable(target, &"_predictable_process")

func _step(input: GMSInput, state: GMSState = null) -> void:
    if state != null: state.apply(target)
    _process_func.call(input)