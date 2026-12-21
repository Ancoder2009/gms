extends GMSTransport
class_name ENetTransport

## The address of the server to connect to.
## This is only used on the client.
@export var address: String = "localhost"
## The port of the server to connect to.
## This is used on the client and server.
@export var port: int = 8000
## The max amount of clients allowed to connect to the server.
## This is used on only the server.
@export var max_clients: int = 32

var _peer: ENetMultiplayerPeer

func create_peer() -> MultiplayerPeer:
    _peer = ENetMultiplayerPeer.new()
    return _peer

func start_client() -> Error:
    return _peer.create_client(address, port)

func start_server() -> Error:
    return _peer.create_server(port, max_clients)

func stop() -> void:
    if _peer != null:
        _peer.close()
    _peer = null