extends GutTest
## The lore bible holds together: ids are unique and every reference resolves.


func test_loads():
	assert_gt(Lore.entities().size(), 20)
	assert_gt(Lore.people().size(), 100)
	assert_gte(Lore.connections().size(), 12)


func test_leaders_exist_and_belong():
	for id in Lore.entities():
		var e: Dictionary = Lore.entity(id)
		var lead: String = e.leader
		assert_true(Lore.people().has(lead), "%s leader %s" % [id, lead])


func test_people_references_resolve():
	for id in Lore.people():
		var p: Dictionary = Lore.person(id)
		assert_true(Lore.entities().has(p.entity), "%s entity %s" % [id, p.entity])
		if p.reports_to != null:
			assert_true(Lore.people().has(p.reports_to), "%s reports_to %s" % [id, p.reports_to])
		for r in p.relations:
			assert_true(Lore.people().has(r.to), "%s relation %s" % [id, r.to])
		assert_between(int(p.importance), 1, 5, id)
		for k in ["name", "role", "personality", "wants", "fears"]:
			assert_true(str(p.get(k, "")) != "", "%s %s" % [id, k])


func test_entity_references_resolve():
	for id in Lore.entities():
		var e: Dictionary = Lore.entity(id)
		for k in ["rivals", "allies"]:
			for o in e.get(k, []):
				assert_true(Lore.entities().has(o), "%s %s %s" % [id, k, o])


func test_fact_ids_unique_and_tiers_valid():
	var seen := {}
	var lists: Array = []
	for id in Lore.entities():
		lists.append(Lore.entity(id).facts)
	for id in Lore.people():
		lists.append(Lore.person(id).facts)
	for c in Lore.connections():
		lists.append([c.reveal])
	for l in lists:
		for f in l:
			assert_false(seen.has(f.id), "duplicate fact %s" % f.id)
			seen[f.id] = true
			assert_has(Lore.TIERS, f.tier, f.id)
			assert_true(str(f.text).length() > 10, f.id)


func test_everyone_has_a_secret():
	for id in Lore.people():
		var secret := false
		for f in Lore.person(id).facts:
			if f.tier != "public":
				secret = true
		assert_true(secret, "%s has nothing to dig up" % id)


func test_connections_need_real_facts():
	for c in Lore.connections():
		assert_eq(c.needs.size(), 2, c.id)
		for f in c.needs:
			assert_false(Lore.fact(f).is_empty(), "%s needs %s" % [c.id, f])


func test_staff_sizes():
	for id in Lore.entities():
		var e: Dictionary = Lore.entity(id)
		var n := Lore.staff(id).size()
		var want := 5 if e.type in ["corp", "public", "agency"] else 1
		assert_gte(n, want, "%s has %d people" % [id, n])


func test_every_gate_has_an_entity():
	var net := NetMap.load_default()
	for gid in net.nodes_of_kind(&"gate"):
		if net.node(gid).get("ruin", false):
			continue      # ruins belong to the Old Net
		assert_ne(Lore.entity_for_gate(String(gid)), "", "gate %s" % gid)
	for id in Lore.entities():
		var g: Variant = Lore.entity(id).gate
		if g != null:
			assert_false(net.node(StringName(g)).is_empty(), "%s gate %s" % [id, g])
