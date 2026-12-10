class_name BrokerPanel
extends NodePanel
## The Broker sells host intel: the layout (your run starts with the map
## revealed) and which IC the host launches at which tally.

const PRICE_PER_GRADE := 150


static func price(h: HostDef) -> int:
	return PRICE_PER_GRADE * h.grade


const LEAD_PRICE_PER_GRADE := 100
const BIG_FILES := ["merger files", "trial data", "offshore ledger", "board blackmail", "prototype schematics"]


func _build() -> void:
	_leads()
	heading("Host intel")
	line("Buy a host's layout and your runs there start with the map and tally bar revealed, as if you'd analyzed it.")
	var hosts := JobBoard.hosts()
	for nid in hosts:
		var h: HostDef = hosts[nid]
		if career.has_intel(h.id):
			line("%s (grade %d): layout known.\n%s" % [h.display_name, h.grade, alarm_ladder(h)], ThemeUtil.INK)
		else:
			row("%s (grade %d)" % [h.display_name, h.grade], "Buy intel (%d Cr)" % price(h), "Intel_" + String(h.id),
				_buy.bind(h), career.can_afford(price(h)))


## Data Brokerage 3+: the Broker sells big leads (size 3, the most valuable
## data), one per host each run.
func _leads() -> void:
	heading("Leads for sale")
	if career.decker.data_brokerage < 3:
		line("The Broker only sells leads to people who know the trade (Data Brokerage 3+). You have %d." % career.decker.data_brokerage,
			Color(0.6, 0.65, 0.75))
		return
	var m := NetMap.load_default()
	for nid in m.nodes_of_kind(&"gate"):
		var h := m.host_def(nid)
		if h == null:
			continue
		var lead := broker_lead(h, nid, career.runs)
		var price := LEAD_PRICE_PER_GRADE * h.grade
		var have := false
		for l in career.leads:
			if l.get("id") == lead.id:
				have = true
		if have or career.has_item("heists_done", lead.id):
			line("%s: lead bought." % h.display_name, ThemeUtil.INK)
			continue
		row("%s (grade %d): %s, size 3. Sells for about %d Credits." % [h.display_name, h.grade, lead.data,
			CareerRules.fence_price(h.grade, 3, career.decker.data_brokerage)], "Buy lead (%d Cr)" % price, "Lead_" + String(h.id),
			_buy_lead.bind(lead, price), career.can_afford(price))


static func broker_lead(h: HostDef, gate: StringName, runs: int) -> Dictionary:
	var file: String = BIG_FILES[absi(hash(String(h.id) + str(runs))) % BIG_FILES.size()]
	return {"id": "broker_%s_%d" % [h.id, runs], "gate": String(gate), "title": "%s's %s" % [h.display_name, file],
		"data": file, "size": 3, "buyer": "a buyer the Broker knows"}


func _buy_lead(lead: Dictionary, price: int) -> void:
	if career.spend(price):
		career.add_lead(lead)
		say("Lead added to your heist board.")
		changed.emit()
	else:
		say("Not enough Credits.")
	rebuild()


static func alarm_ladder(h: HostDef) -> String:
	var parts: PackedStringArray = []
	for e in h.tally_sheet:
		var what := ""
		match e.kind:
			&"launch_ic": what = "%s launched" % (e.ic.display_name if e.ic else "IC")
			&"passive_alert": what = "passive alert"
			&"active_alert": what = "active alert"
			&"shutdown": what = "shutdown"
			_: what = String(e.kind)
		parts.append("%d: %s" % [e.at, what])
	return "Alarm ladder: " + ", ".join(parts)


func _buy(h: HostDef) -> void:
	if career.spend(price(h)):
		career.add_item("intel", String(h.id))
		say("Intel bought for %s." % h.display_name)
		changed.emit()
	else:
		say("Not enough Credits.")
	rebuild()
