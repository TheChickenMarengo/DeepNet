extends GutTest
## The Dead Zone: ruins (runs with no client, rich paydata, a relic in the
## vault), relic effects, and the Wire Saint's shrines.

var c: Career


func before_each():
	c = Career.new()


func _ruin(id: String) -> HostDef:
	return NetMap.load_default().host_def(StringName("gate_" + id.trim_prefix("ruin_")))


func test_ruins_are_hosts_but_not_on_the_job_boards():
	for id in ["ruin_commons", "ruin_friendloop", "ruin_mutual"]:
		var h := _ruin(id)
		assert_not_null(h, id)
		assert_eq(String(h.id), id)
		assert_ne(Relics.for_ruin(id), "")
		assert_false(Intel.HOST_ENTITIES.get(id, []).is_empty())
	for nid in JobBoard.hosts():
		assert_false(Relics.is_ruin(String(JobBoard.hosts()[nid].id)))


func test_ruin_job_is_rich_and_pays_a_relic():
	var j := JobBoard.free_job(_ruin("ruin_commons"))
	assert_true(j.ruin)
	assert_false(j.free)
	var run := RunState.new(j, c.decker, c.deck, Dice.new(2))
	assert_false(run.paydata.is_empty())
	for n in run.paydata:
		assert_eq(run.paydata[n], 2)
	run.has_file = true
	var p := Payout.apply(c, j, run, &"success")
	assert_true(Relics.has(c, "ghostkey"))
	assert_eq(p.credits, 0, "no client")
	assert_eq(c.bonus_dice(&"kessler_mori").get(&"log_on", 0), 1, "Ghostkey: +1 die to log on anywhere")
	var run2 := RunState.new(j, c.decker, c.deck, Dice.new(2))
	run2.has_file = true
	Payout.apply(c, j, run2, &"success")
	assert_eq(c.loot().size(), 1, "second time: old backups instead")


func test_patchwork_and_old_root():
	c.add_item("relics", "patchwork")
	var j := JobBoard.free_job(load("res://data/host_redline.tres"))
	var run := RunState.new(j, c.decker, c.deck, Dice.new(2))
	run.persona.filled = 5
	Payout.apply(c, j, run, &"failed")
	assert_eq(c.persona_damage, 3)
	var who := ICInstance.new(SecurityDeckers.make_def("ruin_mutual"), 6, &"entry")
	who.acts = 1
	var fighters: Array[ICInstance] = [who]
	var e := Encounter.new(Dice.new(4), c.decker, c.deck, run.host, run.tally, run.persona, run.body, fighters)
	e.trace_shield = Relics.TRACE_SHIELD
	var rolls := []
	e.resolved.connect(func(ev): if ev.action == &"trace": rolls.append(ev.roll))
	e._decker_act(who)
	assert_eq(rolls[0].tn, c.deck.mask + Relics.TRACE_SHIELD)


func test_old_net_secrets_connect():
	Intel.add_fact(c, "mirror_valcourt", "t")
	var got := Intel.add_fact(c, "haugen_mirror", "t")
	assert_has(got, "mirror_proof")


func test_shrine_offering_and_favours():
	assert_false(Shrines.used_this_run(c))
	c.credits = 1000
	assert_true(Shrines.offer(c, ""))
	assert_eq(c.credits, 600)
	assert_false(Shrines.offer(c, ""), "once a run")
	Intel.add_heat(c, "halberd", 6)
	assert_eq(Shrines.cool(c, "halberd"), Shrines.COOL)
	var n := Shrines.show_the_way(c, NetMap.load_default())
	assert_gt(n, 3)
	c.runs += 1
	Intel.add_fact(c, "lucien_debts", "t")
	assert_true(Shrines.offer(c, "lucien_debts"))
	assert_eq(Intel.used(c, "lucien_debts"), "offered")


func test_shrine_panel():
	c.credits = 1000
	Intel.add_heat(c, "redline", 3)
	var p: ShrinePanel = NodePanels.make(&"shrine", {"id": &"shrine_landing", "label": "Shrine"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("OfferCredits", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	(p.find_child("Cool_redline", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_eq(Intel.heat(c, "redline"), 0)


func test_warden_deckers_guard_two_ruins():
	assert_eq(SecurityDeckers.for_host("ruin_mutual").person, "tariq_benali")
	assert_eq(SecurityDeckers.for_host("ruin_friendloop").person, "bex_albright")
	assert_true(SecurityDeckers.for_host("ruin_commons").is_empty())
