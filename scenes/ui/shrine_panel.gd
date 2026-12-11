class_name ShrinePanel
extends NodePanel
## A shrine of the Wire Saint: prayers runners left, an offering, a favour.

var _offered := false


func _build() -> void:
	line("Prayers scroll around the shrine: LET ME THROUGH · WATCH MY BACK · BLIND THE WATCHERS · ONE MORE RUN · REMEMBER ME", ThemeUtil.PHOSPHOR, 13)
	line("WIRE_SAINT: \"%s\"" % ("Ask." if _offered else "Everything out here is free, except what matters. Leave something, and ask."), Color(1.0, 0.72, 0.3), 16)
	if Shrines.used_this_run(career) and not _offered:
		line("The shrine is quiet. The Saint has already answered you this run.")
		return
	if not _offered:
		heading("Offering")
		row("%d Credits" % Shrines.CREDIT_OFFERING, "Offer Credits", "OfferCredits", _offer.bind(""), career.can_afford(Shrines.CREDIT_OFFERING))
		var secrets := Shrines.secret_offerings(career)
		if secrets.is_empty():
			line("Or a secret you haven't used. (You have none to give.)")
		for f in secrets.slice(0, 6):
			row("[%s] %s" % [Intel.TIER_NAMES[Intel.tier(f)], Lore.fact(f).text], "Offer this secret", "OfferSecret_" + String(f), _offer.bind(String(f)))
		return
	heading("Favour")
	var h: Dictionary = career.flags.get("heat", {})
	if h.is_empty():
		line("Nobody's angry with you. (No heat to cool.)")
	for e in h:
		row("Cool %s's anger (heat %d)" % [Lore.entity(e).get("name", e), int(h[e])], "Ask", "Cool_" + String(e), _cool.bind(String(e)))
	var hosts := JobBoard.hosts()
	for nid in hosts:
		var hd: HostDef = hosts[nid]
		if not career.has_intel(hd.id):
			row("Show me inside %s (layout and alarm ladder)" % hd.display_name, "Ask", "Layout_" + String(hd.id), _layout.bind(String(hd.id)))
	row("Show me the way through the Dead Zone (every ruin and shrine on your map)", "Ask", "Way", _way)


func _offer(secret: String) -> void:
	if Shrines.offer(career, secret):
		_offered = true
		changed.emit()
		rebuild()
		say("The Saint accepts.")


func _cool(e: String) -> void:
	var n := Shrines.cool(career, e)
	_done("%s forgets a little (heat -%d)." % [Lore.entity(e).get("name", e), n])


func _layout(h: String) -> void:
	Shrines.reveal_layout(career, h)
	_done("You see it all at once: rooms, IC, the alarm ladder.")


func _way() -> void:
	var n := Shrines.show_the_way(career, NetMap.load_default())
	_done("The broken paths light up in your head. %d new places on your map." % n)


func _done(text: String) -> void:
	_offered = false
	changed.emit()
	rebuild()
	say(text)
