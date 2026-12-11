class_name SprawlDistrict
extends District
## The Tangle (id "sprawl", renamed by the owner): low, dense, cluttered blocks with narrow alleys. Ramps climb to
## the rooftops; short rails and cables link roofs, so you can cross the
## district without touching the street. Neon everywhere.

const SIGNS := ["BOARD ROW", "KOBA//BOARD 24H", "PAWN // DATA", "LUCKY 8", "FREE HOSTING", "ONLINE", "KARAOKE",
	"CHEAP RAM", "DOCS NO QUESTIONS", "UPTIME 99%", "FAN SITES", "MIRRORS", "404"]
const CELL := 26.0


func _build() -> void:
	var wall := ShaderMaterial.new()
	wall.shader = preload("res://shaders/sprawl_walls.gdshader")
	wall.set_shader_parameter("accent", info.color)
	var roof := CityKit.dark(Color(0.08, 0.06, 0.07), 0.1, 0.9)
	var trim := CityKit.emissive(info.color, 2.5)
	var warm := CityKit.emissive(Color(1.0, 0.55, 0.2), 2.0)
	var leds := [CityKit.emissive(Color(0.3, 1.0, 0.45), 3.0), CityKit.emissive(Color(1.0, 0.7, 0.2), 3.0)]
	var radius: float = info.radius - 50.0
	var n := int(radius / CELL)
	var roofs := []      # [local top-centre, size] for rails and cables
	var sign_i := 0
	for gx in range(-n, n + 1):
		for gz in range(-n, n + 1):
			var c := Vector3(gx * CELL, 0, gz * CELL)
			if c.length() > radius or r() < 0.32:
				continue
			if not is_clear(c, 22.0, 60.0):
				continue
			var sx := 12.0 + r() * 8.0
			var sz := 12.0 + r() * 8.0
			var h := 4.0 + pow(r(), 1.3) * 18.0
			var block := CityKit.solid(self, Vector3(sx, h, sz), c + Vector3(0, h * 0.5, 0), wall)
			# Street art on the street faces: tags and sprays (hash-picked, layout dice untouched).
			var gk := hash(Vector2i(gx, gz) * 7)
			Graffiti.dress_wall(self, c + Vector3(0, 0, sz * 0.5), Vector3(0, 0, 1), sx, h, gk, 0.45, 0.3)
			Graffiti.dress_wall(self, c + Vector3(-sx * 0.5, 0, 0), Vector3(-1, 0, 0), sz, h, gk >> 3, 0.25, 0.2)
			CityKit.prop(self, Vector3(sx + 0.3, 0.4, sz + 0.3), c + Vector3(0, h, 0), trim if r() < 0.4 else roof)
			# Server status lights down one side (hash-picked, so the layout's dice don't change).
			var hv := absi(hash(Vector2i(gx, gz)))
			if hv % 3 != 0:
				for k in mini(int(h / 2.5), 6):
					CityKit.prop(self, Vector3(0.12, 0.35, 0.35), c + Vector3(sx * 0.5 + 0.07, 1.2 + k * 2.2, sz * 0.3),
						leds[0] if (hv >> k) % 5 != 0 else leds[1])
			# Lit windows: a strip on the street side.
			if h > 7.0:
				CityKit.prop(self, Vector3(sx * 0.8, 0.6, 0.1), c + Vector3(0, h * 0.55, sz * 0.5 + 0.06), warm)
			# Rooftop clutter you can vault: vents, tanks, antennae.
			for k in int(r() * 3.0):
				var cs := Vector3(1.4 + r() * 2.0, 0.8 + r() * 1.4, 1.4 + r() * 2.0)
				CityKit.solid(self, cs, c + Vector3((r() - 0.5) * sx * 0.6, h + cs.y * 0.5, (r() - 0.5) * sz * 0.6), roof)
			if r() < 0.25:
				CityKit.prop(self, Vector3(0.12, 6.0, 0.12), c + Vector3(sx * 0.3, h + 3.0, -sz * 0.3), trim)
			# A ramp up to some roofs, so the rooftops are reachable on foot.
			if h < 12.0 and r() < 0.3:
				var length := h / sin(deg_to_rad(28.0))
				var ramp_c := c + Vector3(sx * 0.5 + length * 0.42, h * 0.5 - 0.3, 0)
				CityKit.solid(self, Vector3(length, 0.6, 4.0), ramp_c, roof, Vector3(0, 0, deg_to_rad(28.0)))
			if r() < 0.35:
				add_sign(SIGNS[sign_i % SIGNS.size()], c + Vector3(sx * 0.5 + 0.2, minf(h - 1.5, 3.5 + r() * 6.0), 0),
					Color.from_hsv(r(), 0.8, 1.0), r() < 0.6, 120).rotation_degrees.y = 90.0
				sign_i += 1
			roofs.append([c + Vector3(0, h, 0), Vector2(sx, sz)])
			block.set_meta("roof", h)
	_links_between_roofs(roofs, trim)
	for nid in map.nodes_in(id):
		var k: StringName = map.node(nid).kind
		if k == &"safehouse":
			loiterers(map.node(nid).pos, 3)
	LoreScenery.district_staff(self)


## Rails and cables between nearby roofs of similar height.
func _links_between_roofs(roofs: Array, trim: Material) -> void:
	var cable := CityKit.emissive(Color(0.25, 0.2, 0.3), 0.6)
	var made := 0
	for i in roofs.size():
		var a: Vector3 = roofs[i][0]
		for j in range(i + 1, roofs.size()):
			var b: Vector3 = roofs[j][0]
			var flat := Vector2(b.x - a.x, b.z - a.z).length()
			if flat < CELL * 1.5 or flat > CELL * 2.2 or absf(a.y - b.y) > 4.0:
				continue
			var lift := Vector3(0, 1.4, 0)
			if made < 14 and r() < 0.35:
				# A rideable rail: jump onto it from one roof to grind to the next.
				var mid := (a + b) * 0.5 + Vector3(0, 2.0, 0)
				rails.append(CityKit.rail(self, [a + lift, mid, b + lift], info.color, 0.18))
				made += 1
				if made % 4 == 1:
					cache_points.append(mid + Vector3(0, 0.9, 0))   # grab it while grinding
			elif r() < 0.25:
				add_child(CityKit.tube(CityKit.curve_through([a + Vector3(0, 3, 0), (a + b) * 0.5 + Vector3(0, 1.5, 0), b + Vector3(0, 3, 0)]),
					0.05, cable, 4))
