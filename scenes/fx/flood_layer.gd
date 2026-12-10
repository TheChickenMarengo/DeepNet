class_name FloodLayer
extends CanvasLayer
## Puts the flood shader over the screen and drives it from a RunState.

@onready var _settings: Node = SettingsAccess.of(self)

var run: RunState
var controller := FloodController.new()
var rect: ColorRect
var _mat: ShaderMaterial
var _last_damage := 0


func _ready() -> void:
	layer = 5
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/flood_post.gdshader")
	_mat.set_shader_parameter("tint_only", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	rect.material = _mat
	add_child(rect)
	_apply_settings()
	_settings.changed.connect(_apply_settings)


func setup(p_run: RunState) -> void:
	run = p_run
	_last_damage = run.persona.filled + run.body.filled


func _apply_settings() -> void:
	controller.strength = _settings.flood_strength
	controller.reduce_flashes = _settings.reduce_flashes
	if _mat:
		_mat.set_shader_parameter("hue_speed", 0.0625 if _settings.reduce_flashes else 0.25)


func _process(delta: float) -> void:
	if run == null:
		return
	var dmg := run.persona.filled + run.body.filled
	if dmg > _last_damage:
		controller.pulse_on_damage(dmg - _last_damage)
	_last_damage = dmg
	var top := maxf(float(run.tally.shutdown_at()), 1.0)
	var v := controller.update(delta, run.tally.value / top, run.encounter != null)
	_mat.set_shader_parameter("intensity", v)
	rect.visible = v > 0.001
