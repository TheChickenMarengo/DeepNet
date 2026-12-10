class_name RetroFX
extends CanvasLayer
## The "90s screen": low resolution, dither, scanlines, colour fringe, grain
## and a slight CRT curve over everything, UI included. Settings turn it off
## or down; the web build gets a cheap version. Also desaturates the world
## during the encounter freeze.

const SHADER := preload("res://shaders/retro_screen.gdshader")

var rect: ColorRect
var freeze := 0.0
var impact := 0.0
var _enabled := true
var _strength := 1.0
var _mat: ShaderMaterial


func _init() -> void:
	layer = 50
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	rect.material = _mat
	add_child(rect)


func configure(enabled: bool, strength: float, reduce_flashes: bool, web: bool) -> void:
	_enabled = enabled
	_strength = clampf(strength, 0.0, 1.0)
	_apply()
	_mat.set_shader_parameter("grain", 0.0 if reduce_flashes else 0.05)
	_mat.set_shader_parameter("pixel_size", 1.0 if web else 2.0)
	_mat.set_shader_parameter("aberration", 0.0 if web else 1.2)
	_mat.set_shader_parameter("curve", 0.03 if web else 0.06)


## 0 = full colour, 1 = the drained look of a frozen encounter.
func set_freeze(amount: float) -> void:
	freeze = clampf(amount, 0.0, 1.0)
	_mat.set_shader_parameter("desaturate", freeze)
	_apply()


# With the filter off, the screen still drains during a freeze (strength 0
# makes the shader a plain pass-through apart from the colour drain).
func _apply() -> void:
	rect.visible = _enabled or freeze > 0.0 or impact > 0.0
	_mat.set_shader_parameter("strength", _strength if _enabled else 0.0)


## An impact frame: the picture inverts for `seconds` of real time (a heavy
## hit). Toned down when "reduce flashing" is on.
func flash_impact(seconds := 0.05, strength := 1.0) -> void:
	impact = clampf(strength, 0.0, 1.0)
	_mat.set_shader_parameter("impact", impact)
	_apply()
	add_child(BattleFX.real_timer(seconds, _end_impact))


func _end_impact() -> void:
	impact = 0.0
	_mat.set_shader_parameter("impact", 0.0)
	_apply()


## Reads the Settings autoload (when there is one) and keeps following it.
func follow_settings() -> void:
	var s := get_node_or_null("/root/Settings")
	if s == null:
		configure(true, 1.0, false, OS.has_feature("web"))
		return
	var apply := func(): configure(s.retro_enabled, s.retro_strength, s.reduce_flashes, OS.has_feature("web"))
	apply.call()
	s.changed.connect(apply)
