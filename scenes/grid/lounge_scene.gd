class_name LoungeScene
extends RefCounted
## Talk zones for people and assistants out in the city. (Lounges themselves
## are building interiors now: see InteriorRooms.)

## An interaction zone around someone you can talk to.
static func talk_area(parent: Node3D, pos: Vector3, info: Dictionary) -> Area3D:
	var area := Area3D.new()
	area.name = "Talk_" + String(info.handle).replace("?", "Q")
	area.position = pos
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 2.2
	cs.shape = sh
	area.add_child(cs)
	area.set_meta("talk", info)
	parent.add_child(area)
	return area
