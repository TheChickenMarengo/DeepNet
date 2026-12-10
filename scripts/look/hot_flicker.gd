extends Node3D
## Hot connection: the persona briefly flickers with static. Softer and rarer
## when the player has asked for reduced flashing.

var _t := 0.6   # start between bursts, so a fresh body doesn't flash at once


func _process(delta: float) -> void:
	_t += delta
	var st := get_node_or_null("Static") as Node3D
	if st == null:
		return
	var settings := get_node_or_null("/root/Settings")
	var calm: bool = settings != null and settings.reduce_flashes
	var period := 3.0 if calm else 1.3
	var on_time := 0.05 if calm else 0.12
	st.visible = fmod(_t, period) < on_time
