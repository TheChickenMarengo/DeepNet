class_name ThemeUtil
extends RefCounted
## Shared look for all UI, styled like a 1990s cyberdeck: hard bevelled
## panels, amber and phosphor-green readouts, Chakra Petch for headings,
## Share Tech Mono for data, VT323 for terminal logs.

const INK := Color(0.85, 0.96, 1.0)
const DIM := Color(0.5, 0.85, 0.93)
const CYAN := Color(0.25, 0.95, 1.0)
const PINK := Color(1.0, 0.24, 0.55)
const GOLD := Color(1.0, 0.84, 0.42)
const PANEL := Color(0.03, 0.04, 0.1, 0.78)
const EMPTY_BOX := Color(0.14, 0.2, 0.31)
const AMBER := Color(1.0, 0.69, 0.18)
const PHOSPHOR := Color(0.36, 1.0, 0.56)
const MONO_FONT := "res://assets/fonts/share-tech-mono-latin-400-normal.woff2"
const TERMINAL_FONT := "res://assets/fonts/vt323-latin-400-normal.woff2"

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/chakra-petch-latin-400-normal.woff2")
	_theme.default_font = font
	_theme.default_font_size = 16
	var bold := load("res://assets/fonts/chakra-petch-latin-700-normal.woff2")
	_theme.set_font("bold_font", "RichTextLabel", bold)
	_theme.set_color("font_color", "Label", INK)
	_theme.set_color("font_color", "Button", INK)
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL
	panel.border_color = Color(AMBER, 0.55)
	panel.set_border_width_all(1)
	panel.border_width_top = 2
	panel.shadow_color = Color(0, 0, 0, 0.6)
	panel.shadow_offset = Vector2(4, 4)
	panel.set_content_margin_all(12)
	_theme.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.04, 0.1, 0.18)
	btn.border_color = CYAN
	btn.set_border_width_all(1)
	btn.border_width_bottom = 4          # a chunky bevel, like a deck key
	btn.border_width_right = 2
	btn.set_content_margin_all(10)
	var hover := btn.duplicate()
	hover.bg_color = Color(0.07, 0.2, 0.3)
	var focus := btn.duplicate()
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	var disabled := btn.duplicate()
	disabled.border_color = EMPTY_BOX
	_theme.set_stylebox("normal", "Button", btn)
	_theme.set_stylebox("hover", "Button", hover)
	_theme.set_stylebox("pressed", "Button", hover)
	_theme.set_stylebox("focus", "Button", focus)
	_theme.set_stylebox("disabled", "Button", disabled)
	_theme.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.6))
	return _theme


static func label(text: String, size := 16, color := INK, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", load("res://assets/fonts/chakra-petch-latin-700-normal.woff2"))
	return l


## Data readouts in the mono font.
static func mono(text: String, size := 14, color := AMBER) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", load(MONO_FONT))
	return l


## Green-phosphor terminal text (logs).
static func terminal(text: String, size := 20, color := PHOSPHOR) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", load(TERMINAL_FONT))
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(on_press)
	return b


## A row of boxes for a condition track.
static func boxes_row(count: int, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for i in count:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(16, 9)
		r.color = EMPTY_BOX
		r.set_meta("fill", color)
		row.add_child(r)
	return row


static func set_boxes(row: HBoxContainer, filled: int) -> void:
	for i in row.get_child_count():
		var r: ColorRect = row.get_child(i)
		r.color = r.get_meta("fill") if i < filled else EMPTY_BOX


## Anchor `c` to `preset` and put its top-left corner at `corner` from the
## anchor point; it grows right and down to its minimum size. (Setting
## `position` after anchoring adds the parent size and can push it off-screen.)
static func place(c: Control, preset: Control.LayoutPreset, corner: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END
	c.offset_left = corner.x
	c.offset_top = corner.y
	c.offset_right = corner.x
	c.offset_bottom = corner.y
