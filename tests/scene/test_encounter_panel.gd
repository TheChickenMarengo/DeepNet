extends GutTest

var rs: RunState
var dice: Dice
var persona: Persona
var panel: EncounterPanel

func before_each():
	dice = Dice.new(1)
	rs = RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), dice)
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	add_child_autofree(persona)
	panel = EncounterPanel.new()
	add_child_autofree(panel)
	panel.setup(rs, persona)

func _start_encounter():
	var vals: Array[int] = []
	for i in 5:
		vals.append_array([6, 1] as Array[int])
	for i in 6:
		vals.append(1)
	dice.force_next(vals)
	rs.start_operation(&"log_on", 0)
	rs.tick(3.0)
	rs.tally.add(6)
	rs.report_proximity(rs.ic[0], true)
	dice.force_next([5, 5, 5, 5, 5] as Array[int])
	rs.tick(2.0)

func test_encounter_shows_panel_and_freezes_persona():
	_start_encounter()
	assert_not_null(rs.encounter)
	assert_true(panel.visible)
	assert_false(persona.input_enabled)
	assert_eq(panel.target_box.item_count, 1)

func test_jack_out_button_ends_encounter_and_restores_input():
	_start_encounter()
	panel.act_pressed(&"jack_out")
	assert_null(rs.encounter)
	assert_false(panel.visible)
	assert_true(persona.input_enabled)
	assert_true(rs.ended)

func test_actions_are_announced_for_animation():
	_start_encounter()
	watch_signals(panel)
	panel.act_pressed(&"evade")
	assert_signal_emitted(panel, "action_taken")

func test_deck_cards_and_terminal_log():
	_start_encounter()
	var hacking := rs.deck.programs.filter(func(p): return not MovePrograms.is_movement(p.id))
	assert_eq(panel.cards.get_child_count(), hacking.size())
	assert_ne(panel.log_label.text, "")

func test_dice_tray_shows_the_last_roll():
	_start_encounter()
	panel.act_pressed(&"attack")
	if rs.encounter != null:
		assert_gt(panel.tray.get_child_count(), 0)

func test_pool_dice_default_to_everything_left():
	_start_encounter()
	if rs.encounter == null:
		pass_test("encounter already over")
		return
	assert_gt(rs.encounter.pool_remaining(), 0)
	assert_eq(int(panel.pool_spin.value), rs.encounter.pool_remaining())
