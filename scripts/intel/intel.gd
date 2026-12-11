class_name Intel
extends RefCounted
## Dirt: facts you dig up about the people and companies in the lore bible,
## and what you do with them (sell, blackmail, leak), plus how much each
## company hates you (heat). Pure rules on a Career; all state lives in
## career.flags so it saves with everything else.
##
## flags["dossier"]   fact id -> {from, run, used}   used: "", sold, leaked, blackmailed, burned
## flags["heat"]      entity id -> 0..10
## flags["messages"]  [{from, text, run}] newest first
## flags["tribute"]   [{person, amount, runs_left}]
## flags["fired"]     [person id]

const TIER_VALUE := {"public": 0, "private": 1, "damaging": 2, "explosive": 3}
const TIER_PRICE := {"public": 20, "private": 150, "damaging": 450, "explosive": 1200}
const TIER_NAMES := {"public": "Public", "private": "Private", "damaging": "Damaging", "explosive": "Explosive"}
const HEAT_MAX := 10
## Heat at which a company is out to get you: its hosts start hot and it
## puts a bounty out (owner decided: never worse than that outside a run).
const BOUNTY_HEAT := 8
const FENCE_RATE := 0.6
const BROKER_RATE := 1.0
const MEDIA_RATE := 1.4
const RIVAL_RATE := 2.0
const BROKER_SELL_RATE := 1.5
const TRIBUTE_RUNS := 4
const PASSWORD_DICE := 4
const PUBLIC_RECORDS_PRICE := 25
const MESSAGES_KEPT := 20

## Whose dirt sits in which host: the host's own company, and the companies
## whose files pass through it.
const HOST_ENTITIES := {
	"kessler_mori": ["kessler_mori", "orbital_loans", "signal_nine", "mother_of_pearl", "the_broker"],
	"redline": ["redline", "valcourt", "nine_lives", "synapse_plus"],
	"rustjaw": ["rustjaw", "lucky8", "halberd", "pawn_data"],
	"ruin_commons": ["old_net", "deed_registry", "koba_noodle"],
	"ruin_friendloop": ["old_net", "valcourt", "wardens"],
	"ruin_mutual": ["old_net", "kessler_mori", "orbital_loans"],
	"registry": ["deed_registry", "wardens", "civic_transit"],
	"saint_heart": ["wire_saint", "wardens", "old_net"],
}


# --- the dossier ---------------------------------------------------------------

static func dossier(c: Career) -> Dictionary:
	if not c.flags.has("dossier"):
		c.flags["dossier"] = {}
	return c.flags["dossier"]


static func has_fact(c: Career, id: String) -> bool:
	return dossier(c).has(id)


## Adds a fact. Returns the ids that are new to you: the fact itself, plus any
## connection whose two halves you now hold.
static func add_fact(c: Career, id: String, from: String) -> Array:
	var out := []
	if Lore.fact(id).is_empty() or has_fact(c, id):
		return out
	dossier(c)[id] = {"from": from, "run": c.runs, "used": ""}
	out.append(id)
	for con in Lore.connections():
		if has_fact(c, con.reveal.id):
			continue
		var all := true
		for need in con.needs:
			if not has_fact(c, need):
				all = false
		if all:
			dossier(c)[con.reveal.id] = {"from": "Put together from two facts", "run": c.runs, "used": ""}
			out.append(con.reveal.id)
	return out


static func used(c: Career, id: String) -> String:
	return String(dossier(c).get(id, {}).get("used", ""))


static func usable(c: Career, id: String) -> bool:
	return has_fact(c, id) and used(c, id) == "" and tier(id) != "public"


static func tier(id: String) -> String:
	return String(Lore.fact(id).get("tier", "public"))


# --- who it's about ------------------------------------------------------------

## {person, entity}: who a fact is about. Entity facts have no person;
## connections are about the person in their first half.
static func subject(id: String) -> Dictionary:
	match Lore.fact_kind(id):
		"person":
			var pid := Lore.fact_owner(id)
			return {"person": pid, "entity": String(Lore.person(pid).entity)}
		"entity":
			return {"person": "", "entity": Lore.fact_owner(id)}
		"connection":
			return subject(String(Lore.connection(Lore.fact_owner(id)).needs[0]))
	return {"person": "", "entity": ""}


static func importance(id: String) -> int:
	var s := subject(id)
	if s.person != "":
		return int(Lore.person(s.person).importance)
	var e := Lore.entity(s.entity)
	return 5 if String(e.get("type", "")) in ["corp", "public", "agency"] else 3


static func price(id: String) -> int:
	return int(round(TIER_PRICE[tier(id)] * (1.0 + 0.25 * importance(id)) / 10.0)) * 10


# --- selling -------------------------------------------------------------------

## Who'll pay for a fact, best first: [{id, name, rate, price, kind}].
## kind: fence, broker, media, rival.
static func buyers(c: Career, id: String) -> Array:
	var s := subject(id)
	var base := price(id)
	var out := []
	for e in Lore.entity(s.entity).get("rivals", []):
		var r := Lore.entity(e)
		if String(r.get("type", "")) in ["corp", "public", "agency", "gang"] and heat(c, e) < BOUNTY_HEAT:
			out.append({"id": e, "name": String(r.name), "rate": RIVAL_RATE, "kind": "rival"})
	if TIER_VALUE[tier(id)] >= 2 and s.entity != "signal_nine":
		out.append({"id": "signal_nine", "name": "Signal Nine (it'll be news)", "rate": MEDIA_RATE, "kind": "media"})
	if s.entity != "the_broker" and String(dossier(c).get(id, {}).get("from", "")) != "Bought from the Broker":
		out.append({"id": "the_broker", "name": "The Broker", "rate": BROKER_RATE, "kind": "broker"})
	out.append({"id": "pawn_data", "name": "Pawn // Data (the fence)", "rate": FENCE_RATE, "kind": "fence"})
	for b in out:
		b["price"] = int(round(base * b.rate / 10.0)) * 10
	out.sort_custom(func(a, b): return a.price > b.price)
	return out


static func sell(c: Career, id: String, buyer_id: String) -> int:
	if not usable(c, id):
		return 0
	for b in buyers(c, id):
		if b.id != buyer_id:
			continue
		dossier(c)[id].used = "sold"
		c.credits += int(b.price)
		var e := String(subject(id).entity)
		if b.kind == "rival":
			add_heat(c, e, 1)
		elif b.kind == "media":
			_go_public(c, id)
		return int(b.price)
	return 0


# --- leaking -------------------------------------------------------------------

## Put it out for free: the tickers run it, the company hates you, the street
## respects you, and small fish get fired.
static func leak(c: Career, id: String) -> String:
	if not usable(c, id):
		return ""
	dossier(c)[id].used = "leaked"
	var what := _go_public(c, id)
	if TIER_VALUE[tier(id)] >= 2:
		c.reputation += 1
	return what


static func _go_public(c: Career, id: String) -> String:
	var s := subject(id)
	var e := Lore.entity(s.entity)
	var t: int = TIER_VALUE[tier(id)]
	add_heat(c, s.entity, t + 1)
	var headline := "%s // %s" % [String(e.get("name", "?")).to_upper(), String(Lore.fact(id).text)]
	if t >= 2:
		Trade.scandal(c, s.entity)     # the markets react
	var news: Array = c.flags.get("news", [])
	news.push_front(headline)
	c.flags["news"] = news.slice(0, 6)
	var what := "The tickers run it."
	if s.person != "" and t >= 2 and int(Lore.person(s.person).importance) <= 3 and not is_fired(c, s.person):
		var fired: Array = c.flags.get("fired", [])
		fired.append(s.person)
		c.flags["fired"] = fired
		what += " %s is fired." % String(Lore.person(s.person).name)
	for r in e.get("rivals", []):
		message(c, String(Lore.entity(r).get("name", r)), "We saw the news about %s. Nicely done. If you find more, we pay well." % e.get("name", "them"))
		break
	return what


static func is_fired(c: Career, person: String) -> bool:
	return (c.flags.get("fired", []) as Array).has(person)


# --- blackmail -----------------------------------------------------------------

## Who you'd be leaning on: the person the fact is about, or the company's head.
static func blackmail_target(id: String) -> String:
	var s := subject(id)
	return s.person if s.person != "" else String(Lore.entity(s.entity).get("leader", ""))


## The host you'd get a password for, or "" if their company has none.
static func target_host(id: String) -> String:
	var e := String(Lore.person(blackmail_target(id)).get("entity", ""))
	return e if HOST_ENTITIES.has(e) else ""


## What you can demand: [{id, label}].
static func demands(id: String) -> Array:
	var p := price(id)
	var out := [
		{"id": "credits", "label": "Credits now (%d)" % int(p * 1.5)},
		{"id": "tribute", "label": "A cut every run (%d × %d runs)" % [int(p * 0.4), TRIBUTE_RUNS]},
	]
	if target_host(id) != "":
		out.append({"id": "password", "label": "A way into their host (+%d dice to log on)" % PASSWORD_DICE})
	var guards := SecurityDeckers.host_of(blackmail_target(id))
	if guards != "":
		out.append({"id": "stand_down", "label": "Stand down: stay offline during your next run at %s" % SecurityDeckers.place_name(guards)})
	return out


static func can_blackmail(c: Career, id: String) -> bool:
	var who := blackmail_target(id)
	return usable(c, id) and who != "" and not is_fired(c, who) and Lore.person(who).get("entity") != "wire_saint" \
		and not String(Lore.person(who).get("entity")) in ["mother_of_pearl", "ghost_channel"]


## Your dice: how bad the fact is (×2) plus Data Brokerage. Theirs: how
## important they are, how much you ask, and how much they already hate you.
static func pressure_pool(c: Career, id: String) -> int:
	return TIER_VALUE[tier(id)] * 2 + c.decker.data_brokerage


static func resist_pool(c: Career, id: String, demand: String) -> int:
	var who := blackmail_target(id)
	var e := String(Lore.person(who).get("entity", ""))
	return int(Lore.person(who).get("importance", 1)) + (0 if demand == "credits" else 1) + int(heat(c, e) / 3.0) + 1


## A rough read for the screen: "likely", "even" or "risky".
static func odds_word(c: Career, id: String, demand: String) -> String:
	var d := pressure_pool(c, id) - resist_pool(c, id, demand)
	return "likely to pay" if d >= 3 else ("could go either way" if d >= 0 else "risky")


## Leans on them. Returns {reaction, text, credits}: reaction is paid,
## bargained, called_bluff or retaliated.
static func blackmail(c: Career, id: String, demand: String, dice: Dice) -> Dictionary:
	var res := {"reaction": "", "text": "", "credits": 0}
	if not can_blackmail(c, id):
		return res
	var who := blackmail_target(id)
	var person := Lore.person(who)
	var e := String(person.entity)
	var you := dice.roll(pressure_pool(c, id), 4).successes
	var them := dice.roll(resist_pool(c, id, demand), 4).successes
	var net := you - them
	var p := price(id)
	var pname := String(person.name)
	if net >= 0:
		var full := net >= 2
		res.reaction = "paid" if full else "bargained"
		dossier(c)[id].used = "blackmailed"
		add_heat(c, e, 1 if full else 2)
		match demand:
			"credits":
				res.credits = int(p * 1.5) if full else int(p * 0.75)
				c.credits += res.credits
				res.text = "%s pays %d Credits%s." % [pname, res.credits, "" if full else " after haggling you down"]
			"tribute":
				var runs := TRIBUTE_RUNS if full else TRIBUTE_RUNS / 2
				var t: Array = c.flags.get("tribute", [])
				t.append({"person": who, "amount": int(p * 0.4), "runs_left": runs})
				c.flags["tribute"] = t
				res.text = "%s agrees to pay %d Credits after each of your next %d runs." % [pname, int(p * 0.4), runs]
			"stand_down":
				var sd: Dictionary = c.flags.get("stand_down", {})
				sd[SecurityDeckers.host_of(who)] = c.runs
				c.flags["stand_down"] = sd
				res.text = "%s agrees to stay offline during your next run at %s." % [pname, SecurityDeckers.place_name(SecurityDeckers.host_of(who))]
			"password":
				var host := target_host(id)
				var dice_n := PASSWORD_DICE if full else PASSWORD_DICE / 2
				c.add_password(host, "log_on", dice_n, "%s's access" % pname)
				res.text = "%s sends you their access to %s: +%d dice to log on there." % [pname, Lore.entity(host).name, dice_n]
		message(c, pname, "Fine. You'll get what you asked for. Don't contact me again." if full else "Half. That's all you get. Then we're done.")
	elif net >= -2:
		res.reaction = "called_bluff"
		dossier(c)[id].used = "burned"
		add_heat(c, e, 1)
		res.text = "%s calls your bluff. You can still sell or leak it, but they won't pay." % pname
		message(c, pname, "Do your worst. Nobody will believe you.")
	else:
		res.reaction = "retaliated"
		dossier(c)[id].used = "burned"
		add_heat(c, e, 4)
		res.text = "%s goes to %s. They've put a price on your persona: their hosts will be waiting for you." % [pname, Lore.entity(e).name]
		message(c, String(Lore.entity(e).name), "We know who you are, %s. Every door of ours is watching for you now." % c.name)
	return res


## After each run: tribute comes in and old grudges cool.
static func after_run(c: Career) -> PackedStringArray:
	var lines: PackedStringArray = []
	var keep := []
	for t in c.flags.get("tribute", []):
		if is_fired(c, t.person):
			continue
		c.credits += int(t.amount)
		lines.append("%s paid you %d Credits." % [Lore.person(t.person).name, int(t.amount)])
		t.runs_left = int(t.runs_left) - 1
		if t.runs_left > 0:
			keep.append(t)
	c.flags["tribute"] = keep
	var h: Dictionary = c.flags.get("heat", {})
	for e in h.keys():
		h[e] = int(h[e]) - 1
		if h[e] <= 0:
			h.erase(e)
	return lines


# --- heat ----------------------------------------------------------------------

static func heat(c: Career, entity: String) -> int:
	return int((c.flags.get("heat", {}) as Dictionary).get(entity, 0))


static func add_heat(c: Career, entity: String, n: int) -> void:
	if entity == "" or Lore.entity(entity).is_empty():
		return
	var h: Dictionary = c.flags.get("heat", {})
	var before := int(h.get(entity, 0))
	h[entity] = clampi(before + n, 0, HEAT_MAX)
	c.flags["heat"] = h
	if before < BOUNTY_HEAT and h[entity] >= BOUNTY_HEAT:
		Trade.security_scare(c)
		message(c, "Static Lounge", "Word is %s has put a bounty on you. Their hosts will be on alert the moment you log on." % Lore.entity(entity).name)


## Where a host's security tally starts because its company hates you.
static func start_tally(c: Career, host_id: StringName) -> int:
	return int(heat(c, String(host_id)) / 2.0)


static func has_bounty(c: Career, entity: String) -> bool:
	return heat(c, entity) >= BOUNTY_HEAT


# --- messages ------------------------------------------------------------------

static func message(c: Career, from: String, text: String) -> void:
	var m: Array = c.flags.get("messages", [])
	m.push_front({"from": from, "text": text, "run": c.runs})
	c.flags["messages"] = m.slice(0, MESSAGES_KEPT)


static func messages(c: Career) -> Array:
	return c.flags.get("messages", [])


# --- where dirt comes from -----------------------------------------------------

## Facts you could still dig up about these companies, worst-kept first.
static func open_facts(c: Career, entities: Array, min_tier := 1) -> Array:
	var out := []
	for e in entities:
		for f in Lore.entity(e).get("facts", []):
			if TIER_VALUE[f.tier] >= min_tier and not has_fact(c, f.id):
				out.append(f.id)
		for pid in Lore.staff(e):
			for f in Lore.person(pid).facts:
				if TIER_VALUE[f.tier] >= min_tier and not has_fact(c, f.id):
					out.append(f.id)
	return out


## Dirt in a host: node id -> fact id. One stash per room past the entry;
## the deeper the room, the worse the secret. Seeded by the run count.
static func host_dirt(c: Career, host: HostDef, job: JobDef = null) -> Dictionary:
	var out := {}
	var pool := open_facts(c, HOST_ENTITIES.get(String(host.id), []))
	if job != null and job.dirt_on != "":
		# An intel job: their worst open secret waits in the job's room.
		var theirs := person_open_facts(c, job.dirt_on)
		if theirs.is_empty():
			# You already know their secrets: the client still wants the proof.
			for f in Lore.person(job.dirt_on).get("facts", []):
				if f.tier != "public":
					theirs.append(f.id)
		if not theirs.is_empty():
			out[job.file_node] = theirs[-1]
			pool.erase(theirs[-1])
	if pool.is_empty():
		return out
	var d := Dice.new(absi(hash(String(host.id) + str(c.runs))) % 100000 + 1)
	_shuffle(pool, d)
	pool.sort_custom(func(a, b): return TIER_VALUE[tier(a)] < TIER_VALUE[tier(b)])
	var rooms := []
	for n in host.nodes:
		if n.id != host.entry_node and not out.has(n.id):
			rooms.append(n.id)
	rooms.sort_custom(func(a, b): return host.path_between(host.entry_node, a).size() < host.path_between(host.entry_node, b).size())
	var n := mini(rooms.size(), pool.size())
	for i in n:
		# Spread the rooms over the pool so the deepest gets the worst.
		var j := int(floor(float(i + 1) / n * pool.size())) - 1
		out[rooms[i]] = pool[clampi(j, 0, pool.size() - 1)]
	return out


## A person's secrets you don't have yet, mildest first.
static func person_open_facts(c: Career, person: String) -> Array:
	var out := []
	for f in Lore.person(person).get("facts", []):
		if f.tier != "public" and not has_fact(c, f.id):
			out.append(f.id)
	out.sort_custom(func(a, b): return TIER_VALUE[tier(a)] < TIER_VALUE[tier(b)])
	return out


## Three facts the Broker has for sale this run.
static func broker_stock(c: Career) -> Array:
	var all := []
	for e in Lore.entities():
		if e != "the_broker":
			all.append(e)
	# The run's three are picked from every secret (held or not), so buying one
	# doesn't reshuffle the rest; what you already know just drops off.
	var pool := []
	for f in Lore.all_fact_ids():
		var k := Lore.fact_kind(f)
		if k == "connection" or not all.has(String(subject(f).entity)):
			continue
		if TIER_VALUE[tier(f)] >= 1 and TIER_VALUE[tier(f)] <= 2:
			pool.append(f)
	pool.sort()
	var d := Dice.new(absi(hash("broker" + str(c.runs))) % 100000 + 1)
	_shuffle(pool, d)
	return pool.slice(0, 3).filter(func(f): return not has_fact(c, f))


static func broker_price(id: String) -> int:
	return int(round(price(id) * BROKER_SELL_RATE / 10.0)) * 10


## Gossip in a chat room: one private fact per room per run, free.
static func gossip(c: Career, room: String) -> String:
	if c.has_item("gossip", "%s_%d" % [room, c.runs]):
		return ""
	var all := Lore.entities().keys()
	var pool := open_facts(c, all, 1).filter(func(f): return tier(f) == "private")
	if pool.is_empty():
		return ""
	return pool[absi(hash(room + str(c.runs))) % pool.size()]


## The Archivist: every public fact about a company and its people.
static func public_records(c: Career, entity: String) -> int:
	var n := 0
	for f in Lore.entity(entity).get("facts", []):
		if f.tier == "public" and add_fact(c, f.id, "Public records").size() > 0:
			n += 1
	for pid in Lore.staff(entity):
		for f in Lore.person(pid).facts:
			if f.tier == "public" and add_fact(c, f.id, "Public records").size() > 0:
				n += 1
	return n


static func _shuffle(a: Array, d: Dice) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := (d.d6() * 1000 + d.d6() * 100 + d.d6() * 10 + d.d6()) % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
