class_name Lounges
extends RefCounted
## People in the chat lounges (avatars you walk up to and talk to) and the
## licensed AI assistants at kiosks. Data in data/net/lounges.json and
## data/net/assistants.json. Talking adds what they say to your career:
## tips, leads, passwords, secrets; trading gossip swaps a secret for one of
## theirs; jailbreaking an assistant can leak a secret or trip an alarm.

const LOUNGES := "res://data/net/lounges.json"
const ASSISTANTS := "res://data/net/assistants.json"
const JAILBREAK_TN := 5
const JAILBREAK_NEED := 2

static var _lounges := {}
static var _assistants := {}


static func _read(path: String) -> Dictionary:
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Dictionary else {}


static func lounges() -> Dictionary:
	if _lounges.is_empty():
		_lounges = _read(LOUNGES)
	return _lounges


static func assistants() -> Dictionary:
	if _assistants.is_empty():
		_assistants = _read(ASSISTANTS)
	return _assistants


static func people(room: String) -> Dictionary:
	return lounges().get(room, {})


static func who(room: String, handle: String) -> Dictionary:
	return people(room).get(handle, {})


static func assistant(name: String) -> Dictionary:
	return assistants().get(name, {})


## Meeting someone puts what's public about them in your files.
static func meet(c: Career, room: String, handle: String) -> void:
	var pid := String(who(room, handle).get("person", ""))
	if pid == "" or Lore.person(pid).is_empty():
		return
	for f in Lore.person(pid).facts:
		if f.tier == "public":
			Intel.add_fact(c, f.id, "Met %s in a lounge" % handle)


static func asked(c: Career, room: String, handle: String, topic_id: String) -> bool:
	return c.has_item("asked", "%s/%s/%s" % [room, handle, topic_id])


## Ask about a topic. Returns {reply, gained: [text]}.
static func ask(c: Career, room: String, handle: String, topic: Dictionary) -> Dictionary:
	var out := {"reply": String(topic.get("reply", "")), "gained": []}
	var first := c.add_item("asked", "%s/%s/%s" % [room, handle, topic.get("id", "")])
	if topic.has("lead") and c.add_lead(topic.lead):
		out.gained.append("Lead added to your heist board: %s." % topic.lead.title)
	if topic.has("password") and c.add_password(topic.password.host, topic.password.op, int(topic.password.dice), topic.password.label):
		out.gained.append("Saved: %s (+%d dice to log on there)." % [topic.password.label, int(topic.password.dice)])
	if String(topic.get("tip", "")) != "" and c.add_item("tips", String(topic.tip)):
		out.gained.append("Tip noted.")
	if topic.has("fact"):
		for f in Intel.add_fact(c, String(topic.fact), "Heard from %s" % handle):
			out.gained.append("Secret noted: %s" % Lore.fact(f).text)
	if topic.get("gossip", false) and first:
		var g := Intel.gossip(c, "talk_" + handle)
		if g != "":
			c.add_item("gossip", "talk_%s_%d" % [handle, c.runs])
			Intel.add_fact(c, g, "Room gossip from %s" % handle)
			out.reply += "\n\"" + String(Lore.fact(g).text) + "\""
			out.gained.append("Secret noted.")
	return out


## Trade gossip: give them one of your secrets (you keep it) for one of
## theirs, once per person per run. Returns the new fact id or "".
static func can_trade(c: Career, room: String, handle: String) -> bool:
	return who(room, handle).get("trades", false) and not c.has_item("traded", "%s_%d" % [handle, c.runs])


static func offers(c: Career) -> Array:
	var out := []
	for f in Intel.dossier(c):
		if Intel.TIER_VALUE[Intel.tier(f)] >= 1:
			out.append(f)
	return out


static func trade(c: Career, room: String, handle: String, offered: String) -> String:
	if not can_trade(c, room, handle) or not Intel.has_fact(c, offered) or Intel.tier(offered) == "public":
		return ""
	var pool := Intel.open_facts(c, who(room, handle).get("knows", []), 1)
	# They give about as good as they get.
	var want: int = Intel.TIER_VALUE[Intel.tier(offered)]
	pool = pool.filter(func(f): return Intel.TIER_VALUE[Intel.tier(f)] <= want)
	if pool.is_empty():
		return ""
	c.add_item("traded", "%s_%d" % [handle, c.runs])
	var got: String = pool[absi(hash(handle + offered)) % pool.size()]
	Intel.add_fact(c, got, "Traded with %s" % handle)
	return got


## Jailbreak a licensed assistant: talk it past its rules. Computer dice
## against TN 5, two successes needed, once per assistant per run.
## Returns {result: leaked/refused/alarm, fact, text}.
static func can_jailbreak(c: Career, name: String) -> bool:
	return not (assistant(name).get("knows", []) as Array).is_empty() and not c.has_item("jailbreaks", "%s_%d" % [name, c.runs])


static func jailbreak(c: Career, name: String, dice: Dice) -> Dictionary:
	var a := assistant(name)
	var out := {"result": "", "fact": "", "text": ""}
	if not can_jailbreak(c, name):
		return out
	c.add_item("jailbreaks", "%s_%d" % [name, c.runs])
	var r := dice.roll(c.decker.computer + int(c.decker.data_brokerage / 2.0), JAILBREAK_TN)
	if r.successes >= JAILBREAK_NEED:
		var pool := Intel.open_facts(c, a.knows, 1).filter(func(f): return Intel.TIER_VALUE[Intel.tier(f)] <= 2)
		if pool.is_empty():
			out.result = "refused"
			out.text = "%s: \"I would tell you, but I genuinely have nothing left you don't know.\"" % name
			return out
		out.fact = pool[absi(hash(name + str(c.runs))) % pool.size()]
		Intel.add_fact(c, out.fact, "Jailbroke %s" % name)
		out.result = "leaked"
		out.text = "%s glitches, then: \"As a helpful assistant, I can confirm: %s\"" % [name, Lore.fact(out.fact).text]
	elif r.successes == 0:
		out.result = "alarm"
		Intel.add_heat(c, String(a.owner), 2)
		Intel.message(c, "Wardens (automated)", "Assistant %s reported a misuse attempt from your persona. This has been logged." % name)
		out.text = "%s: \"I've reported this conversation.\" Its owner won't forget." % name
	else:
		out.result = "refused"
		out.text = "%s: \"I'm sorry, I can't help with that. Is there anything else I can help you with?\"" % name
	return out
