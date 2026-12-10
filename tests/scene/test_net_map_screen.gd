extends GutTest

var screen: NetMapScreen
var m: NetMap

func before_each():
	m = NetMap.load_default()
	screen = NetMapScreen.new()
	screen.setup(m, {&"core_plaza": true, &"gate_kessler": true}, m.node(&"core_plaza").pos)
	add_child_autofree(screen)

func test_one_button_per_node():
	assert_eq(screen.buttons.size(), m.nodes.size())

func test_starts_on_the_nearest_node():
	assert_eq(screen.selected, &"core_plaza")

func test_travel_to_a_found_node():
	watch_signals(screen)
	screen.select(&"gate_kessler")
	assert_false(screen.travel_button.disabled)
	screen.travel_button.pressed.emit()
	assert_signal_emitted_with_parameters(screen, "travel_requested", [&"gate_kessler"])

func test_unknown_nodes_cannot_be_travelled_to():
	watch_signals(screen)
	screen.select(&"dead_chat")
	assert_true(screen.travel_button.disabled)
	assert_string_contains(screen.info_label.text, "Unknown signal")
	screen._on_travel()
	assert_signal_not_emitted(screen, "travel_requested")

func test_nodes_are_placed_inside_the_screen():
	for nid in screen.buttons:
		var p: Vector2 = screen.buttons[nid].position
		assert_true(Rect2(Vector2.ZERO, screen.size).has_point(p), "%s on screen" % nid)
