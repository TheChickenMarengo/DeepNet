class_name Grid
extends Node3D
## The DeepNet you jack into: a vast information city of districts floating in
## the void, joined by data highways. Built from the NetMap (data/net). Gates,
## landmarks, node markers, grounds and highways always exist; each district's
## dense detail streams in as you come near and is freed when you leave.
## It lives: traffic on the highways, hosts that pulse when on alert, news on
## the towers, runners standing around, and the odd event. Layout randomness
## goes through seeded Dice.

signal host_chosen(host: HostDef)
## Career only: a host gate you have no job for — go in anyway for paydata.
signal free_run(host: HostDef)
signal message(text: String)
signal node_discovered(node_id: StringName)
signal traveled(node_id: StringName)
signal district_entered(district_id: StringName)
signal node_used(node_id: StringName)
## Someone to talk to: {room, handle} (room "assistant" for AI assistants).
signal talk_used(info: Dictionary)
signal courier_tick(seconds_left: float, target_label: String)
signal career_changed

const SKY := preload("res://shaders/smog_sky.gdshader")
const GROUND := preload("res://shaders/grid_ground.gdshader")
const DISTRICT_SCRIPTS := {
	&"core": preload("res://scenes/grid/districts/core_district.gd"),
	&"sprawl": preload("res://scenes/grid/districts/sprawl_district.gd"),
	&"harbour": preload("res://scenes/grid/districts/harbour_district.gd"),
	&"deadzone": preload("res://scenes/grid/districts/deadzone_district.gd"),
	&"strip": preload("res://scenes/grid/districts/strip_district.gd"),
}
const BUILD_MARGIN := 350.0     # build a district when you come this close to its edge
const FREE_MARGIN := 600.0      # free it when you are further than this
const DISCOVER_RANGE := 40.0
const FALL_LIMIT := -45.0
## Rideable highways: three inside the Core, and one from the Core to each district.
const HIGHWAY_SPECS := [
	{"color": Color(0.45, 1.0, 0.5), "points": [Vector3(6, 3.0, 4), Vector3(8, 9, -60), Vector3(4, 12, -140), Vector3(0, 4.0, -196)]},
	{"color": Color(0.3, 0.95, 1.0), "points": [Vector3(-6, 3.0, 4), Vector3(-80, 18, -90), Vector3(-110, 22, -140), Vector3(20, 30, -180), Vector3(120, 14, -170)]},
	{"color": Color(1.0, 0.3, 0.75), "points": [Vector3(150, 3.0, -60), Vector3(60, 20, -110), Vector3(-40, 26, -60), Vector3(-200, 30, -20)]},
	{"color": Color(1.0, 0.31, 0.7), "to": &"sprawl", "points": [Vector3(-16, 3.0, 30), Vector3(-200, 35, 45), Vector3(-600, 45, 25), Vector3(-900, 35, -40), Vector3(-1080, 3.0, -92)]},
	{"color": Color(0.24, 0.94, 0.82), "to": &"harbour", "points": [Vector3(16, 3.0, 30), Vector3(200, 35, 45), Vector3(600, 45, 25), Vector3(900, 35, -60), Vector3(1085, 3.0, -102)]},
	{"color": Color(1.0, 0.82, 0.24), "to": &"strip", "points": [Vector3(0, 3.0, 40), Vector3(25, 30, 160), Vector3(15, 42, 330), Vector3(0, 30, 470), Vector3(0, 3.0, 548)]},
	{"color": Color(0.71, 1.0, 0.42), "to": &"deadzone", "points": [Vector3(-24, 3.0, -16), Vector3(-90, 40, -200), Vector3(-110, 55, -500), Vector3(-60, 40, -800), Vector3(0, 3.0, -905)]},
]
const TAP_COOLDOWN := 20.0
## Walk-in buildings: how far behind their node the front wall (and door) stands.
const FACADE_FRONT := 4.0
## Launch pads sit this far under the end of their rail.
const PAD_DROP := 2.92
const CACHE_PROGRAMS := [&"blink", &"gravity", &"wallwalker", &"railrider"]
const NEWS := [
	"MARKETS // Kessler-Mori stock up 3% on rumours of a data-vault upgrade",
	"WEATHER // Data storm warning for the Dead Zone tonight",
	"CIVIC // Transit Authority blames 'rogue packets' for a 40-minute outage",
	"HEALTH // Redline Clinic opens three more memory-care wards",
	"SECURITY // Halberd wins the Core's patrol contract for a fifth year",
	"HARBOUR // Bazaar prices for cracked software fall as the Exchange floods with stolen data",
	"STREET // Rustjaw Collective denies any part in last week's blackout",
]

var job: JobDef
var map: NetMap
## Little internet touches: tracker drones, ad popups, avatars logging on and off.
var touches: NetTouches
## Data storms and blackouts.
var weather: CityWeather
## Bounty hunters (when a company has a bounty on you).
var hunters: Hunters
## The career playing (null in a quick run): public nodes, caches, couriers, taps.
var career: Career
var courier_target: StringName = &""
var courier_left := 0.0
var caches := {}                 # cache id -> Area3D (in built districts)
var _courier_beacon: Node3D
var _courier_pay := 0
var _tap_cd := 0.0
var persona: Persona
var highways: Array[Path3D] = []
var discovered := {}             # node id -> true; shared with Main so it lasts between visits
var districts := {}              # id -> District (only the built ones)
var current_district: StringName = &""
var env: Environment
var _near: Dictionary = {}       # the node you're standing at
var _gates := {}                 # node id -> {area, light, beam, base_energy}
var _markers: Array[Area3D] = []
var _skylines := {}              # district id -> Node3D
var _dice := Dice.new(77)
var _packets: Array[MultiMeshInstance3D] = []
var life: CityLife
var _riders: Array[Node3D] = []
var _rider_t: Array[float] = []
var _rings: Array[Node3D] = []
var _searchlight: Node3D
var _tickers: Array[Label3D] = []
var _news: Array[String] = []
var _ticker_text := ""
var _ticker_off := 0
var _ticker_t := 0.0
var _rain: CPUParticles3D
var _last_safe := Vector3.ZERO
var _stream_t := 0.0
var _event_t := 0.0
var _event_left := 0.0
var _event: StringName = &""
var _convoy: MultiMeshInstance3D
var _convoy_path: Path3D
var _base_fog := 0.0028
## Each district's air: the fog and horizon take its colour as you move.
const DISTRICT_FOG := {
	&"core": [Color(0.17, 0.11, 0.05), 0.0026], &"sprawl": [Color(0.17, 0.05, 0.13), 0.0034],
	&"harbour": [Color(0.03, 0.13, 0.14), 0.0030], &"strip": [Color(0.17, 0.08, 0.04), 0.0028],
	&"deadzone": [Color(0.06, 0.13, 0.04), 0.0045],
}
var _sky_mat: ShaderMaterial
var _t := 0.0


func setup(p_job: JobDef, p_discovered: Dictionary = {}) -> void:
	job = p_job
	discovered = p_discovered


func _ready() -> void:
	if map == null:
		map = NetMap.load_default()
	_environment()
	for did in map.districts:
		_ground(did)
		_skyline(did)
	for nid in map.nodes:
		var n: Dictionary = map.node(nid)
		if n.kind == &"gate":
			_landmark(n)
			_gate(n)
		else:
			_marker(n)
	_highways()
	LoreScenery.high_stack(self)
	touches = NetTouches.new()
	touches.name = "NetTouches"
	add_child(touches)
	touches.setup(self)
	weather = CityWeather.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(self)
	hunters = Hunters.new()
	hunters.name = "Hunters"
	add_child(hunters)
	hunters.setup(self)
	hunters.note.connect(message.emit)
	_tickers_build()
	_rain_build()
	_riders_build()
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = map.node(map.start).pos + Vector3(0, 0.05, 0)
	add_child(persona)
	persona.pivot.rotation.x = -0.15
	_last_safe = persona.position
	_discover(map.start)
	_trophies_build()
	life = CityLife.new()
	add_child(life)
	life.setup(self)
	if career:
		for line in career.news():
			_news.push_front(line)
		for nid in _gates:
			var h := map.host_def(nid)
			if h and career.host_on_alert(h.id):
				_gates[nid].alert = 2
	_update_streaming(true)
	_event_t = 70.0 + CityKit.rand(_dice) * 60.0
	for line in NEWS:
		_news.append(line)
	_refresh_ticker()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		try_interact()
		get_viewport().set_input_as_handled()   # don't let Main open the ops menu with the same press
	elif event.is_action_pressed("spray") and career and persona and persona.input_enabled:
		spray_here()
		get_viewport().set_input_as_handled()


# --- sprays and trophies -----------------------------------------------------

const SPRAY_REACH := 8.0
const SPRAY_SIZE := 1.8
var _spray_cd := 0.0


## T: spray your design on the wall you're looking at.
func spray_here() -> bool:
	if _spray_cd > 0.0 or persona.camera == null:
		return false
	var from := persona.camera.global_position
	var to := from + -persona.camera.global_basis.z * (SPRAY_REACH + 4.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [persona.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.position.distance_to(persona.global_position) > SPRAY_REACH or absf((hit.normal as Vector3).y) > 0.6:
		message.emit("Nothing to spray on. Face a wall up close and press T.")
		return false
	return place_player_spray(hit.position, hit.normal)


func place_player_spray(at: Vector3, normal: Vector3) -> bool:
	var did := map.district_at(at)
	if not districts.has(did):
		return false
	var d: District = districts[did]
	var local := d.to_local(at)
	Graffiti.spray(d, local, normal, Graffiti.player_design(career), SPRAY_SIZE).add_to_group(&"player_sprays")
	Graffiti.add_player_spray(career, did, local, normal)
	_spray_cd = 1.0
	Sfx.play(self, &"whoosh", -10.0, 1.6)
	message.emit("Sprayed your %s. (You keep %d sprays around the city; the oldest fades.)" % [
		Graffiti.DESIGNS[Graffiti.player_design(career)].name, Graffiti.PLAYER_LIMIT])
	career_changed.emit()
	return true


func _player_sprays_build(d: District) -> void:
	if career == null:
		return
	for s in Graffiti.player_sprays(career, d.id):
		Graffiti.spray(d, Vector3(s.p[0], s.p[1], s.p[2]), Vector3(s.n[0], s.n[1], s.n[2]), String(s.design), SPRAY_SIZE).add_to_group(&"player_sprays")


## Your sigil floats at every place you've beaten: hosts you've cleaned out,
## ruins you've cleared, security deckers you've thrown offline.
func _trophies_build() -> void:
	if career == null:
		return
	for nid in career.flags.get("trophies", []):
		var n := map.node(StringName(nid))
		if n.is_empty():
			continue
		var root := Node3D.new()
		root.name = "Trophy_" + String(nid)
		root.position = n.pos + Vector3(6.5, 5.0, 0)
		var sig := RigBuilder.sigil(career.look, 2.4)
		root.add_child(sig)
		var l := Label3D.new()
		l.text = "%s WAS HERE" % career.name.to_upper()
		l.font_size = 64
		l.pixel_size = 0.01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = career.look.accent * 1.4
		l.outline_size = 10
		l.position = Vector3(0, -2.0, 0)
		root.add_child(l)
		root.add_to_group(&"trophies")
		add_child(root)


## Use whatever you're standing at. Returns true if a host was chosen.
func try_interact() -> bool:
	if career and persona and persona.move_state == &"ride":
		tap_highway()
		return false
	if _near.is_empty():
		return false
	var n: Dictionary = _near
	if n.kind == &"talk":
		if career:
			talk_used.emit(n)
		return false
	if career and n.kind != &"gate" and n.kind != &"plaza":
		node_used.emit(n.id)
		return false
	if n.kind == &"gate":
		var host := map.host_def(n.id)
		if SaintStory.gate_closed(career, n.id):
			message.emit("%s: REGISTRY LAND. Closed by Warden order." % n.label)
			return false
		if host != null and job != null and job.host == host:
			host_chosen.emit(host)
			return true
		if n.get("story", false):
			message.emit("%s: the door won't open for you. Not yet." % n.label)
			return false
		if host != null and career != null:
			free_run.emit(host)
			return true
		message.emit("%s: no contract here." % n.label)
		return false
	var blurbs := {
		&"plaza": "%s. Highways leave from here to the rest of the DeepNet.",
		&"jobs": "%s. The job board opens here soon.",
		&"info": "%s. Someone left information here. Reading it comes soon.",
		&"chat": "%s. Runners chatting. Joining in comes soon.",
		&"safehouse": "%s. Saving, healing and your deck screen come here soon.",
		&"market": "%s. Programs, upgrades and a fence come here soon.",
		&"broker": "%s. Host intel for Credits comes here soon.",
	}
	message.emit(String(blurbs.get(n.kind, "%s.")) % n.label)
	return false


func icon_area(label: String) -> Area3D:
	for nid in _gates:
		if map.node(nid).label == label:
			return _gates[nid].area
	return null


## Test and scene hook: pretend the persona is at this node (by label).
func set_near(label: String) -> void:
	for nid in map.nodes:
		if map.node(nid).label == label:
			_near = map.node(nid)


## Fast travel along the network to a node you've found. Builds the district
## first so there's ground under you. Not while carrying a courier packet.
func travel_to(node_id: StringName) -> bool:
	if not map.nodes.has(node_id) or not discovered.has(node_id) or persona == null or courier_active():
		return false
	var n: Dictionary = map.node(node_id)
	_ensure_district(n.district)
	var arrive: Vector3 = n.pos + Vector3(0, 0.1, 5.0)
	if n.kind == &"gate":
		arrive = n.pos + Vector3(0, -1.9, 9.0)
	persona.teleport(arrive)
	_last_safe = arrive
	_update_streaming(true)
	traveled.emit(node_id)
	return true


## A host's alarm, as the city sees it: 0 calm, 1 passive, 2 active.
func set_host_alert(node_id: StringName, level: int) -> void:
	if _gates.has(node_id):
		_gates[node_id].alert = clampi(level, 0, 2)


func post_news(text: String) -> void:
	_news.push_front(text)
	_refresh_ticker()


func is_built(district_id: StringName) -> bool:
	return districts.has(district_id)


# --- career extras: caches, couriers, highway taps ---------------------------------

## Hidden caches: each district offers spots you can reach; found ones stay found.
func _spawn_caches(d: District) -> void:
	if career == null:
		return
	var spots := d.cache_spots()
	for i in spots.size():
		var cid := "%s_%d" % [d.id, i]
		if career.has_item("caches", cid):
			continue
		var area := Area3D.new()
		area.name = "Cache_" + cid
		area.position = spots[i]
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 2.2
		cs.shape = sph
		area.add_child(cs)
		var cube := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.9, 0.9)
		cube.mesh = bm
		cube.name = "Cube"
		cube.material_override = CityKit.emissive(Color(1.0, 0.9, 0.3), 5.0)
		area.add_child(cube)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.85, 0.3)
		l.omni_range = 8.0
		l.light_energy = 2.0
		area.add_child(l)
		area.body_entered.connect(func(b): if b is Persona: collect_cache(cid))
		d.add_child(area)
		caches[cid] = area


func collect_cache(cid: String) -> void:
	if career == null or not career.add_item("caches", cid):
		return
	var area: Area3D = caches.get(cid)
	if area and is_instance_valid(area):
		area.queue_free()
	caches.erase(cid)
	# What's inside is fixed per cache, so it can't be farmed by reloading.
	var h := absi(hash(cid))
	var text := ""
	if h % 5 == 0:
		var prog: StringName = CACHE_PROGRAMS[h % CACHE_PROGRAMS.size()]
		if career.owned.get(prog, 0) < 2:
			career.owned[prog] = 2
			text = "Cache cracked: %s 2! Load it on your server." % NodePanels.PROGRAMS.get(prog, String(prog))
	if text == "":
		var credits := 150 + (h % 11) * 25
		career.credits += credits
		text = "Cache cracked: %d Credits." % credits
	message.emit(text)
	career_changed.emit()


func courier_active() -> bool:
	return courier_target != &""


## A packet for another public node, against the clock.
func start_courier() -> bool:
	if career == null or courier_active() or persona == null:
		return false
	if career.couriers_left() <= 0:
		message.emit("No more courier packets until you've done another run.")
		return false
	var here := persona.global_position
	var best: StringName = &""
	var best_d := 0.0
	var dice := Dice.new(career.runs * 31 + career.flags.get("couriers", []).size() * 7 + 5)
	var choices: Array[StringName] = []
	for nid in map.nodes:
		var n: Dictionary = map.node(nid)
		if n.kind == &"gate" or n.kind == &"plaza" or here.distance_to(n.pos) < 150.0:
			continue
		choices.append(nid)
	if choices.is_empty():
		return false
	best = choices[(dice.d6() * 7 + dice.d6()) % choices.size()]
	career.use_courier()
	best_d = here.distance_to(map.node(best).pos)
	courier_target = best
	courier_left = best_d / 12.0 + 25.0
	_courier_pay = 100 + int(best_d / 5.0)
	_courier_beacon = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.5
	cm.bottom_radius = 2.5
	cm.height = 400.0
	(_courier_beacon as MeshInstance3D).mesh = cm
	(_courier_beacon as MeshInstance3D).material_override = CityKit.additive(Color(1.0, 0.85, 0.3), 0.4)
	_courier_beacon.position = map.node(best).pos + Vector3(0, 200, 0)
	add_child(_courier_beacon)
	message.emit("Courier: get the packet to %s in %d seconds. Follow the gold beam." % [map.node(best).label, int(courier_left)])
	return true


func _end_courier(delivered: bool) -> void:
	if delivered:
		career.credits += _courier_pay
		career.add_item("couriers", "%d_%s" % [career.runs, courier_target])
		message.emit("Delivered! +%d Credits." % _courier_pay)
		career_changed.emit()
	else:
		message.emit("Courier run failed: too slow. The packet expired.")
	courier_target = &""
	if _courier_beacon:
		_courier_beacon.queue_free()
		_courier_beacon = null


func _tick_courier(delta: float) -> void:
	if not courier_active():
		return
	courier_left -= delta
	var target: Vector3 = map.node(courier_target).pos
	if persona.global_position.distance_to(target) < 9.0:
		_end_courier(true)
	elif courier_left <= 0.0:
		_end_courier(false)
	else:
		courier_tick.emit(courier_left, map.node(courier_target).label)


## While riding a highway: skim a stray packet (Computer vs TN 5).
func tap_highway() -> int:
	if career == null or _tap_cd > 0.0:
		message.emit("Tap cooling down.")
		return 0
	_tap_cd = TAP_COOLDOWN
	var r := _dice.roll(career.decker.computer, 5)
	var gain := r.successes * 25
	career.credits += gain
	message.emit("Highway tap: %s → %s" % [r.describe(), ("+%d Credits" % gain) if gain > 0 else "nothing"])
	if gain > 0:
		career_changed.emit()
	return gain


# --- world ------------------------------------------------------------------------

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SKY
	sky.sky_material = sm
	_sky_mat = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.2, 0.3)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.06, 0.1)
	env.fog_density = _base_fog
	env.fog_sky_affect = 0.25
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-18, 160, 0)
	moon.light_color = Color(1.0, 0.55, 0.3)
	moon.light_energy = 0.5
	add_child(moon)


## Each district stands on its own plate of grid floor; between them is void.
## The Dead Zone has no floor at all.
func _ground(did: StringName) -> void:
	if did == &"deadzone":
		return
	var d: Dictionary = map.district(did)
	var size: float = d.radius * 2.0 + 60.0
	var b := StaticBody3D.new()
	b.name = "Ground_" + String(did)
	b.position = Vector3(d.center.x, 0, d.center.z)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 2, size)
	cs.shape = box
	cs.position.y = -1.0
	b.add_child(cs)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	g.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GROUND
	g.material_override = m
	b.add_child(g)
	var rim := CityKit.emissive(d.color, 2.0)
	for s in [-1.0, 1.0]:
		CityKit.prop(b, Vector3(size, 0.3, 0.3), Vector3(0, 0.1, size * 0.5 * s), rim)
		CityKit.prop(b, Vector3(0.3, 0.3, size), Vector3(size * 0.5 * s, 0.1, 0), rim)
	add_child(b)


## A cheap silhouette and a beacon, seen from other districts. Hidden while
## the real district is built.
func _skyline(did: StringName) -> void:
	var d: Dictionary = map.district(did)
	var root := Node3D.new()
	root.name = "Skyline_" + String(did)
	root.position = d.center
	var dice := Dice.new(hash(did) & 0xffff)
	var mat := CityKit.tower_material()
	var low := did == &"sprawl" or did == &"harbour"
	for k in 14:
		var a := CityKit.rand(dice) * TAU
		var dist: float = CityKit.rand(dice) * d.radius * 0.8
		var h := (8.0 + CityKit.rand(dice) * 22.0) if low else (40.0 + CityKit.rand(dice) * 150.0)
		if did == &"deadzone":
			h = 6.0
			CityKit.prop(root, Vector3(20, h, 20), Vector3(cos(a) * dist, -10.0 + CityKit.rand(dice) * 30.0, sin(a) * dist),
				CityKit.dark(Color(0.03, 0.05, 0.03)))
			continue
		CityKit.prop(root, Vector3(30, h, 30), Vector3(cos(a) * dist, h * 0.5, sin(a) * dist), mat)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 10.0
	cm.bottom_radius = 3.0
	cm.height = 600.0
	beam.mesh = cm
	beam.position = Vector3(0, 300, 0)
	beam.material_override = CityKit.additive(d.color, 0.08)
	add_child(root)
	root.add_child(beam)
	var label := Label3D.new()
	label.text = String(d.label).to_upper()
	label.font_size = 400
	label.pixel_size = 0.08
	label.shaded = false
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.modulate = (d.color as Color) * 1.5
	label.position = Vector3(0, 230, 0)
	root.add_child(label)
	_skylines[did] = root


func _landmark(n: Dictionary) -> void:
	var base: Vector3 = n.landmark
	var color: Color = n.get("color", Color.WHITE)
	var black := CityKit.dark(Color(0.01, 0.01, 0.012), 0.9, 0.08)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 6.0
	light.omni_range = 140.0
	var beam_mat := CityKit.additive(color, 0.2)
	match n.shape:
		&"ziggurat":
			var stone := CityKit.dark(Color(0.06, 0.045, 0.03), 0.6, 0.4)
			var gold := CityKit.emissive(color, 4.0)
			for k in 6:
				var w := 76.0 - k * 12.0
				var y := k * 13.0
				CityKit.solid(self, Vector3(w, 13, w), base + Vector3(0, y + 6.5, 0), stone)
				CityKit.prop(self, Vector3(w + 0.6, 0.7, w + 0.6), base + Vector3(0, y + 13, 0), gold)
			light.position = base + Vector3(0, 90, 30)
		&"monolith":
			CityKit.solid(self, Vector3(30, 210, 30), base + Vector3(0, 105, 0), black)
			CityKit.prop(self, Vector3(1.2, 180, 30.4), base + Vector3(0, 105, 0), CityKit.emissive(color, 5.0))
			_searchlight = Node3D.new()
			_searchlight.position = base + Vector3(0, 206, 0)
			add_child(_searchlight)
			var cone := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 1.5
			cc.bottom_radius = 45.0
			cc.height = 400.0
			cone.mesh = cc
			cone.rotation_degrees = Vector3(70, 0, 0)
			cone.position = Vector3(0, -70, 190)
			cone.material_override = CityKit.additive(color, 0.05)
			_searchlight.add_child(cone)
			light.position = base + Vector3(0, 120, 30)
		&"rings":
			var cyan := CityKit.emissive(color, 3.5)
			for k in 4:
				var ring := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 24.0 - k * 4.0
				tm.outer_radius = 26.0 - k * 4.0
				tm.rings = 48
				ring.mesh = tm
				ring.position = base + Vector3(0, 30 + k * 24, 0)
				ring.rotation_degrees = Vector3(12 * (k % 2 * 2 - 1), 0, 0)
				ring.material_override = cyan
				add_child(ring)
				_rings.append(ring)
			CityKit.solid(self, Vector3(4, 120, 4), base + Vector3(0, 60, 0), black)
			light.position = base + Vector3(0, 80, 30)
		&"crystal":
			var crystal := MeshInstance3D.new()
			var pr := PrismMesh.new()
			pr.size = Vector3(46, 140, 38)
			crystal.mesh = pr
			crystal.position = base + Vector3(0, 70, 0)
			var pink := StandardMaterial3D.new()
			pink.albedo_color = Color(color, 0.35)
			pink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pink.emission_enabled = true
			pink.emission = color
			pink.emission_energy_multiplier = 1.2
			pink.rim_enabled = true
			crystal.material_override = pink
			add_child(crystal)
			light.position = base + Vector3(0, 60, 30)
		&"ruin":
			# A dead site of the old net: a broken tower of slabs, gaps where floors fell out.
			var old := CityKit.dark(Color(0.07, 0.09, 0.07), 0.3, 0.8)
			var glow := CityKit.emissive(color, 3.0)
			var rd := Dice.new(absi(hash(String(n.id))) % 997 + 1)
			for k in 12:
				if CityKit.rand(rd) < 0.22:
					continue      # a missing floor
				var w := 64.0 - k * 3.5
				var p := base + Vector3((CityKit.rand(rd) - 0.5) * 10.0, k * 14.0, (CityKit.rand(rd) - 0.5) * 10.0)
				var rot := Vector3(CityKit.rand(rd) * 0.2 - 0.1, CityKit.rand(rd) * 0.6, CityKit.rand(rd) * 0.2 - 0.1)
				CityKit.prop(self, Vector3(w, 9.0, w * 0.8), p, old, rot)
				CityKit.prop(self, Vector3(w + 0.6, 0.6, 0.6), p + Vector3(0, 4.5, w * 0.4), glow, rot)
			# Its last posts still float around it, fading.
			var posts: Array = n.get("posts", ["last backup 2041-02-11", "they're closing the roads", "mirror everything", "404", "is anyone still here?", "login: ________"])
			for k in posts.size():
				var a := TAU * k / posts.size()
				var pl := CityKit.sign_label(self, posts[k], base + Vector3(cos(a) * 55.0, 40.0 + k * 12.0, sin(a) * 55.0), color.darkened(0.2), 200)
				pl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			var sign := CityKit.sign_label(self, String(n.get("address", n.label)), base + Vector3(0, 175, 0), color, 400)
			sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			light.position = base + Vector3(0, 60, 30)
		&"scrap":
			# A gang server: a heap of wrecked blocks and a leaning mast.
			var rust := CityKit.dark(Color(0.16, 0.07, 0.03), 0.5, 0.8)
			var hot := CityKit.emissive(color, 3.0)
			var dice := Dice.new(9)
			for k in 18:
				var s := Vector3(8 + CityKit.rand(dice) * 14, 4 + CityKit.rand(dice) * 8, 8 + CityKit.rand(dice) * 14)
				var p := base + Vector3((CityKit.rand(dice) - 0.5) * 40, k * 3.2, (CityKit.rand(dice) - 0.5) * 40) * Vector3(1.0 - k / 22.0, 1, 1.0 - k / 22.0)
				CityKit.solid(self, s, p, rust, Vector3(CityKit.rand(dice) * 0.4 - 0.2, CityKit.rand(dice) * TAU, CityKit.rand(dice) * 0.4 - 0.2))
				if k % 3 == 0:
					CityKit.prop(self, Vector3(s.x + 0.4, 0.3, 0.3), p + Vector3(0, s.y * 0.5, s.z * 0.5), hot)
			CityKit.prop(self, Vector3(1.5, 90, 1.5), base + Vector3(10, 60, 0), rust, Vector3(0, 0, 0.18))
			light.position = base + Vector3(0, 50, 30)
	add_child(light)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 6.0
	bm.bottom_radius = 2.0
	bm.height = 500.0
	beam.mesh = bm
	beam.position = base + Vector3(0, 330, 0)
	beam.material_override = beam_mat
	add_child(beam)
	var name_label := Label3D.new()
	name_label.text = String(n.label).to_upper()
	name_label.font_size = 240
	name_label.pixel_size = 0.03
	name_label.shaded = false
	name_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	name_label.modulate = color * 2.0
	name_label.position = (n.pos as Vector3) + Vector3(0, 12, 0)
	name_label.visible = n.shape != &"none"     # "none": the gate stands at a building that already wears its name
	add_child(name_label)
	_gates[n.id] = {"light": light, "beam": beam_mat, "base_energy": light.light_energy, "alert": 0}


## The entrance gate: a glowing frame with a trigger. Press E inside it.
func _gate(n: Dictionary) -> void:
	var color: Color = n.get("color", Color.WHITE)
	var area := _node_area(n, 6.0)
	var frame := CityKit.emissive(color, 4.0)
	for side in [-1.0, 1.0]:
		CityKit.prop(area, Vector3(0.5, 7, 0.5), Vector3(3.5 * side, 1.5, 0), frame)
	CityKit.prop(area, Vector3(7.5, 0.5, 0.5), Vector3(0, 5.0, 0), frame)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.5, 6.5)
	veil.mesh = q
	veil.position = Vector3(0, 1.6, 0)
	veil.material_override = CityKit.additive(color, 0.25, 0.0)
	area.add_child(veil)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 14
	light.light_energy = 2.5
	light.position.y = 3
	area.add_child(light)
	var label := Label3D.new()
	label.text = ("PRESS E" if map.host_def(n.id) != null else "NO CONTRACT") + ("\n" + String(n.address) if n.has("address") else "")
	if SaintStory.gate_closed(career, n.id):
		label.text = "REGISTRY LAND\nCLOSED BY WARDEN ORDER"
		label.modulate = Color(1.0, 0.3, 0.3)
		veil.material_override = CityKit.additive(Color(1.0, 0.2, 0.2), 0.35, 0.0)
		# Warden tape across the frame, and a sign you can read from the landing.
		var tape := CityKit.emissive(Color(1.0, 0.15, 0.15), 5.0)
		for side in [-1.0, 1.0]:
			CityKit.prop(area, Vector3(9.0, 0.35, 0.2), Vector3(0, 2.0, 0.3), tape, Vector3(0, 0, 0.6 * side))
		var big := CityKit.sign_label(area, "CLOSED BY WARDEN ORDER", Vector3(0, 7.6, 0), Color(1.0, 0.3, 0.3), 110)
		big.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	elif n.get("story", false) and not (job != null and job.host == map.host_def(n.id)):
		label.text = "SHUT\n" + String(n.get("address", ""))
	label.position.y = 6.2
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	area.add_child(label)
	_gates[n.id].area = area
	# A slow beam of the company's colour rakes the air above its gate.
	Decor.light_shaft(area, Vector3(0, 0.2, -2.0), Vector3(0.25, 1.0, -0.35), 90.0, 9.0, color, 0.25, 0.18, false)


## A marker for every non-gate node: a small structure you walk up to.
func _marker(n: Dictionary) -> void:
	var d: Dictionary = map.district(n.district)
	var color: Color = d.color
	var area := _node_area(n, 5.0)
	var glow := CityKit.emissive(color, 3.0)
	var body := CityKit.dark(Color(0.05, 0.05, 0.07), 0.5, 0.4)
	var title := String(NetMap.KIND_NAMES.get(n.kind, "")).to_upper()
	match n.kind:
		&"plaza":
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 7.5
			tm.outer_radius = 8.0
			tm.rings = 48
			ring.mesh = tm
			ring.position.y = 0.06
			ring.scale.y = 0.05
			ring.material_override = glow
			area.add_child(ring)
			CityKit.solid(area, Vector3(1.2, 9, 1.2), Vector3(9.5, 4.5, 0), body)
			CityKit.prop(area, Vector3(1.3, 0.3, 1.3), Vector3(9.5, 9.1, 0), glow)
			title = "UPLINK"
		&"jobs":
			CityKit.solid(area, Vector3(2.4, 3.0, 0.8), Vector3(0, 1.5, -2.5), body)
			CityKit.prop(area, Vector3(2.0, 1.4, 0.05), Vector3(0, 2.1, -2.08), CityKit.emissive(Color(0.3, 1.0, 0.5), 2.5))
			title = "GIGS"
			_assistant(area, Vector3(2.6, 0, -2.2), "GIGI")
		&"info":
			var shard := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(1.2, 2.2, 1.2)
			shard.mesh = pm
			shard.position.y = 2.4
			shard.material_override = CityKit.emissive(Color(0.6, 0.9, 1.0), 4.0)
			shard.name = "Shard"
			area.add_child(shard)
			title = "BOARD"
		&"chat", &"safehouse", &"market", &"arena", &"casino", &"arcade":
			title = _facade(area, n, color)
		&"shrine":
			# A shrine of the Wire Saint: a turning glyph ring over a slab of light.
			var amber := CityKit.emissive(Color(1.0, 0.72, 0.3), 3.0)
			CityKit.prop(area, Vector3(2.4, 0.6, 1.2), Vector3(0, 0.3, -2.5), amber)
			var halo := MeshInstance3D.new()
			var ht := TorusMesh.new()
			ht.inner_radius = 1.4
			ht.outer_radius = 1.55
			halo.mesh = ht
			halo.material_override = amber
			halo.position = Vector3(0, 2.6, -2.5)
			halo.rotation.x = PI * 0.5
			halo.name = "Shard"
			area.add_child(halo)
			title = "SHRINE"
		&"bazaar", &"broker":
			title = _facade(area, n, color)
	var label := Label3D.new()
	label.text = "%s\n%s" % [title, n.label] + ("\n" + String(n.address) if n.has("address") else "")
	label.position.y = 7.0 if n.kind != &"plaza" else 11.0
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color * 1.6
	label.outline_size = 8
	area.add_child(label)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 10
	light.light_energy = 1.6
	light.position.y = 3
	area.add_child(light)
	_markers.append(area)


const FACADE_TITLES := {&"chat": "LOUNGE", &"safehouse": "YOUR SERVER", &"market": "EXCHANGE", &"arena": "ARENA",
	&"casino": "CASINO", &"arcade": "ARCADE", &"bazaar": "MARKET", &"broker": "BROKER"}
const FACADE_SIZES := {&"chat": Vector3(22, 10, 16), &"safehouse": Vector3(14, 8, 12), &"market": Vector3(26, 14, 16),
	&"arena": Vector3(26, 16, 18), &"casino": Vector3(20, 18, 14), &"arcade": Vector3(18, 9, 12), &"bazaar": Vector3(24, 10, 16),
	&"broker": Vector3(10, 12, 10)}


## The air follows you: fog colour and density blend to the district you're
## in, the sky's horizon takes the same tint, and the High Stack's glow sits
## where the Stack is.
func _tick_air(delta: float) -> void:
	if persona == null or env == null:
		return
	var did := map.district_at(persona.global_position)
	var want: Array = DISTRICT_FOG.get(did, [Color(0.08, 0.05, 0.09), 0.0035])
	var k := minf(1.0, delta * 0.8)
	env.fog_light_color = env.fog_light_color.lerp(want[0], k)
	if _event != &"storm":
		_base_fog = lerpf(_base_fog, float(want[1]), k)
		env.fog_density = _base_fog
	if _sky_mat:
		_sky_mat.set_shader_parameter("tint", Vector3(env.fog_light_color.r, env.fog_light_color.g, env.fog_light_color.b) * 1.6)
		var to: Vector3 = LoreScenery.HIGH_STACK_POS + Vector3(0, 60, 0) - persona.global_position
		_sky_mat.set_shader_parameter("stack_dir", to.normalized())
		_sky_mat.set_shader_parameter("stack_glow", clampf(1.4 - to.length() / 1600.0, 0.2, 1.2))


## Test and event hook: start a city event now (storm, blackout, convoy, flicker).
func force_event(kind: StringName) -> void:
	if _event != &"":
		_end_event()
	match kind:
		&"storm":
			_event = &"storm"
			_event_left = 35.0
			weather.start_storm(_event_left)
		&"blackout":
			_event = &"blackout"
			_event_left = 25.0
			weather.start_blackout(_event_left)


## A building you can walk into: a block behind the node with a glowing door
## facing it, a sign and lit windows. Press E at the door to go inside.
func _facade(area: Area3D, n: Dictionary, color: Color) -> String:
	var kind: StringName = n.kind
	var sz: Vector3 = FACADE_SIZES.get(kind, Vector3(16, 9, 12))
	var c: Color = {&"arena": Color(1.0, 0.4, 0.3), &"casino": Color(0.75, 0.3, 1.0), &"arcade": Color(0.4, 1.0, 1.0),
		&"bazaar": Color(1.0, 0.85, 0.4), &"safehouse": Color(1.0, 0.65, 0.3), &"broker": Color(0.85, 0.6, 1.0)}.get(kind, color)
	var back := Vector3(0, 0, -FACADE_FRONT - sz.z * 0.5)
	var wall := CityKit.dark(Color(0.05, 0.05, 0.07), 0.4, 0.5)
	# The block, split round a doorway so the door glows in the front face.
	CityKit.solid(area, Vector3(sz.x, sz.y, sz.z - 0.6), back + Vector3(0, sz.y * 0.5, -0.3), wall)
	var door := CityKit.emissive(Color(0.4, 1.0, 0.9), 3.0)
	for sd in [-1.0, 1.0]:
		CityKit.prop(area, Vector3(0.3, 4.2, 0.4), Vector3(sd * 2.2, 2.1, -FACADE_FRONT), door)
	CityKit.prop(area, Vector3(4.7, 0.3, 0.4), Vector3(0, 4.2, -FACADE_FRONT), door)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.1, 4.0)
	veil.mesh = q
	veil.material_override = CityKit.additive(Color(0.4, 1.0, 0.9), 0.35, 0.0)
	veil.position = Vector3(0, 2.0, -3.9)
	veil.add_to_group(&"facade_veil")
	area.add_child(veil)
	# Trim and lit windows on the front.
	CityKit.prop(area, Vector3(sz.x + 0.3, 0.3, 0.3), Vector3(0, sz.y, -4.0), CityKit.emissive(c, 3.0))
	for k in int(sz.x / 4.0):
		var x := -sz.x * 0.5 + 2.0 + k * 4.0
		if absf(x) < 3.0:
			continue
		CityKit.prop(area, Vector3(2.4, 1.6, 0.1), Vector3(x, sz.y * 0.55, -3.98), CityKit.emissive(c.darkened(0.3), 1.3))
	# The building's name on its roofline (the node's own label floats lower, by the door).
	var sign := CityKit.sign_label(area, String(n.label).to_upper(), Vector3(0, sz.y - 1.2, -3.95), c, 90)
	sign.name = "FacadeSign"
	return FACADE_TITLES.get(kind, "")


## A licensed AI assistant you can talk to (and try to jailbreak).
func _assistant(parent: Node3D, pos: Vector3, name: String) -> void:
	NetTouches.assistant(parent, pos, name, String(Lounges.assistant(name).get("role", "assistant")))
	var t := LoungeScene.talk_area(parent, pos, {"id": "talk:assistant:" + name, "kind": &"talk", "room": "assistant", "handle": name, "label": name})
	_wire_talker(t)


func _wire_talker(t: Area3D) -> void:
	var info: Dictionary = t.get_meta("talk")
	t.body_entered.connect(func(b): if b is Persona: _near = info)
	t.body_exited.connect(func(b): if b is Persona and not _near.is_empty() and _near.id == info.id: _near = {})


func _node_area(n: Dictionary, radius: float) -> Area3D:
	var area := Area3D.new()
	area.name = "Node_" + String(n.id)
	area.position = n.pos
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	cs.shape = sphere
	area.add_child(cs)
	area.set_meta("node", n.id)
	area.body_entered.connect(func(b): if b is Persona: _near = map.node(n.id))
	area.body_exited.connect(func(b): if b is Persona and not _near.is_empty() and _near.id == n.id: _near = {})
	add_child(area)
	return area


# --- highways -----------------------------------------------------------------------

func _highways() -> void:
	for spec in HIGHWAY_SPECS:
		var pts: Array = spec.points
		var path := CityKit.rail(self, pts, spec.color)
		highways.append(path)
		_launch_pad(pts[0], spec.color, "RIDE TO " + String(map.district(spec.to).label).to_upper() if spec.has("to") else "JUMP TO RIDE")
		if spec.has("to"):
			_launch_pad(pts[-1], spec.color, "RIDE TO " + String(map.district(&"core").label).to_upper())
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.4, 2.0)
		mm.mesh = bm
		mm.instance_count = 30 if not spec.has("to") else 80
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = CityKit.emissive((spec.color as Color).lerp(Color.WHITE, 0.5), 6.0)
		add_child(mmi)
		_packets.append(mmi)


func _launch_pad(rail_point: Vector3, color: Color, text: String) -> void:
	var pad := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.2
	cm.bottom_radius = 2.4
	cm.height = 0.15
	pad.mesh = cm
	pad.position = Vector3(rail_point.x, rail_point.y - PAD_DROP, rail_point.z)
	pad.material_override = CityKit.emissive(color, 3.0)
	add_child(pad)
	var label := Label3D.new()
	label.text = text
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.position = Vector3(rail_point.x, rail_point.y + 1.5, rail_point.z)
	add_child(label)


# --- life ---------------------------------------------------------------------------

## News crawls on boards around the Uplink Plaza.
func _tickers_build() -> void:
	var plaza: Vector3 = map.node(map.start).pos
	var spots := [[Vector3(-22, 14, -30), 25.0], [Vector3(24, 18, -36), -25.0], [Vector3(0, 26, -70), 0.0]]
	var frame := CityKit.dark(Color(0.02, 0.02, 0.03), 0.5, 0.4)
	for s in spots:
		var p: Vector3 = plaza + (s[0] as Vector3)
		CityKit.prop(self, Vector3(22, 2.2, 0.4), p, frame, Vector3(0, deg_to_rad(s[1]), 0))
		var l := Label3D.new()
		l.font_size = 64
		l.pixel_size = 0.02
		l.shaded = false
		l.modulate = Color(1.0, 0.75, 0.3) * 1.8
		l.position = p + Vector3(0, 0, 0.25).rotated(Vector3.UP, deg_to_rad(s[1]))
		l.rotation_degrees.y = s[1]
		l.font = load(ThemeUtil.MONO_FONT)
		add_child(l)
		_tickers.append(l)


func _refresh_ticker() -> void:
	_ticker_text = "   ///   ".join(_news.slice(0, 6)) + "   ///   "
	_ticker_off = 0


func _rain_build() -> void:
	_rain = CPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 1200 if not OS.has_feature("web") else 500
	_rain.lifetime = 2.5
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(120, 2, 120)
	_rain.direction = Vector3(0, -1, 0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 60.0
	_rain.initial_velocity_max = 80.0
	_rain.gravity = Vector3.ZERO
	_rain.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 2.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.4, 1.0, 0.55, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	_rain.mesh = q
	_rain.position = Vector3(0, 120, -60)
	add_child(_rain)


## Other runners surfing the highways (scenery for now).
func _riders_build() -> void:
	for i in (2 if OS.has_feature("web") else 5):
		var l := PersonaLook.default_look()
		l.kit = PersonaLook.KITS[i % 2]
		l.primary = Color.from_hsv(CityKit.rand(_dice), 0.8, 1.0)
		l.accent = Color.from_hsv(CityKit.rand(_dice), 0.8, 1.0)
		var r := RigBuilder.build(l.clamped(), null, OS.has_feature("web"))
		add_child(r)
		var ap := RigBuilder.animation_player(r)
		if ap and ap.has_animation("Crouch_Idle"):
			ap.play("Crouch_Idle")
		_riders.append(r)
		_rider_t.append(CityKit.rand(_dice))


# --- streaming, discovery, safety -----------------------------------------------------

func _ensure_district(did: StringName) -> void:
	if districts.has(did) or not DISTRICT_SCRIPTS.has(did):
		return
	var d: District = DISTRICT_SCRIPTS[did].new()
	d.setup(map, did, 1000 + map.districts.keys().find(did))
	d.build()
	add_child(d)
	districts[did] = d
	_spawn_caches(d)
	_player_sprays_build(d)
	for t in d.talkers:
		_wire_talker(t)
	if _skylines.has(did):
		_skylines[did].visible = false
	for r in d.rails:
		if not highways.has(r):
			highways.append(r)


func _free_district(did: StringName) -> void:
	if not districts.has(did):
		return
	var d: District = districts[did]
	for cid in caches.keys():
		if String(cid).begins_with(String(did) + "_"):
			caches.erase(cid)
	for r in d.rails:
		highways.erase(r)
	districts.erase(did)
	d.queue_free()
	if _skylines.has(did):
		_skylines[did].visible = true


func _update_streaming(force := false) -> void:
	if persona == null:
		return
	var p := persona.global_position
	for did in map.districts:
		var d: Dictionary = map.district(did)
		var dist: float = Vector2(p.x - d.center.x, p.z - d.center.z).length() - d.radius
		if dist < BUILD_MARGIN:
			_ensure_district(did)
		elif dist > FREE_MARGIN:
			_free_district(did)
	var here := map.district_at(p)
	if here != current_district and (here != &"" or force):
		current_district = here
		if here != &"":
			district_entered.emit(here)


func _discover(nid: StringName) -> void:
	if discovered.has(nid):
		return
	discovered[nid] = true
	node_discovered.emit(nid)


func _check_discovery() -> void:
	var p := persona.global_position
	for nid in map.nodes:
		if not discovered.has(nid) and p.distance_to(map.node(nid).pos) <= DISCOVER_RANGE:
			_discover(nid)
			message.emit("Found: %s (%s)" % [map.node(nid).label, NetMap.KIND_NAMES.get(map.node(nid).kind, "")])


func _physics_process(_delta: float) -> void:
	if persona == null:
		return
	if persona.is_on_floor():
		_last_safe = persona.global_position
	elif persona.global_position.y < FALL_LIMIT:
		persona.teleport(_last_safe + Vector3(0, 0.5, 0))
		message.emit("Lost your footing in the void. Back to safe ground.")


# --- events -------------------------------------------------------------------------

func _start_event() -> void:
	var roll := CityKit.rand(_dice)
	if roll < 0.4:
		_event = &"storm"
		_event_left = 35.0
		weather.start_storm(_event_left)
		message.emit("A data storm sweeps through %s. Lightning in the code." % map.district(current_district).get("label", "the DeepNet"))
	elif roll > 0.9:
		_event = &"blackout"
		_event_left = 25.0
		weather.start_blackout(_event_left)
		message.emit("BLACKOUT. The city's lights die around you.")
	elif roll < 0.75:
		_event = &"convoy"
		_event_left = 20.0
		_convoy_path = highways[int(CityKit.rand(_dice) * HIGHWAY_SPECS.size()) % HIGHWAY_SPECS.size()]
		_convoy_build()
	else:
		_event = &"flicker"
		_event_left = 6.0


func _convoy_build() -> void:
	if _convoy:
		_convoy.queue_free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.0, 5.0)
	mm.mesh = bm
	mm.instance_count = 12
	_convoy = MultiMeshInstance3D.new()
	_convoy.multimesh = mm
	_convoy.material_override = CityKit.emissive(Color(1.0, 0.85, 0.4), 8.0)
	add_child(_convoy)


func _end_event() -> void:
	if _event == &"flicker":
		for d in districts.values():
			for s in (d as District).signs:
				s.visible = true
	if _convoy:
		_convoy.queue_free()
		_convoy = null
	env.fog_density = _base_fog
	if weather and weather.active():
		weather.stop()
	_event = &""


func _tick_event(delta: float) -> void:
	if _event == &"":
		_event_t -= delta
		if _event_t <= 0.0:
			_event_t = 70.0 + CityKit.rand(_dice) * 70.0
			_start_event()
		return
	_event_left -= delta
	match _event:
		&"storm":
			var k := clampf(minf(35.0 - _event_left, _event_left) / 4.0, 0.0, 1.0)
			env.fog_density = lerpf(_base_fog, 0.012, k)
			_rain.speed_scale = 1.0 + k * 1.5
		&"convoy":
			if _convoy and is_instance_valid(_convoy_path):
				var c := _convoy_path.curve
				var length := c.get_baked_length()
				for i in 12:
					var off := fmod(_t * 60.0 + i * 7.0, length)
					_convoy.multimesh.set_instance_transform(i, c.sample_baked_with_rotation(off))
		&"flicker":
			if districts.has(current_district):
				for s in (districts[current_district] as District).signs:
					s.visible = fmod(_t * 13.0 + s.position.x, 1.0) > 0.35
	if _event_left <= 0.0:
		_rain.speed_scale = 1.0
		_end_event()


func _process(delta: float) -> void:
	_t += delta
	for h in mini(_packets.size(), HIGHWAY_SPECS.size()):
		var c := highways[h].curve
		var length := c.get_baked_length()
		var mm := _packets[h].multimesh
		for i in mm.instance_count:
			var off := fmod(float(i) / mm.instance_count * length + _t * (30.0 + h * 8.0), length)
			mm.set_instance_transform(i, c.sample_baked_with_rotation(off))
	for i in _riders.size():
		var c := highways[(i + 1) % HIGHWAY_SPECS.size()].curve
		var length := c.get_baked_length()
		var off := fmod(_rider_t[i] * length + _t * 22.0, length - 2.0)
		var p := c.sample_baked(off)
		var ahead := c.sample_baked(off + 2.0)
		var r := _riders[i]
		r.position = p
		var dir := ahead - p
		if dir.length() > 0.01:
			r.rotation.y = atan2(dir.x, dir.z) + deg_to_rad(70)
	if _searchlight:
		_searchlight.rotation.y = sin(_t * 0.35) * 1.1 - 0.5
	for i in _rings.size():
		_rings[i].rotation.y += delta * (0.3 if i % 2 == 0 else -0.25)
	# Hosts on alert pulse: faster and brighter the higher the alarm.
	for nid in _gates:
		var g: Dictionary = _gates[nid]
		var lvl: int = g.alert
		var pulse := 1.0 if lvl == 0 else 1.0 + lvl * (0.6 + 0.6 * sin(_t * (4.0 + lvl * 4.0)))
		g.light.light_energy = g.base_energy * pulse
		(g.beam as ShaderMaterial).set_shader_parameter("energy", 0.2 * pulse)
	for m in _markers:
		var shard := m.get_node_or_null("Shard")
		if shard:
			shard.rotation.y += delta * 1.5
			shard.position.y = 2.4 + sin(_t * 2.0) * 0.25
	_ticker_t += delta
	if _ticker_t > 0.12 and _ticker_text.length() > 0:
		_ticker_t = 0.0
		_ticker_off = (_ticker_off + 1) % _ticker_text.length()
		var window := (_ticker_text + _ticker_text).substr(_ticker_off, 44)
		for l in _tickers:
			l.text = window
	if persona:
		_rain.global_position = persona.global_position + Vector3(0, 90, 0)
		_stream_t += delta
		if _stream_t > 0.25:
			_stream_t = 0.0
			_update_streaming()
			_check_discovery()
	_tick_event(delta)
	_tick_air(delta)
	_tap_cd = maxf(0.0, _tap_cd - delta)
	_spray_cd = maxf(0.0, _spray_cd - delta)
	if persona:
		_tick_courier(delta)
	for cid in caches:
		var cube := (caches[cid] as Node).get_node_or_null("Cube")
		if cube:
			cube.rotation.y += delta * 2.0
			cube.rotation.x += delta * 1.3
