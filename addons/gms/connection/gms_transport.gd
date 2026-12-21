@abstract
extends Resource
class_name GMSTransport

## This class provides a generic abstraction over [class MultiplayerPeer].
## This is required due to many implementations of [class MultiplayerPeer] haveing different methods and parameters to start clients/servers .

@abstract func create_peer() -> MultiplayerPeer
@abstract func start_client() -> Error
@abstract func start_server() -> Error

## Called to stop a MultiplayerPeer of this transport.
@abstract func stop() -> void