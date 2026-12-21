extends GMSTransport
class_name WebsocketTransport

## The address uri of the server to connect to.
## This is only used on the client.
@export var address: String = "ws://localhost:8000"
## The port of the server to connect to.
## This is used on the server.
@export var port: int = 8000

var _peer: WebSocketMultiplayerPeer

func create_peer() -> MultiplayerPeer:
    _peer = WebSocketMultiplayerPeer.new()
    return _peer

func start_client() -> Error:
    return _peer.create_client(address)

func start_server() -> Error:
    return _peer.create_server(port)

func stop() -> void:
    if _peer != null:
        _peer.close()
    _peer = null