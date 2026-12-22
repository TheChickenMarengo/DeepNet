class_name InteriorRooms
extends RefCounted
## Builds the furnished rooms you walk into. Every room is a hall with a
## floor, walls and ceiling (solid), neon trim, wall screens and lights; then
## each kind of place gets its own furniture, people and things to use.

const DOOR_W := 4.0


static func build(s: InteriorScene, kind: StringName, nid: String) -> void:
	match kind:
		&"safehouse": _server(s)
		&"chat": _lounge(s, nid)
		&"bazaar": _bazaar(s, nid)
		&"market": _exchange(s)
		&"broker": _broker(s)
		&"arena": _arena(s)
		&"casino": _casino(s)
		&"arcade": _arcade(s)
		_: _shell(s, Vector3(20, 8, 20), s.colour, "")


# --- shell and helpers ---------------------------------------------------------

## The hall: floor, walls with a doorway in the front (+Z), ceiling, trim,
## the door out, lights and the room's own sky.
static func _shell(s: InteriorScene, size: Vector3, col: Color, title: String, floor_col := Color(0.04, 0.045, 0.07),
		wall_col := Color(0.05, 0.05, 0.08), ambient := 0.5) -> void:
	s.size = size
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.01, 0.02)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = col.lerp(Color(0.6, 0.55, 0.6), 0.5)
	e.ambient_light_energy = ambient
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.8
	e.glow_bloom = 0.1
	# Haze: the room's air holds a little of its colour.
	e.fog_enabled = true
	e.fog_light_color = col.darkened(0.88)
	e.fog_density = 0.011
	e.fog_sky_affect = 0.0
	env.environment = e
	s.add_child(env)
	var fl := CityKit.dark(floor_col.lerp(col, 0.06), 0.2, 0.35)
	var wall := CityKit.dark(wall_col.lerp(col, 0.12), 0.05, 0.8)
	CityKit.solid(s, Vector3(size.x, 1, size.z), Vector3(0, -0.5, 0), fl)
	CityKit.solid(s, Vector3(size.x, 1, size.z), Vector3(0, size.y + 0.5, 0), wall)
	CityKit.solid(s, Vector3(size.x, size.y, 1), Vector3(0, size.y * 0.5, -size.z * 0.5 - 0.5), wall)
	for sd in [-1.0, 1.0]:
		CityKit.solid(s, Vector3(1, size.y, size.z), Vector3(sd * (size.x * 0.5 + 0.5), size.y * 0.5, 0), wall)
		# The front wall, either side of the doorway.
		var seg := (size.x - DOOR_W) * 0.5
		CityKit.solid(s, Vector3(seg, size.y, 1), Vector3(sd * (DOOR_W * 0.5 + seg * 0.5), size.y * 0.5, size.z * 0.5 + 0.5), wall)
	CityKit.solid(s, Vector3(DOOR_W, size.y - 4.0, 1), Vector3(0, 4.0 + (size.y - 4.0) * 0.5, size.z * 0.5 + 0.5), wall)
	var trim := CityKit.emissive(col, 2.5)
	# Neon trim along the floor and ceiling edges, and a grid on the floor.
	for sd in [-1.0, 1.0]:
		CityKit.prop(s, Vector3(size.x, 0.08, 0.08), Vector3(0, 0.05, sd * (size.z * 0.5 - 0.05)), trim)
		CityKit.prop(s, Vector3(0.08, 0.08, size.z), Vector3(sd * (size.x * 0.5 - 0.05), 0.05, 0), trim)
		CityKit.prop(s, Vector3(size.x, 0.12, 0.12), Vector3(0, size.y - 0.1, sd * (size.z * 0.5 - 0.1)), trim)
		CityKit.prop(s, Vector3(0.12, 0.12, size.z), Vector3(sd * (size.x * 0.5 - 0.1), size.y - 0.1, 0), trim)
	var faint := CityKit.emissive(col.darkened(0.5), 0.8)
	for k in range(-int(size.x / 6.0), int(size.x / 6.0) + 1):
		CityKit.prop(s, Vector3(0.04, 0.01, size.z), Vector3(k * 6.0, 0.01, 0), faint)
	for k in range(-int(size.z / 6.0), int(size.z / 6.0) + 1):
		CityKit.prop(s, Vector3(size.x, 0.01, 0.04), Vector3(0, 0.01, k * 6.0), faint)
	# The doorway: a frame of light and the way out.
	var door := CityKit.emissive(Color(0.4, 1.0, 0.9), 3.0)
	for sd in [-1.0, 1.0]:
		CityKit.prop(s, Vector3(0.3, 4.0, 0.3), Vector3(sd * DOOR_W * 0.5, 2.0, size.z * 0.5), door)
	CityKit.prop(s, Vector3(DOOR_W, 0.3, 0.3), Vector3(0, 4.0, size.z * 0.5), door)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(DOOR_W, 4.0)
	veil.mesh = q
	veil.material_override = CityKit.additive(Color(0.4, 1.0, 0.9), 0.4, 0.0)
	veil.position = Vector3(0, 2.0, size.z * 0.5 + 0.4)
	s.add_child(veil)
	CityKit.solid(s, Vector3(DOOR_W, 4, 0.4), Vector3(0, 2, size.z * 0.5 + 1.2), wall)   # nothing beyond
	s.add_use(Vector3(0, 1, size.z * 0.5 - 1.0), {"kind": "exit", "label": "Leave"}, 1.6)
	if title != "":
		var t := CityKit.sign_label(s, title, Vector3(0, size.y - 1.2, -size.z * 0.5 + 0.1), col, 120)
		t.pixel_size = 0.012
		t.name = "RoomTitle"
	# Ceiling lights: a lamp, a shaft of light down through the haze, and a
	# pool of light on the floor beneath.
	var lamp_col := col.lerp(Color.WHITE, 0.5)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var at := Vector3(x * size.x * 0.25, size.y - 0.1, z * size.z * 0.25)
			var l := OmniLight3D.new()
			l.light_color = lamp_col
			l.light_energy = 1.2
			l.omni_range = maxf(size.x, size.z) * 0.6
			l.position = at + Vector3(0, -1.4, 0)
			s.add_child(l)
			CityKit.prop(s, Vector3(1.2, 0.12, 1.2), at, CityKit.emissive(lamp_col, 3.0))
			Decor.light_shaft(s, at, Vector3.DOWN, size.y - 0.2, 2.2, lamp_col, 0.0, 0.16, false)
			var pool := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 2.4
			cm.bottom_radius = 2.4
			cm.height = 0.02
			pool.mesh = cm
			pool.material_override = CityKit.additive(lamp_col, 0.22, 0.0)
			pool.position = Vector3(at.x, 0.03, at.z)
			s.add_child(pool)
	# Dust drifting in the air, catching the light.
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = 60 if OS.has_feature("web") else 160
	dust.lifetime = 10.0
	dust.preprocess = 10.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(size.x * 0.45, size.y * 0.45, size.z * 0.45)
	dust.position = Vector3(0, size.y * 0.5, 0)
	dust.direction = Vector3(0.3, 1, 0.1)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.05
	dust.initial_velocity_max = 0.25
	dust.gravity = Vector3.ZERO
	var dq := QuadMesh.new()
	dq.size = Vector2(0.05, 0.05)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.55)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dq.material = dm
	dust.mesh = dq
	s.add_child(dust)


## A wall screen with text on it (scrolling chat, prices, a view out).
static func _screen(s: Node3D, pos: Vector3, rot_y: float, w: float, h: float, col: Color, text: String, font := 38) -> void:
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.1)
	back.mesh = bm
	back.material_override = CityKit.emissive(col.darkened(0.75), 1.0)
	back.position = pos
	back.rotation.y = rot_y
	s.add_child(back)
	var l := Label3D.new()
	l.text = text
	l.font_size = font
	l.pixel_size = 0.01
	l.width = w * 92.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.modulate = col.lightened(0.3) * 1.3
	l.position = pos + Vector3(sin(rot_y), 0, cos(rot_y)) * 0.08
	l.rotation.y = rot_y
	l.shaded = false
	s.add_child(l)
	# Big screens throw their colour onto the room.
	if w >= 3.0:
		var glow := OmniLight3D.new()
		glow.light_color = col
		glow.light_energy = 0.7
		glow.omni_range = w * 0.9
		glow.position = pos + Vector3(sin(rot_y), 0, cos(rot_y)) * 1.2
		s.add_child(glow)


static func _sofa(s: Node3D, pos: Vector3, rot_y: float, col: Color, w := 3.2) -> void:
	var cloth := CityKit.dark(col.darkened(0.6), 0.1, 0.8)
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	s.add_child(root)
	CityKit.solid(root, Vector3(w, 0.5, 1.0), Vector3(0, 0.25, 0), cloth)
	CityKit.solid(root, Vector3(w, 0.9, 0.3), Vector3(0, 0.6, -0.5), cloth)
	CityKit.prop(root, Vector3(w, 0.05, 0.05), Vector3(0, 0.08, 0.52), CityKit.emissive(col, 2.0))


static func _table(s: Node3D, pos: Vector3, col: Color, r := 0.7) -> void:
	var t := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.08
	t.mesh = cm
	t.material_override = CityKit.emissive(col, 1.5, 0.8)
	t.position = pos + Vector3(0, 0.75, 0)
	s.add_child(t)
	CityKit.solid(s, Vector3(0.15, 0.75, 0.15), pos + Vector3(0, 0.37, 0), CityKit.dark())


## A person standing (or sitting) here you can talk to.
static func _person(s: InteriorScene, pos: Vector3, face: Vector3, look: PersonaLook, info: Dictionary, clip := "Idle") -> void:
	var web := OS.has_feature("web")
	var rig := RigBuilder.build(look.clamped(), null, web)
	rig.position = pos
	rig.rotation.y = atan2(face.x - pos.x, face.z - pos.z)
	rig.name = "Person_" + String(info.get("label", "x")).replace("?", "Q").replace("/", "_")
	rig.add_to_group(&"avatars")
	s.add_child(rig)
	var ap := RigBuilder.animation_player(rig)
	if ap and ap.has_animation(clip):
		ap.play(clip)
		ap.seek(float(absi(hash(info.get("label", ""))) % 20) / 10.0, true)
	s.add_use(pos + Vector3(0, 1, 0), info, 2.0)


static func _look(primary: String, accent: String, kit := "ghost") -> PersonaLook:
	var l := PersonaLook.default_look()
	l.kit = StringName(kit)
	l.primary = Color(primary)
	l.accent = Color(accent)
	return l


static func _plant(s: Node3D, pos: Vector3, col: Color) -> void:
	CityKit.solid(s, Vector3(0.7, 0.6, 0.7), pos + Vector3(0, 0.3, 0), CityKit.dark(Color(0.08, 0.08, 0.1)))
	Decor.holo_tree(s, pos + Vector3(0, 0.6, 0), col, 1.6, absi(hash(pos)) % 997 + 1)


# --- the rooms -----------------------------------------------------------------

## Your server: a private room that grows with your server tier, in your
## colour theme. Terminal (save, heal, deck, training), the intel wall, the
## decorating console, storage racks, the trophy wall, HOMEBOT, and whatever
## you've bought (Home).
static func _server(s: InteriorScene) -> void:
	var c := s.career
	var col := Home.theme_colour(c)
	var size := Home.size(c)
	_shell(s, size, col, "YOUR SERVER // home://%s" % (c.name.to_lower() if c else "you"), Color(0.05, 0.04, 0.04), Color(0.06, 0.05, 0.05), 0.6)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	# Terminal desk with three screens.
	CityKit.solid(s, Vector3(5, 0.9, 1.4), Vector3(-hx + 5, 0.45, -hz + 2.5), CityKit.dark(Color(0.08, 0.07, 0.07)))
	for k in 3:
		_screen(s, Vector3(-hx + 3.4 + k * 1.6, 1.9, -hz + 2.0), 0.0, 1.4, 0.9, col, ["SAVE // HEAL", "DECK // TRAIN", "HEIST BOARD"][k], 20)
	s.add_use(Vector3(-hx + 5, 1, -hz + 3.6), {"kind": "panel", "panel": "safehouse", "label": "Terminal"})
	# The intel wall.
	_screen(s, Vector3(hx - 5, 3.2, -hz + 0.1), 0.0, 7.0, 3.6, Color(0.4, 1.0, 0.6), "INTEL // people · companies · secrets\n%d on file" % (Intel.dossier(c).size() if c else 0), 44)
	s.add_use(Vector3(hx - 5, 1, -hz + 1.8), {"kind": "panel", "panel": "intel", "label": "Intel wall"})
	# The decorating console: upgrades, furniture, themes, pets.
	CityKit.solid(s, Vector3(1.4, 1.1, 1.0), Vector3(hx - 1.5, 0.55, hz - 5.0), CityKit.dark(Color(0.07, 0.07, 0.08)))
	_screen(s, Vector3(hx - 1.5, 1.6, hz - 5.0 - 0.52), 0.0, 1.2, 0.7, Color(1.0, 0.85, 0.4), "DECORATE", 22)
	s.add_use(Vector3(hx - 2.6, 1, hz - 5.0), {"kind": "panel", "panel": "home", "label": "Decorate"})
	# Storage racks along the left wall, lit by how full they are.
	var full := float(Trade.used_space(c)) / Trade.space(c) if c else 0.0
	var racks := 0
	for k in 4 + Home.tier(c) * 2:
		if -hz + 5.5 + k * 2.6 <= hz - 4.0:
			racks += 1          # as many as fit along the wall
	for k in racks:
		var z := -hz + 5.5 + k * 2.6
		CityKit.solid(s, Vector3(1.2, 4.0, 2.2), Vector3(-hx + 1.0, 2.0, z), CityKit.dark(Color(0.05, 0.05, 0.06)))
		for j in 6:
			var lit := (k * 6 + j) < int(full * racks * 6.0)
			CityKit.prop(s, Vector3(0.05, 0.25, 1.6), Vector3(-hx + 1.63, 0.6 + j * 0.6, z), CityKit.emissive(Color(0.3, 1.0, 0.5) if lit else Color(0.2, 0.3, 0.3), 2.0 if lit else 0.5))
	# A view of the Tangle (or the High Stack, if you've paid for it).
	if not Home.owns(c, "stack_window"):
		_screen(s, Vector3(hx - 0.1, 3.0, 0), -PI * 0.5, 8.0, 3.5, Color(1.0, 0.4, 0.75), "▙▟▙▟▟▙▟▙▙▟▟▙▟▙▟▙\n▟▙▟▙▙▟▙▟▟▙▙▟▙▟▙▟\nTHE TANGLE // live view", 60)
	# The trophy wall: relics, badges, sigils.
	var tro := Home.trophies(c) if c else []
	_screen(s, Vector3(-hx + 0.1, 5.0 if size.y > 7.5 else 4.6, 2.0), PI * 0.5, 7.0, 2.0, Color(1.0, 0.84, 0.42),
		"TROPHIES\n" + ("\n".join(tro.slice(0, 6)) if not tro.is_empty() else "nothing yet. go and win something."), 26)
	NetTouches.assistant(s, Vector3(0, 0, -hz + 2.5), "HOMEBOT", "your server's assistant")
	s.add_use(Vector3(0, 1, -hz + 2.5), {"kind": "talk", "room": "assistant", "handle": "HOMEBOT", "label": "HOMEBOT"})
	_plant(s, Vector3(hx - 1.6, 0, hz - 1.6), col.lightened(0.3))
	if c:
		for item in c.flags.get("home_items", []):
			_home_item(s, String(item), col, size)


## One bought item, placed by its fractions of the room.
static func _home_item(s: InteriorScene, item: String, col: Color, size: Vector3) -> void:
	var at: Array = Home.ITEMS[item].at
	var p := Vector3(float(at[0]) * size.x, 0, float(at[1]) * size.z)
	match item:
		"neon_sofa":
			_sofa(s, p + Vector3(0, 0, 1.6), PI, col)
			_sofa(s, p + Vector3(0, 0, -1.6), 0.0, col)
			_table(s, p, col, 0.7)
		"koi_tank":
			var tank := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.4
			cm.bottom_radius = 1.4
			cm.height = 3.6
			tank.mesh = cm
			tank.material_override = CityKit.additive(Color(0.3, 0.7, 1.0), 0.25, 0.0)
			tank.position = p + Vector3(0, 1.8, 0)
			s.add_child(tank)
			for k in 3:
				var koi := Decor.koi(s, p + Vector3(0, 1.2 + k * 0.8, 0), Decor.TREE_COLOURS[k], k * 3 + 1)
				koi.set_meta("radius", 0.8)
				koi.scale = Vector3.ONE * 0.4
				koi.position = p + Vector3(0.8, 1.2 + k * 0.8, 0)
		"tree_grove":
			for k in 3:
				Decor.holo_tree(s, p + Vector3((k - 1) * 1.4, 0, (k % 2) * 1.0), Decor.TREE_COLOURS[k + 1], 2.4 + k * 0.4, k + 40)
		"news_wall":
			_screen(s, p + Vector3(0, 4.2, 0.12), 0.0, 7.0, 2.6, col, "YOUR FEED\n" + "\n".join((s.career.news() if s.career else []).slice(0, 3)), 30)
		"name_sign":
			var l := CityKit.sign_label(s, (s.career.name if s.career else "RUNNER").to_upper(), p + Vector3(0, 5.2, -0.15), col, 200)
			l.pixel_size = 0.014
			l.rotation.y = PI
		"arcade_cab":
			CityKit.solid(s, Vector3(1.4, 2.3, 1.1), p + Vector3(0, 1.15, 0), CityKit.dark(Color(0.05, 0.05, 0.08)))
			_screen(s, p + Vector3(0.57, 1.6, 0), PI * 0.5, 1.0, 0.8, Color(0.4, 1.0, 1.0), "ICEBREAKER", 18)
			s.add_use(p + Vector3(1.6, 1, 0), {"kind": "panel", "panel": "arcade", "label": "Your cabinet"})
		"floor_glow":
			var faint := CityKit.emissive(col, 1.6)
			for k in 7:
				CityKit.prop(s, Vector3(5.0 - k * 0.5, 0.02, 0.06), p + Vector3(0, 0.02, -1.5 + k * 0.5), faint)
				CityKit.prop(s, Vector3(0.06, 0.02, 3.0 - k * 0.3), p + Vector3(-2.0 + k * 0.6, 0.02, 0), faint)
		"orb_lamps":
			for k in 5:
				var a := TAU * k / 5.0
				var orb := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.25
				sm.height = 0.5
				orb.mesh = sm
				orb.material_override = CityKit.emissive(col.lightened(0.3), 4.0)
				orb.position = Vector3(cos(a) * size.x * 0.3, size.y - 1.6, sin(a) * size.z * 0.3)
				s.add_child(orb)
				var light := OmniLight3D.new()
				light.light_color = col
				light.light_energy = 0.6
				light.omni_range = 6.0
				light.position = orb.position
				s.add_child(light)
		"stack_window":
			_screen(s, p + Vector3(-0.1, 3.4, 0), -PI * 0.5, 9.0, 4.0, Color(1.0, 0.8, 0.4), "          ▄▄▄\n         ▟███▙\n        ▟█████▙\n          ▀▀▀\nTHE HIGH STACK // gold over the void", 48)


## A chat lounge: booths and sofas, walls of scrolling chat, a moderator's
## desk; the regulars around the room. Pulse Hall gets a stage and a crowd,
## Lucky 8 karaoke booths, the Ghost Channel a broken dark room.
static func _lounge(s: InteriorScene, nid: String) -> void:
	var chat: Dictionary = ChatPanel.content().get(nid, {})
	var col := s.colour
	var ghost := nid == "dead_chat"
	var concert := nid == "strip_concert"
	var karaoke := nid == "strip_karaoke"
	var size := Vector3(34, 10, 30) if concert else Vector3(28, 8, 26)
	_shell(s, size, col, String(chat.get("title", s.node.label)), Color(0.03, 0.03, 0.05), Color(0.04, 0.04, 0.06), 0.25 if ghost else 0.5)
	var amb: Array = chat.get("ambient", [])
	for k in 2:
		var lines: PackedStringArray = []
		for i in mini(amb.size(), 6):
			var l: Array = amb[(i + k * 3) % amb.size()]
			lines.append("<%s> %s" % [l[0], l[1]])
		_screen(s, Vector3((k * 2 - 1) * (size.x * 0.5 - 0.15), 3.6, -2.0), (1 - k * 2) * PI * 0.5, 12.0, 4.5, col, "\n".join(lines), 30)
	s.add_use(Vector3(-size.x * 0.5 + 1.6, 1, -2.0), {"kind": "panel", "panel": "chat", "label": "Room chat"})
	if concert:
		# The stage: a lit platform, light beams, the band, a crowd facing it.
		CityKit.solid(s, Vector3(16, 1.0, 6), Vector3(0, 0.5, -size.z * 0.5 + 3.5), CityKit.dark(Color(0.06, 0.05, 0.08)))
		CityKit.prop(s, Vector3(16, 0.08, 0.1), Vector3(0, 1.02, -size.z * 0.5 + 6.5), CityKit.emissive(col, 3.0))
		for k in 5:
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.15
			cm.bottom_radius = 1.8
			cm.height = size.y - 1.0
			beam.mesh = cm
			beam.material_override = CityKit.additive(Color.from_hsv(0.12 * k, 0.7, 1.0), 0.15)
			beam.position = Vector3(-6.0 + k * 3.0, (size.y - 1.0) * 0.5 + 0.5, -size.z * 0.5 + 4.0)
			beam.rotation.z = (k - 2) * 0.12
			s.add_child(beam)
		# The dance floor: packed at the front, loose at the back.
		var floor_spots: Array[Dictionary] = []
		var jitter := Dice.new(77)
		for p in [Vector2(-1.2, -6.6), Vector2(2.4, -6.8), Vector2(-4.4, -6.4), Vector2(0.7, -4.9), Vector2(5.6, -6.2), Vector2(-3.0, -4.7),
				Vector2(3.6, -4.6), Vector2(-6.2, -4.4), Vector2(1.6, -3.0), Vector2(-1.6, -2.8), Vector2(5.2, -2.2), Vector2(-4.6, -1.2),
				Vector2(2.8, 0.8), Vector2(-1.4, 1.6)]:
			var at := Vector3(p.x + (CityKit.rand(jitter) - 0.5) * 0.6, 0, p.y + (CityKit.rand(jitter) - 0.5) * 0.5)
			floor_spots.append({"pos": at, "face": Vector3(at.x * 0.6, 0, -size.z * 0.5), "act": &"dance"})
		IndoorCrowd.add(s, floor_spots, 77)
	elif karaoke:
		# Private karaoke booths along the back, each with a lit screen.
		for k in 4:
			var x := -9.0 + k * 6.0
			CityKit.solid(s, Vector3(0.3, 3.5, 4.5), Vector3(x - 2.6, 1.75, -size.z * 0.5 + 2.4), CityKit.dark(Color(0.07, 0.05, 0.08)))
			_screen(s, Vector3(x, 2.4, -size.z * 0.5 + 0.2), 0.0, 4.0, 2.0, Color.from_hsv(0.1 * k, 0.6, 1.0), "♪ ROOM %d ♪\nnow singing: %s" % [k + 1, ["somebody", "Mama Rust (!)", "nobody, mercifully", "DJ KILOWATT"][k]], 26)
			_sofa(s, Vector3(x, 0, -size.z * 0.5 + 3.8), PI, Color.from_hsv(0.1 * k, 0.6, 1.0), 3.0)
	elif ghost:
		# Broken floor tiles hanging in the dark and old glyphs drifting.
		for k in 18:
			var d := Dice.new(k + 3)
			var p := Vector3((CityKit.rand(d) - 0.5) * size.x, 1.5 + CityKit.rand(d) * 5.0, (CityKit.rand(d) - 0.5) * size.z)
			CityKit.prop(s, Vector3(1.2, 0.1, 1.2), p, CityKit.emissive(col.darkened(0.4), 1.2), Vector3(CityKit.rand(d), CityKit.rand(d), 0))
	else:
		# The moderator's desk (no drinks: it's the DeepNet) and booths.
		CityKit.solid(s, Vector3(8, 1.1, 1.2), Vector3(0, 0.55, -size.z * 0.5 + 4.0), CityKit.dark(Color(0.06, 0.06, 0.08)))
		CityKit.prop(s, Vector3(8, 0.06, 1.25), Vector3(0, 1.12, -size.z * 0.5 + 4.0), CityKit.emissive(col, 2.5))
		_screen(s, Vector3(0, 4.2, -size.z * 0.5 + 0.2), 0.0, 10.0, 2.4, col, "HOUSE RULES: no tracers · no bots · no corp scrapers", 40)
		for k in 3:
			_sofa(s, Vector3(size.x * 0.5 - 2.0, 0, -6.0 + k * 5.0), -PI * 0.5, col)
			_table(s, Vector3(size.x * 0.5 - 3.6, 0, -6.0 + k * 5.0), col, 0.5)
		_sofa(s, Vector3(-6, 0, 6), 0.0, col)
		_sofa(s, Vector3(-6, 0, 9), PI, col)
		_table(s, Vector3(-6, 0, 7.5), col)
	if ghost:
		IndoorCrowd.add(s, [{"pos": Vector3(-4, 0, 0), "face": Vector3(-4, 0, -9), "act": &"watch"},
			{"pos": Vector3(5.5, 0, -9), "face": Vector3(0, 0, 0), "act": &"watch"}], 23)
	elif not concert:
		# A pair on a sofa and three people deep in conversation.
		var guests := IndoorCrowd.seats(Vector3(-3, 0, -size.z * 0.5 + 3.8), PI, [-0.6, 0.6], &"sit_talk") if karaoke \
			else IndoorCrowd.seats(Vector3(size.x * 0.5 - 2.0, 0, -1.0), -PI * 0.5, [-0.7, 0.7], &"sit_talk")
		guests.append_array(IndoorCrowd.ring(Vector3(-3.5, 0, -2.5), 1.0, [80, 200, 320], &"talk"))
		IndoorCrowd.add(s, guests, absi(hash(nid)) % 997 + 1)
	_plant(s, Vector3(size.x * 0.5 - 1.5, 0, size.z * 0.5 - 2.0), col.lightened(0.2))
	_plant(s, Vector3(-size.x * 0.5 + 1.5, 0, size.z * 0.5 - 2.0), col.lightened(0.2))
	# The regulars, spread around the room.
	var people := Lounges.people(nid)
	var spots := [Vector3(0, 0, -size.z * 0.5 + 5.6), Vector3(size.x * 0.5 - 3.5, 0, -3.5), Vector3(-6, 0, 4.5),
		Vector3(6, 0, 6), Vector3(-size.x * 0.5 + 4.0, 0, -8.0), Vector3(3, 0, -2.0)]
	if concert:
		spots = [Vector3(0, 1.0, -size.z * 0.5 + 3.5), Vector3(-9, 0, 4), Vector3(10, 0, 2)]
	var i := 0
	for handle in people:
		if OS.has_feature("web") and i >= 3:
			break
		if SaintStory.gone(s.career, nid, String(handle)):
			continue      # left because of the story (burned, or the Ghost Channel went quiet)
		var w: Dictionary = people[handle]
		var at: Vector3 = spots[i % spots.size()]
		_person(s, at, Vector3(0, 0, 4), _look(String(w.get("primary", "#ffffff")), String(w.get("accent", "#ffffff")), String(w.get("kit", "ghost"))),
			{"kind": "talk", "room": nid, "handle": String(handle), "label": String(handle)}, ["Idle", "Spell_Simple_Idle"][i % 2])
		i += 1


## The Bazaar or Pawn // Data: rows of stalls with awnings, each with a clerk.
static func _bazaar(s: InteriorScene, nid: String) -> void:
	var m := Trade.market(nid)
	var pawn := nid == "sprawl_pawn"
	var col := Color(1.0, 0.85, 0.4) if not pawn else Color(1.0, 0.45, 0.3)
	_shell(s, Vector3(32, 9, 28), col, String(m.get("name", "MARKET")).to_upper(), Color(0.05, 0.045, 0.03), Color(0.05, 0.04, 0.04), 0.55)
	var kinds := ["SOFTWARE", "SKINS", "FAB FILES", "MEDIA", "DATA", "GREY GOODS" if pawn else "LICENCES"]
	for k in 6:
		var x := -10.0 + (k % 3) * 10.0
		var z := -7.0 + (k / 3) * 9.0
		var c := Color.from_hsv(0.08 + k * 0.13, 0.65, 1.0)
		CityKit.solid(s, Vector3(5.0, 1.0, 1.6), Vector3(x, 0.5, z), CityKit.dark(Color(0.07, 0.06, 0.05)))
		CityKit.prop(s, Vector3(5.4, 0.15, 2.6), Vector3(x, 3.4, z - 0.4), CityKit.emissive(c, 2.0))
		for sd in [-1.0, 1.0]:
			CityKit.prop(s, Vector3(0.12, 3.4, 0.12), Vector3(x + sd * 2.6, 1.7, z - 1.4), CityKit.dark())
		var sign := CityKit.sign_label(s, kinds[k], Vector3(x, 3.9, z + 0.9), c, 110)
		sign.pixel_size = 0.012
		# Goods floating over the counter.
		for g in 3:
			var cube := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.4, 0.4, 0.4)
			cube.mesh = bm
			cube.material_override = CityKit.emissive(c.lightened(0.2), 2.0)
			cube.position = Vector3(x - 1.5 + g * 1.5, 1.5, z)
			cube.rotation = Vector3(0.5, g, 0.3)
			s.add_child(cube)
		s.add_use(Vector3(x, 1, z + 1.6), {"kind": "panel", "panel": "bazaar", "node": nid, "label": kinds[k].capitalize() + " stall"})
	var clerks: Array = m.get("clerks", [])
	for k in clerks.size():
		var cl: Array = clerks[k]
		var pos := Vector3(-13.0 + k * 26.0, 0, -11.0)
		if Lounges.assistant(cl[0]).is_empty():
			_person(s, pos, Vector3.ZERO, _look("#ffb070", "#ffe0a0", "punk"), {"kind": "panel", "panel": "bazaar", "node": nid, "label": cl[0]})
		else:
			NetTouches.assistant(s, pos, cl[0], cl[1])
			s.add_use(pos + Vector3(0, 1, 0), {"kind": "talk", "room": "assistant", "handle": cl[0], "label": cl[0]})
	# Shoppers drift from stall to stall, crossing between the rows.
	var looks: Array = []
	for k in 6:
		var at := Vector3(-10.0 + (k % 3) * 10.0, 0, -7.0 + (k / 3) * 9.0)
		for sd in [-1.0, 1.0]:
			looks.append({"pos": at + Vector3(sd * 1.8, 0, 2.9), "face": at})
	var shoppers: Array[Dictionary] = []
	for k in [7, 0, 9, 4, 11, 2, 6, 5]:
		shoppers.append({"pos": looks[k].pos, "face": looks[k].face, "act": &"browse", "stops": looks, "gaps": [-5.0, 5.0]})
	IndoorCrowd.add(s, shoppers, 31)


## The Harbour Exchange: a trading floor of tickers, the program counter.
static func _exchange(s: InteriorScene) -> void:
	var col := Color(0.3, 1.0, 0.9)
	_shell(s, Vector3(30, 11, 26), col, "HARBOUR EXCHANGE", Color(0.03, 0.05, 0.05), Color(0.04, 0.05, 0.06), 0.5)
	for k in 3:
		_screen(s, Vector3(-10 + k * 10, 6.5, -12.9), 0.0, 9.0, 3.5, col, ["PROGRAMS ▲ SPIKE +3% ▲ BLINK +1%\nDECK CORES ▼ 2%", "FENCE RATES\nGRADE 1 ▲ · GRADE 2 ▲ · GRADE 3 ▼", "MOTHER OF PEARL // 0.000002s per trade\nPEARL HOLDINGS ???"][k], 34)
	CityKit.solid(s, Vector3(12, 1.1, 1.4), Vector3(0, 0.55, -6), CityKit.dark(Color(0.05, 0.07, 0.07)))
	CityKit.prop(s, Vector3(12, 0.06, 1.45), Vector3(0, 1.12, -6), CityKit.emissive(col, 2.5))
	s.add_use(Vector3(0, 1, -4.6), {"kind": "panel", "panel": "market", "label": "Exchange counter"})
	NetTouches.assistant(s, Vector3(-4, 0, -7.5), "TALLY", "licensed exchange clerk")
	s.add_use(Vector3(-4, 1, -7.5), {"kind": "talk", "room": "assistant", "handle": "TALLY", "label": "TALLY"})
	# Trading desks with traders hunched over them.
	for k in 4:
		var p := Vector3(-9 + k * 6, 0, 4)
		CityKit.solid(s, Vector3(3.5, 0.9, 1.5), p + Vector3(0, 0.45, 0), CityKit.dark(Color(0.06, 0.06, 0.07)))
		_screen(s, p + Vector3(0, 1.5, -0.5), 0.0, 2.6, 0.9, col, "▲▼▲▲▼ %d.%02d" % [100 + k * 37, k * 13 % 100], 24)
	var traders: Array[Dictionary] = [{"pos": Vector3(-5.5, 0, -1.2), "face": Vector3(-7, 0, -12), "act": &"watch"},
		{"pos": Vector3(6.0, 0, -0.8), "face": Vector3(8, 0, -12), "act": &"watch"},
		{"pos": Vector3(-7.0, 0, -0.4), "face": Vector3(-8, 0, -12), "act": &"watch"}]
	traders.append_array(IndoorCrowd.ring(Vector3(6.0, 0, 7.5), 1.0, [30, 150, 270], &"talk"))
	IndoorCrowd.add(s, traders, 55)


## The Broker's office: dim, a desk, files glowing in the dark.
static func _broker(s: InteriorScene) -> void:
	var col := Color(0.85, 0.6, 1.0)
	_shell(s, Vector3(16, 6, 16), col, "", Color(0.03, 0.02, 0.04), Color(0.03, 0.02, 0.04), 0.18)
	CityKit.solid(s, Vector3(4, 0.9, 1.6), Vector3(0, 0.45, -4.5), CityKit.dark(Color(0.06, 0.04, 0.03), 0.2, 0.5))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 2.0
	lamp.omni_range = 5.0
	lamp.position = Vector3(0, 2.0, -4.5)
	s.add_child(lamp)
	_person(s, Vector3(0, 0, -6.0), Vector3(0, 0, 4), _look("#2a2030", "#c0a0ff"), {"kind": "panel", "panel": "broker", "label": "The Broker"})
	for k in 14:
		var d := Dice.new(k + 11)
		var p := Vector3((CityKit.rand(d) - 0.5) * 12.0, 1.0 + CityKit.rand(d) * 3.5, -7.5 + CityKit.rand(d) * 3.0)
		CityKit.prop(s, Vector3(0.5, 0.65, 0.02), p, CityKit.emissive(col, 1.5, 0.7), Vector3(0, CityKit.rand(d) - 0.5, 0))


## The Arena: stands round a pit where a fight replays as a hologram.
static func _arena(s: InteriorScene) -> void:
	var col := Color(1.0, 0.45, 0.3)
	_shell(s, Vector3(36, 14, 34), col, "THE ARENA // LIVE", Color(0.05, 0.03, 0.03), Color(0.05, 0.03, 0.03), 0.4)
	var pit := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 7.0
	cm.bottom_radius = 7.0
	cm.height = 0.1
	pit.mesh = cm
	pit.material_override = CityKit.additive(col, 0.35, 0.0)
	pit.position = Vector3(0, 0.06, -3)
	s.add_child(pit)
	# Tiered stands on three sides.
	for tier in 3:
		var y := 0.5 + tier * 1.0
		var r := 10.0 + tier * 2.5
		CityKit.solid(s, Vector3(r * 2.0, 1.0, 1.6), Vector3(0, y, -3 - r), CityKit.dark(Color(0.06, 0.05, 0.05)))
		for sd in [-1.0, 1.0]:
			CityKit.solid(s, Vector3(1.6, 1.0, r * 1.6), Vector3(sd * r, y, -3), CityKit.dark(Color(0.06, 0.05, 0.05)))
	# The crowd in the stands, on their feet, facing the pit.
	var pit_at := Vector3(0, 0, -3)
	var fans: Array[Dictionary] = []
	for p in [Vector3(-2.2, 1, -13), Vector3(2.6, 1, -13), Vector3(-10, 1, -5), Vector3(10, 1, -4.2), Vector3(0.4, 2, -15.5), Vector3(-6.4, 1, -13),
			Vector3(6.8, 1, -13), Vector3(-10, 1, -1.8), Vector3(10, 1, -7.4), Vector3(-4.2, 2, -15.5), Vector3(4.8, 2, -15.5), Vector3(-12.5, 2, -3.4),
			Vector3(12.5, 2, -5.6)]:
		fans.append({"pos": p, "face": Vector3(pit_at.x, p.y, pit_at.z), "act": &"watch"})
	var crowd := IndoorCrowd.add(s, fans, 91)
	# The fight: a runner hologram and an IC trading blows.
	ArenaFight.add(s, pit_at, _look("#4cf2ff", "#ffffff", "punk")).crowd = crowd
	_screen(s, Vector3(0, 9.0, -16.9), 0.0, 16.0, 4.0, col, "LIVE // NEXT FIGHT · ODDS EVEN · BETS AT THE WINDOW", 48)
	CityKit.solid(s, Vector3(4, 1.2, 1.2), Vector3(12, 0.6, 9), CityKit.dark())
	_screen(s, Vector3(12, 2.4, 8.4), 0.0, 4.0, 1.4, col, "BETTING WINDOW", 40)
	s.add_use(Vector3(12, 1, 10.4), {"kind": "panel", "panel": "arena", "label": "Betting window"})


## The Black Orchid: dark velvet, a chandelier of light, gaming tables, the
## high rollers' corner.
static func _casino(s: InteriorScene) -> void:
	var col := Color(0.75, 0.3, 1.0)
	_shell(s, Vector3(30, 10, 28), col, "THE BLACK ORCHID", Color(0.04, 0.02, 0.05), Color(0.06, 0.02, 0.06), 0.35)
	var ch := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.0
	tm.outer_radius = 3.4
	ch.mesh = tm
	ch.material_override = CityKit.emissive(Color(1.0, 0.85, 0.6), 3.0)
	ch.position = Vector3(0, 8.0, -2)
	s.add_child(ch)
	for k in 4:
		var p := Vector3(-8 + (k % 2) * 16, 0, -6 + (k / 2) * 9)
		var t := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.8
		cm.bottom_radius = 1.6
		cm.height = 0.9
		t.mesh = cm
		t.material_override = CityKit.dark(Color(0.05, 0.25, 0.12), 0.1, 0.8)
		t.position = p + Vector3(0, 0.45, 0)
		s.add_child(t)
		CityKit.prop(s, Vector3(3.8, 0.05, 0.05), p + Vector3(0, 0.92, 0), CityKit.emissive(col, 2.0))
		s.add_use(p + Vector3(0, 1, 2.4), {"kind": "panel", "panel": "casino", "label": "Overflow table %d" % (k + 1)})
	# Players round two of the tables, and three high rollers talking business.
	var players := IndoorCrowd.ring(Vector3(8, 0, 3), 2.3, [-50, -130, 5, 175], &"play")
	players.append_array(IndoorCrowd.ring(Vector3(-8, 0, -6), 2.3, [-60, -120, 0, 180], &"play"))
	players.append_array(IndoorCrowd.seats(Vector3(10, 0, -12.5), 0.0, [-1.2, 0.0, 1.2], &"sit_talk"))
	IndoorCrowd.add(s, players, 13)
	# The high rollers' corner, behind a curtain of light.
	var curtain := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(8, 6)
	curtain.mesh = q
	curtain.material_override = CityKit.additive(col, 0.3, 0.0)
	curtain.position = Vector3(10, 3, -10)
	s.add_child(curtain)
	_sofa(s, Vector3(10, 0, -12.5), 0.0, Color(1.0, 0.8, 0.4), 4.0)
	s.add_use(Vector3(10, 1, -8.6), {"kind": "panel", "panel": "casino", "label": "High rollers' corner"})
	_person(s, Vector3(0, 0, 9), Vector3(0, 0, 14), _look("#ff8ad8", "#ffffff", "punk"), {"kind": "panel", "panel": "casino", "label": "Hostess"})


## An arcade: rows of glowing cabinets, a neon floor.
static func _arcade(s: InteriorScene) -> void:
	var col := Color(0.4, 1.0, 1.0)
	_shell(s, Vector3(26, 8, 24), col, String(s.node.label).to_upper(), Color(0.02, 0.03, 0.06), Color(0.03, 0.03, 0.07), 0.3)
	for row in 2:
		for k in 5:
			var p := Vector3(-8 + k * 4, 0, -6 + row * 8)
			var c := Color.from_hsv(0.12 * k + row * 0.4, 0.7, 1.0)
			CityKit.solid(s, Vector3(1.6, 2.4, 1.2), p + Vector3(0, 1.2, 0), CityKit.dark(Color(0.05, 0.05, 0.08)))
			_screen(s, p + Vector3(0, 1.7, 0.62), 0.0, 1.2, 0.9, c, ["ICEBREAKER", "SPIKE!", "GRID RUN", "DATA SNAKE", "GHOSTS"][k], 20)
			CityKit.prop(s, Vector3(1.62, 0.06, 1.22), p + Vector3(0, 2.4, 0), CityKit.emissive(c, 2.5))
			if k == 0:
				s.add_use(p + Vector3(0, 1, 1.6), {"kind": "panel", "panel": "arcade", "label": "ICEBREAKER cabinet %d" % (row + 1)})
	var players: Array[Dictionary] = []
	for at in [Vector2(2, 1), Vector2(4, 1), Vector2(1, 0), Vector2(3, 0), Vector2(1, 1), Vector2(4, 0)]:
		var p := Vector3(-8 + at.x * 4, 0, -6 + at.y * 8)
		players.append({"pos": p + Vector3(0, 0, 1.3), "face": p, "act": &"play"})
	IndoorCrowd.add(s, players, 41)
