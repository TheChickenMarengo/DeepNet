class_name Main
extends Node
## Game flow: Title → (Persona creator, the first time) → Briefing → Grid → Host run → Result → Title.

const JOB_PATH := "res://data/job_halvorsen_ledger.tres"
const DECKER_PATH := "res://data/decker_premade.tres"
const DECK_PATH := "res://data/deck_premade.tres"

var state: StringName = &"title"
var job: JobDef
var decker: DeckerDef
var deck: DeckDef
## The persona look you wear; saved by the creator.
var look: PersonaLook
var creator: PersonaCreator
var retro: RetroFX
var run: RunState
var world: Node            # current 3D scene
var ui: CanvasLayer
var screen: Control        # current full-screen menu (title, briefing, result)
var hud: Hud
var ops_menu: OpsMenu
var dice_log: DiceLog
var encounter_panel: EncounterPanel
var flood: FloodLayer
var pause_menu: PanelContainer
var grid_message: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	job = load(JOB_PATH)
	decker = load(DECKER_PATH)
	deck = (load(DECK_PATH) as DeckDef).duplicate(true)
	look = LookStore.load_current() if LookStore.has_current() else PersonaLook.default_look()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	retro = RetroFX.new()
	add_child(retro)
	retro.follow_settings()
	show_title()


# --- screens ---------------------------------------------------------------

func _clear() -> void:
	if screen:
		screen.queue_free()
		screen = null
	if world:
		world.queue_free()
		world = null
	if is_instance_valid(creator):
		creator.queue_free()
		creator = null
	for n in [hud, ops_menu, dice_log, encounter_panel, pause_menu, grid_message]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(flood):
		flood.queue_free()
	run = null
	if retro:
		retro.set_freeze(0.0)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _menu_screen(title: String, subtitle: String, see_through := false) -> VBoxContainer:
	screen = Control.new()
	screen.theme = ThemeUtil.theme()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.02, 0.045, 0.55 if see_through else 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(460, 0)
	center.add_child(box)
	box.add_child(ThemeUtil.label(title, 48, ThemeUtil.CYAN, true))
	if subtitle != "":
		var s := ThemeUtil.label(subtitle, 16, ThemeUtil.INK)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(s)
	ui.add_child(screen)
	return box


func show_title() -> void:
	_clear()
	state = &"title"
	_title_backdrop()
	var box := _menu_screen("DeepNet", "A decker, a deck, and a network that dreams back.", true)
	var go := ThemeUtil.button("Jack in", _jack_in)
	go.name = "JackIn"
	box.add_child(go)
	var edit := ThemeUtil.button("Persona", func(): show_creator(show_title))
	edit.name = "Persona"
	box.add_child(edit)
	box.add_child(SettingsPanel.new())
	box.add_child(ThemeUtil.button("Quit", func(): get_tree().quit()))
	go.grab_focus()


## Behind the title: a slow camera drift over the grid city.
func _title_backdrop() -> void:
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(job)
	world = g
	add_child(g)
	g.persona.visible = false
	g.persona.input_enabled = false
	g.persona.use_player_input = false
	var cam := Camera3D.new()
	cam.name = "TitleCamera"
	cam.far = 3000.0
	g.add_child(cam)
	cam.make_current()
	cam.set_meta("drift", true)


func _drift_title_camera(delta: float) -> void:
	if state != &"title" or world == null:
		return
	var cam := world.get_node_or_null("TitleCamera") as Camera3D
	if cam == null:
		return
	var t := float(Time.get_ticks_msec()) / 1000.0 * 0.05
	cam.look_at_from_position(Vector3(sin(t) * 120.0, 60.0 + sin(t * 1.7) * 10.0, 80.0 + cos(t) * 40.0), Vector3(0, 30, -260))


func _jack_in() -> void:
	if LookStore.has_current():
		show_briefing()
	else:
		show_creator(show_briefing)


## The persona creator; `then` runs after Done.
func show_creator(then: Callable) -> void:
	_clear()
	state = &"creator"
	creator = PersonaCreator.new()
	creator.setup(look, deck, Dice.new())
	creator.finished.connect(func(l: PersonaLook):
		look = l
		then.call())
	ui.add_child(creator)
	screen = creator


func show_briefing() -> void:
	_clear()
	state = &"briefing"
	var box := _menu_screen(job.title, job.briefing)
	box.add_child(ThemeUtil.label("Target: %s (grade %d)" % [job.host.display_name, job.host.grade], 14, ThemeUtil.GOLD))
	var hot := CheckButton.new()
	hot.name = "Hot"
	hot.text = "Hot connection (faster, but lethal IC and dumpshock hit harder)"
	hot.button_pressed = deck.hot
	hot.toggled.connect(func(on): deck.hot = on)
	box.add_child(hot)
	var go := ThemeUtil.button("Go", show_grid)
	go.name = "Go"
	box.add_child(go)
	box.add_child(ThemeUtil.button("Back", show_title))
	go.grab_focus()


func show_grid() -> void:
	_clear()
	state = &"grid"
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(job)
	g.host_chosen.connect(func(_h): start_run())
	world = g
	add_child(g)
	g.persona.apply_look(look, deck)
	# Your mark floats above you on the grid.
	var mark := RigBuilder.sigil(look, 2.2)
	mark.name = "GridSigil"
	# On the camera pivot, so it always faces the camera as you look around.
	mark.position = Vector3(0, 1.1, 0.6)
	mark.rotation_degrees.y = 180.0
	g.persona.pivot.add_child(mark)
	grid_message = ThemeUtil.label("Run to Kessler-Mori's gold ziggurat and press E at its gate. Jump up at a launch pad to ride a data highway.", 16, ThemeUtil.INK)
	grid_message.position = Vector2(24, 20)
	grid_message.theme = ThemeUtil.theme()
	ui.add_child(grid_message)
	g.message.connect(func(t): grid_message.text = t)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func start_run() -> void:
	_clear()
	state = &"run"
	run = RunState.new(job, decker, deck, Dice.new())
	var hs: HostScene = preload("res://scenes/host/host_scene.tscn").instantiate()
	world = hs
	add_child(hs)
	hs.setup(run)
	hs.persona.apply_look(look, deck)
	flood = FloodLayer.new()
	add_child(flood)
	flood.setup(run)
	hud = Hud.new()
	ui.add_child(hud)
	hud.setup(run)
	hud.set_persona(hs.persona)
	hs.move_refused.connect(func(_id): hud.show_message("The way is sealed. Finish what you're doing, or log on first."))
	dice_log = DiceLog.new()
	ui.add_child(dice_log)
	run.dice_log.connect(dice_log.add_line)
	ops_menu = OpsMenu.new()
	ui.add_child(ops_menu)
	ops_menu.setup(run)
	encounter_panel = EncounterPanel.new()
	ui.add_child(encounter_panel)
	encounter_panel.setup(run, hs.persona)
	# The freeze: drain the colour, frame the fight, animate each action.
	run.encounter_started.connect(func(enc: Encounter):
		retro.set_freeze(0.85)
		hs.begin_freeze(enc.ic))
	run.encounter_ended.connect(func(_o):
		retro.set_freeze(0.0)
		hs.end_freeze())
	encounter_panel.action_taken.connect(func(action, target):
		hs.persona.animator.play_action(action, hs.ic_position(target) if target else hs.persona.global_position))
	encounter_panel.took_hit.connect(func(): hs.persona.animator.play_hit())
	_build_pause_menu()
	# Main runs while paused (for Esc); the world and run UI must not.
	for n in [hs, flood, hud, dice_log, ops_menu, encounter_panel]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
	run.run_ended.connect(func(o, f): show_result(o, f))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_message("Press E and log on.")


func show_result(outcome: StringName, has_file: bool) -> void:
	var tally := run.tally.value if run else 0
	var persona_dmg := run.persona.filled if run else 0
	var body_dmg := run.body.filled if run else 0
	_clear()
	state = &"result"
	var titles := {&"success": "Success", &"failed": "Job failed", &"dumpshocked": "Dumpshocked", &"flatlined": "Flatlined"}
	var lines := {
		&"success": "You got out with the %s." % job.file_label,
		&"failed": "You got out, but without the file.",
		&"dumpshocked": "Thrown out of the DeepNet. Your head is ringing and the file is gone.",
		&"flatlined": "The IC found your body through the wire. This career is over.",
	}
	var box := _menu_screen(titles.get(outcome, String(outcome)), lines.get(outcome, ""))
	var outcome_label: Label = box.get_child(0)
	outcome_label.name = "Outcome"
	box.add_child(ThemeUtil.label("Security tally %d · persona damage %d · body damage %d" % [tally, persona_dmg, body_dmg], 14, ThemeUtil.DIM))
	box.add_child(ThemeUtil.button("Back to title", show_title))


func result_title() -> String:
	if state != &"result" or screen == null:
		return ""
	var l := screen.find_child("Outcome", true, false) as Label
	return l.text if l else ""


# --- run controls ----------------------------------------------------------

func _build_pause_menu() -> void:
	pause_menu = PanelContainer.new()
	pause_menu.theme = ThemeUtil.theme()
	ThemeUtil.place(pause_menu, Control.PRESET_CENTER, Vector2(-170, -180))
	pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pause_menu.add_child(box)
	box.add_child(ThemeUtil.label("Paused", 22, ThemeUtil.INK, true))
	box.add_child(ThemeUtil.button("Resume", func(): set_paused(false)))
	box.add_child(SettingsPanel.new())
	box.add_child(ThemeUtil.button("Abandon run (jack out)", func(): set_paused(false); if run: run.jack_out()))
	pause_menu.visible = false
	ui.add_child(pause_menu)


func set_paused(on: bool) -> void:
	if run == null:
		return
	run.paused = on
	get_tree().paused = on
	if pause_menu:
		pause_menu.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not (ops_menu and ops_menu.visible) and run.encounter == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == &"run" and run and not run.ended:
		set_paused(true)


func _process(delta: float) -> void:
	_drift_title_camera(delta)
	if run and not get_tree().paused:
		run.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if state != &"run" or run == null:
		if state == &"grid" and event.is_action_pressed("menu"):
			show_title()
		return
	if event.is_action_pressed("menu"):
		if ops_menu.visible:
			ops_menu.close()
		else:
			set_paused(not run.paused)
	elif get_tree().paused or run.encounter != null:
		return
	elif event.is_action_pressed("interact") and not ops_menu.visible:
		ops_menu.open()
	elif event.is_action_pressed("analyze") and run.available_operations().has(&"analyze"):
		run.start_operation(&"analyze", 0)
	elif event.is_action_pressed("jack_out"):
		run.jack_out()
