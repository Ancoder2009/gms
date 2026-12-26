extends Node3D

@onready var cube: MeshInstance3D = %Cube
@onready var cube_sync: GMSTransformSynchronizer3D = %CubeSync
@onready var authority_display: Label = %AuthorityDisplay
@onready var steal_authority_button: Button = %StealAuthority

func _on_steal_authority() -> void:
	if multiplayer.multiplayer_peer == null or cube.is_multiplayer_authority(): return
	cube.set_multiplayer_authority(multiplayer.get_unique_id())
	_steal_authority_remote.rpc()

func _ready() -> void:
	steal_authority_button.pressed.connect(_on_steal_authority)

func _physics_process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null: return
	if not cube.is_multiplayer_authority(): return

	var dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up").normalized()
	var pos: Vector2 = dir * 5 * delta
	cube.position += Vector3(pos.x, pos.y, 0)

	var dir_scale: float = Input.get_axis("ui_page_down", "ui_page_up")
	cube.scale += Vector3.ONE * dir_scale * 2.5 * delta

	if Input.is_action_pressed("ui_end"):
		cube.rotation_degrees.z += 180 * delta

	if Input.is_action_just_pressed("ui_text_backspace"):
		cube.position.x += 5
		cube_sync.teleport()

func _process(_delta: float) -> void:
	if multiplayer.multiplayer_peer == null: return
	steal_authority_button.disabled = cube.is_multiplayer_authority()
	authority_display.text = "%s authority!" % ("YOU have" if cube.is_multiplayer_authority() else ("%d has" % cube.get_multiplayer_authority()))

@rpc("any_peer", "reliable", "call_remote")
func _steal_authority_remote() -> void: # TODO: fix bug where new peers aren't synced to this
	cube.set_multiplayer_authority(multiplayer.get_remote_sender_id())