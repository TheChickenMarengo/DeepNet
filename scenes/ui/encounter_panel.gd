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
var cards: HBoxContainer
var tray: HBoxContainer
var log_label: Label
var _lines: Array[String] = []
var _damage := 0

## An action was chosen (the scene animates it). target is null for jack out.
signal action_taken(action: StringName, target: ICInstance)
## Your persona or body took damage during the IC's turn.
signal took_hit


func _ready() -> void:
	theme = ThemeUtil.theme()
	ThemeUtil.place(self, Control.PRESET_CENTER_BOTTOM, Vector2(-360, -330))
	custom_minimum_size = Vector2(720, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	turn_label = ThemeUtil.label("", 20, ThemeUtil.PINK, true)
	box.add_child(turn_label)
	strip = ThemeUtil.mono("", 14, ThemeUtil.AMBER)
	box.add_child(strip)
	# Loaded programs as chunky deck cards.
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	box.add_child(cards)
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
	readout.custom_minimum_size = Vector2(680, 0)
	readout.visible = false
	box.add_child(readout)
	# The dice tray: your last roll, die by die (sixes explode and stack).
	tray = HBoxContainer.new()
	tray.add_theme_constant_override("separation", 4)
	box.add_child(tray)
	# Green phosphor log.
	var term := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.01, 0.04, 0.02, 0.92)
	ts.border_color = Color(0.12, 0.48, 0.23)
	ts.set_border_width_all(2)
	ts.set_content_margin_all(8)
	term.add_theme_stylebox_override("panel", ts)
	log_label = ThemeUtil.terminal("", 19)
	log_label.custom_minimum_size = Vector2(680, 100)
	term.add_child(log_label)
	box.add_child(term)
	visible = false


func setup(p_run: RunState, p_persona: Persona) -> void:
	run = p_run
	persona = p_persona
	run.encounter_started.connect(begin)
	run.encounter_ended.connect(func(_o): finish())


func begin(enc: Encounter) -> void:
	encounter = enc
	enc.actor_turn.connect(_on_actor_turn)
	enc.log.connect(_on_log)
	_lines.clear()
	_damage = _total_damage()
	_build_cards()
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
	var acted := encounter.can_act(action, target)
	if acted:
		action_taken.emit(action, target)   # only animate moves that happen
	encounter.player_action(action, target, int(pool_spin.value))
	if encounter:
		_refresh()
	_show_dice()
	var dmg := _total_damage()
	if dmg > _damage:
		if acted and is_inside_tree():
			# Let your own move play out before the flinch.
			get_tree().create_timer(0.6).timeout.connect(took_hit.emit)
		else:
			took_hit.emit()
	_damage = dmg


func _total_damage() -> int:
	return (run.persona.filled + run.body.filled) if run else 0


func _on_log(t: String) -> void:
	readout.text = t
	_lines.append("> " + t.to_upper())
	while _lines.size() > 4:
		_lines.pop_front()
	log_label.text = "\n".join(_lines)


func _build_cards() -> void:
	for c in cards.get_children():
		c.queue_free()
	for p in run.deck.programs:
		if MovePrograms.is_movement(p.id):
			continue   # movement programs do nothing in a fight
		var card := PanelContainer.new()
		var st := StyleBoxFlat.new()
		var hot: bool = p.id == &"spike"
		st.bg_color = Color(0.05, 0.1, 0.18) if not hot else Color(0.05, 0.16, 0.22)
		st.border_color = ThemeUtil.CYAN if hot else Color(0.17, 0.29, 0.42)
		st.set_border_width_all(2 if hot else 1)
		st.border_width_bottom = 4
		st.set_content_margin_all(6)
		card.add_theme_stylebox_override("panel", st)
		var row := HBoxContainer.new()
		row.add_child(ThemeUtil.label(String(p.id).to_upper(), 14, ThemeUtil.INK, true))
		row.add_child(ThemeUtil.terminal(" %d" % p.rating, 22, ThemeUtil.CYAN))
		card.add_child(row)
		cards.add_child(card)


func _show_dice() -> void:
	for c in tray.get_children():
		c.queue_free()
	if encounter == null or encounter.last_decker_roll == null:
		return
	var r: RollResult = encounter.last_decker_roll
	for v in r.dice:
		var die := PanelContainer.new()
		var st := StyleBoxFlat.new()
		var hit: bool = v >= r.tn
		st.bg_color = Color(0.9, 0.95, 1.0) if v <= 6 else ThemeUtil.GOLD
		st.border_color = ThemeUtil.PHOSPHOR if hit else Color(0.5, 0.5, 0.6)
		st.set_border_width_all(3 if hit else 1)
		st.set_content_margin_all(4)
		die.add_theme_stylebox_override("panel", st)
		var l := ThemeUtil.terminal(str(v), 24, Color(0.05, 0.05, 0.08))
		l.custom_minimum_size = Vector2(22, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		die.add_child(l)
		tray.add_child(die)
	tray.add_child(ThemeUtil.mono("  vs TN %d → %d hit%s" % [r.tn, r.successes, "" if r.successes == 1 else "s"], 15, ThemeUtil.AMBER))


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
			parts.append("%s %d  [%d/%d]%s" % [who.def.display_name, encounter.ic_scores[i] if i < encounter.ic_scores.size() else 0, who.track.filled, who.track.boxes,
				("  TRACE %d/%d" % [who.trace, SecurityDeckers.TRACE_NEED]) if who.def.family == &"decker" else ""])
	strip.text = "Initiative:  " + "   ·   ".join(parts)
	_targets = encounter.engaged_ic()
	target_box.clear()
	for who in _targets:
		target_box.add_item(who.def.display_name)
	if _targets.size() > 0:
		target_box.select(0)
	pool_spin.max_value = encounter.pool_remaining()
	pool_spin.value = encounter.pool_remaining()   # default to everything you have left this turn
