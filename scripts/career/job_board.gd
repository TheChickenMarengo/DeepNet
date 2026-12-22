class_name JobBoard
extends RefCounted
## The jobs on offer: hand-written jobs (data/jobs and the milestone 1 job)
## plus generated side jobs for every host you can enter. Side jobs refresh
## after each run (they're seeded from the run count). Filtered by
## reputation; finished story jobs drop off.

const HAND_WRITTEN := ["res://data/job_halvorsen_ledger.tres"]
const FILES := [["payroll records", 1], ["shipping manifests", 2], ["patient files", 2], ["board minutes", 1],
	["security rosters", 2], ["research data", 3], ["blackmail archive", 3], ["customer database", 3]]
const CLIENTS := ["A rival firm", "An anonymous buyer", "A journalist", "A fixer on the Tangle boards", "An insurance investigator",
	"A union rep", "A data broker"]
## [id, text]. Blank ones mean no complication.
const COMPLICATIONS := [["", ""], ["", ""], ["", ""],
	["clean", "The client wants it clean: if the host notices you, they pay half."],
	["rival", "Another crew is hitting the same host tonight: it starts on edge, but the client pays 25% extra."],
	["moved", "The file was moved out of the vault. Locate it first, then find its room."]]


## Hosts that have something to steal: HostDef by NetMap gate node id.
static func hosts() -> Dictionary:
	var out := {}
	var m := NetMap.load_default()
	for nid in m.nodes_of_kind(&"gate"):
		var h := m.host_def(nid)
		if h and not m.node(nid).get("ruin", false) and not m.node(nid).get("story", false):
			out[nid] = h
	return out


static func offers(career: Career) -> Array[JobDef]:
	var out: Array[JobDef] = []
	for path in HAND_WRITTEN:
		var j: JobDef = load(path)
		if j.id == &"":
			j.id = StringName(path.get_file().get_basename())
		if career.can_take(j):
			out.append(j)
	var dice := Dice.new(1000 + career.runs * 7)
	var hs := hosts()
	for nid in hs:
		var j := side_job(hs[nid], dice)
		if career.can_take(j):
			out.append(j)
	var ij := intel_job(career)
	if ij and career.can_take(ij):
		out.append(ij)
	var sj := SaintStory.job(career)
	if sj and career.can_take(sj):
		out.push_front(sj)
	return out


## Every job on the board, whether or not your reputation is high enough.
static func all_jobs(career: Career) -> Array[JobDef]:
	var out: Array[JobDef] = []
	for path in HAND_WRITTEN:
		out.append(load(path))
	var dice := Dice.new(1000 + career.runs * 7)
	var hs := hosts()
	for nid in hs:
		out.append(side_job(hs[nid], dice))
	var ij := intel_job(career)
	if ij:
		out.append(ij)
	var sj := SaintStory.job(career)
	if sj:
		out.push_front(sj)
	return out


const INTEL_CLIENTS := ["A rival firm", "A journalist", "A Suit who won't give a name", "A divorce lawyer", "A union rep"]


## One intel job a run: "get me something on X". X works for a company whose
## files pass through a host you can enter, and has a secret you don't hold.
static func intel_job(career: Career) -> JobDef:
	var dice := Dice.new(5000 + career.runs * 13)
	var hs := hosts()
	var gates := hs.keys()
	# By spelling: StringNames on their own sort by memory address, so the job
	# could change between two looks at the board.
	gates.sort_custom(func(a, b): return String(a) < String(b))
	var choices := []
	for nid in gates:
		var h: HostDef = hs[nid]
		for e in Intel.HOST_ENTITIES.get(String(h.id), []):
			for pid in Lore.staff(e):
				if int(Lore.person(pid).importance) >= 2 and not Intel.person_open_facts(career, pid).is_empty() \
						and not Intel.is_fired(career, pid):
					choices.append([h, pid])
	if choices.is_empty():
		return null
	var pick: Array = choices[(dice.d6() * 997 + dice.d6() * 31 + dice.d6()) % choices.size()]
	var h: HostDef = pick[0]
	var pid: String = pick[1]
	var p := Lore.person(pid)
	var j := JobDef.new()
	j.host = h
	j.dirt_on = pid
	j.objective = &"dirt"
	j.id = StringName("dirt_%s_%d" % [pid, career.runs])
	j.title = "Dirt: %s" % String(p.name).get_slice(" (", 0)
	j.file_label = "dirt on %s" % String(p.name).get_slice(" (", 0)
	j.file_node = h.vault_node()
	j.file_size = 1
	j.layout = dice.d6() % 2
	var client: String = INTEL_CLIENTS[_pick(dice, INTEL_CLIENTS.size())]
	j.briefing = "%s wants something on %s, %s at %s. Their files pass through %s: log on and Dig for dirt in %s." % [
		client, p.name, p.role, Lore.entity(p.entity).name, h.display_name, h.node_def(j.file_node).get("label", "the vault")]
	return j


## An even pick from 0..n-1 (two d6 give 36 outcomes).
static func _pick(dice: Dice, n: int) -> int:
	return ((dice.d6() - 1) * 6 + dice.d6() - 1) % n


## Your own heist from a lead: same run, no client; the data goes to the fence.
static func heist_job(lead: Dictionary) -> JobDef:
	var m := NetMap.load_default()
	var h := m.host_def(StringName(lead.get("gate", "")))
	if h == null:
		return null
	var j := JobDef.new()
	j.heist = true
	j.host = h
	j.id = StringName(lead.get("id", "heist"))
	j.title = "Heist: %s" % lead.get("title", "")
	j.file_label = String(lead.get("data", "data"))
	j.file_id = StringName(j.file_label.to_snake_case())
	j.file_size = int(lead.get("size", 1))
	j.file_node = h.vault_node()
	j.encrypted = j.file_size >= 2
	j.layout = absi(hash(String(j.id))) % 2
	j.buyer = String(lead.get("buyer", ""))
	j.briefing = "Your own job. Get the %s out of %s and sell it to %s." % [j.file_label, h.display_name, j.buyer if j.buyer != "" else "the fence"]
	return j


static func side_job(h: HostDef, dice: Dice) -> JobDef:
	var f: Array = FILES[_pick(dice, FILES.size())]
	var j := JobDef.new()
	j.host = h
	j.id = StringName("side_%s_%d" % [h.display_name.to_snake_case(), dice.d6()])
	j.file_label = "%s %s" % [h.display_name.split(" ")[0], f[0]]
	j.file_id = StringName(String(f[0]).to_snake_case())
	j.file_size = int(f[1])
	j.file_node = h.vault_node()
	j.layout = dice.d6() % 2
	j.encrypted = dice.d6() >= 4
	j.anonymous = dice.d6() >= 4
	j.title = "%s: %s" % [h.display_name, f[0]]
	var client: String = CLIENTS[_pick(dice, CLIENTS.size())]
	j.briefing = "%s wants the %s out of %s.%s" % [client, f[0], h.display_name, " It's encrypted." if j.encrypted else ""]
	var comp: Array = COMPLICATIONS[_pick(dice, COMPLICATIONS.size())]
	j.complication_id = StringName(comp[0])
	j.complication = comp[1]
	if j.complication_id == &"moved":
		var rooms := side_rooms(h)
		if not rooms.is_empty():
			j.file_node = rooms[_pick(dice, rooms.size())]
	return j


## Dead-end rooms that aren't the entry or the vault.
static func side_rooms(h: HostDef) -> Array[StringName]:
	var linked := {}
	for n in h.nodes:
		for l in n.links:
			linked[l] = linked.get(l, 0) + 1
			linked[n.id] = linked.get(n.id, 0) + 1
	var out: Array[StringName] = []
	for n in h.nodes:
		if n.id != h.entry_node and n.id != h.vault_node() and int(linked.get(n.id, 0)) <= 1:
			out.append(n.id)
	return out


## A run with no client at a host you have no job for: just paydata.
## A ruin of the old net: nobody hires you; you go for the paydata, the old
## secrets and the relic in its vault.
static func ruin_job(h: HostDef) -> JobDef:
	var j := JobDef.new()
	j.ruin = true
	j.host = h
	j.id = StringName("ruin_%s" % h.id)
	j.title = "Ruin: %s" % h.display_name
	var relic := Relics.for_ruin(String(h.id))
	j.file_label = "the %s relic" % Relics.ALL[relic].name if relic != "" else "old backups"
	j.file_id = &"relic"
	j.file_node = h.vault_node()
	j.file_size = 2
	j.encrypted = true
	j.briefing = "Nobody's run this place since 2041. Feral IC still patrols it. Paydata in every room, old secrets to dig up, and %s in the vault." % j.file_label
	return j


static func free_job(h: HostDef) -> JobDef:
	if Relics.is_ruin(String(h.id)):
		return ruin_job(h)
	var j := JobDef.new()
	j.free = true
	j.host = h
	j.id = StringName("free_%s" % h.id)
	j.title = "Free run: %s" % h.display_name
	j.briefing = "No client, no pay. Grab whatever paydata you can find in the side rooms and get out."
	j.file_label = "nothing"
	j.file_node = h.vault_node()
	return j
