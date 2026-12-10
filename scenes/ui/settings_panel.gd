class_name SettingsPanel
extends VBoxContainer
## Flood strength, flash reduction, show dice.

@onready var _settings: Node = SettingsAccess.of(self)

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	add_child(ThemeUtil.label("Settings", 20, ThemeUtil.INK, true))
	add_child(ThemeUtil.label("Psychedelic effects strength", 14))
	var slider := HSlider.new()
	slider.name = "FloodStrength"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = _settings.flood_strength * 100.0
	slider.custom_minimum_size = Vector2(280, 32)
	slider.value_changed.connect(func(v): _settings.flood_strength = v / 100.0; _settings.save_settings())
	add_child(slider)
	var flashes := CheckBox.new()
	flashes.name = "ReduceFlashes"
	flashes.text = "Reduce flashing"
	flashes.button_pressed = _settings.reduce_flashes
	flashes.toggled.connect(func(on): _settings.reduce_flashes = on; _settings.save_settings())
	add_child(flashes)
	var dice := CheckBox.new()
	dice.name = "ShowDice"
	dice.text = "Show dice rolls"
	dice.button_pressed = _settings.show_dice
	dice.toggled.connect(func(on): _settings.show_dice = on; _settings.save_settings())
	add_child(dice)
	var retro := CheckBox.new()
	retro.name = "RetroScreen"
	retro.text = "90s screen filter"
	retro.button_pressed = _settings.retro_enabled
	retro.toggled.connect(func(on): _settings.retro_enabled = on; _settings.save_settings())
	add_child(retro)
	add_child(ThemeUtil.label("90s screen strength", 14))
	var rs := HSlider.new()
	rs.name = "RetroStrength"
	rs.min_value = 0
	rs.max_value = 100
	rs.step = 5
	rs.value = _settings.retro_strength * 100.0
	rs.custom_minimum_size = Vector2(280, 32)
	rs.value_changed.connect(func(v): _settings.retro_strength = v / 100.0; _settings.save_settings())
	add_child(rs)
