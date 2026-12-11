class_name ShrinePanel
extends NodePanel
## A shrine of the Wire Saint: prayers runners left, an offering, a favour.

var _story_text := ""


func _build() -> void:
	if SaintStory.shrines_dark(career):
		line("The shrine is dark. The prayers have stopped scrolling. Nobody answers.", ThemeUtil.DIM, 16)
		return
	if _story():
		return
	var _offered := Shrines.pending(career)
	var voice := "ADA" if SaintStory.ending(career) == "saint" else "WIRE_SAINT"
	line("Prayers scroll around the shrine: LET ME THROUGH · WATCH MY BACK · BLIND THE WATCHERS · ONE MORE RUN · REMEMBER ME", ThemeUtil.PHOSPHOR, 13)
	line("%s: \"%s\"" % [voice, "Ask." if _offered else ("You carried me home. Ask, and keep your Credits." if voice == "ADA" else "Everything out here is free, except what matters. Leave something, and ask.")], Color(1.0, 0.72, 0.3), 16)
	if Shrines.used_this_run(career) and not _offered:
		line("The shrine is quiet. The Saint has already answered you this run.")
		return
	if not _offered:
		heading("Offering")
		var price := SaintStory.offering_price(career)
		row("%d Credits" % price if price > 0 else "Nothing: just ask", "Offer Credits" if price > 0 else "Ask", "OfferCredits", _offer.bind(""), career.can_afford(price))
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
	changed.emit()
	rebuild()
	say(text)


## The Saint's story (SaintStory): its first message, then the ending choice.
## Returns true when the story takes over the window.
func _story() -> bool:
	if _story_text != "":
		line(_story_text, Color(1.0, 0.72, 0.3), 16)
		return true
	if SaintStory.step(career) == SaintStory.NOT_STARTED:
		SaintStory.start(career)
	match SaintStory.step(career):
		SaintStory.SHRINE:
			line("The prayers stop scrolling. Every one of them turns to face you.", ThemeUtil.PHOSPHOR, 13)
			line("WIRE_SAINT: \"%s\"" % SaintStory.SHRINE_MESSAGE, Color(1.0, 0.72, 0.3), 16)
			var b := ThemeUtil.button("\"Who's Ada?\"", _heard)
			b.name = "Heard"
			body.add_child(b)
			return false      # the shrine still works below the message
		SaintStory.ENDING:
			line("WIRE_SAINT: \"She's here. All of her: every road, every page, every picture of the world before the walls. You carried it, so you choose what happens to it.\"", Color(1.0, 0.72, 0.3), 16)
			heading("What happens to the archive?")
			for k in SaintStory.ENDINGS:
				row(String(SaintStory.ENDINGS[k][1]), String(SaintStory.ENDINGS[k][0]), "End_" + k, _end.bind(k))
			return true
	return false


func _heard() -> void:
	SaintStory.heard(career)
	_story_text = "WIRE_SAINT: \"The last keeper of the Commons. She told everyone to back everything up, and then the roads closed. First, the pen: the Deed Registry keeps the map. Go and look at it.\""
	changed.emit()
	rebuild()
	say("New story job on every gig board: The moving map.")


func _end(which: String) -> void:
	_story_text = SaintStory.end(career, which)
	changed.emit()
	rebuild()
