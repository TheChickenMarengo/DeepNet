class_name EncounterPanel
extends PanelContainer
## The freeze: initiative strip, action bar, target choice, pool dice, last roll.

var run: RunState
var persona: Persona
var encounter: Encounter
var strip: Label
var turn_label: Label
var target_box: OptionButton
var pool_spin: SpinBox
var readout: Label
var actions: HBoxContainer
var _targets: Array[ICInstance] = []


func _ready() -> void:
	theme = ThemeUtil.theme()
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	custom_minimum_size = Vector2(640, 0)
	position = Vector2(-320, -250)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	turn_label = ThemeUtil.label("", 18, ThemeUtil.PINK, true)
	box.add_child(turn_label)
	strip = ThemeUtil.label("", 14, ThemeUtil.INK)
	box.add_child(strip)
	var row := HBoxContainer.new()
	row.add_child(ThemeUtil.label("Target", 14))
	target_box = OptionButton.new()
	target_box.custom_minimum_size = Vector2(180, 40)
	row.add_child(target_box)
	row.add_child(ThemeUtil.label("Pool dice", 14))
	pool_spin = SpinBox.new()
	pool_spin.min_value = 0
	row.add_child(pool_spin)
	box.add_child(row)
	actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	for pair in [["Attack", &"attack"], ["Evade", &"evade"], ["Deceive", &"deceive"], ["Jack out", &"jack_out"]]:
		var act: StringName = pair[1]
		var b := ThemeUtil.button(pair[0], func(): act_pressed(act))
		b.name = String(act)
		actions.add_child(b)
	box.add_child(actions)
	readout = ThemeUtil.label("", 13, ThemeUtil.DIM)
	readout.autowrap_mode = TextServer.AUTOWRAP_WORD
	readout.custom_minimum_size = Vector2(600, 0)
	box.add_child(readout)
	visible = false


func setup(p_run: RunState, p_persona: Persona) -> void:
	run = p_run
	persona = p_persona
	run.encounter_started.connect(begin)
	run.encounter_ended.connect(func(_o): finish())


func begin(enc: Encounter) -> void:
	encounter = enc
	enc.actor_turn.connect(_on_actor_turn)
	enc.log.connect(func(t): readout.text = t)
	enc.turn_started.connect(func(_t): _refresh())
	visible = true
	if persona:
		persona.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func finish() -> void:
	visible = false
	encounter = null
	if persona:
		persona.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func act_pressed(action: StringName) -> void:
	if encounter == null:
		return
	var target: ICInstance = null
	if target_box.selected >= 0 and target_box.selected < _targets.size():
		target = _targets[target_box.selected]
	encounter.player_action(action, target, int(pool_spin.value))
	if encounter:
		_refresh()


func _on_actor_turn(actor) -> void:
	_refresh()


func _refresh() -> void:
	if encounter == null:
		return
	turn_label.text = "Encounter · turn %d" % encounter.turn
	var parts := ["You %d" % encounter.decker_score]
	for i in encounter.ic.size():
		var who := encounter.ic[i]
		if who.is_engaged():
			parts.append("%s %d  [%d/%d]" % [who.def.display_name, encounter.ic_scores[i] if i < encounter.ic_scores.size() else 0, who.track.filled, who.track.boxes])
	strip.text = "Initiative:  " + "   ·   ".join(parts)
	_targets = encounter.engaged_ic()
	target_box.clear()
	for who in _targets:
		target_box.add_item(who.def.display_name)
	if _targets.size() > 0:
		target_box.select(0)
	pool_spin.max_value = encounter.pool_remaining()
	pool_spin.value = mini(int(pool_spin.value), encounter.pool_remaining())
