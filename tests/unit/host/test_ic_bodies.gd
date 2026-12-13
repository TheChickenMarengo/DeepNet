extends GutTest
## Every IC design builds, moves on its own, and keeps a sane part count.

const THEMES := [&"cathedral", &"clinic", &"junkyard", &"default"]
const IDS := {&"watcher": "res://data/ic_watcher.tres", &"shredder": "res://data/ic_shredder.tres", &"neuroburn": "res://data/ic_neuroburn.tres"}


func test_every_design_builds_and_moves():
	for th in THEMES:
		for id in IDS:
			var av := ICAvatar.new()
			add_child_autofree(av)
			av.setup(ICInstance.new(load(IDS[id]), 5, &"entry"), Vector3.ZERO, th)
			var name := "%s %s" % [th, id]
			assert_not_null(av.look.find_child("Body", false, false), name)
			var moving: int = av._spins.size() + av._waves.size()
			assert_gte(moving, 3, "%s has moving parts" % name)
			var meshes := av.find_children("*", "MeshInstance3D", true, false).size()
			assert_between(meshes, 15, 260, "%s part count" % name)


func test_eyes_turn_toward_you():
	var av := ICAvatar.new()
	add_child_autofree(av)
	av.setup(ICInstance.new(load(IDS[&"watcher"]), 5, &"entry"), Vector3.ZERO, &"default")
	assert_false(av._eyes.is_empty())
	av.look_target = Vector3(6, 1, 0)
	for i in 30:
		av._animate(0.1)
	var e: Node3D = av._eyes[0]
	var facing := e.global_basis.z.normalized()
	var to := (av.look_target - e.global_position).normalized()
	assert_gt(facing.dot(to), 0.8, "the eye looks at you")
