class_name SaintStory
extends RefCounted
## Story chapter A, "The Saint's Archive" (docs/story/outlines.md). The
## Wardens are moving the Dead Zone's borders so they can legally hunt the
## Wire Saint; the only thing that can save it is the archive of the old net
## that Ada Kwan hid in the Commons before the Partition Winter.
##
## Everything lives in career.flags["saint"]: the step you're on and the
## choices you made. The steps hook into systems that already exist: shrines,
## story jobs on the gig boards, the Static Lounge regulars, a talk with Agent
## Benali, and a Warden security decker in the final raid.

enum { NOT_STARTED, SHRINE, REGISTRY, INFORMANT, COMMONS, BENALI, RAID, ENDING, DONE }

const START_AFTER_RUNS := 2
const LOUNGE := "sprawl_chat"
const CLAIMED_GATE := &"gate_friendloop"     # the ruin the Registry claims for the Wardens
const SELL_PRICE := 15000

const OBJECTIVES := {
	SHRINE: "Go to a shrine of the Wire Saint in the Dead Zone. It asked for you by name.",
	REGISTRY: "Break into the Deed Registry (Corporate Core) and find out who is moving the Dead Zone's borders. The job is on every gig board.",
	INFORMANT: "Someone in the Static Lounge (the Tangle) is selling you out to the Wardens. Ask the regulars.",
	COMMONS: "Ada Kwan hid an archive of the old net in the Commons (Dead Zone). Get it out. The job is on every gig board.",
	BENALI: "Bring the archive back through the Dead Zone.",
	RAID: "The Wardens are raiding the Saint's Heart (Dead Zone). Get the archive to the Saint before they cut through.",
	ENDING: "Go to a shrine. The Saint is waiting for your answer: what happens to the archive?",
}
const TITLES := {REGISTRY: "Story: The moving map", COMMONS: "Story: The Commons", RAID: "Story: The raid"}
const JOB_IDS := {REGISTRY: &"saint_registry", COMMONS: &"saint_commons", RAID: &"saint_raid"}


static func state(c: Career) -> Dictionary:
	if not c.flags.has("saint"):
		c.flags["saint"] = {"step": NOT_STARTED}
	return c.flags["saint"]


static func step(c: Career) -> int:
	return int(state(c).get("step", NOT_STARTED)) if c else NOT_STARTED


static func choice(c: Career, key: String) -> String:
	return String(state(c).get(key, "")) if c else ""


static func _go(c: Career, s: int) -> void:
	state(c)["step"] = s


## What to do next, for the HUD and your server ("" when there's nothing).
static func objective(c: Career) -> String:
	return OBJECTIVES.get(step(c), "") if c else ""


static func start(c: Career) -> void:
	if step(c) != NOT_STARTED:
		return
	_go(c, SHRINE)
	Intel.message(c, "Ghost Channel", "ECHO: the saint asked for you. by name. it never does that. go to a shrine, runner.")


# --- jobs ------------------------------------------------------------------------

## The story job for the step you're on, or null.
static func job(c: Career) -> JobDef:
	var s := step(c)
	if not JOB_IDS.has(s):
		return null
	var j := JobDef.new()
	j.story = true
	j.id = JOB_IDS[s]
	j.title = TITLES[s]
	j.min_reputation = 0
	match s:
		REGISTRY:
			j.host = load(NetMap.HOSTS[&"registry"])
			j.file_label = "the Dead Zone survey"
			j.file_id = &"deadzone_survey"
			j.file_size = 2
			j.briefing = "The Saint says someone is moving the Dead Zone's borders. The Deed Registry keeps the map of every plot in Meridian. Get into its vault and pull the latest survey of the Dead Zone. The Saint pays in Credits, oddly exact ones."
		COMMONS:
			j.host = load(NetMap.HOSTS[&"ruin_commons"])
			j.file_label = "Ada Kwan's archive"
			j.file_id = &"ada_archive"
			j.file_size = 3
			j.encrypted = true
			j.complication_id = &"rival"
			j.complication = "The Wardens are already sweeping the Commons: it starts on edge, and the Saint pays 25% extra."
			j.briefing = "Ada Kwan, the Commons' last sysop, posted 'Back everything up' and vanished in 2041. She hid a full archive of the old net in the forum's dead server. Get to the vault and carry it out."
		RAID:
			j.host = load(NetMap.HOSTS[&"saint_heart"])
			j.file_label = "the archive handoff"
			j.file_id = &"saint_handoff"
			j.file_size = 3
			j.briefing = "The Wardens are cutting into the Saint's Heart. Get to its core and hand the archive over before they reach it. %s" % raid_note(c)
	j.file_node = j.host.vault_node()
	return j


## A line on who's leading the raid, from the choices you made.
static func raid_note(c: Career) -> String:
	var who := "Agent Benali leads the raid himself, and he's not holding back." if choice(c, "benali") == "refused" \
		else "Benali got himself taken off the raid: a nervous recruit called Bex Albright leads it."
	if choice(c, "rom") == "lies":
		who += " Thanks to the lies you fed Rom, the Wardens are watching the wrong door: their decker logs in late."
	return who


## The Warden decker defending the Saint's Heart, adjusted for your choices.
static func decker_for(c: Career, base: Dictionary) -> Dictionary:
	var d := base.duplicate(true)
	if c == null:
		return d
	if choice(c, "benali") == "refused":
		var b: Dictionary = SecurityDeckers.for_host("ruin_mutual")
		d.person = "tariq_benali"
		d.at = 6
		d.rating_bonus = 2
		d.boxes = 9
		d.kit = b.get("kit", "ghost")
		d.primary = b.get("primary", "#9aa4b8")
		d.accent = b.get("accent", "#ffffff")
	if choice(c, "rom") == "lies":
		d.at = int(d.at) + 6
	return d


## After every run (Payout): the story starts, and story jobs move it on.
static func after_run(c: Career, j: JobDef, outcome: StringName, got_it: bool) -> PackedStringArray:
	var lines: PackedStringArray = []
	if step(c) == NOT_STARTED and c.runs >= START_AFTER_RUNS:
		start(c)
		lines.append("A message on the Ghost Channel: the Wire Saint is asking for you.")
	if j == null or not j.story:
		return lines
	match j.id:
		&"saint_registry":
			if got_it:
				Intel.add_fact(c, "wren_redrawing", "The Registry's Dead Zone survey")
				state(c)["claimed"] = true
				_go(c, INFORMANT)
				Intel.message(c, "WIRE_SAINT", "Wren draws, and the Wardens walk in where the ink dries. Friendloop is already theirs. Someone tells them where you go. Ask in the Static.")
				lines.append("The survey shows Registry surveyor Tobias Wren redrawing the Dead Zone, ruin by ruin. Friendloop is now Registry land, closed by Warden order.")
		&"saint_commons":
			if got_it:
				Intel.add_fact(c, "ada_archive", "Found in the Commons")
				state(c)["archive"] = true
				_go(c, BENALI)
				lines.append("Ada Kwan's archive: every post, page and picture of the old net, and it's heavy. The Wardens will have noticed.")
		&"saint_raid":
			if got_it:
				_go(c, ENDING)
				Intel.message(c, "WIRE_SAINT", "I have it. I have her. Come to a shrine. You carried it, so you choose.")
				lines.append("The archive is with the Saint, and the Wardens are locked out. Go to a shrine: the Saint wants your answer.")
			else:
				lines.append("The Wardens are still cutting through. Try again before they get in.")
	return lines


# --- the shrine ------------------------------------------------------------------

## The Saint's first message, when you visit a shrine.
const SHRINE_MESSAGE := "They are moving the borders. Ink on a map, and where it dries, the Wardens may walk. Find out who holds the pen. Then find Ada."


## You heard the Saint out at a shrine: on to the Registry.
static func heard(c: Career) -> void:
	if step(c) > SHRINE:
		return
	_go(c, REGISTRY)
	Intel.add_fact(c, "ada_last_post", "The Wire Saint")
	c.add_item("tips", "Ada Kwan was the Commons' last sysop. Her last post: 'They're closing the roads. Back everything up.'")


const ENDINGS := {
	"publish": ["Publish it", "The whole old net, free, on every ticker. The Registry can't claim land everyone remembers. The Saint is safe, but no longer hidden."],
	"saint": ["Give it to the Saint", "It swallows the archive and goes quiet. Its shrines will answer in Ada Kwan's voice, and ask for nothing."],
	"sell": ["Sell it to the Wardens", "Director Vale pays %d Credits and the Wardens take the Saint. They'll leave you alone for good. The shrines go dark." % SELL_PRICE],
}


## The ending you choose at a shrine. Returns what happens.
static func end(c: Career, which: String) -> String:
	if step(c) != ENDING or not ENDINGS.has(which):
		return ""
	state(c)["ending"] = which
	_go(c, DONE)
	match which:
		"publish":
			state(c)["claimed"] = false
			c.reputation += 3
			c.karma += 2
			Intel.add_heat(c, "wardens", 4)
			Intel.message(c, "Signal Nine", "BREAKING: the entire pre-2041 internet has appeared on every public board at once. The Deed Registry says it is 'reviewing' its Dead Zone surveys.")
			return "The archive goes out on every ticker in Meridian. People pour into the Dead Zone to see the old net, and the Registry's claim on Friendloop collapses. Reputation +3, karma +2. The Wardens will remember this."
		"saint":
			c.karma += 3
			Intel.message(c, "WIRE_SAINT", "Thank you. I remember the roads now. I remember all of them.")
			return "The Saint takes the archive into itself. The shrines flicker, and when they speak again, the voice is a woman's: stubborn, funny, a little tired. Karma +3. Its favours cost you nothing now."
		"sell":
			c.credits += SELL_PRICE
			c.karma -= 3
			var h: Dictionary = c.flags.get("heat", {})
			h.erase("wardens")
			state(c)["warden_friend"] = true
			Intel.message(c, "Director Imogen Vale", "Thank you for your cooperation. The Wardens will not trouble you again.")
			return "Vale's people take the archive, and then the Saint. %d Credits land in your account. The shrines go dark, and the Ghost Channel stops answering." % SELL_PRICE
	return ""


static func ending(c: Career) -> String:
	return choice(c, "ending")


## True when the shrines no longer answer (you sold the Saint).
static func shrines_dark(c: Career) -> bool:
	return ending(c) == "sell"


## The Credits a shrine asks: nothing once the Saint has the archive.
static func offering_price(c: Career) -> int:
	return 0 if ending(c) == "saint" else Shrines.CREDIT_OFFERING


## Gates the story closes: Friendloop once the Registry claims it.
static func gate_closed(c: Career, gate: StringName) -> bool:
	return c != null and gate == CLAIMED_GATE and bool(state(c).get("claimed", false))


# --- the informant (Static Lounge) ------------------------------------------------

## Story questions you can ask someone in a lounge: [{id, ask}].
static func topics(c: Career, room: String, handle: String) -> Array:
	if c == null or room != LOUNGE or step(c) != INFORMANT:
		return []
	if handle == "STATIC_MARY":
		return [{"id": "saint_mary", "ask": "Someone's selling me to the Wardens. Who?"}]
	if handle == "GRANDPA_ROM" and bool(state(c).get("asked_mary", false)):
		return [{"id": "saint_rom", "ask": "Who do you talk to when we've all logged off, Rom?"}]
	return []


static func ask(c: Career, id: String) -> String:
	match id:
		"saint_mary":
			state(c)["asked_mary"] = true
			return "Not me, sugar. I don't talk to cops, I outrun them. But whoever it is, they're old, and they're always in here before anyone else. Think about who's always here first."
		"saint_rom":
			state(c)["confronted"] = true
			Intel.add_fact(c, "rom_informant", "GRANDPA_ROM told you himself")
			return "...Agent Benali. He's polite. He pays my server rent. He listens to my stories, which is more than you lot do. I never told him anything that mattered. ...Did I?"
	return ""


## Choices on offer after a story question: [[id, label]].
static func choices(c: Career, handle: String) -> Array:
	if c == null or handle != "GRANDPA_ROM" or step(c) != INFORMANT or not bool(state(c).get("confronted", false)):
		return []
	return [["rom_burn", "Burn him: tell the whole lounge what he's done"],
		["rom_forgive", "Forgive him, and ask for help with the Commons"],
		["rom_lies", "Say nothing, and feed him lies to pass on"]]


static func choose(c: Career, id: String) -> String:
	if step(c) != INFORMANT:
		return ""
	var text := ""
	match id:
		"rom_burn":
			state(c)["rom"] = "burned"
			c.reputation += 1
			c.karma -= 1
			text = "You post it to the room. MOD bans him from every lounge he runs before Rom can finish typing. Reputation +1. The Static is quieter without his stories."
		"rom_forgive":
			state(c)["rom"] = "forgiven"
			c.karma += 2
			c.add_password("ruin_commons", "log_on", 2, "Rom's old Commons login")
			text = "Rom cries a little, which is strange to watch on an avatar. He gives you his old Commons login from 2039: +2 dice to log on there. Karma +2."
		"rom_lies":
			state(c)["rom"] = "lies"
			text = "You tell Rom, carefully, about a plan you don't have. He'll pass it on. When the Wardens come, they'll be watching the wrong door."
		_:
			return ""
	_go(c, COMMONS)
	return text


## A regular who has left the lounge because of the story (Rom, if you burned
## him; everyone on the Ghost Channel, if you sold the Saint).
static func gone(c: Career, room: String, handle: String) -> bool:
	if c == null:
		return false
	if room == LOUNGE and handle == "GRANDPA_ROM" and choice(c, "rom") == "burned":
		return true
	return room == "dead_chat" and shrines_dark(c)


# --- Agent Benali -----------------------------------------------------------------

## True when Benali should step out of the static to talk to you.
static func benali_due(c: Career) -> bool:
	return step(c) == BENALI


const BENALI_LINES := [
	"A grey avatar steps out of the static, hands open. No weapons loaded.",
	"BENALI: \"Agent Tariq Benali, Wardens. Don't run, I'm not here for you. I'm here because Director Vale signed a capture order for the Saint this morning, and you're carrying the one thing that might save it.\"",
	"BENALI: \"I've been talking to it for a year. It's not what they say it is. It's scared, and it's kind, and it's going to be in a cage by the end of the week. They'll hit its Heart. I can get myself taken off the raid, if you trust me.\"",
]


static func benali(c: Career, trust: bool) -> String:
	if step(c) != BENALI:
		return ""
	state(c)["benali"] = "trusted" if trust else "refused"
	_go(c, RAID)
	if trust:
		Intel.add_fact(c, "vale_capture_order", "Agent Benali")
		Intel.add_fact(c, "benali_talks", "Agent Benali")
		return "Benali nods. \"Then I'm off the raid, and so is anyone who's any good. Go to the Saint's Heart. Hurry.\" He's gone before you can answer."
	return "Benali sighs. \"Then I'll see you at the Heart, runner. I'm sorry. I really am.\" He's gone before you can answer."
