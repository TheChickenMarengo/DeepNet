class_name SettingsPanel
extends VBoxContainer
## Player options: effects, screen look, crowds, fights and sound.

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
	var blur := CheckBox.new()
	blur.name = "DistanceBlur"
	blur.text = "Distance blur and colour bleed"
	blur.button_pressed = _settings.blur_enabled
	blur.toggled.connect(func(on): _settings.blur_enabled = on; _settings.save_settings())
	add_child(blur)
	add_child(ThemeUtil.label("Distance blur strength", 14))
	var bls := HSlider.new()
	bls.name = "BlurStrength"
	bls.min_value = 0
	bls.max_value = 100
	bls.step = 5
	bls.value = _settings.blur_strength * 100.0
	bls.custom_minimum_size = Vector2(280, 32)
	bls.value_changed.connect(func(v): _settings.blur_strength = v / 100.0; _settings.save_settings())
	add_child(bls)
	add_child(ThemeUtil.label("Crowds in the city", 14))
	var cd := OptionButton.new()
	cd.name = "CrowdDensity"
	cd.add_item("Low (faster)", 0)
	cd.add_item("Normal", 1)
	cd.add_item("High", 2)
	cd.select(cd.get_item_index(_settings.crowd_density))
	cd.item_selected.connect(func(i): _settings.crowd_density = cd.get_item_id(i); _settings.save_settings())
	add_child(cd)
	add_child(ThemeUtil.label("Fight animations", 14))
	var bs := OptionButton.new()
	bs.name = "BattleSpeed"
	bs.add_item("Skip (results only)", 0)
	bs.add_item("Normal", 1)
	bs.add_item("Fast (2x)", 2)
	bs.select(bs.get_item_index(_settings.battle_speed))
	bs.item_selected.connect(func(i): _settings.battle_speed = bs.get_item_id(i); _settings.save_settings())
	add_child(bs)
	add_child(ThemeUtil.label("Sound effects volume", 14))
	var vol := HSlider.new()
	vol.name = "SfxVolume"
	vol.min_value = 0
	vol.max_value = 100
	vol.step = 5
	vol.value = _settings.sfx_volume * 100.0
	vol.custom_minimum_size = Vector2(280, 32)
	vol.value_changed.connect(func(v): _settings.sfx_volume = v / 100.0; _settings.save_settings())
	add_child(vol)
