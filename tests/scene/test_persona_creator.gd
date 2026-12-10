extends GutTest

var creator: PersonaCreator
var deck: DeckDef

func before_each():
	LookStore.dir = "user://test_looks"
	LookStore.clear_all()
	deck = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	creator = _make(7)

func after_each():
	LookStore.clear_all()
	LookStore.dir = LookStore.DEFAULT_DIR

func _make(seed_value: int) -> PersonaCreator:
	var c := PersonaCreator.new()
	add_child_autofree(c)
	c.setup(PersonaLook.default_look(), deck, Dice.new(seed_value))
	return c

func _find(name: String) -> Node:
	var n := creator.find_child(name, true, false)
	assert_not_null(n, name)
	return n

func test_height_slider_updates_look_and_preview():
	(_find("Height") as Range).value = 1.15
	assert_almost_eq(creator.look.height, 1.15, 0.001)
	assert_almost_eq(creator.preview.body.scale.y, 1.15, 0.001)

func test_part_picker_changes_part():
	var opt := _find("PartHead") as OptionButton
	var idx := creator.part_ids(&"head").find(&"head_helm")
	opt.select(idx)
	opt.item_selected.emit(idx)
	assert_eq(creator.look.parts[&"head"], &"head_helm")

func test_undo_and_redo():
	(_find("Height") as Range).value = 1.1
	creator.end_drag()   # let go of the slider: the next change is a new step
	(_find("Height") as Range).value = 0.9
	creator.undo()
	assert_almost_eq(creator.look.height, 1.1, 0.001)
	assert_almost_eq((_find("Height") as Range).value, 1.1, 0.001)
	creator.redo()
	assert_almost_eq(creator.look.height, 0.9, 0.001)

func test_randomize_is_reproducible():
	creator.randomize_look(&"all")
	var other := _make(7)
	other.randomize_look(&"all")
	assert_eq(creator.look.to_dict(), other.look.to_dict())
	assert_ne(creator.look.to_dict(), PersonaLook.default_look().to_dict())

func test_randomize_one_tab_keeps_the_rest():
	creator.randomize_look(&"colour")
	assert_eq(creator.look.parts, PersonaLook.default_look().parts)
	assert_ne(creator.look.primary, PersonaLook.default_look().primary)

func test_show_gear_toggle_hides_gear():
	assert_not_null(creator.preview.body.get_node_or_null("Gear"))
	var cb := _find("ShowGear") as BaseButton
	cb.button_pressed = false
	assert_false(creator.look.show_gear)
	assert_null(creator.preview.body.get_node_or_null("Gear"))

func test_preset_round_trip():
	creator.randomize_look(&"all")
	assert_true(LookStore.save_preset("Neon saint", creator.look))
	assert_true(LookStore.list_presets().has("Neon saint"))
	assert_eq(LookStore.load_preset("Neon saint").to_dict(), creator.look.to_dict())

func test_preset_limit_ten():
	for i in LookStore.MAX_PRESETS:
		assert_true(LookStore.save_preset("Look %d" % i, creator.look))
	assert_false(LookStore.save_preset("One too many", creator.look))
	assert_true(LookStore.save_preset("Look 3", creator.look), "overwriting is fine")

func test_done_saves_and_emits():
	watch_signals(creator)
	(_find("Height") as Range).value = 1.05
	(_find("Done") as BaseButton).pressed.emit()
	assert_signal_emitted(creator, "finished")
	assert_almost_eq(LookStore.load_current().height, 1.05, 0.001)

func test_one_drag_is_one_undo_step():
	(_find("Height") as Range).value = 1.1
	var s := _find("ArmsLength") as Range
	for v in [1.05, 1.1, 1.15, 1.2, 1.25]:
		s.value = v
	creator.end_drag()
	creator.undo()
	assert_eq((creator.look.scale[&"arms"] as Vector3).y, 1.0)
	assert_almost_eq(creator.look.height, 1.1, 0.001)

func test_presets_differing_by_case_are_separate():
	assert_true(LookStore.save_preset("Mine", creator.look))
	assert_true(LookStore.save_preset("mine", creator.look))
	assert_eq(LookStore.list_presets().size(), 2)
