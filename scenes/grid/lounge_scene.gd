class_name LoungeScene
extends RefCounted
## A chat lounge you walk into: a glowing floor, walls of scrolling chat, and
## the regulars standing around as avatars with handle tags. Walk up to one
## and press E to talk (the district's `talkers`; Grid wires them up).

static func build(d: District, n: Dictionary) -> void:
	var room := String(n.id)
	var col: Color = d.info.color
	var centre := d.to_local_pos(n.pos) + Vector3(0, 0, -17)
	var floor := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 13.0
	cm.bottom_radius = 13.0
	cm.height = 0.1
	floor.mesh = cm
	floor.material_override = CityKit.additive(col, 0.25, 0.0)
	floor.position = centre + Vector3(0, 0.05 + n.pos.y, 0)
	floor.name = "LoungeFloor"
	d.add_child(floor)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 12.8
	tm.outer_radius = 13.2
	tm.rings = 48
	ring.mesh = tm
	ring.material_override = CityKit.emissive(col, 3.0)
	ring.position = floor.position
	ring.scale.y = 0.1
	d.add_child(ring)
	# Walls of chat: the room's lines scrolling on glass.
	var chat: Dictionary = ChatPanel.content().get(room, {})
	var amb: Array = chat.get("ambient", [])
	for k in 3:
		var a := PI + (k - 1) * 0.9
		var wall := Label3D.new()
		var text: PackedStringArray = []
		for i in mini(amb.size(), 5):
			var l: Array = amb[(i + k * 2) % amb.size()]
			text.append("<%s> %s" % [l[0], l[1]])
		wall.text = "\n".join(text)
		wall.font_size = 40
		wall.pixel_size = 0.012
		wall.width = 900
		wall.autowrap_mode = TextServer.AUTOWRAP_WORD
		wall.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		wall.modulate = col.lightened(0.4) * 1.3
		wall.position = centre + Vector3(sin(a) * 12.0, 4.5 + n.pos.y, cos(a) * 12.0)
		wall.rotation.y = a
		wall.double_sided = true
		wall.name = "ChatWall%d" % k
		d.add_child(wall)
	CityKit.sign_label(d, String(chat.get("title", n.label)), centre + Vector3(0, 9.5 + n.pos.y, -13.5), col, 90)
	var web := OS.has_feature("web")
	var people := Lounges.people(room)
	var i := 0
	for handle in people:
		if web and i >= 2:
			break
		var w: Dictionary = people[handle]
		var at: Array = w.get("at", [0, 0])
		var pos := centre + Vector3(float(at[0]), n.pos.y, float(at[1]))
		var l := PersonaLook.default_look()
		l.kit = StringName(w.get("kit", "ghost"))
		l.primary = Color(String(w.get("primary", "#ffffff")))
		l.accent = Color(String(w.get("accent", "#ffffff")))
		var rig := RigBuilder.build(l.clamped(), null, web)
		rig.position = pos
		rig.rotation.y = atan2(centre.x - pos.x, centre.z - pos.z)
		rig.name = "Regular_" + String(handle).replace("?", "Q")
		rig.add_to_group(&"avatars")
		d.add_child(rig)
		var ap := RigBuilder.animation_player(rig)
		if ap:
			var clip: String = ["Idle", "Spell_Simple_Idle"][i % 2]
			if ap.has_animation(clip):
				ap.play(clip)
				ap.seek(i * 0.7, true)
		var tag := Label3D.new()
		tag.name = "Tag"
		tag.text = "%s\n[E] talk" % handle
		tag.font_size = 56
		tag.pixel_size = 0.006
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = l.primary.lightened(0.3)
		tag.outline_size = 8
		tag.position = Vector3(0, 2.3, 0)
		rig.add_child(tag)
		d.talkers.append(talk_area(d, pos, {"id": "talk:%s:%s" % [room, handle], "kind": &"talk", "room": room, "handle": String(handle), "label": String(handle)}))
		i += 1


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
