extends GutTest
## Story chapter A, "The Saint's Archive": every step, choice and ending.

var c: Career


func before_each():
	c = Career.create("Vex", load("res://data/decker_premade.tres"), &"balanced")


func _win(step_job: JobDef) -> void:
	c.runs += 1
	SaintStory.after_run(c, step_job, &"success", true)


func test_starts_after_two_runs_with_a_message():
	c.runs = 1
	SaintStory.after_run(c, null, &"success", true)
	assert_eq(SaintStory.step(c), SaintStory.NOT_STARTED)
	c.runs = 2
	SaintStory.after_run(c, null, &"success", true)
	assert_eq(SaintStory.step(c), SaintStory.SHRINE)
	assert_eq(String(Intel.messages(c)[0].from), "Ghost Channel")
	assert_string_contains(SaintStory.objective(c), "shrine")


func test_shrine_starts_it_and_still_works():
	c.credits = 1000
	var p: ShrinePanel = NodePanels.make(&"shrine", {"id": &"shrine_landing", "label": "Shrine"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_eq(SaintStory.step(c), SaintStory.SHRINE, "visiting a shrine starts the story")
	assert_not_null(p.find_child("OfferCredits", true, false), "offerings still work")
	(p.find_child("Heard", true, false) as Button).pressed.emit()
	assert_eq(SaintStory.step(c), SaintStory.REGISTRY)
	assert_true(Intel.has_fact(c, "ada_last_post"))


func test_the_registry_job_is_first_on_the_board():
	SaintStory.start(c)
	SaintStory.heard(c)
	var offers := JobBoard.offers(c)
	assert_eq(offers[0].id, &"saint_registry")
	assert_eq(offers[0].host.id, &"registry")
	assert_eq(offers[0].file_node, offers[0].host.vault_node())
	assert_false(JobBoard.hosts().values().any(func(h): return h.id == &"saint_heart"), "no side jobs at the Saint's Heart")


func test_registry_claims_friendloop_and_points_at_the_lounge():
	SaintStory.start(c)
	SaintStory.heard(c)
	var j := SaintStory.job(c)
	c.runs += 1
	SaintStory.after_run(c, j, &"failed", false)
	assert_eq(SaintStory.step(c), SaintStory.REGISTRY, "a failed run leaves the job open")
	_win(j)
	assert_eq(SaintStory.step(c), SaintStory.INFORMANT)
	assert_true(Intel.has_fact(c, "wren_redrawing"))
	assert_true(SaintStory.gate_closed(c, &"gate_friendloop"))
	assert_false(SaintStory.gate_closed(c, &"gate_commons"))


func _to_informant() -> void:
	SaintStory.start(c)
	SaintStory.heard(c)
	_win(SaintStory.job(c))


func test_find_the_informant_through_mary_then_rom():
	_to_informant()
	assert_true(SaintStory.topics(c, "sprawl_chat", "GRANDPA_ROM").is_empty(), "Rom only once Mary's pointed you at him")
	assert_eq(SaintStory.topics(c, "sprawl_chat", "STATIC_MARY").size(), 1)
	SaintStory.ask(c, "saint_mary")
	assert_eq(SaintStory.topics(c, "sprawl_chat", "GRANDPA_ROM").size(), 1)
	assert_true(SaintStory.choices(c, "GRANDPA_ROM").is_empty(), "no choice until you confront him")
	SaintStory.ask(c, "saint_rom")
	assert_true(Intel.has_fact(c, "rom_informant"))
	assert_eq(SaintStory.choices(c, "GRANDPA_ROM").size(), 3)


func test_burning_rom_removes_him_from_the_lounge():
	_to_informant()
	SaintStory.ask(c, "saint_mary")
	SaintStory.ask(c, "saint_rom")
	SaintStory.choose(c, "rom_burn")
	assert_eq(SaintStory.step(c), SaintStory.COMMONS)
	assert_true(SaintStory.gone(c, "sprawl_chat", "GRANDPA_ROM"))
	assert_false(SaintStory.gone(c, "sprawl_chat", "STATIC_MARY"))


func test_forgiving_rom_gets_his_commons_login():
	_to_informant()
	SaintStory.ask(c, "saint_mary")
	SaintStory.ask(c, "saint_rom")
	SaintStory.choose(c, "rom_forgive")
	assert_gt(int(c.bonus_dice(&"ruin_commons").get("log_on", 0)), 0)


func test_talk_panel_shows_the_story_topic_and_choices():
	_to_informant()
	SaintStory.ask(c, "saint_mary")
	var p := TalkPanel.new().open_talk("sprawl_chat", "GRANDPA_ROM")
	p.setup("GRANDPA_ROM", c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("Topic_saint_rom", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	(p.find_child("Choice_rom_lies", true, false) as Button).pressed.emit()
	assert_eq(SaintStory.choice(c, "rom"), "lies")
	assert_eq(SaintStory.step(c), SaintStory.COMMONS)


func _to_benali(rom := "rom_lies") -> void:
	_to_informant()
	SaintStory.ask(c, "saint_mary")
	SaintStory.ask(c, "saint_rom")
	SaintStory.choose(c, rom)
	var j := SaintStory.job(c)
	assert_eq(j.host.id, &"ruin_commons")
	assert_eq(j.complication_id, &"rival")
	_win(j)


func test_the_archive_then_benali():
	_to_benali()
	assert_eq(SaintStory.step(c), SaintStory.BENALI)
	assert_true(Intel.has_fact(c, "ada_archive"))
	assert_true(SaintStory.benali_due(c))
	SaintStory.benali(c, true)
	assert_eq(SaintStory.step(c), SaintStory.RAID)
	assert_true(Intel.has_fact(c, "benali_talks"))
	assert_eq(SaintStory.job(c).host.id, &"saint_heart")


func test_who_leads_the_raid():
	_to_benali("rom_forgive")
	SaintStory.benali(c, false)
	var d := SaintStory.decker_for(c, SecurityDeckers.for_host("saint_heart"))
	assert_eq(d.person, "tariq_benali")
	assert_eq(int(d.at), 6)
	c.flags["saint"]["benali"] = "trusted"
	c.flags["saint"]["rom"] = "lies"
	d = SaintStory.decker_for(c, SecurityDeckers.for_host("saint_heart"))
	assert_eq(d.person, "bex_albright")
	assert_eq(int(d.at), 14, "Rom's lies make them log in late")


func test_the_raid_puts_the_right_decker_on_the_ladder():
	_to_benali()
	SaintStory.benali(c, false)
	var j := SaintStory.job(c)
	var run := RunState.new(j, c.decker, c.deck, Dice.new(5))
	SecurityDeckers.add_to(run, c)
	var spawned := []
	run.ic_spawned.connect(func(w): spawned.append(w))
	run.tally.add(12)
	var deckers := spawned.filter(func(w): return w.def.family == &"decker")
	assert_eq(deckers.size(), 1)
	assert_eq(deckers[0].def.person, "tariq_benali")


func _to_ending() -> void:
	_to_benali()
	SaintStory.benali(c, true)
	var j := SaintStory.job(c)
	c.runs += 1
	SaintStory.after_run(c, j, &"dumpshocked", false)
	assert_eq(SaintStory.step(c), SaintStory.RAID, "a lost raid can be tried again")
	_win(j)
	assert_eq(SaintStory.step(c), SaintStory.ENDING)


func test_ending_publish():
	_to_ending()
	var rep := c.reputation
	assert_ne(SaintStory.end(c, "publish"), "")
	assert_eq(SaintStory.step(c), SaintStory.DONE)
	assert_eq(c.reputation, rep + 3)
	assert_false(SaintStory.gate_closed(c, &"gate_friendloop"), "the Registry's claim collapses")
	assert_false(SaintStory.shrines_dark(c))
	assert_eq(SaintStory.objective(c), "")


func test_ending_saint_makes_favours_free():
	_to_ending()
	SaintStory.end(c, "saint")
	c.credits = 0
	assert_eq(SaintStory.offering_price(c), 0)
	assert_true(Shrines.offer(c, ""), "no Credits needed")


func test_ending_sell_pays_and_darkens_the_shrines():
	_to_ending()
	Intel.add_heat(c, "wardens", 6)
	var cr := c.credits
	SaintStory.end(c, "sell")
	assert_eq(c.credits, cr + SaintStory.SELL_PRICE)
	assert_eq(Intel.heat(c, "wardens"), 0)
	assert_true(SaintStory.shrines_dark(c))
	assert_true(SaintStory.gone(c, "dead_chat", "ECHO"))
	var p: ShrinePanel = NodePanels.make(&"shrine", {"id": &"shrine_landing", "label": "Shrine"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_null(p.find_child("OfferCredits", true, false), "nobody answers")


func test_shrine_offers_the_three_endings():
	_to_ending()
	var p: ShrinePanel = NodePanels.make(&"shrine", {"id": &"shrine_landing", "label": "Shrine"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	for k in ["publish", "saint", "sell"]:
		assert_not_null(p.find_child("End_" + k, true, false), k)
	(p.find_child("End_saint", true, false) as Button).pressed.emit()
	assert_eq(SaintStory.ending(c), "saint")


func test_the_story_survives_saving():
	_to_benali()
	var c2 := Career.from_dict(c.to_dict())
	assert_eq(SaintStory.step(c2), SaintStory.BENALI)
	assert_eq(SaintStory.choice(c2, "rom"), "lies")
