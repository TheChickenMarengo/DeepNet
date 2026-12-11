extends GutTest
## The Neon Strip: the Arena's bets, the Black Orchid, the arcade, the new lounges.

var c: Career


func before_each():
	c = Career.new()
	c.credits = 5000


func test_strip_is_a_district_with_venues():
	var m := NetMap.load_default()
	assert_true(m.districts.has(&"strip"))
	for nid in [&"strip_arena", &"strip_casino", &"strip_arcade", &"strip_concert", &"strip_karaoke", &"sprawl_arcade"]:
		assert_false(m.node(nid).is_empty(), String(nid))
	assert_true(m.is_highway(&"core_plaza", &"strip_arrivals"))
	assert_false(Lounges.people("strip_karaoke").is_empty())


func test_arena_simulation_uses_the_fight_rules():
	var wins := 0
	for s in 100:
		if ArenaPanel.simulate(6, load("res://data/ic_shredder.tres"), 3, Dice.new(s + 1)):
			wins += 1
	assert_gt(wins, 60, "a skilled runner usually beats weak IC")
	var weak := 0
	for s in 100:
		if ArenaPanel.simulate(3, load("res://data/ic_shredder.tres"), 6, Dice.new(s + 1)):
			weak += 1
	assert_lt(weak, wins)


func test_arena_bets_pay_and_are_limited():
	var p: ArenaPanel = NodePanels.make(&"arena", {"id": &"strip_arena", "label": "Arena"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	for i in ArenaPanel.BETS_PER_RUN:
		(p.find_child("BetRunner", true, false) as Button).pressed.emit()
		await wait_process_frames(1)
	assert_eq(p.bets_left(), 0)
	assert_null(p.find_child("BetRunner", true, false))
	assert_true(c.credits != 5000, "money moved")


func test_overflow_rules():
	var d := Dice.new()
	d.force_next([6, 6, 1, 1])
	assert_eq(CasinoPanel.overflow(100, d)[0], 300, "doubles that win pay triple")
	d.force_next([3, 4, 1, 2])
	assert_eq(CasinoPanel.overflow(100, d)[0], 100)
	d.force_next([2, 3, 3, 2])
	assert_eq(CasinoPanel.overflow(100, d)[0], -100, "ties go to the house")


func test_casino_listen_once_a_run():
	var p: CasinoPanel = NodePanels.make(&"casino", {"id": &"strip_casino", "label": "Orchid"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("Listen", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_gt(Intel.dossier(c).size(), 0)
	assert_null(p.find_child("Listen", true, false))


func test_arcade_round():
	var p: ArcadePanel = NodePanels.make(&"arcade", {"id": &"strip_arcade", "label": "MEGAPLAY"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	var seq := p.sequence.duplicate()
	(p.find_child("Hide", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	for g in seq:
		(p.find_child("Glyph%d" % ArcadePanel.GLYPHS.find(g), true, false) as Button).pressed.emit()
		await wait_process_frames(1)
	assert_eq(c.credits, 5000 + ArcadePanel.START * ArcadePanel.PRIZE_PER_GLYPH)
	assert_eq(p.level, ArcadePanel.START + 1)
	assert_eq(p.prizes_left(), ArcadePanel.PRIZES_PER_RUN - 1)


func test_strip_district_builds():
	var m := NetMap.load_default()
	var d := StripDistrict.new().setup(m, &"strip", 3)
	add_child_autofree(d)
	d.build()
	assert_not_null(d.find_child("OrchidSign", true, false))
	assert_gte(d.talkers.size(), 6, "Pulse Hall and Lucky 8 regulars")
