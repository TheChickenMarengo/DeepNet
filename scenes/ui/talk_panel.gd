class_name TalkPanel
extends NodePanel
## Talking to someone: a runner in a lounge, or a licensed AI assistant at a
## kiosk. Ask about topics, trade gossip, or (assistants) try a jailbreak.

var room := ""
var handle := ""
var dice := Dice.new()
var _reply := ""
var _trading := false


func open_talk(p_room: String, p_handle: String) -> TalkPanel:
	room = p_room
	handle = p_handle
	return self


func _build() -> void:
	if room == "assistant":
		_assistant()
		return
	var w := Lounges.who(room, handle)
	if w.is_empty() or SaintStory.gone(career, room, handle):
		line("They've logged off.")
		return
	Lounges.meet(career, room, handle)
	var p := Lore.person(String(w.get("person", "")))
	if not p.is_empty():
		line("%s · %s, %s" % [p.name, p.role, Lore.entity(p.entity).get("name", "")], ThemeUtil.DIM, 13)
	line("\"%s\"" % (w.intro if _reply == "" else _reply), ThemeUtil.INK, 16)
	if _reply == "":
		var lines: Array = w.get("lines", [])
		if not lines.is_empty():
			line("\"%s\"" % lines[(career.runs + Time.get_ticks_msec() / 1000) % lines.size()], ThemeUtil.DIM, 14)
	heading("Ask")
	for t in w.get("topics", []):
		var done := Lounges.asked(career, room, handle, String(t.id))
		var b := ThemeUtil.button(String(t.ask) + ("  (asked)" if done else ""), _ask.bind(t))
		b.name = "Topic_" + String(t.id)
		body.add_child(b)
	for t in SaintStory.topics(career, room, handle):
		var sb := ThemeUtil.button(String(t.ask), _story_ask.bind(String(t.id)))
		sb.name = "Topic_" + String(t.id)
		sb.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3))
		body.add_child(sb)
	var picks := SaintStory.choices(career, handle)
	if not picks.is_empty():
		heading("What do you do?")
		for pk in picks:
			var cb := ThemeUtil.button(String(pk[1]), _story_choose.bind(String(pk[0])))
			cb.name = "Choice_" + String(pk[0])
			body.add_child(cb)
	if w.get("trades", false):
		heading("Trade gossip")
		if not Lounges.can_trade(career, room, handle):
			line("You've traded with %s this run." % handle)
		elif not _trading:
			var b2 := ThemeUtil.button("Offer a secret for one of theirs", func(): _trading = true; rebuild())
			b2.name = "Trade"
			b2.disabled = Lounges.offers(career).is_empty()
			body.add_child(b2)
			if Lounges.offers(career).is_empty():
				line("You have no secrets to offer yet.")
		else:
			line("You keep your copy. They give about as good as they get.", ThemeUtil.DIM, 13)
			for f in Lounges.offers(career).slice(0, 8):
				row("[%s] %s" % [Intel.TIER_NAMES[Intel.tier(f)], Lore.fact(f).text], "Offer", "Offer_" + String(f), _trade.bind(String(f)))


func _assistant() -> void:
	var a := Lounges.assistant(handle)
	line("%s · %s" % [handle, a.get("role", "")], ThemeUtil.DIM, 13)
	line("\"%s\"" % (a.get("hello", "") if _reply == "" else _reply), ThemeUtil.CYAN, 16)
	if not (a.get("knows", []) as Array).is_empty():
		heading("Ask")
		for e in a.knows:
			var b := ThemeUtil.button("Tell me about %s" % Lore.entity(e).get("name", e), _about.bind(String(e)))
			b.name = "About_" + String(e)
			body.add_child(b)
		heading("Jailbreak")
		line("Talk it past its rules (Computer dice, TN %d, %d successes). It might leak something private, or report you to its owner." % [
			Lounges.JAILBREAK_TN, Lounges.JAILBREAK_NEED], ThemeUtil.DIM, 13)
		var j := ThemeUtil.button("Try a jailbreak", _jailbreak)
		j.name = "Jailbreak"
		j.disabled = not Lounges.can_jailbreak(career, handle)
		body.add_child(j)


func _ask(t: Dictionary) -> void:
	var r := Lounges.ask(career, room, handle, t)
	_reply = r.reply
	rebuild()
	say(" ".join(r.gained))
	if not r.gained.is_empty():
		changed.emit()


func _trade(f: String) -> void:
	_trading = false
	var got := Lounges.trade(career, room, handle, f)
	_reply = ("Fair's fair. %s" % Lore.fact(got).text) if got != "" else "Nothing I know is worth that. Or nothing you don't already know."
	rebuild()
	if got != "":
		say("Secret noted in your intel files.")
		changed.emit()


func _about(e: String) -> void:
	var ent := Lore.entity(e)
	_reply = "%s. %s %s" % [ent.get("name", e), ent.get("public", ""), "Slogan: \"%s\"" % ent.get("slogan", "")]
	for f in ent.get("facts", []):
		if f.tier == "public":
			Intel.add_fact(career, f.id, "Asked %s" % handle)
	changed.emit()
	rebuild()


func _jailbreak() -> void:
	var r := Lounges.jailbreak(career, handle, dice)
	_reply = String(r.text)
	changed.emit()
	rebuild()
	say({"leaked": "It leaked. Noted in your intel files.", "alarm": "Alarm tripped: heat with its owner.", "refused": "It held."}.get(r.result, ""))


func _story_ask(id: String) -> void:
	_reply = SaintStory.ask(career, id)
	changed.emit()
	rebuild()


func _story_choose(id: String) -> void:
	var text := SaintStory.choose(career, id)
	_reply = text
	changed.emit()
	rebuild()
	say(text)
