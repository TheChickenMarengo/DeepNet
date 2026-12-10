extends GutTest

var decker: DeckerDef
var deck: DeckDef
var host: HostDef
var job: JobDef

func before_each():
	decker = load("res://data/decker_premade.tres")
	deck = load("res://data/deck_premade.tres")
	host = load("res://data/host_kessler_mori.tres")
	job = load("res://data/job_halvorsen_ledger.tres")

func test_premade_decker():
	assert_eq([decker.computer, decker.reaction, decker.intelligence, decker.willpower], [5, 4, 5, 4])

func test_premade_deck():
	assert_eq([deck.core, deck.armor, deck.evasion, deck.mask, deck.sensors, deck.response_boost], [6, 3, 4, 4, 3, 1])
	assert_false(deck.hot)

func test_premade_programs():
	assert_eq(deck.program_rating(&"probe"), 4)
	assert_eq(deck.program_rating(&"spoof"), 4)
	assert_eq(deck.program_rating(&"breach"), 4)
	assert_eq(deck.program_rating(&"siphon"), 4)
	assert_eq(deck.program_rating(&"spike"), 4)
	assert_eq(deck.program_rating(&"nothing"), 0)

func test_detection():
	assert_eq(deck.detection(), 4)

func test_detection_floor_two():
	var d := DeckDef.new()
	d.core = 3
	d.mask = 0
	assert_eq(d.detection(), 2)

func test_premade_deck_valid():
	assert_true(deck.validate().is_empty())

func test_illegal_deck_invalid():
	var d: DeckDef = deck.duplicate(true)
	d.armor = 7
	assert_false(d.validate().is_empty())

func test_attribute_sum_limit():
	var d := DeckDef.new()
	d.core = 3
	d.armor = 3
	d.evasion = 3
	d.mask = 3
	d.sensors = 3   # sum 12 > 9
	assert_false(d.validate().is_empty())

func test_host_numbers():
	assert_eq(host.display_name, "Kessler-Mori Financial")
	assert_eq(host.grade, 3)
	assert_eq(host.security_dice(), 6)
	assert_eq(host.ic_rating(), 5)
	assert_eq([host.subsystem(&"gate"), host.subsystem(&"control"), host.subsystem(&"index"), host.subsystem(&"vault"), host.subsystem(&"relay")], [6, 6, 5, 7, 5])

func test_tally_sheet():
	var ats := []
	var kinds := []
	for e in host.tally_sheet:
		ats.append(e.at)
		kinds.append(e.kind)
	assert_eq(ats, [6, 12, 18, 24, 30, 36])
	assert_eq(kinds, [&"launch_ic", &"launch_ic", &"passive_alert", &"launch_ic", &"active_alert", &"shutdown"])
	assert_eq(host.tally_sheet[0].ic.id, &"watcher")
	assert_eq(host.tally_sheet[1].ic.id, &"shredder")
	assert_eq(host.tally_sheet[3].ic.id, &"neuroburn")

func test_host_nodes():
	var ids := []
	for n in host.nodes:
		ids.append(n.id)
	assert_eq(ids, [&"entry", &"nave", &"index", &"control", &"vault"])
	assert_eq(host.entry_node, &"entry")
	assert_eq(host.node_links(&"nave").size(), 4)
	assert_true(host.node_links(&"vault").has(&"nave"))

func test_ic_defs():
	var w: ICDef = load("res://data/ic_watcher.tres")
	var s: ICDef = load("res://data/ic_shredder.tres")
	var n: ICDef = load("res://data/ic_neuroburn.tres")
	assert_eq([w.family, s.family, n.family], [&"nuisance", &"harmful", &"lethal"])
	assert_eq(w.condition_boxes, 4)

func test_job():
	assert_eq(job.host, host)
	assert_eq(job.file_id, &"halvorsen_ledger")
	assert_eq(job.file_node, &"vault")
	assert_eq(job.file_size, 3)
	assert_true(job.encrypted)
