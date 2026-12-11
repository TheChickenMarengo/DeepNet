class_name CoreDistrict
extends District
## Corporate Core: towering glass data spires with lit windows, beacons and
## neon signs, kept clear of the avenue to Kessler-Mori and every gate.

const SIGNS := ["ORBITAL LOANS", "SEARCH//ALL", "SYNAPSE+", "DREAMS ON CREDIT", "VOLT",
	"NINE LIVES INSURANCE", "BLACK ORCHID", "MEMORY CLINIC", "SODA-9", "NO REFUNDS", "HALVA TEK", "LIVE // ARENA", "VOLT//AGE TONIGHT"]


func _build() -> void:
	var mat := CityKit.tower_material()
	var beacon := CityKit.emissive(Color(1, 0.15, 0.1), 6.0)
	var count := 50 if OS.has_feature("web") else 80
	var placed := 0
	var tries := 0
	var sign_i := 0
	var radius: float = info.radius - 30.0
	for plot in LoreScenery.CORE_PLOTS:
		LoreScenery.corp_tower(self, plot[0], plot[1], plot[2], plot[3], plot[4], plot[5])
	LoreScenery.district_staff(self)
	while placed < count and tries < 500:
		tries += 1
		var p := Vector3((r() - 0.5) * 2.0 * radius, 0, (r() - 0.5) * 2.0 * radius)
		var w: Vector3 = p + info.center
		if p.length() > radius or (absf(w.x) < 40.0 and w.z > -240.0 and w.z < 60.0):
			continue
		if not is_clear(p, 26.0) or _on_plot(w):
			continue
		placed += 1
		var sx := 14.0 + r() * 24.0
		var sz := 14.0 + r() * 24.0
		var h := 25.0 + pow(r(), 1.6) * 170.0
		var variant := absi(hash(Vector2i(int(p.x), int(p.z)))) % 10
		if variant < 5:
			# Not every tower is a box: setbacks, round towers, twisted stacks, spires.
			Decor.tower_variant(self, p, minf(sx, sz), h, variant, mat, Color.from_hsv(float(variant) / 5.0, 0.6, 1.0))
		else:
			CityKit.solid(self, Vector3(sx, h, sz), p + Vector3(0, h * 0.5, 0), mat)
		if r() < 0.35:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.9
			sm.height = 1.8
			b.mesh = sm
			b.material_override = beacon
			b.position = p + Vector3(0, h + 1.5, 0)
			add_child(b)
		if r() < 0.3:
			var ad := add_sign(SIGNS[sign_i % SIGNS.size()], p + Vector3(0, minf(h * 0.5, 30.0) + r() * 10.0, sz * 0.5 + 0.3),
				Color.from_hsv(r(), 0.85, 1.0), r() < 0.5)
			if sign_i % 3 == 0:
				ad.add_to_group(&"ad_follow")
			sign_i += 1
	Decor.holo_statue(self, to_local_pos(Vector3(60, 0, 70)), Color(1.0, 0.82, 0.45), "SÉRAPHINE VALCOURT // FOREVER, BEAUTIFULLY")
	# Caches float on the Core's own highways: grab them as you ride past.
	for spec in Grid.HIGHWAY_SPECS:
		if spec.has("to"):
			continue
		var c := CityKit.curve_through(spec.points)
		var at := c.sample_baked(c.get_baked_length() * 0.6)
		cache_points.append(to_local_pos(at) + Vector3(0, 0.9, 0))


## Keep the random towers off the corps' plots.
func _on_plot(w: Vector3) -> bool:
	for plot in LoreScenery.CORE_PLOTS:
		var c: Vector3 = plot[1]
		if Vector2(w.x - c.x, w.z - c.z).length() < float(plot[3]) * 0.75 + 30.0:
			return true
	return false


func _decor_trees() -> int:
	return 16


func _decor_koi() -> int:
	return 10
