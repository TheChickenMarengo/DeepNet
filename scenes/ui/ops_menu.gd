class_name OpsMenu
extends PanelContainer
## Lists the operations valid here, lets the player commit Hacking Pool dice, and starts one.

signal closed

var run: RunState
var list: VBoxContainer
var pool_spin: SpinBox
var title: Label


func _ready() -> void:
	theme = ThemeUtil.theme()
	ThemeUtil.place(self, Control.PRESET_CENTER, Vector2(-170, -160))
	custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	title = ThemeUtil.label("Operations", 20, ThemeUtil.INK, true)
	box.add_child(title)
	var prow := HBoxContainer.new()
	prow.add_child(ThemeUtil.label("Hacking Pool dice", 14))
	pool_spin = SpinBox.new()
	pool_spin.min_value = 0
	pool_spin.step = 1
	prow.add_child(pool_spin)
	box.add_child(prow)
	list = VBoxContainer.new()
	box.add_child(list)
	box.add_child(ThemeUtil.button("Close", close))
	visible = false


func setup(p_run: RunState) -> void:
	run = p_run
	run.encounter_started.connect(func(_e): if visible: close())


func open() -> void:
	if run == null:
		return
	pool_spin.max_value = run.hacking_pool()
	pool_spin.value = run.hacking_pool()   # it refreshes after every operation: default to all of it
	for c in list.get_children():
		c.queue_free()
	for op in operation_ids():
		var o: StringName = op
		var tn := Operations.target_number(o, run.deck, run.host, run.wound_penalty(), run.tally.alert_modifier())
		list.add_child(ThemeUtil.button("%s  (TN %d)" % [Operations.DEFS[o].label, tn], func(): choose(o)))
	if operation_ids().is_empty():
		list.add_child(ThemeUtil.label("Nothing to do here.", 14, ThemeUtil.DIM))
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if list.get_child_count() > 0 and list.get_child(0) is Button:
		list.get_child(0).grab_focus()


func operation_ids() -> Array[StringName]:
	return run.available_operations() if run else ([] as Array[StringName])


func choose(op: StringName) -> void:
	run.start_operation(op, int(pool_spin.value))
	close()


func close() -> void:
	visible = false
	if run == null or run.encounter == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()
