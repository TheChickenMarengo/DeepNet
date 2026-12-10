extends GutTest

var fc: FloodController

func before_each():
	fc = FloodController.new()

func test_tally_weight():
	assert_almost_eq(fc.target_intensity(0.5, 0.0, false), 0.3, 0.0001)

func test_encounter_is_full_flood():
	assert_eq(fc.target_intensity(0.0, 0.0, true), 1.0)

func test_strength_zero_turns_off():
	fc.strength = 0.0
	assert_eq(fc.target_intensity(1.0, 1.0, true), 0.0)

func test_pulse_decays_within_one_and_a_quarter_seconds():
	fc.pulse_on_damage(6)
	assert_eq(fc.damage_pulse, 1.0)
	for i in 125:
		fc.update(0.01, 0.0, false)
	assert_almost_eq(fc.damage_pulse, 0.0, 0.0001)

func test_reduce_flashes_caps_pulse():
	fc.reduce_flashes = true
	fc.pulse_on_damage(10)
	assert_eq(fc.damage_pulse, FloodController.REDUCED_PULSE_CAP)

func test_intensity_eases():
	fc.update(0.1, 1.0, false)
	assert_almost_eq(fc.intensity, 0.2, 0.0001)
