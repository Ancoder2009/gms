@abstract
extends GMSNetSerializable
class_name GMSState

## The tick this state represents
var tick: int

## Apply the state to the target
@abstract func apply(target: Node) -> void