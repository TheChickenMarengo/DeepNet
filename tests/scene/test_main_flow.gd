extends GutTest

var main: Main

func before_each():
	LookStore.dir = "user://test_looks"
	LookStore.clear_all()
	_new_main()

func _new_main():
	main = preload("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)

func after_each():
	get_tree().paused = false
	LookStore.clear_all()
	LookStore.dir = LookStore.DEFAULT_DIR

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
