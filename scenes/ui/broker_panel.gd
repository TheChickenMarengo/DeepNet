class_name BrokerPanel
extends NodePanel
## The Broker sells host intel: the layout (your run starts with the map
## revealed) and which IC the host launches at which tally.

const PRICE_PER_GRADE := 150


static func price(h: HostDef) -> int:
	return PRICE_PER_GRADE * h.grade


func _build() -> void:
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
