extends Node3D
## Runtime life for a built persona body: the glow pulse and spinning orbiters.

var materials: Array = []
var pulse: StringName = &"steady"
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	var f := pulse_factor(pulse, _t)
	var settings := get_node_or_null("/root/Settings")
	if settings != null and settings.reduce_flashes:
		f = lerpf(1.0, f, 0.35)   # a gentler pulse, no hard drops
	for m in materials:
		var base: float = m.get_meta("base_energy", 1.0)
		if m is StandardMaterial3D:
			m.emission_energy_multiplier = base * f
		elif m is ShaderMaterial:
			m.set_shader_parameter("energy", base * f)
	var orb := get_node_or_null("Extras/Orbiters") as Node3D
	if orb:
		orb.rotation.y += delta * 1.2


## Glow multiplier over time. Deterministic (no random numbers).
static func pulse_factor(kind: StringName, t: float) -> float:
	match kind:
		&"breathe":
			return 0.75 + 0.25 * sin(t * 2.0)
		&"heartbeat":
			var p := fmod(t, 1.2)
			return 0.7 + 0.5 * (exp(-pow((p - 0.1) * 18.0, 2.0)) + 0.7 * exp(-pow((p - 0.35) * 18.0, 2.0)))
		&"glitch":
			var step := floori(t * 12.0)
			var h := fposmod(sin(step * 12.9898) * 43758.5453, 1.0)
			return 0.3 if h > 0.85 else 1.0
	return 1.0
