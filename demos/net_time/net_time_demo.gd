extends Control

@onready var net_time: GMSNetTime = %GMSNetTime
@onready var time_info_label: Label = %TimeInfo

func _physics_process(_delta: float) -> void:
	time_info_label.text = "Ping: %dms | Avg. Ping: %dms | Tick: %d" % [
		net_time.raw_rtt * 0.5 * 1000,
		net_time.average_rtt * 0.5 * 1000,
		net_time.network_tick
	]
