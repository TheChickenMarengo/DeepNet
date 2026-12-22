extends GutTest
## The light bodies crowds wear, and the one place that knows clip names.

const USED: Array[StringName] = [&"Walk_Loop", &"Walk_Formal_Loop", &"Jog_Fwd_Loop", &"Idle_Loop", &"Idle_Talking_Loop",
	&"Jump_Loop", &"Fixing_Kneeling", &"Push_Loop", &"Interact", &"Dance_Loop", &"Sitting_Idle_Loop", &"Sitting_Talking_Loop"]


func _rig(kit: StringName) -> Node3D:
	var r := RigBuilder.build_citizen(kit)
	add_child_autofree(r)
	return r


func test_bodies_are_light():
	for kit in PersonaLook.KITS:
		var r := _rig(kit)
		assert_lte(r.find_children("*", "MeshInstance3D", true, false).size(), 1, "%s: one piece" % kit)
		var skin: MeshInstance3D = r.find_children("*", "MeshInstance3D", true, false)[0]
		var points := 0
		for i in skin.mesh.get_surface_count():
			points += skin.mesh.surface_get_array_len(i)
		assert_lt(points, 900, "%s: %d points" % [kit, points])
		assert_null(r.find_child("Weapon", true, false), kit)
		assert_not_null(RigBuilder.animation_player(r), kit)


func test_dressing_recolours_without_adding_anything():
	var a := _rig(&"ghost")
	var b := _rig(&"ghost")
	RigBuilder.dress_citizen(a, Color.RED, Color.GREEN)
	RigBuilder.dress_citizen(b, Color.BLUE, Color.YELLOW)
	assert_eq(a.get_meta("suit").get_shader_parameter("color"), Color.RED, "two people, two colours")
	assert_eq(b.get_meta("suit").get_shader_parameter("color"), Color.BLUE)
	var nodes := a.find_children("*", "", true, false).size()
	RigBuilder.dress_citizen(a, Color.WHITE, Color.CYAN)
	assert_eq(a.get_meta("suit").get_shader_parameter("color"), Color.WHITE)
	assert_eq(a.get_meta("glow").albedo_color, Color.CYAN.lightened(0.25))
	assert_eq(a.find_children("*", "", true, false).size(), nodes)


func test_every_clip_the_city_uses_exists():
	var ap := RigBuilder.animation_player(_rig(&"punk"))
	for clip in USED:
		assert_ne(Clips.resolve(ap, clip), &"", clip)
	assert_eq(Clips.resolve(ap, &"Nope"), &"")


func test_play_does_not_restart_the_same_clip():
	var ap := RigBuilder.animation_player(_rig(&"punk"))
	Clips.play(ap, &"Walk_Loop", 0.0)
	ap.advance(0.3)
	var at := ap.current_animation_position
	Clips.play(ap, &"Walk_Loop")
	assert_eq(ap.current_animation_position, at)
	assert_eq(ap.get_animation(ap.current_animation).loop_mode, Animation.LOOP_LINEAR)
