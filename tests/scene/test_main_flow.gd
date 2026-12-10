extends GutTest

var main: Main

func before_each():
	main = preload("res://scenes/main/main.tscn").instantiate()
	add_child_autofree(main)

func after_each():
	get_tree().paused = false

func _press(name: String):
	var b := main.screen.find_child(name, true, false) as BaseButton
	assert_not_null(b, "button %s" % name)
	b.pressed.emit()

func test_title_to_grid():
	assert_eq(main.state, &"title")
	_press("JackIn")
	assert_eq(main.state, &"briefing")
	_press("Go")
	assert_eq(main.state, &"grid")

func test_hot_toggle_sets_deck():
	_press("JackIn")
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
