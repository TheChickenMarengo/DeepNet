extends Node
## Autoload "Settings": player options, saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

var flood_strength := 1.0:
	set(v):
		flood_strength = clampf(v, 0.0, 1.0)
		changed.emit()
var reduce_flashes := false:
	set(v):
		reduce_flashes = v
		changed.emit()
var show_dice := false:
	set(v):
		show_dice = v
		changed.emit()
## The "90s screen" filter (on by default).
var retro_enabled := true:
	set(v):
		retro_enabled = v
		changed.emit()
var retro_strength := 1.0:
	set(v):
		retro_strength = clampf(v, 0.0, 1.0)
		changed.emit()

## Distance blur and colour bleed over the DeepNet (on by default).
var blur_enabled := true:
	set(v):
		blur_enabled = v
		changed.emit()
var blur_strength := 0.8:
	set(v):
		blur_strength = clampf(v, 0.0, 1.0)
		changed.emit()

## People on the streets: 0 low, 1 normal, 2 high.
var crowd_density := 1:
	set(v):
		crowd_density = clampi(v, 0, 2)
		changed.emit()

## Fight animations: 1 normal, 2 double speed, 0 skip (results only).
var battle_speed := 1:
	set(v):
		battle_speed = clampi(v, 0, 2)
		changed.emit()
var sfx_volume := 0.8:
	set(v):
		sfx_volume = clampf(v, 0.0, 1.0)
		changed.emit()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	flood_strength = cfg.get_value("fx", "flood_strength", 1.0)
	reduce_flashes = cfg.get_value("fx", "reduce_flashes", false)
	show_dice = cfg.get_value("ui", "show_dice", false)
	retro_enabled = cfg.get_value("fx", "retro_enabled", true)
	retro_strength = cfg.get_value("fx", "retro_strength", 1.0)
	blur_enabled = cfg.get_value("fx", "blur_enabled", true)
	blur_strength = cfg.get_value("fx", "blur_strength", 0.8)
	crowd_density = cfg.get_value("fx", "crowd_density", 1)
	battle_speed = cfg.get_value("fx", "battle_speed", 1)
	sfx_volume = cfg.get_value("audio", "sfx_volume", 0.8)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("fx", "flood_strength", flood_strength)
	cfg.set_value("fx", "reduce_flashes", reduce_flashes)
	cfg.set_value("ui", "show_dice", show_dice)
	cfg.set_value("fx", "retro_enabled", retro_enabled)
	cfg.set_value("fx", "retro_strength", retro_strength)
	cfg.set_value("fx", "blur_enabled", blur_enabled)
	cfg.set_value("fx", "blur_strength", blur_strength)
	cfg.set_value("fx", "crowd_density", crowd_density)
	cfg.set_value("fx", "battle_speed", battle_speed)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.save(PATH)
