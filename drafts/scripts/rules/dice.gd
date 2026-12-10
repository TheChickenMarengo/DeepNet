class_name Dice
extends RefCounted
## All randomness in the rules goes through one Dice instance.

var _rng := RandomNumberGenerator.new()
var _forced: Array[int] = []


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


## Test hook: queue exact faces for upcoming d6() calls.
func force_next(values: Array[int]) -> void:
	_forced.append_array(values)


func d6() -> int:
	if not _forced.is_empty():
		return _forced.pop_front()
	return _rng.randi_range(1, 6)


## A die whose sixes are rolled again and added.
func exploding_die() -> int:
	var total := 0
	var face := 6
	while face == 6:
		face = d6()
		total += face
	return total


func roll(pool: int, tn: int) -> RollResult:
	var r := RollResult.new()
	r.tn = maxi(tn, 2)
	var all_ones := pool > 0
	for i in maxi(pool, 0):
		var v := exploding_die()
		r.dice.append(v)
		if v >= r.tn:
			r.successes += 1
		if v != 1:
			all_ones = false
	r.critical_failure = all_ones
	return r


static func clamp_pool_spend(requested: int, available: int) -> int:
	return clampi(requested, 0, maxi(available, 0))
