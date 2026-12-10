class_name DiceLog
extends PanelContainer
## Scrolling roll log, shown when _settings.show_dice is on.

@onready var _settings: Node = SettingsAccess.of(self)

const MAX_LINES := 60

var text: RichTextLabel
var _lines: PackedStringArray = []


func _ready() -> void:
	theme = ThemeUtil.theme()
	ThemeUtil.place(self, Control.PRESET_CENTER_LEFT, Vector2(16, -140))
	custom_minimum_size = Vector2(420, 280)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = RichTextLabel.new()
	text.scroll_following = true
	text.add_theme_font_override("normal_font", load(ThemeUtil.TERMINAL_FONT))
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_color_override("default_color", ThemeUtil.PHOSPHOR)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text)
	_apply_setting()
	_settings.changed.connect(_apply_setting)


func add_line(line: String) -> void:
	_lines.append(line)
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	text.text = "\n".join(_lines)


func _apply_setting() -> void:
	visible = _settings.show_dice
