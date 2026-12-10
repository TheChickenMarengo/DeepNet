extends GutTest

var main: Main

func before_each():
	LookStore.dir = "user://test_looks"
	LookStore.clear_all()
	SaveGame.dir = "user://test_saves_main"
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	_new_main()

func _new_main():
	main = preload("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)

func after_each():
	get_tree().paused = false
	LookStore.clear_all()
	LookStore.dir = LookStore.DEFAULT_DIR
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	SaveGame.dir = "user://saves"

func _press(name: String):
	var b := main.screen.find_child(name, true, false) as BaseButton
	assert_not_null(b, "button %s" % name)
	b.pressed.emit()

func test_first_jack_in_goes_through_the_creator():
	assert_eq(main.state, &"title")
	_press("JackIn")
	assert_eq(main.state, &"creator")
	_press("Done")
	assert_eq(main.state, &"briefing")
	_press("Go")
	assert_eq(main.state, &"grid")

func test_saved_look_skips_creator_and_is_worn():
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	LookStore.save_current(l)
	main.free()
	_new_main()
	_press("JackIn")
	assert_eq(main.state, &"briefing")
	_press("Go")
	var g: Grid = main.world
	assert_eq(g.persona.look.kit, &"punk")
	assert_not_null(g.persona.pivot.get_node_or_null("GridSigil"))
	main.start_run()
	var hs: HostScene = main.world
	assert_eq(hs.persona.look.kit, &"punk")
	assert_null(hs.persona.pivot.get_node_or_null("GridSigil"))

func test_persona_button_edits_and_returns_to_title():
	_press("Persona")
	assert_eq(main.state, &"creator")
	_press("Done")
	assert_eq(main.state, &"title")
	assert_true(LookStore.has_current())

func test_hot_deck_shows_on_the_run_persona():
	main.deck.hot = true
	main.start_run()
	var hs: HostScene = main.world
	assert_not_null(hs.persona.rig.find_child("HotFlicker", true, false))

func test_hot_toggle_sets_deck():
	_press("JackIn")
	_press("Done")   # first time: the creator comes first
	var hot := main.screen.find_child("Hot", true, false) as CheckButton
	hot.button_pressed = true
	assert_true(main.deck.hot)
	var premade: DeckDef = load("res://data/deck_premade.tres")
	assert_false(premade.hot)

func test_run_end_shows_result():
	main.start_run()
	assert_eq(main.state, &"run")
	main.run.run_ended.emit(&"success", true)
	assert_eq(main.state, &"result")
	assert_eq(main.result_title(), "Success")

func test_focus_loss_pauses_run():
	main.start_run()
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(main.run.paused)
	main.set_paused(false)
	assert_false(main.run.paused)

func test_pause_freezes_world_and_run_ui():
	main.start_run()
	main.set_paused(true)
	assert_false(main.world.can_process())
	assert_false(main.encounter_panel.can_process())
	assert_true(main.pause_menu.can_process())
	main.set_paused(false)
	assert_true(main.world.can_process())

func test_encounter_freezes_the_screen():
	main.start_run()
	main.run.encounter_started.emit(null if false else Encounter.new(Dice.new(1), main.decker, main.deck, main.job.host, main.run.tally, main.run.persona, main.run.body, [] as Array[ICInstance]))
	assert_gt(main.retro.freeze, 0.5)
	main.run.encounter_ended.emit(&"cleared")
	assert_eq(main.retro.freeze, 0.0)

func test_map_opens_travels_and_remembers_what_you_found():
	_press("JackIn")
	_press("Done")
	_press("Go")
	main.open_map()
	assert_not_null(main.net_map_screen)
	assert_false((main.world as Grid).persona.input_enabled)
	main.net_discovered[&"harbour_market"] = true
	main.net_map_screen.select(&"harbour_market")
	main.net_map_screen._on_travel()
	assert_null(main.net_map_screen)
	var g: Grid = main.world
	assert_true(g.persona.input_enabled)
	assert_eq(g.current_district, &"harbour")
	main.show_title()
	_press("JackIn")
	_press("Go")
	assert_true((main.world as Grid).discovered.has(&"harbour_market"), "found nodes are kept")


func test_new_career_goes_creator_look_then_deepnet():
	_press("NewCareer")
	assert_eq(main.state, &"decker")
	_press("Next")
	assert_eq(main.state, &"creator")
	_press("Done")
	assert_eq(main.state, &"grid")
	assert_not_null(main.career)
	assert_eq(main.career.credits, 500)

func test_career_run_pays_out_and_returns_to_the_deepnet():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.career.reputation = 10
	main.current_job = load("res://data/job_halvorsen_ledger.tres")
	main.enter_deepnet()
	main.start_run()
	main.run.has_file = true
	main.show_result(&"success", true)
	assert_not_null(main.last_payout)
	assert_gt(main.career.credits, 500)
	assert_null(main.current_job, "the job is done")
	assert_not_null(main.screen.find_child("Payout", true, false))
	_press("BackToNet")
	assert_eq(main.state, &"grid")

func test_hardcore_flatline_deletes_the_save():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.career.hardcore = true
	SaveGame.save(main.career, 0)
	main.career.reputation = 10
	main.current_job = load("res://data/job_halvorsen_ledger.tres")
	main.start_run()
	main.show_result(&"flatlined", false)
	assert_null(SaveGame.load_slot(0))
	assert_null(main.career)

func test_continue_loads_the_latest_save():
	var c := Career.create("Kit", CareerRules.recommended_decker(), &"ghost")
	c.credits = 4321
	SaveGame.save(c, 2)
	main.show_title()
	_press("Continue")
	assert_eq(main.state, &"grid")
	assert_eq(main.career.credits, 4321)

func test_city_hud_shows_career_and_points_to_the_job():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.current_job = JobBoard.side_job(load("res://data/host_redline.tres"), Dice.new(2))
	main.enter_deepnet()
	assert_not_null(main.city_hud)
	main.city_hud.refresh()
	assert_string_contains(main.city_hud.stats.text, "500 Credits")
	assert_string_contains(main.city_hud.task.text, "Redline Clinic")
	assert_ne(main.city_hud.target, Vector3.INF)

func test_host_hud_shows_what_the_job_pays():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.current_job = JobBoard.side_job(load("res://data/host_redline.tres"), Dice.new(2))
	main.start_run()
	assert_string_contains(main.hud.objective_label.text, "Pays 600 Credits")

func test_a_heist_puts_the_host_on_alert():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.career.add_lead({"id": "lead_x", "gate": "gate_redline", "title": "x", "data": "trial data", "size": 2})
	main.current_job = JobBoard.heist_job(main.career.leads[0])
	main.start_run()
	main.run.has_file = true
	main.show_result(&"success", true)
	assert_true(main.career.host_on_alert(&"redline"))
	assert_eq(main.career.loot().size(), 1)
	assert_string_contains(String(main.career.news()[0]), "Redline Clinic")
	main.current_job = JobBoard.side_job(load("res://data/host_redline.tres"), Dice.new(2))
	main.start_run()
	assert_eq(main.run.tally.value, Career.ALERT_START_TALLY)

func test_career_map_uses_the_careers_found_nodes():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.career.discovered[&"harbour_market"] = true
	main.enter_deepnet()
	main.open_map()
	main.net_map_screen.select(&"harbour_market")
	assert_false(main.net_map_screen.travel_button.disabled)
	main.net_map_screen._on_travel()
	assert_eq((main.world as Grid).current_district, &"harbour")

func test_esc_on_the_grid_opens_a_menu_and_quitting_needs_confirming():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	main.enter_deepnet()
	main.toggle_grid_menu()
	assert_not_null(main.grid_menu)
	var quit := main.grid_menu.find_child("QuitToTitle", true, false) as Button
	quit.pressed.emit()
	assert_eq(main.state, &"grid", "first press only arms it")
	quit.pressed.emit()
	assert_eq(main.state, &"title")

func test_quitting_a_hardcore_run_counts_as_dumpshock():
	var c := Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	c.hardcore = true
	c.reputation = 6
	SaveGame.save(c, 0)
	main.career = c
	main.current_job = JobBoard.side_job(load("res://data/host_redline.tres"), Dice.new(2))
	main.start_run()
	main.free()
	_new_main()
	main.load_career(0)
	assert_eq(main.career.reputation, 3)
	assert_eq(main.career.body_damage, 3)
	assert_false(main.career.flags.has("in_run"))

func test_rival_jobs_start_on_edge_and_free_runs_keep_your_job():
	main.career = Career.create("Vex", CareerRules.recommended_decker(), &"balanced")
	var j := JobBoard.side_job(load("res://data/host_redline.tres"), Dice.new(2))
	j.complication_id = &"rival"
	main.current_job = j
	main.start_run()
	assert_eq(main.run.tally.value, CareerRules.RIVAL_START_TALLY)
	main.show_result(&"failed", false)
	main.current_job = j
	main.start_run(JobBoard.free_job(load("res://data/host_rustjaw.tres")))
	assert_true(main.run.job.free)
	main.show_result(&"success", false)
	assert_eq(main.current_job, j, "the taken job is still yours")
