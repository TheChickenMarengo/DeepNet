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


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("fx", "flood_strength", flood_strength)
	cfg.set_value("fx", "reduce_flashes", reduce_flashes)
	cfg.set_value("ui", "show_dice", show_dice)
	cfg.set_value("fx", "retro_enabled", retro_enabled)
	cfg.set_value("fx", "retro_strength", retro_strength)
	cfg.save(PATH)
