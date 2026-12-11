extends GutTest
## Lounges: the people you talk to, what they give, gossip trades, jailbreaks.

var c: Career


func before_each():
	c = Career.new()


func test_lounge_data_points_at_real_things():
	for room in Lounges.lounges():
		assert_true(ChatPanel.content().has(room), "chat room %s" % room)
		for handle in Lounges.people(room):
			var w := Lounges.who(room, handle)
			var pid := String(w.get("person", ""))
			if pid != "":
				assert_false(Lore.person(pid).is_empty(), "%s person %s" % [handle, pid])
			for k in w.get("knows", []):
				assert_false(Lore.entity(k).is_empty(), "%s knows %s" % [handle, k])
			for t in w.get("topics", []):
				if t.has("fact"):
					assert_false(Lore.fact(t.fact).is_empty(), "%s fact %s" % [handle, t.fact])
	for a in Lounges.assistants():
		for k in Lounges.assistant(a).get("knows", []):
			assert_false(Lore.entity(k).is_empty(), "%s knows %s" % [a, k])


func test_meeting_and_asking():
	Lounges.meet(c, "sprawl_chat", "NOODLE_KID")
	assert_true(Intel.has_fact(c, "noodlekid_rookie"), "public facts on meeting")
	var t: Dictionary = Lounges.who("sprawl_chat", "NOODLE_KID").topics[0]
	var r := Lounges.ask(c, "sprawl_chat", "NOODLE_KID", t)
	assert_true(Intel.has_fact(c, "pilar_notices"))
	assert_false(r.gained.is_empty())
	assert_true(Lounges.asked(c, "sprawl_chat", "NOODLE_KID", String(t.id)))


func test_trade_gossip_once_a_run():
	Intel.add_fact(c, "lucien_debts", "t")
	assert_true(Lounges.can_trade(c, "sprawl_chat", "STATIC_MARY"))
	var got := Lounges.trade(c, "sprawl_chat", "STATIC_MARY", "lucien_debts")
	assert_ne(got, "")
	assert_true(Intel.has_fact(c, got))
	assert_lte(Intel.TIER_VALUE[Intel.tier(got)], 2)
	assert_false(Lounges.can_trade(c, "sprawl_chat", "STATIC_MARY"))
	assert_true(Intel.usable(c, "lucien_debts"), "you keep your copy")


func test_jailbreak_outcomes():
	var d := Dice.new()
	c.decker.computer = 4
	d.force_next([5, 5, 5, 5, 5, 5, 5, 5])
	var r := Lounges.jailbreak(c, "SHOPPA", d)
	assert_eq(r.result, "leaked")
	assert_true(Intel.has_fact(c, String(r.fact)))
	assert_false(Lounges.can_jailbreak(c, "SHOPPA"), "once a run")
	var d2 := Dice.new()
	d2.force_next([1, 1, 1, 1, 1, 1, 1, 1])
	var r2 := Lounges.jailbreak(c, "TALLY", d2)
	assert_eq(r2.result, "alarm")
	assert_eq(Intel.heat(c, "harbour_exchange"), 2)
	assert_false(Lounges.can_jailbreak(c, "HOMEBOT"), "your own assistant has nothing to leak")


func test_lounge_builds_regulars_you_can_talk_to():
	var m := NetMap.load_default()
	var d := SprawlDistrict.new().setup(m, &"sprawl", 5)
	add_child_autofree(d)
	d.build()
	assert_gte(d.talkers.size(), 5)
	assert_not_null(d.find_child("Regular_STATIC_MARY", true, false))
	assert_eq(String(d.talkers[0].get_meta("talk").room), "sprawl_chat")


func test_talk_panel_asks_and_trades():
	Intel.add_fact(c, "lucien_debts", "t")
	var p := TalkPanel.new().open_talk("sprawl_chat", "VOLTA")
	p.setup("VOLTA", c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("Topic_volta_halberd", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_true(Intel.has_fact(c, "rasmussen_routes"))
	(p.find_child("Trade", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	(p.find_child("Offer_*", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_false(Lounges.can_trade(c, "sprawl_chat", "VOLTA"))


func test_assistant_panel_jailbreak_button():
	var p := TalkPanel.new().open_talk("assistant", "GIGI")
	p.setup("GIGI", c)
	add_child_autofree(p)
	await wait_process_frames(1)
	assert_not_null(p.find_child("Jailbreak", true, false))
	(p.find_child("About_halberd", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_true(Intel.has_fact(c, "halberd_contract") or Intel.dossier(c).size() > 0)
