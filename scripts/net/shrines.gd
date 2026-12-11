class_name Shrines
extends RefCounted
## The Wire Saint's shrines in the Dead Zone. Leave an offering (a secret,
## or Credits) and ask a favour, once per run across all shrines:
## cool a company's heat, learn a host's layout, or be shown the way to the
## ruins (every Dead Zone node found, and a hint).

const CREDIT_OFFERING := 400
const COOL := 4


static func used_this_run(c: Career) -> bool:
	return c.has_item("shrine", str(c.runs))


## Secrets the Saint would take: private or worse, not yet used.
static func secret_offerings(c: Career) -> Array:
	var out := []
	for f in Intel.dossier(c):
		if Intel.usable(c, f):
			out.append(f)
	return out


## Pays the offering. Returns false if you can't.
static func offer(c: Career, secret: String) -> bool:
	if used_this_run(c):
		return false
	if secret != "":
		if not Intel.usable(c, secret):
			return false
		Intel.dossier(c)[secret].used = "offered"
	elif not c.spend(CREDIT_OFFERING):
		return false
	c.add_item("shrine", str(c.runs))
	return true


static func cool(c: Career, entity: String) -> int:
	var before := Intel.heat(c, entity)
	Intel.add_heat(c, entity, -COOL)
	return before - Intel.heat(c, entity)


static func reveal_layout(c: Career, host_id: String) -> void:
	c.add_item("intel", host_id)


static func show_the_way(c: Career, map: NetMap) -> int:
	var n := 0
	for nid in map.nodes_in(&"deadzone"):
		if not c.discovered.has(nid):
			c.discovered[nid] = true
			n += 1
	c.add_item("tips", "The Wire Saint: the Commons is the gentlest ruin; Meridian Mutual the most dangerous. A Warden hunts there.")
	return n
