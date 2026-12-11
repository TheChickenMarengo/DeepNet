extends GutTest
## Distance blur: the depth map follows what the camera sees, and settings
## turn it off.


func test_depth_map_reads_near_and_far():
	var root := Node3D.new()
	add_child_autofree(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	# A wall 10 m away on the left half of the view; nothing on the right.
	CityKit.solid(root, Vector3(20, 40, 1), Vector3(-10, 0, -10), CityKit.dark())
	var fx := DistanceFX.new()
	add_child_autofree(fx)
	await wait_physics_frames(2)
	fx.sample(cam)
	var near := fx._img.get_pixel(fx.cols / 2 - 3, fx.rows / 2).r
	var far := fx._img.get_pixel(fx.cols - 2, fx.rows / 2).r
	assert_almost_eq(near, 10.0, 1.5, "the wall")
	assert_eq(far, DistanceFX.FAR, "open sky")


func test_settings_turn_it_off():
	var fx := DistanceFX.new()
	add_child_autofree(fx)
	fx.configure(false, 0.8)
	await wait_process_frames(1)
	assert_false(fx.rect.visible)
