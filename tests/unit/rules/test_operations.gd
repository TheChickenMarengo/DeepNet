extends GutTest

var decker: DeckerDef
var deck: DeckDef
var host: HostDef

func before_each():
	decker = load("res://data/decker_premade.tres")
	deck = load("res://data/deck_premade.tres")
	host = load("res://data/host_kessler_mori.tres")

func _dice(values: Array[int]) -> Dice:
	var d := Dice.new(1)
	d.force_next(values)
	return d

func _ones(n: int) -> Array[int]:
	var a: Array[int] = []
	for i in n:
		a.append(1)
	return a

func _rep(v: int, n: int) -> Array[int]:
	var a: Array[int] = []
	for i in n:
		a.append(v)
	return a

func test_hacking_pool_premade():
	assert_eq(Operations.hacking_pool(decker, deck), 3)

func test_tn_locate():
	# Index 5 - floor(4/2) = 3
	assert_eq(Operations.target_number(&"locate", deck, host, 0, 0), 3)

func test_tn_with_penalties():
	# Vault 7 - floor(4/2) + 1 + 2 = 8
	assert_eq(Operations.target_number(&"decrypt", deck, host, 1, 2), 8)

func test_tn_floor_two():
	var strong: DeckDef = deck.duplicate(true)
	for p in strong.programs:
		p.rating = 12
	assert_eq(Operations.target_number(&"locate", strong, host, 0, 0), 2)

func test_duration_divides_by_successes():
	# analyze TN = 6 - 2 = 4; two successes
	var vals: Array[int] = [4, 5, 1, 1, 2]
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"analyze", _dice(vals), decker, deck, host, 0, 0, 0)
	assert_true(r.success)
	assert_eq(r.duration, 4.0)

func test_duration_min_one_second():
	var big := DeckerDef.new()
	big.computer = 30
	var vals := _rep(5, 30)   # download TN = 7 - 2 = 5
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"download", _dice(vals), big, deck, host, 0, 0, 0, 3)
	assert_eq(r.decker_roll.successes, 30)
	assert_eq(r.duration, 1.0)

func test_failure_full_duration():
	var vals := _rep(2, 5)
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"decrypt", _dice(vals), decker, deck, host, 0, 0, 0)
	assert_false(r.success)
	assert_eq(r.duration, 10.0)

func test_download_failure_scales_with_size():
	var vals := _rep(2, 5)
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"download", _dice(vals), decker, deck, host, 0, 0, 0, 3)
	assert_eq(r.duration, 12.0)

func test_host_successes_go_to_tally():
	var vals := _rep(5, 5)
	vals.append_array([4, 4, 4, 1, 1, 1, 1, 1] as Array[int])
	var r := Operations.resolve(&"locate", _dice(vals), decker, deck, host, 0, 0, 0)
	assert_eq(r.host_roll.successes, 3)
	assert_eq(r.tally_added, 3)

func test_log_on_crit_fail_adds_three():
	var vals := _ones(5)
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"log_on", _dice(vals), decker, deck, host, 0, 0, 0)
	assert_false(r.success)
	assert_eq(r.tally_added, 3)

func test_node_entry_uses_half_security_dice():
	var r := Operations.node_entry_roll(_dice(_ones(3)), deck, host)
	assert_eq(r.dice.size(), 3)
	assert_eq(r.tn, 4)

func test_pool_spent_adds_dice_clamped():
	var vals := _rep(2, 8)
	vals.append_array(_ones(8))
	var r := Operations.resolve(&"locate", _dice(vals), decker, deck, host, 5, 0, 0)
	assert_eq(r.decker_roll.dice.size(), 8)
