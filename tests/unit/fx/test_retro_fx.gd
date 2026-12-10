extends GutTest

var fx: RetroFX

func before_each():
	fx = RetroFX.new()
	add_child_autofree(fx)

func _param(name: String):
	return (fx.rect.material as ShaderMaterial).get_shader_parameter(name)

func test_on_by_default_at_full_strength():
	fx.configure(true, 1.0, false, false)
	assert_true(fx.rect.visible)
	assert_almost_eq(_param("strength"), 1.0, 0.001)

func test_off_hides_it():
	fx.configure(false, 1.0, false, false)
	assert_false(fx.rect.visible)

func test_strength_is_clamped_and_passed_on():
	fx.configure(true, 1.7, false, false)
	assert_almost_eq(_param("strength"), 1.0, 0.001)
	fx.configure(true, 0.4, false, false)
	assert_almost_eq(_param("strength"), 0.4, 0.001)

func test_reduce_flashes_stops_grain_flicker():
	fx.configure(true, 1.0, true, false)
	assert_eq(_param("grain"), 0.0)

func test_web_uses_the_cheap_version():
	fx.configure(true, 1.0, false, true)
	assert_eq(_param("pixel_size"), 1.0)
	assert_eq(_param("aberration"), 0.0)

func test_freeze_desaturates():
	fx.configure(true, 1.0, false, false)
	fx.set_freeze(1.0)
	assert_almost_eq(_param("desaturate"), 1.0, 0.001)

func test_freeze_is_readable():
	fx.set_freeze(1.0)
	assert_eq(fx.freeze, 1.0)
