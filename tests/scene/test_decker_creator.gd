extends GutTest

var dc: DeckerCreator

func before_each():
	dc = DeckerCreator.new()
	add_child_autofree(dc)

func test_starts_on_the_recommended_build_and_can_go_on():
	assert_eq(dc.decker.computer, 5)
	assert_false(dc.next_button.disabled)
	assert_string_contains(dc.points_label.text, "left: 0")

func test_overspending_blocks_next():
	dc.spins[&"electronics"].value = 6
	assert_true(dc.next_button.disabled)
	assert_ne(dc.errors_label.text, "")

func test_makes_a_career_with_name_deck_and_hardcore():
	watch_signals(dc)
	dc.name_edit.text = "Vex"
	dc.deck_buttons[&"bruiser"].pressed.emit()
	dc.hardcore.button_pressed = true
	dc.next_button.pressed.emit()
	assert_signal_emitted(dc, "finished")
	var c: Career = get_signal_parameters(dc, "finished")[0]
	assert_eq(c.name, "Vex")
	assert_eq(c.deck.armor, 5)
	assert_true(c.hardcore)
