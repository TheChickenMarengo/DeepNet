class_name FloodController
extends RefCounted
## How much psychedelic flood to show. Meaningful, not decorative:
## rises with the tally, spikes on damage, floods fully in encounters.

const TALLY_WEIGHT := 0.6
const PULSE_DECAY := 0.8      # per second
const EASE_RATE := 2.0        # per second
const REDUCED_PULSE_CAP := 0.4

var strength := 1.0          # Settings.flood_strength
var reduce_flashes := false  # Settings.reduce_flashes
var damage_pulse := 0.0
var intensity := 0.0


func target_intensity(tally_ratio: float, pulse: float, in_encounter: bool) -> float:
	var t := maxf(clampf(tally_ratio, 0.0, 1.0) * TALLY_WEIGHT, pulse)
	if in_encounter:
		t = 1.0
	return clampf(t, 0.0, 1.0) * clampf(strength, 0.0, 1.0)


func pulse_on_damage(boxes: int) -> void:
	var p := minf(1.0, boxes / 6.0)
	if reduce_flashes:
		p = minf(p, REDUCED_PULSE_CAP)
	damage_pulse = maxf(damage_pulse, p)


func update(delta: float, tally_ratio: float, in_encounter: bool) -> float:
	damage_pulse = maxf(0.0, damage_pulse - PULSE_DECAY * delta)
	var target := target_intensity(tally_ratio, damage_pulse, in_encounter)
	intensity = move_toward(intensity, target, EASE_RATE * delta)
	return intensity
