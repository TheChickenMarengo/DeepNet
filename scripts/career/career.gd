class_name Career
extends RefCounted
## One decker's career between runs: who you are, your deck, Credits, karma,
## reputation, the programs you own, what you've done and found. Saved and
## loaded as a plain dictionary (SaveGame). Rules numbers: CareerRules.

const VERSION := 1

var name := "Runner"
var decker := DeckerDef.new()
var deck := DeckDef.new()
var look: PersonaLook = PersonaLook.default_look()
var credits := CareerRules.START_CREDITS
var karma := 0
var reputation := 0
## Programs you own (id -> rating). The deck's loaded programs are a subset.
var owned := {}
var body_damage := 0
var persona_damage := 0
var runs := 0
var finished_jobs: Array[StringName] = []
var flags := {}
var discovered := {}            # DeepNet nodes found
var leads: Array[Dictionary] = []
var hardcore := false
var slot := -1                  # save slot, -1 if never saved


## A new decker from creation: point-buy stats and a starting deck kind.
static func create(p_name: String, p_decker: DeckerDef, deck_kind: StringName, p_look: PersonaLook = null) -> Career:
	var c := Career.new()
	c.name = p_name.strip_edges() if p_name.strip_edges() != "" else "Runner"
	c.decker = p_decker.duplicate()
	c.deck = CareerRules.starting_deck(deck_kind)
	if p_look:
		c.look = p_look.copy()
	for p in c.deck.programs:
		c.owned[p.id] = p.rating
	return c


# --- money and karma ------------------------------------------------------------

func can_afford(price: int) -> bool:
	return price >= 0 and credits >= price


func spend(price: int) -> bool:
	if not can_afford(price):
		return false
	credits -= price
	return true


## Buy a program you don't own, or raise one you do. Ratings 1–Core.
func buy_program(id: StringName, rating: int) -> bool:
	if rating < 1 or rating > deck.core:
		return false
	var have: int = owned.get(id, 0)
	if rating <= have:
		return false
	if not spend(CareerRules.upgrade_price(have, rating)):
		return false
	owned[id] = rating
	for p in deck.programs:
		if p.id == id:
			p.rating = rating
	return true


## Load an owned program on the deck (memory = Core) or take it off.
func load_program(id: StringName) -> bool:
	if not owned.has(id) or deck.programs.size() >= deck.core:
		return false
	for p in deck.programs:
		if p.id == id:
			return false
	var pd := ProgramDef.new()
	pd.id = id
	pd.rating = owned[id]
	deck.programs.append(pd)
	return true


func unload_program(id: StringName) -> bool:
	for i in deck.programs.size():
		if deck.programs[i].id == id:
			deck.programs.remove_at(i)
			return true
	return false


func is_loaded(id: StringName) -> bool:
	for p in deck.programs:
		if p.id == id:
			return true
	return false


func raise_core() -> bool:
	if deck.core >= CareerRules.RATING_MAX:
		return false
	if not spend(CareerRules.core_price(deck.core + 1, decker.electronics)):
		return false
	deck.core += 1
	return true


## Raise Armor, Evasion, Mask or Sensors by one (each at most Core; total at most Core × 3).
func raise_stat(stat: StringName) -> bool:
	if not [&"armor", &"evasion", &"mask", &"sensors"].has(stat):
		return false
	var next: int = int(deck.get(stat)) + 1
	if next > deck.core or deck.armor + deck.evasion + deck.mask + deck.sensors + 1 > deck.core * 3:
		return false
	if not spend(CareerRules.stat_price(next, decker.electronics)):
		return false
	deck.set(stat, next)
	return true


## Spend karma on a skill or attribute.
func train(stat: StringName) -> bool:
	var is_skill := CareerRules.SKILLS.has(stat)
	if not is_skill and not CareerRules.ATTRIBUTES.has(stat):
		return false
	var next: int = int(decker.get(stat)) + 1
	if next > CareerRules.RATING_MAX:
		return false
	var cost := CareerRules.skill_cost(next) if is_skill else CareerRules.attribute_cost(next)
	if karma < cost:
		return false
	karma -= cost
	decker.set(stat, next)
	return true


func heal_price() -> int:
	return CareerRules.heal_price(body_damage)


func repair_price() -> int:
	return CareerRules.repair_price(persona_damage, decker.electronics)


func heal() -> bool:
	if body_damage == 0 or not spend(heal_price()):
		return false
	body_damage = 0
	return true


func repair() -> bool:
	if persona_damage == 0 or not spend(repair_price()):
		return false
	persona_damage = 0
	return true


## Avatar licence (0 Street, 1 Licensed, 2 Charter): how much of your look
## the DeepNet lets you show. Prices by level.
const LICENCE_PRICES := [0, 2500, 9000]


func licence() -> int:
	return int(flags.get("licence", 0))


func buy_licence() -> bool:
	var next := licence() + 1
	if next >= LICENCE_PRICES.size() or not spend(LICENCE_PRICES[next]):
		return false
	flags["licence"] = next
	return true


# --- what you've found ------------------------------------------------------------

## A set-like list stored in flags (read info nodes, asked questions, caches...).
func has_item(key: String, item: String) -> bool:
	return (flags.get(key, []) as Array).has(item)


func add_item(key: String, item: String) -> bool:
	var a: Array = flags.get(key, [])
	if a.has(item):
		return false
	a.append(item)
	flags[key] = a
	return true


func add_lead(lead: Dictionary) -> bool:
	if has_item("heists_done", String(lead.get("id", ""))):
		return false      # already pulled off; the tip is stale
	for l in leads:
		if l.get("id") == lead.get("id"):
			return false
	leads.append(lead.duplicate(true))
	return true


func remove_lead(id: String) -> void:
	for i in leads.size():
		if String(leads[i].get("id", "")) == id:
			leads.remove_at(i)
			return


func add_password(host: String, op: String, dice: int, label: String) -> bool:
	var pw: Dictionary = flags.get("passwords", {})
	if pw.has(host) and int(pw[host].dice) >= dice:
		return false
	pw[host] = {"op": op, "dice": dice, "label": label}
	flags["passwords"] = pw
	return true


## Extra dice your passwords give on a host, op -> dice.
func bonus_dice(host_id: StringName) -> Dictionary:
	var pw: Dictionary = flags.get("passwords", {})
	var out := {}
	if pw.has(String(host_id)):
		out[StringName(pw[String(host_id)].op)] = int(pw[String(host_id)].dice)
	if Relics.has(self, "ghostkey"):
		out[&"log_on"] = int(out.get(&"log_on", 0)) + 1
	return out


func has_intel(host_id: StringName) -> bool:
	return has_item("intel", String(host_id))


## Stolen data you haven't sold yet: [{label, grade, size}].
func loot() -> Array:
	return flags.get("loot", [])


## Paydata has a fixed value; stolen files go by the fence's rate.
func loot_price(item: Dictionary) -> int:
	if item.has("value"):
		return int(item.value)
	return CareerRules.fence_price(int(item.grade), int(item.size), decker.data_brokerage)


func add_paydata(host: HostDef, units: int) -> void:
	var a: Array = loot()
	a.append({"label": "%d unit%s of %s paydata" % [units, "s" if units != 1 else "", host.display_name], "grade": host.grade, "size": units,
		"value": CareerRules.paydata_value(host.grade, units)})
	flags["loot"] = a


func add_loot(label: String, grade: int, size: int) -> void:
	var a: Array = loot()
	a.append({"label": label, "grade": grade, "size": size})
	flags["loot"] = a


func sell_loot(index: int) -> int:
	var a: Array = loot()
	if index < 0 or index >= a.size():
		return 0
	var item: Dictionary = a[index]
	var price := loot_price(item)
	a.remove_at(index)
	flags["loot"] = a
	credits += price
	return price


## Big scores leave a mark: the host stays on alert for a couple of runs and
## the news picks it up.
const ALERT_RUNS := 2
const ALERT_START_TALLY := 3


func mark_heist(host: HostDef, what: String) -> void:
	var alerts: Dictionary = flags.get("alerts", {})
	alerts[String(host.id)] = runs + ALERT_RUNS
	flags["alerts"] = alerts
	flags["last_heist"] = host.display_name
	Intel.add_heat(self, String(host.id), 3)
	var news: Array = flags.get("news", [])
	news.push_front("BREACH // %s confirms the theft of %s; security tightened" % [host.display_name, what])
	flags["news"] = news.slice(0, 6)


func host_on_alert(host_id: StringName) -> bool:
	return int((flags.get("alerts", {}) as Dictionary).get(String(host_id), -1)) > runs


func news() -> Array:
	return flags.get("news", [])


## Courier runs are capped per run (owner decided): taking a packet uses one,
## delivered or not; the count resets when you next run a host.
const COURIERS_PER_RUN := 3


func couriers_left() -> int:
	var used: int = int(flags.get("courier_runs", {}).get(str(runs), 0))
	return maxi(0, COURIERS_PER_RUN - used)


func use_courier() -> bool:
	if couriers_left() <= 0:
		return false
	flags["courier_runs"] = {str(runs): COURIERS_PER_RUN - couriers_left() + 1}
	return true


func can_take(job: JobDef) -> bool:
	return reputation >= CareerRules.min_reputation(job) and not (job.story and finished_jobs.has(job.id))


# --- saving ---------------------------------------------------------------------

func to_dict() -> Dictionary:
	var progs := []
	for p in deck.programs:
		progs.append([String(p.id), p.rating])
	var owned_s := {}
	for k in owned:
		owned_s[String(k)] = owned[k]
	var disc := []
	for k in discovered:
		disc.append(String(k))
	var jobs := []
	for j in finished_jobs:
		jobs.append(String(j))
	return {
		"version": VERSION, "name": name, "credits": credits, "karma": karma, "reputation": reputation,
		"decker": {"computer": decker.computer, "reaction": decker.reaction, "intelligence": decker.intelligence,
			"willpower": decker.willpower, "electronics": decker.electronics, "data_brokerage": decker.data_brokerage},
		"deck": {"core": deck.core, "armor": deck.armor, "evasion": deck.evasion, "mask": deck.mask,
			"sensors": deck.sensors, "response_boost": deck.response_boost, "hot": deck.hot, "programs": progs},
		"owned": owned_s, "look": var_to_str(look.to_dict()), "body_damage": body_damage, "persona_damage": persona_damage,
		"runs": runs, "finished_jobs": jobs, "flags": flags.duplicate(true), "discovered": disc,
		"leads": leads.duplicate(true), "hardcore": hardcore,
	}


static func from_dict(d: Dictionary) -> Career:
	var c := Career.new()
	c.name = String(d.get("name", "Runner"))
	c.credits = int(d.get("credits", 0))
	c.karma = int(d.get("karma", 0))
	c.reputation = int(d.get("reputation", 0))
	var dk: Dictionary = d.get("decker", {})
	for k in ["computer", "reaction", "intelligence", "willpower", "electronics", "data_brokerage"]:
		if dk.has(k):
			c.decker.set(k, int(dk[k]))
	var dd: Dictionary = d.get("deck", {})
	c.deck = CareerRules.starting_deck(&"balanced")
	c.deck.programs.clear()
	for k in ["core", "armor", "evasion", "mask", "sensors", "response_boost"]:
		if dd.has(k):
			c.deck.set(k, int(dd[k]))
	c.deck.hot = bool(dd.get("hot", false))
	for pr in dd.get("programs", []):
		var pd := ProgramDef.new()
		pd.id = StringName(pr[0])
		pd.rating = int(pr[1])
		c.deck.programs.append(pd)
	for k in d.get("owned", {}):
		c.owned[StringName(k)] = int(d.owned[k])
	# The look keeps its typed values (colours, names) as a Godot value string.
	var lk = d.get("look", "")
	var look_d = str_to_var(lk) if lk is String and lk != "" else lk
	c.look = PersonaLook.from_dict(look_d if look_d is Dictionary else {})
	c.body_damage = int(d.get("body_damage", 0))
	c.persona_damage = int(d.get("persona_damage", 0))
	c.runs = int(d.get("runs", 0))
	for j in d.get("finished_jobs", []):
		c.finished_jobs.append(StringName(j))
	c.flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	for k in d.get("discovered", []):
		c.discovered[StringName(k)] = true
	for l in d.get("leads", []):
		c.leads.append(l)
	c.hardcore = bool(d.get("hardcore", false))
	return c
