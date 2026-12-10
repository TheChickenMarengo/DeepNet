class_name Hud
extends Control
## In-run display: host, alert, tally (after Analyze), condition tracks, programs, progress, messages.

var run: RunState
var host_label: Label
var alert_label: Label
var node_label: Label
var tally_box: VBoxContainer
var tally_bar: ProgressBar
var tally_value: Label
var persona_row: HBoxContainer
var body_row: HBoxContainer
var programs_label: Label
var moves_label: Label
var persona: Runner
var progress: ProgressBar
var progress_label: Label
var _centre: Control
var message_label: Label
var shutdown_label: Label
var objective_label: Label
var _op_total := 1.0
var _message_time := 0.0


func _ready() -> void:
	theme = ThemeUtil.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Top left: host block.
	var tl := VBoxContainer.new()
	tl.position = Vector2(24, 20)
	add_child(tl)
	tl.add_child(ThemeUtil.label("Host", 13, ThemeUtil.DIM))
	host_label = ThemeUtil.label("", 22, ThemeUtil.INK, true)
	tl.add_child(host_label)
	alert_label = ThemeUtil.mono("", 14, ThemeUtil.PINK)
	tl.add_child(alert_label)
	node_label = ThemeUtil.label("", 14, ThemeUtil.GOLD)
	tl.add_child(node_label)
	objective_label = ThemeUtil.label("", 13, ThemeUtil.DIM)
	tl.add_child(objective_label)
	# Top right: tally and tracks.
	var tr_panel := PanelContainer.new()
	ThemeUtil.place(tr_panel, Control.PRESET_TOP_RIGHT, Vector2(-284, 20))
	tr_panel.custom_minimum_size = Vector2(260, 0)
	add_child(tr_panel)
	var tr := VBoxContainer.new()
	tr_panel.add_child(tr)
	tally_box = VBoxContainer.new()
	var trow := HBoxContainer.new()
	trow.add_child(ThemeUtil.label("Security tally", 13))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(sp)
	tally_value = ThemeUtil.mono("", 14, ThemeUtil.AMBER)
	trow.add_child(tally_value)
	tally_box.add_child(trow)
	tally_bar = ProgressBar.new()
	tally_bar.show_percentage = false
	tally_bar.custom_minimum_size = Vector2(0, 10)
	tally_box.add_child(tally_bar)
	tr.add_child(tally_box)
	tr.add_child(ThemeUtil.label("Persona", 13))
	persona_row = ThemeUtil.boxes_row(10, ThemeUtil.CYAN)
	tr.add_child(persona_row)
	tr.add_child(ThemeUtil.label("Body", 13))
	body_row = ThemeUtil.boxes_row(10, ThemeUtil.GOLD)
	tr.add_child(body_row)
	shutdown_label = ThemeUtil.label("", 15, ThemeUtil.PINK, true)
	tr.add_child(shutdown_label)
	# Bottom left: programs and hint.
	var bl := VBoxContainer.new()
	ThemeUtil.place(bl, Control.PRESET_BOTTOM_LEFT, Vector2(24, -150))
	add_child(bl)
	moves_label = ThemeUtil.mono("", 14, ThemeUtil.PHOSPHOR)
	bl.add_child(moves_label)
	programs_label = ThemeUtil.mono("", 14, ThemeUtil.AMBER)
	bl.add_child(programs_label)
	bl.add_child(ThemeUtil.mono("E OPS · Q ANALYZE · SPACE JUMP · SHIFT SPRINT · F DASH · C SLIDE · J JACK OUT · ESC MENU", 12, ThemeUtil.DIM))
	# Centre bottom: operation progress.
	var cb := VBoxContainer.new()
	ThemeUtil.place(cb, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -140))
	cb.custom_minimum_size = Vector2(320, 0)
	add_child(cb)
	_centre = cb
	progress_label = ThemeUtil.label("", 14, ThemeUtil.GOLD)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.add_child(progress_label)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(320, 10)
	cb.add_child(progress)
	message_label = ThemeUtil.label("", 15, ThemeUtil.INK)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.add_child(message_label)
	progress.visible = false


func setup(p_run: RunState) -> void:
	run = p_run
	host_label.text = run.host.display_name
	objective_label.text = "Job: %s" % run.job.title
	var progs := []
	for p in run.deck.programs:
		if MovePrograms.is_movement(p.id):
			continue   # movement programs show in the moves list
		progs.append("%s %d" % [String(p.id).capitalize(), p.rating])
	programs_label.text = "  ".join(progs)
	run.operation_started.connect(func(op, d):
		_op_total = maxf(d, 0.01)
		progress_label.text = Operations.DEFS[op].label + "…"
		progress.visible = true)
	run.operation_finished.connect(func(r: OpResult):
		progress.visible = false
		progress_label.text = ""
		show_message("%s %s" % [Operations.DEFS[r.op].label, "done" if r.success else "failed"]))
	run.tally_event.connect(_on_tally_event)
	refresh()


func _on_tally_event(e: TallyEvent) -> void:
	match e.kind:
		&"launch_ic": show_message("Something wakes up in the system.")
		&"passive_alert": show_message("Passive alert.")
		&"active_alert": show_message("ACTIVE ALERT.")
		&"shutdown": show_message("The host is shutting down!")


func show_message(text: String) -> void:
	message_label.text = text
	_message_time = 3.5


func _process(delta: float) -> void:
	if run == null:
		return
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			message_label.text = ""
	_centre.visible = run.encounter == null   # the encounter panel sits here
	refresh()


## Shows the persona's movement programs and their cooldowns.
func set_persona(p: Runner) -> void:
	persona = p


func _moves_text() -> String:
	if persona == null or persona.programs.is_empty():
		return ""
	var parts: Array[String] = []
	var i := 1
	for pr in persona.programs:
		var act := persona.active_left(pr.id)
		var cd := persona.cooldown_left(pr.id)
		var st := ("ON %ds" % ceili(act)) if act > 0.0 else (("%ds" % ceili(cd)) if cd > 0.0 else "READY")
		parts.append("[%d] %s %d %s" % [i, MovePrograms.label(pr.id).to_upper(), pr.rating, st])
		i += 1
	return "   ".join(parts)


func refresh() -> void:
	if moves_label:
		moves_label.text = _moves_text()
	var alerts := {&"none": "No alert", &"passive": "Passive alert", &"active": "Active alert"}
	alert_label.text = "Grade %d · %s" % [run.host.grade, alerts[run.tally.alert]]
	var node: Dictionary = run.host.node_def(run.current_node)
	node_label.text = node.get("label", "") if run.logged_on else "Outside the gate"
	tally_box.visible = run.analyzed
	var top := maxi(run.tally.shutdown_at(), 1)
	tally_bar.max_value = top
	tally_bar.value = run.tally.value
	tally_value.text = "%d / %d" % [run.tally.value, top]
	ThemeUtil.set_boxes(persona_row, run.persona.boxes - run.persona.filled)
	ThemeUtil.set_boxes(body_row, run.body.boxes - run.body.filled)
	shutdown_label.text = "Shutdown in %d s" % ceili(run.shutdown_left) if run.shutdown_left >= 0.0 else ""
	if progress.visible:
		progress.max_value = _op_total
		progress.value = _op_total - run.operation_time_left
