class_name IntelPanel
extends NodePanel
## Your intel files: messages, who's angry with you, the relationship web,
## and every secret you hold, with what you can do with each one (sell it,
## blackmail someone with it, or leak it).

const TIER_COLORS := IntelWeb.TIER_COLORS
const USED := {"sold": "sold", "leaked": "leaked", "blackmailed": "used for blackmail", "burned": "they called your bluff", "offered": "given to the Wire Saint"}

var selected := ""
var dice := Dice.new()


func _build() -> void:
	if selected != "":
		_using()
	heading("Messages")
	var msgs := Intel.messages(career)
	if msgs.is_empty():
		line("Nothing yet.")
	for m in msgs.slice(0, 5):
		line("%s: %s" % [m.from, m.text], ThemeUtil.INK)
	_heat()
	heading("The web")
	var web := IntelWeb.new().setup(career)
	web.name = "Web"
	body.add_child(web)
	line("Dots are people you have dirt on (green private, amber damaging, pink explosive). Blue lines: who reports to whom. Gold dashes: other ties.", ThemeUtil.DIM, 12)
	_dossiers()
	_records()


func _heat() -> void:
	var h: Dictionary = career.flags.get("heat", {})
	if h.is_empty():
		return
	heading("Heat")
	for e in h:
		var n := int(h[e])
		var text := "%s: %s" % [Lore.entity(e).get("name", e), "■".repeat(n) + "□".repeat(Intel.HEAT_MAX - n)]
		if Intel.has_bounty(career, e):
			text += "  BOUNTY: their hosts start on alert"
		line(text, ThemeUtil.PINK if Intel.has_bounty(career, e) else ThemeUtil.AMBER)


func _dossiers() -> void:
	heading("Dossiers")
	var by_entity := {}
	for fid in Intel.dossier(career):
		var e := String(Intel.subject(fid).entity)
		if not by_entity.has(e):
			by_entity[e] = []
		by_entity[e].append(fid)
	if by_entity.is_empty():
		line("Empty. Use \"Dig for dirt\" in host rooms, buy secrets from the Broker, or ask for gossip in chat rooms.")
		return
	var ents := by_entity.keys()
	ents.sort()
	for e in ents:
		var ent := Lore.entity(e)
		line("%s  ·  %s" % [ent.get("name", e), ent.get("slogan", "")], ThemeUtil.CYAN, 16)
		var facts: Array = by_entity[e]
		facts.sort_custom(func(a, b): return Intel.TIER_VALUE[Intel.tier(a)] > Intel.TIER_VALUE[Intel.tier(b)])
		for fid in facts:
			var f := Lore.fact(fid)
			var who := String(Intel.subject(fid).person)
			var tag := "[%s]" % Intel.TIER_NAMES[f.tier]
			if who != "" and Intel.is_fired(career, who):
				tag += " [fired]"
			var u := Intel.used(career, fid)
			if Intel.usable(career, fid):
				row("%s %s" % [tag, f.text], "Use (worth ~%d)" % Intel.price(fid), "Use_" + fid, _select.bind(fid))
			else:
				line("%s %s%s" % [tag, f.text, ("  (%s)" % USED[u]) if USED.has(u) else ""], TIER_COLORS[f.tier], 14)


func _records() -> void:
	heading("Public records")
	line("The Archivist answers \"who works there?\" with everything public about a company and its people.")
	var ents := Lore.entities().keys()
	ents.sort()
	for e in ents:
		var n := 0
		for fid in Intel.open_facts(career, [e], 0):
			if Intel.tier(fid) == "public":
				n += 1
		if n == 0:
			continue
		row("%s (%d public facts you don't have)" % [Lore.entity(e).name, n], "Search (%d Cr)" % Intel.PUBLIC_RECORDS_PRICE,
			"Records_" + e, _search.bind(e), career.can_afford(Intel.PUBLIC_RECORDS_PRICE))


func _using() -> void:
	var f := Lore.fact(selected)
	heading("Using: [%s] %s" % [Intel.TIER_NAMES[f.tier], f.text])
	var who := Intel.blackmail_target(selected)
	var p := Lore.person(who)
	if not p.is_empty():
		line("%s, %s. %s Wants: %s Fears: %s" % [p.name, p.role, p.personality, p.wants, p.fears], ThemeUtil.DIM, 13)
	line("Sell it", ThemeUtil.INK, 15)
	for b in Intel.buyers(career, selected):
		var note := ""
		match b.kind:
			"rival": note = " Their rival: pays double. %s will be annoyed." % Lore.entity(Intel.subject(selected).entity).name
			"media": note = " It goes on the tickers, like a leak."
		row("%s.%s" % [b.name, note], "Sell (%d Cr)" % b.price, "Sell_" + String(b.id), _sell.bind(String(b.id)))
	if Intel.can_blackmail(career, selected):
		line("Blackmail %s" % String(p.name), ThemeUtil.INK, 15)
		for d in Intel.demands(selected):
			row("%s. Odds: %s." % [d.label, Intel.odds_word(career, selected, d.id)], "Demand", "Demand_" + String(d.id),
				_blackmail.bind(String(d.id)))
	line("Leak it", ThemeUtil.INK, 15)
	row("Put it out for free. The company's heat rises; runners respect it.", "Leak", "Leak", _leak)
	row("", "Back", "Cancel", _select.bind(""))


func _select(fid: String) -> void:
	selected = fid
	say("")
	rebuild()


func _sell(buyer: String) -> void:
	var got := Intel.sell(career, selected, buyer)
	_done("Sold for %d Credits." % got if got > 0 else "They won't buy it.")


func _blackmail(demand: String) -> void:
	_done(String(Intel.blackmail(career, selected, demand, dice).text))


func _leak() -> void:
	_done("Leaked. " + Intel.leak(career, selected))


func _search(e: String) -> void:
	if career.spend(Intel.PUBLIC_RECORDS_PRICE):
		_done("The Archivist found %d public facts." % Intel.public_records(career, e))


func _done(text: String) -> void:
	selected = ""
	changed.emit()
	rebuild()
	say(text)
