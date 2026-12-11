class_name PersonaCreator
extends Control
## The persona creator: a live 3D preview on the left, tabs of choices on the
## right. Every change goes through _edit(), which records undo history.

signal finished(look: PersonaLook)

const UNDO_LIMIT := 50
const TABS := [
	[&"style", "Style"], [&"gear", "Gear"], [&"colour", "Colour"],
	[&"trail", "Trail"], [&"sigil", "Sigil"], [&"motion", "Motion"],
]
const NICE := {
	&"none": "None", &"glyphs": "Data glyphs", &"ribbon": "Ribbon", &"particles": "Particles",
	&"deck": "Deck pack", &"studded": "Studded jacket", &"vest": "Plain vest",
}
const KIT_BLURB := {
	&"ghost": "Dark bodysuit with glowing circuit lines, a long data-coat and a visor.",
	&"punk": "Hard-edged body drawn in glowing outlines, a spiked crest and a studded jacket.",
}

var look: PersonaLook
var deck: DeckDef
var dice: Dice
var preview: OrbitPreview
var tabs: TabContainer

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _controls := {}       # key -> control, for syncing values back after undo etc.
var _syncing := false
## Slider and colour drags fire many changes; they share one undo step.
var _drag_key := ""
var _last_key := ""
var _preset_name: LineEdit
var _preset_list: OptionButton
var _status: Label
## Your avatar licence (-1: no career, show everything). Locked options still
## save; they just don't show in the DeepNet until you buy a better licence.
var licence := -1


func setup(p_look: PersonaLook, p_deck: DeckDef, p_dice: Dice) -> void:
	look = p_look.clamped()
	deck = p_deck
	dice = p_dice
	_undo.clear()
	_redo.clear()
	if is_node_ready():
		_refresh()


func _ready() -> void:
	theme = ThemeUtil.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if look == null:
		look = PersonaLook.default_look()
	if dice == null:
		dice = Dice.new()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	preview = OrbitPreview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 1.3
	row.add_child(preview)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	col.add_child(ThemeUtil.label("Your persona", 26, ThemeUtil.CYAN, true))
	col.add_child(ThemeUtil.label("How you look in the DeepNet. Drag the preview to turn it; scroll to zoom.", 13, ThemeUtil.DIM))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	for t in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = t[1]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 8)
		scroll.add_child(box)
		tabs.add_child(scroll)
		call("_tab_" + String(t[0]), box)
	col.add_child(_row([
		_button("Randomize all", "RandomizeAll", func(): randomize_look(&"all")),
		_button("Randomize tab", "RandomizeTab", func(): randomize_look(current_tab())),
		_button("Reset tab", "ResetTab", func(): reset_tab(current_tab())),
	]))
	col.add_child(_row([
		_button("Undo", "Undo", undo),
		_button("Redo", "Redo", redo),
		_button("Move test", "MoveTest", func(): preview.move_test()),
	]))
	_preset_name = LineEdit.new()
	_preset_name.placeholder_text = "Preset name"
	_preset_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_list = OptionButton.new()
	_preset_list.name = "Presets"
	_preset_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_row([_preset_name, _button("Save look", "SavePreset", _save_preset)]))
	col.add_child(_row([_preset_list, _button("Load", "LoadPreset", _load_preset)]))
	_status = ThemeUtil.label("", 13, ThemeUtil.GOLD)
	col.add_child(_status)
	if licence >= 0 and licence < PersonaLook.LICENCES.size() - 1:
		var l: Array = PersonaLook.LICENCES[licence]
		var note := ThemeUtil.label("Avatar licence: %s. In the DeepNet your glow is capped at %.1f, and only these show: trails %s; pulses %s. Better licences at the Harbour Exchange." % [
			l[0], l[1], ", ".join((l[2] as Array).map(func(x): return String(x))), ", ".join((l[3] as Array).map(func(x): return String(x)))], 12, ThemeUtil.DIM)
		note.name = "LicenceNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		col.add_child(note)
	var done := _button("Done", "Done", _done)
	done.custom_minimum_size = Vector2(0, 44)
	col.add_child(done)
	_refresh_presets()
	_refresh()


func current_tab() -> StringName:
	return TABS[tabs.current_tab][0]


# --- editing -----------------------------------------------------------------

func _edit(change: Callable) -> void:
	if _syncing:
		return
	var before := look.to_dict()
	var next := look.copy()
	change.call(next)
	next = next.clamped()
	var merge := _drag_key != "" and _drag_key == _last_key
	_last_key = _drag_key
	_drag_key = ""
	if next.to_dict() == before:
		return
	if not merge:
		_undo.append(before)
		if _undo.size() > UNDO_LIMIT:
			_undo.pop_front()
	_redo.clear()
	look = next
	_refresh()


## Ends a slider or colour drag, so the next change starts a new undo step.
func end_drag() -> void:
	_last_key = ""


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(look.to_dict())
	look = PersonaLook.from_dict(_undo.pop_back())
	_refresh()


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(look.to_dict())
	look = PersonaLook.from_dict(_redo.pop_back())
	_refresh()


func reset_tab(tab: StringName) -> void:
	var d := PersonaLook.default_look()
	_edit(func(l: PersonaLook): _copy_tab(d, l, tab))


func randomize_look(tab: StringName) -> void:
	_edit(func(l: PersonaLook): _randomize_into(l, tab))


func _copy_tab(src: PersonaLook, dst: PersonaLook, tab: StringName) -> void:
	match tab:
		&"style":
			dst.kit = src.kit
			dst.options = src.options.duplicate()
			dst.height = src.height
		&"gear":
			if src.kit == dst.kit:
				dst.options = src.options.duplicate()
			else:
				dst.options = PersonaLook.default_options(dst.kit)
			dst.show_gear = src.show_gear
		&"colour":
			dst.primary = src.primary
			dst.accent = src.accent
			dst.glow = src.glow
			dst.glow_strength = src.glow_strength
			dst.pulse = src.pulse
		&"trail": dst.trail = src.trail
		&"sigil": dst.sigil = src.sigil.duplicate(true)
		&"motion": dst.motion = src.motion


func _randomize_into(l: PersonaLook, tab: StringName) -> void:
	var all := tab == &"all"
	if all or tab == &"style":
		l.kit = _pick(PersonaLook.KITS)
		l.options = PersonaLook.default_options(l.kit)
		l.height = lerpf(PersonaLook.HEIGHT_MIN, PersonaLook.HEIGHT_MAX, _rand01())
	if all or tab == &"gear" or tab == &"style":
		for name in PersonaLook.KIT_OPTIONS[l.kit]:
			var spec: Dictionary = PersonaLook.KIT_OPTIONS[l.kit][name]
			match spec.type:
				"enum": l.options[name] = _pick(spec.values)
				"bool": l.options[name] = _rand01() < 0.6
				"float": l.options[name] = lerpf(spec.min, spec.max, _rand01())
	if all or tab == &"colour":
		var hue := _rand01()
		l.primary = Color.from_hsv(hue, lerpf(0.5, 1.0, _rand01()), 1.0)
		l.accent = Color.from_hsv(fposmod(hue + lerpf(0.25, 0.6, _rand01()), 1.0), 0.8, 1.0)
		l.glow = Color.from_hsv(fposmod(hue + lerpf(-0.1, 0.1, _rand01()), 1.0), 0.5, 1.0)
		l.glow_strength = lerpf(1.0, 3.5, _rand01())
		l.pulse = _pick(PersonaLook.PULSES)
	if all or tab == &"trail":
		l.trail = _pick(PersonaLook.TRAILS)
	if all or tab == &"sigil":
		for layer in l.sigil:
			layer["shape"] = _pick(PersonaLook.SIGIL_SHAPES)
			layer["rotation"] = float(_rand_int(24) * 15)
			layer["color"] = Color.from_hsv(_rand01(), 0.7, 1.0)
	if all or tab == &"motion":
		l.motion = _pick(PersonaLook.MOTIONS)


func _rand_int(n: int) -> int:
	var v := 0
	for i in 4:
		v = v * 6 + dice.d6() - 1
	return v % n


func _rand01() -> float:
	return float(_rand_int(1296)) / 1295.0


func _pick(options: Array):
	return options[_rand_int(options.size())]


# --- tabs --------------------------------------------------------------------

func _tab_style(box: VBoxContainer) -> void:
	box.add_child(ThemeUtil.label("Pick your style. Your choices on the other tabs carry over.", 13, ThemeUtil.DIM))
	for k in PersonaLook.KITS:
		var b := Button.new()
		b.name = "Kit" + String(k).capitalize()
		b.toggle_mode = true
		b.text = PersonaLook.KIT_NAMES[k]
		b.custom_minimum_size = Vector2(0, 52)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func():
			_edit(func(l: PersonaLook):
				if l.kit != k:
					l.kit = k
					l.options = PersonaLook.default_options(k))
			_refresh())   # re-clicking your kit keeps its button lit
		_controls["kit/" + k] = b
		box.add_child(b)
		var blurb := ThemeUtil.label(KIT_BLURB[k], 13, ThemeUtil.DIM)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(blurb)
	var h := _slider("Height", PersonaLook.HEIGHT_MIN, PersonaLook.HEIGHT_MAX, 0.01,
		func(v): _edit(func(l: PersonaLook): l.height = v))
	_controls["height"] = h
	box.add_child(_labelled("Height", h))


func _tab_gear(box: VBoxContainer) -> void:
	for k in PersonaLook.KITS:
		var kbox := VBoxContainer.new()
		kbox.name = "Gear" + String(k).capitalize()
		kbox.add_theme_constant_override("separation", 8)
		_controls["gearbox/" + k] = kbox
		box.add_child(kbox)
		kbox.add_child(ThemeUtil.label(PersonaLook.KIT_NAMES[k], 15, ThemeUtil.CYAN, true))
		for name in PersonaLook.KIT_OPTIONS[k]:
			var spec: Dictionary = PersonaLook.KIT_OPTIONS[k][name]
			var node_name := "Opt%s%s" % [String(k).capitalize(), String(name).capitalize().replace(" ", "")]
			var key := "opt/%s/%s" % [k, name]
			match spec.type:
				"enum":
					var values: Array = spec.values
					var labels: Array[String] = []
					for v in values:
						labels.append(NICE.get(v, String(v).capitalize()))
					var o := _option(node_name, labels, func(i): _edit(func(l: PersonaLook): l.options[name] = values[i]))
					_controls[key] = o
					kbox.add_child(_labelled(spec.label, o))
				"bool":
					var c := _check(node_name, spec.label, func(on): _edit(func(l: PersonaLook): l.options[name] = on))
					_controls[key] = c
					kbox.add_child(c)
				"float":
					var sl := _slider(node_name, spec.min, spec.max, 0.05, func(v): _edit(func(l: PersonaLook): l.options[name] = v))
					_controls[key] = sl
					kbox.add_child(_labelled(spec.label, sl))
	box.add_child(ThemeUtil.label("Your deck", 15, ThemeUtil.CYAN, true))
	var gear := _check("ShowGear", "Show gear on persona", func(on): _edit(func(l: PersonaLook): l.show_gear = on))
	_controls["show_gear"] = gear
	box.add_child(gear)
	box.add_child(ThemeUtil.label("Armour plating, a disguise shimmer and a flicker on a risky connection.", 12, ThemeUtil.DIM))


func _tab_colour(box: VBoxContainer) -> void:
	for c in [["Main", "primary"], ["Accent", "accent"], ["Glow", "glow"]]:
		var pick := ColorPickerButton.new()
		pick.name = "Colour" + c[0]
		pick.custom_minimum_size = Vector2(160, 34)
		pick.edit_alpha = false
		pick.color_changed.connect(func(col):
			_drag_key = pick.name
			_edit(func(l: PersonaLook): l.set(c[1], col)))
		pick.popup_closed.connect(end_drag)
		_controls["colour/" + c[1]] = pick
		box.add_child(_labelled(c[0], pick))
	var g := _slider("GlowStrength", 0.0, PersonaLook.GLOW_MAX, 0.05,
		func(v): _edit(func(l: PersonaLook): l.glow_strength = v))
	_controls["glow_strength"] = g
	box.add_child(_labelled("Glow strength", g))
	var pulse := _option("Pulse", _nice_all(PersonaLook.PULSES),
		func(i): _edit(func(l: PersonaLook): l.pulse = PersonaLook.PULSES[i]))
	_controls["pulse"] = pulse
	box.add_child(_labelled("Pulse", pulse))


func _tab_trail(box: VBoxContainer) -> void:
	var opt := _option("Trail", _nice_all(PersonaLook.TRAILS),
		func(i): _edit(func(l: PersonaLook): l.trail = PersonaLook.TRAILS[i]))
	_controls["trail"] = opt
	box.add_child(_labelled("Trail", opt))
	box.add_child(ThemeUtil.label("The trail uses your glow colour.", 12, ThemeUtil.DIM))


func _tab_sigil(box: VBoxContainer) -> void:
	box.add_child(ThemeUtil.label("Your mark: three layered shapes, worn on your chest.", 13, ThemeUtil.DIM))
	for i in 3:
		box.add_child(ThemeUtil.label("Layer %d" % (i + 1), 15, ThemeUtil.CYAN, true))
		var shape := _option("SigilShape%d" % i, _nice_all(PersonaLook.SIGIL_SHAPES),
			func(k): _edit(func(l: PersonaLook): l.sigil[i]["shape"] = PersonaLook.SIGIL_SHAPES[k]))
		_controls["sigil/%d/shape" % i] = shape
		box.add_child(_labelled("Shape", shape))
		var rot := _slider("SigilRotation%d" % i, 0.0, 345.0, 15.0,
			func(v): _edit(func(l: PersonaLook): l.sigil[i]["rotation"] = v))
		_controls["sigil/%d/rotation" % i] = rot
		box.add_child(_labelled("Turn", rot))
		var col := ColorPickerButton.new()
		col.name = "SigilColour%d" % i
		col.custom_minimum_size = Vector2(160, 34)
		col.edit_alpha = false
		col.color_changed.connect(func(c):
			_drag_key = col.name
			_edit(func(l: PersonaLook): l.sigil[i]["color"] = c))
		col.popup_closed.connect(end_drag)
		_controls["sigil/%d/color" % i] = col
		box.add_child(_labelled("Colour", col))


func _tab_motion(box: VBoxContainer) -> void:
	var opt := _option("Motion", _nice_all(PersonaLook.MOTIONS),
		func(i): _edit(func(l: PersonaLook): l.motion = PersonaLook.MOTIONS[i]))
	_controls["motion"] = opt
	box.add_child(_labelled("Style", opt))
	box.add_child(ThemeUtil.label("How you bob and bank as you fly. It never changes your speed.", 12, ThemeUtil.DIM))


# --- syncing -------------------------------------------------------------------

func _refresh() -> void:
	if preview == null:
		return
	preview.show_look(look, deck)
	_syncing = true
	for k in PersonaLook.KITS:
		(_controls["kit/" + k] as BaseButton).set_pressed_no_signal(look.kit == k)
		(_controls["gearbox/" + k] as Control).visible = look.kit == k
	for name in look.options:
		var key := "opt/%s/%s" % [look.kit, name]
		var spec: Dictionary = PersonaLook.KIT_OPTIONS[look.kit][name]
		match spec.type:
			"enum": _select(key, (spec.values as Array).find(look.options[name]))
			"bool": (_controls[key] as BaseButton).set_pressed_no_signal(look.options[name])
			"float": _set_range(key, look.options[name])
	_set_range("height", look.height)
	_set_range("glow_strength", look.glow_strength)
	for k in ["primary", "accent", "glow"]:
		(_controls["colour/" + k] as ColorPickerButton).color = look.get(k)
	_select("pulse", PersonaLook.PULSES.find(look.pulse))
	(_controls["show_gear"] as BaseButton).set_pressed_no_signal(look.show_gear)
	_select("trail", PersonaLook.TRAILS.find(look.trail))
	_select("motion", PersonaLook.MOTIONS.find(look.motion))
	for i in 3:
		_select("sigil/%d/shape" % i, PersonaLook.SIGIL_SHAPES.find(look.sigil[i]["shape"]))
		_set_range("sigil/%d/rotation" % i, look.sigil[i]["rotation"])
		(_controls["sigil/%d/color" % i] as ColorPickerButton).color = look.sigil[i]["color"]
	_syncing = false
	var undo_btn := find_child("Undo", true, false) as BaseButton
	if undo_btn:
		undo_btn.disabled = _undo.is_empty()
		(find_child("Redo", true, false) as BaseButton).disabled = _redo.is_empty()


func _select(key: String, idx: int) -> void:
	(_controls[key] as OptionButton).select(maxi(idx, 0))


func _set_range(key: String, v: float) -> void:
	(_controls[key] as Range).set_value_no_signal(v)


# --- presets and done --------------------------------------------------------------

func _refresh_presets() -> void:
	_preset_list.clear()
	for n in LookStore.list_presets():
		_preset_list.add_item(n)
	_preset_list.disabled = _preset_list.item_count == 0


func _save_preset() -> void:
	var name := _preset_name.text.strip_edges()
	if name.is_empty():
		_status.text = "Type a name for this look first."
	elif LookStore.save_preset(name, look):
		_status.text = "Saved \"%s\"." % name
		_refresh_presets()
	else:
		_status.text = "You can keep %d looks. Load one and save over it." % LookStore.MAX_PRESETS


func _load_preset() -> void:
	if _preset_list.item_count == 0:
		return
	var name := _preset_list.get_item_text(_preset_list.selected)
	var loaded := LookStore.load_preset(name)
	if loaded:
		_edit(func(l: PersonaLook): _copy_all(loaded, l))
		_preset_name.text = name
		_status.text = "Loaded \"%s\"." % name


func _copy_all(src: PersonaLook, dst: PersonaLook) -> void:
	for t in TABS:
		_copy_tab(src, dst, t[0])


func _done() -> void:
	LookStore.save_current(look)
	finished.emit(look)


static func _all_unlocked() -> bool:
	return true   # unlock rules arrive with the career loop


# --- small widget helpers -------------------------------------------------------------

func _nice_all(ids: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for id in ids:
		out.append(NICE.get(id, String(id).capitalize()))
	return out


func _option(node_name: String, labels: Array[String], on_select: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.name = node_name
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l in labels:
		o.add_item(l)
	o.item_selected.connect(on_select)
	return o


func _slider(node_name: String, lo: float, hi: float, step: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.name = node_name
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size = Vector2(200, 28)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v):
		_drag_key = node_name
		on_change.call(v))
	s.drag_ended.connect(func(_changed): end_drag())
	return s


func _check(node_name: String, text: String, on_toggle: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.name = node_name
	c.text = text
	c.toggled.connect(on_toggle)
	return c


func _button(text: String, node_name: String, on_press: Callable) -> Button:
	var b := ThemeUtil.button(text, on_press)
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _labelled(text: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := ThemeUtil.label(text, 14)
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	h.add_child(control)
	return h


func _row(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for c in children:
		h.add_child(c)
	return h
