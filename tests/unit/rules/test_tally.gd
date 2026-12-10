extends GutTest

var host: HostDef
var tally: SecurityTally

func before_each():
	host = load("res://data/host_kessler_mori.tres")
	tally = SecurityTally.new(host.tally_sheet)

func test_single_threshold():
	var fired := tally.add(5)
	assert_eq(fired.size(), 1)
	assert_eq(fired[0].kind, &"launch_ic")
	assert_eq(fired[0].ic.id, &"watcher")
	assert_eq(tally.value, 5)

func test_multiple_thresholds_in_order():
	tally.add(4)
	var fired := tally.add(12)
	assert_eq(fired.size(), 3)
	assert_eq(fired[0].ic.id, &"watcher")
	assert_eq(fired[1].ic.id, &"shredder")
	assert_eq(fired[2].kind, &"passive_alert")
	assert_eq(tally.alert, &"passive")
	assert_eq(tally.alert_modifier(), 2)

func test_signal_emitted_per_event():
	watch_signals(tally)
	tally.add(16)
	assert_signal_emit_count(tally, "event_fired", 3)

func test_no_double_fire():
	tally.add(5)
	assert_eq(tally.add(0).size(), 0)
	assert_eq(tally.add(1).size(), 0)

func test_active_alert_modifier_four():
	tally.add(25)
	assert_eq(tally.alert, &"active")
	assert_eq(tally.alert_modifier(), 4)

func test_shutdown_flag():
	assert_false(tally.shutdown_triggered)
	tally.add(30)
	assert_true(tally.shutdown_triggered)

func test_negative_ignored():
	tally.add(3)
	assert_eq(tally.add(-5).size(), 0)
	assert_eq(tally.value, 3)

func test_starts_clean():
	assert_eq(tally.value, 0)
	assert_eq(tally.alert, &"none")
	assert_eq(tally.alert_modifier(), 0)
