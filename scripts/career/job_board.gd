class_name JobBoard
extends RefCounted
## The jobs on offer: hand-written jobs (data/jobs and the milestone 1 job)
## plus generated side jobs for every host you can enter. Side jobs refresh
## after each run (they're seeded from the run count). Filtered by
## reputation; finished story jobs drop off.

const HAND_WRITTEN := ["res://data/job_halvorsen_ledger.tres"]
const FILES := [["payroll records", 1], ["shipping manifests", 2], ["patient files", 2], ["board minutes", 1],
	["security rosters", 2], ["research data", 3], ["blackmail archive", 3], ["customer database", 3]]
const CLIENTS := ["A rival firm", "An anonymous buyer", "A journalist", "A fixer in the Sprawl", "An insurance investigator",
	"A union rep", "A data broker"]
const COMPLICATIONS := ["", "", "The client wants it clean: no alarms.", "Someone else is hitting the same host tonight.",
	"The file may have been moved since the tip came in."]


## Hosts that have something to steal: HostDef by NetMap gate node id.
static func hosts() -> Dictionary:
	var out := {}
	var m := NetMap.load_default()
	for nid in m.nodes_of_kind(&"gate"):
		var h := m.host_def(nid)
		if h:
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
	return out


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
	j.complication = COMPLICATIONS[(dice.d6() + dice.d6()) % COMPLICATIONS.size()]
	return j
