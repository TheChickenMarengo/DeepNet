class_name StripDistrict
extends District
## The Neon Strip: entertainment. Towers of giant screens running live
## streams, the Arena's dome, Pulse Hall's stage, the Black Orchid's tower,
## Lucky 8's stacked karaoke rooms and the arcade, with crowds of cheap
## avatars between them.

const SCREENS := ["LIVE // ARENA: runner vs IC, place your bets", "VOLT//AGE // TONIGHT AT PULSE HALL", "MEGAPLAY // HIGH SCORE: ???",
	"BLACK ORCHID // MEMBERS ONLY", "LUCKY 8 // ROOMS BY THE HOUR", "SODA-9 // OFFICIAL DRINK OF THE ARENA", "SIGNAL NINE LIVE // 41,212 WATCHING",
	"DREAMS ON CREDIT // SLEEP WITH THE STARS"]


func _build() -> void:
	var mat := CityKit.tower_material()
	var radius: float = info.radius - 30.0
	var placed := 0
	var tries := 0
	var si := 0
	while placed < (30 if OS.has_feature("web") else 50) and tries < 400:
		tries += 1
		var p := Vector3((r() - 0.5) * 2.0 * radius, 0, (r() - 0.5) * 2.0 * radius)
		if p.length() > radius or not is_clear(p, 30.0, 60.0):
			continue
		placed += 1
		var sx := 14.0 + r() * 16.0
		var h := 20.0 + pow(r(), 1.4) * 90.0
		var variant := absi(hash(Vector2i(int(p.x), int(p.z)))) % 8
		if variant < 4:
			Decor.tower_variant(self, p, sx, h, variant, mat, Color.from_hsv(float(variant) / 4.0 + 0.1, 0.8, 1.0))
		else:
			CityKit.solid(self, Vector3(sx, h, sx), p + Vector3(0, h * 0.5, 0), mat)
			Graffiti.dress_wall(self, p + Vector3(0, 0, sx * 0.5), Vector3(0, 0, 1), sx, h, hash(Vector2i(int(p.x), int(p.z))), 0.3, 0.3)
		if r() < 0.6:
			# A giant screen on the street face.
			var col := Color.from_hsv(r(), 0.75, 1.0)
			CityKit.prop(self, Vector3(sx * 0.9, minf(h * 0.4, 14.0), 0.2), p + Vector3(0, h * 0.55, sx * 0.5 + 0.15), CityKit.emissive(col.darkened(0.6), 1.2))
			var l := add_sign(SCREENS[si % SCREENS.size()], p + Vector3(0, h * 0.55, sx * 0.5 + 0.4), col, false, 140)
			l.width = sx * 36.0
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			if si % 2 == 0:
				l.add_to_group(&"ad_follow")      # some screens turn to watch you
			si += 1
	_arena(to_local_pos(map.node(&"strip_arena").pos) + Vector3(0, 0, -30))
	# Searchlights crossing over the Strip, like a premiere every night.
	for k in 6:
		var a := TAU * k / 6.0
		var at := Vector3(cos(a) * 140.0, 0.5, sin(a) * 140.0)
		Decor.light_shaft(self, at, Vector3(-cos(a) * 0.3, 1.0, -sin(a) * 0.3), 260.0, 14.0, Color.from_hsv(0.1 + k * 0.15, 0.6, 1.0), 0.5, 0.2, k % 2 == 0)
	_tower(to_local_pos(map.node(&"strip_casino").pos) + Vector3(0, 0, -28), Color(0.75, 0.3, 1.0), "THE BLACK ORCHID")
	_karaoke(to_local_pos(map.node(&"strip_karaoke").pos) + Vector3(0, 0, -44))
	for nid in [&"strip_arrivals", &"strip_arena"]:
		loiterers(map.node(nid).pos, 4)
	for spec in Grid.HIGHWAY_SPECS:
		if spec.get("to", &"") == &"strip":
			var c := CityKit.curve_through(spec.points)
			cache_points.append(to_local_pos(c.sample_baked(c.get_baked_length() * 0.7)) + Vector3(0, 0.9, 0))


## The Arena: a dome of light over a pit where streamed fights replay.
func _arena(c: Vector3) -> void:
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 26.0
	sm.height = 26.0
	sm.is_hemisphere = true
	dome.mesh = sm
	dome.material_override = CityKit.additive(Color(1.0, 0.4, 0.3), 0.25, 0.0)
	dome.position = c
	add_child(dome)
	for k in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 26.0 - k * 7.0
		tm.outer_radius = 26.6 - k * 7.0
		tm.rings = 48
		ring.mesh = tm
		ring.material_override = CityKit.emissive(Color(1.0, 0.45, 0.3), 3.0)
		ring.position = c + Vector3(0, 0.2 + k * 7.5, 0)
		add_child(ring)
	Decor.light_shaft(self, c + Vector3(0, 26, 0), Vector3.UP, 220.0, 22.0, Color(1.0, 0.45, 0.3), 0.0, 0.2, false)
	var sign := add_sign("THE ARENA // LIVE", c + Vector3(0, 32, 0), Color(1.0, 0.5, 0.35), false, 300)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y


func _tower(c: Vector3, col: Color, name: String) -> void:
	CityKit.solid(self, Vector3(22, 120, 22), c + Vector3(0, 60, 0), CityKit.dark(Color(0.03, 0.02, 0.04), 0.8, 0.2))
	for s in [-1.0, 1.0]:
		CityKit.prop(self, Vector3(0.6, 118, 0.6), c + Vector3(11.0 * s, 60, 11.0), CityKit.emissive(col, 3.0))
	var l := add_sign(name, c + Vector3(0, 100, 11.4), col, true, 220)
	l.name = "OrchidSign"


## Lucky 8: stacked karaoke rooms, each a lit box with a silhouette inside.
func _karaoke(c: Vector3) -> void:
	for k in 9:
		var col := Color.from_hsv(0.08 * k, 0.7, 1.0)
		var p := c + Vector3((k % 3 - 1) * 9.0, 4.5 + (k / 3) * 8.0, 0)
		CityKit.solid(self, Vector3(8, 7, 8), p, CityKit.dark(Color(0.05, 0.04, 0.06)))
		CityKit.prop(self, Vector3(6.5, 5, 0.1), p + Vector3(0, 0, 4.05), CityKit.emissive(col, 1.4))
	var l := add_sign("LUCKY 8 // KARAOKE", c + Vector3(0, 30, 4.2), Color(1.0, 0.8, 0.3), false, 220)
	l.name = "Lucky8Sign"


func _decor_trees() -> int:
	return 18


func _decor_posts() -> int:
	return 16


func _decor_koi() -> int:
	return 12
