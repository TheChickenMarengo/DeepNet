class_name DeckerCreator
extends Control
## New career: your name, point-buy over attributes and skills (rules sheet
## §10), a starting deck and hardcore mode. "Next" goes on to the persona
## look. The recommended build is the milestone 1 decker.

signal finished(career: Career)
signal cancelled

const NAMES := {&"reaction": "Reaction", &"intelligence": "Intelligence", &"willpower": "Willpower",
	&"computer": "Computer", &"electronics": "Electronics", &"data_brokerage": "Data Brokerage"}
const HELP := {&"reaction": "acting first in fights", &"intelligence": "your bonus dice (Hacking Pool)",
	&"willpower": "resisting lethal IC and dumpshock", &"computer": "the dice for every DeepNet test",
	&"electronics": "10% off repairs and deck upgrades per point", &"data_brokerage": "better prices from the fence, better leads"}

var decker := DeckerDef.new()
var deck_kind: StringName = &"balanced"
var spins := {}
var name_edit: LineEdit
var points_label: Label
var errors_label: Label
var next_button: Button
var hardcore: CheckButton
var deck_buttons := {}
var _syncing := false


func _ready() -> void:
	theme = ThemeUtil.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.02, 0.045, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(760, 0)
	center.add_child(box)
	box.add_child(ThemeUtil.label("New decker", 40, ThemeUtil.CYAN, true))
	box.add_child(ThemeUtil.label("Who are you in the DeepNet? Spend your points, pick a deck, then choose your look.", 15, ThemeUtil.DIM))
	var row := HBoxContainer.new()
	row.add_child(ThemeUtil.label("Name", 16))
	name_edit = LineEdit.new()
	name_edit.name = "Name"
	name_edit.placeholder_text = "Your handle"
	name_edit.max_length = 24
	name_edit.custom_minimum_size = Vector2(320, 40)
	row.add_child(name_edit)
	box.add_child(row)
	points_label = ThemeUtil.label("", 15, ThemeUtil.GOLD)
	points_label.name = "Points"
	box.add_child(points_label)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	cols.add_child(_stat_column("Attributes", CareerRules.ATTRIBUTES, 1))
	cols.add_child(_stat_column("Skills", CareerRules.SKILLS, 0))
	var rec := ThemeUtil.button("Recommended build", recommended)
	rec.name = "Recommended"
	box.add_child(rec)
	box.add_child(ThemeUtil.label("Starting deck (all Core 6, with Probe, Spoof, Breach, Siphon, Spike and Overclock)", 15, ThemeUtil.INK, true))
	var decks := HBoxContainer.new()
	decks.add_theme_constant_override("separation", 12)
	var group := ButtonGroup.new()
	for k in CareerRules.DECKS:
		var spec: Dictionary = CareerRules.DECKS[k]
		var b := Button.new()
		b.name = "Deck" + String(k).capitalize()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(240, 96)
		b.text = "%s\nArmor %d · Evasion %d\nMask %d · Sensors %d\n%s" % [spec.label, spec.armor, spec.evasion, spec.mask, spec.sensors, spec.blurb]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.pressed.connect(func(): deck_kind = k)
		decks.add_child(b)
		deck_buttons[k] = b
	box.add_child(decks)
	deck_buttons[deck_kind].button_pressed = true
	hardcore = CheckButton.new()
	hardcore.name = "Hardcore"
	hardcore.text = "Hardcore: one save, saved after every run; flatline and the career is over"
	if SaveGame.first_free() < 0:
		hardcore.disabled = true
		hardcore.text += " (all save slots are full: free one first)"
	box.add_child(hardcore)
	errors_label = ThemeUtil.label("", 14, Color(1.0, 0.45, 0.4))
	box.add_child(errors_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	next_button = ThemeUtil.button("Next: your look", _on_next)
	next_button.name = "Next"
	buttons.add_child(next_button)
	var back := ThemeUtil.button("Back", func(): cancelled.emit())
	back.name = "Back"
	buttons.add_child(back)
	box.add_child(buttons)
	recommended()
	name_edit.grab_focus()


func _stat_column(title: String, keys: Array, low: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(ThemeUtil.label(title, 18, ThemeUtil.INK, true))
	for k in keys:
		var r := HBoxContainer.new()
		var l := ThemeUtil.label(NAMES[k], 15)
		l.custom_minimum_size = Vector2(150, 0)
		r.add_child(l)
		var s := SpinBox.new()
		s.name = "Stat_" + String(k)
		s.min_value = low
		s.max_value = CareerRules.CREATION_MAX
		s.value_changed.connect(func(v): _set_stat(k, int(v)))
		r.add_child(s)
		var h := ThemeUtil.label(HELP[k], 12, ThemeUtil.DIM)
		h.custom_minimum_size = Vector2(170, 0)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD
		r.add_child(h)
		col.add_child(r)
		spins[k] = s
	return col


func _set_stat(k: StringName, v: int) -> void:
	if _syncing:
		return
	decker.set(k, v)
	_refresh()


func recommended() -> void:
	decker = CareerRules.recommended_decker()
	_syncing = true
	for k in spins:
		spins[k].value = decker.get(k)
	_syncing = false
	_refresh()


func _refresh() -> void:
	var left := CareerRules.points_left(decker)
	points_label.text = "Attribute points left: %d   ·   Skill points left: %d" % [left.x, left.y]
	var errs := CareerRules.validate_creation(decker)
	errors_label.text = "\n".join(errs)
	next_button.disabled = not errs.is_empty()


func make_career() -> Career:
	var c := Career.create(name_edit.text, decker, deck_kind)
	c.hardcore = hardcore.button_pressed
	return c


func _on_next() -> void:
	if CareerRules.validate_creation(decker).is_empty():
		finished.emit(make_career())
