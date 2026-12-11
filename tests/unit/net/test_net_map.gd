extends GutTest

var m: NetMap

func before_each():
	m = NetMap.load_default()

func test_loads_four_districts_and_is_consistent():
	assert_eq(m.districts.size(), 5)
	assert_eq(m.validate(), PackedStringArray())

func test_every_node_sits_in_its_district():
	for id in m.nodes:
		var n: Dictionary = m.nodes[id]
		assert_eq(m.district_at(n.pos), n.district, "%s inside %s" % [id, n.district])

func test_everything_is_reachable_from_the_start():
	for id in m.nodes:
		assert_false(m.route(m.start, id).is_empty(), "route to %s" % id)

func test_route_is_shortest():
	var r := m.route(&"gate_kessler", &"dead_chat")
	assert_eq(r, [&"gate_kessler", &"core_plaza", &"dead_landing", &"dead_chat"] as Array[StringName])

func test_highways_link_districts():
	var hw := m.highways()
	assert_eq(hw.size(), 4)
	for pair in hw:
		assert_true(m.is_highway(pair[0], pair[1]))

func test_kessler_gate_opens_its_host():
	var h := m.host_def(&"gate_kessler")
	assert_not_null(h)
	assert_eq(h.display_name, "Kessler-Mori Financial")
	assert_null(m.host_def(&"gate_transit"))

func test_validate_catches_one_way_links():
	var bad := NetMap.from_json_text('{"start": "a", "districts": {"d": {"center": [0,0,0], "radius": 50}}, "nodes": [{"id": "a", "kind": "plaza", "district": "d", "pos": [0,0,0], "links": ["b"]}, {"id": "b", "kind": "plaza", "district": "d", "pos": [1,0,0], "links": []}]}')
	assert_eq(bad.validate().size(), 1)

func test_nearest_node_and_kinds():
	assert_eq(m.nearest_node(Vector3(1, 0, 18), 10.0), &"core_plaza")
	assert_eq(m.nearest_node(Vector3(500, 0, 500), 10.0), &"")
	assert_eq(m.nodes_of_kind(&"gate").size(), 10, "6 hosts, 3 Dead Zone ruins and the Saint's Heart")
