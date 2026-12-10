extends GutTest

var deck: DeckDef
var host: HostDef

func before_each():
	deck = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	# Start from the hacking programs only; tests load movement ones themselves.
	deck.programs = deck.programs.filter(func(p): return not MovePrograms.is_movement(p.id))
	host = load("res://data/host_kessler_mori.tres")
	_load(&"blink", 4)

func _load(id: StringName, rating: int):
	var p := ProgramDef.new()
	p.id = id
	p.rating = rating
	deck.programs.append(p)

func _dice(vals: Array[int]) -> Dice:
	var d := Dice.new(1)
	d.force_next(vals)
	return d

func test_target_number():          # Control 6 − floor(4/2)
	assert_eq(MovePrograms.target_number(&"blink", deck, host, 0, 0), 4)
	assert_eq(MovePrograms.target_number(&"blink", deck, host, 1, 2), 7)

func test_target_number_floor_two():
	deck.programs[-1].rating = 12
	assert_eq(MovePrograms.target_number(&"blink", deck, host, 0, 0), 2)

func test_success_runs_quietly():
	var r := MovePrograms.resolve(&"blink", _dice([5, 1, 2, 3] as Array[int]), deck, host, 0, 0)
	assert_true(r.ran)
	assert_eq(r.tally_added, 0)
	assert_eq(r.roll.dice.size(), 4)

func test_failure_runs_but_host_notices():
	var r := MovePrograms.resolve(&"blink", _dice([2, 3, 2, 3] as Array[int]), deck, host, 0, 0)
	assert_true(r.ran)
	assert_eq(r.tally_added, 2)

func test_critical_failure_fizzles():
	var r := MovePrograms.resolve(&"blink", _dice([1, 1, 1, 1] as Array[int]), deck, host, 0, 0)
	assert_false(r.ran)
	assert_eq(r.tally_added, 2)

func test_not_loaded_does_nothing():
	var r := MovePrograms.resolve(&"overclock", _dice([6, 6] as Array[int]), deck, host, 0, 0)
	assert_false(r.ran)
	assert_eq(r.tally_added, 0)
	assert_null(r.roll)

func test_effects_scale_with_rating():
	assert_eq(MovePrograms.blink_distance(4), 7.0)
	assert_almost_eq(MovePrograms.speed_multiplier(4), 1.4, 0.001)
	assert_almost_eq(MovePrograms.jump_multiplier(4), 1.4, 0.001)
	assert_eq(MovePrograms.tether_range(4), 18.0)
	assert_eq(MovePrograms.duration(&"overclock", 4), 4.0)
	assert_eq(MovePrograms.duration(&"gravity", 4), 8.0)
	assert_eq(MovePrograms.duration(&"wallwalker", 4), 7.0)
	assert_eq(MovePrograms.duration(&"railrider", 4), 9.0)
	assert_eq(MovePrograms.duration(&"blink", 4), 0.0)

func test_cooldowns_and_loudness():
	assert_eq([MovePrograms.cooldown(&"blink"), MovePrograms.cooldown(&"overclock"), MovePrograms.cooldown(&"tether")], [6.0, 12.0, 5.0])
	assert_true(MovePrograms.is_loud(&"blink"))
	assert_true(MovePrograms.is_loud(&"railrider"))
	assert_false(MovePrograms.is_loud(&"gravity"))

func test_deck_memory_is_core():
	assert_true(deck.validate().is_empty(), "6 programs on Core 6 is fine")
	_load(&"overclock", 3)
	assert_false(deck.validate().is_empty(), "7 programs on Core 6 is too many")
