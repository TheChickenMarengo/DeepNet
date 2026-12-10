extends GutTest

var rs: RunState
var hud: Hud
var menu: OpsMenu

func before_each():
	rs = RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), Dice.new(1))
	hud = Hud.new()
	add_child_autofree(hud)
	hud.setup(rs)
	menu = OpsMenu.new()
	add_child_autofree(menu)
	menu.setup(rs)

func test_tally_hidden_until_analyzed():
	assert_false(hud.tally_box.visible)
	rs.analyzed = true
	hud.refresh()
	assert_true(hud.tally_box.visible)

func test_menu_before_log_on_only_log_on():
	assert_eq(menu.operation_ids(), [&"log_on"] as Array[StringName])

func test_menu_in_vault_offers_decrypt():
	rs.logged_on = true
	rs.current_node = &"vault"
	rs.file_located = true
	assert_true(menu.operation_ids().has(&"decrypt"))
	assert_false(menu.operation_ids().has(&"download"))

func test_condition_boxes_show_remaining():
	rs.persona.apply(3)
	hud.refresh()
	var lit := 0
	for r in hud.persona_row.get_children():
		if (r as ColorRect).color != ThemeUtil.EMPTY_BOX:
			lit += 1
	assert_eq(lit, 7)

func test_movement_programs_show_on_the_hud():
	var r := Runner.new()
	r.use_player_input = false
	add_child_autofree(r)
	r.load_program(&"blink", 4)
	hud.set_persona(r)
	hud.refresh()
	assert_string_contains(hud.moves_label.text, "BLINK 4 READY")

func test_fonts_load():
	assert_not_null(load(ThemeUtil.MONO_FONT))
	assert_not_null(load(ThemeUtil.TERMINAL_FONT))
