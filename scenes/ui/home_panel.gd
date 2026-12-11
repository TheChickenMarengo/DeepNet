class_name HomePanel
extends NodePanel
## Decorating your server: upgrade the server tier, buy furniture and
## decorations, pick a colour theme, and adopt a pet daemon.


func _build() -> void:
	var t := Home.tier(career)
	heading("Server · %s" % Home.TIERS[t].name)
	line(String(Home.TIERS[t].text), ThemeUtil.DIM)
	if t + 1 < Home.TIERS.size():
		var nx: Dictionary = Home.TIERS[t + 1]
		row("%s: %s" % [nx.name, nx.text], "Upgrade (%d Cr)" % int(nx.price), "Upgrade", _do.bind(func(): return Home.upgrade(career), "Upgraded. Walk back in to see your new room."),
			career.can_afford(int(nx.price)))
	heading("Colour theme")
	var row_box := HBoxContainer.new()
	for id in Home.THEMES:
		var b := ThemeUtil.button(("▶ " if String(career.flags.get("home_theme", "ember")) == id else "") + String(Home.THEMES[id].name),
			_do.bind(func(): return Home.set_theme(career, id), "Theme set."))
		b.name = "Theme_" + String(id)
		b.add_theme_color_override("font_color", Home.THEMES[id].colour)
		row_box.add_child(b)
	body.add_child(row_box)
	heading("Furniture and decorations")
	for id in Home.ITEMS:
		var it: Dictionary = Home.ITEMS[id]
		if Home.owns(career, id):
			line("%s: %s (yours)" % [it.name, it.text], ThemeUtil.INK)
		else:
			row("%s: %s" % [it.name, it.text], "Buy (%d Cr)" % int(it.price), "Buy_" + String(id),
				_do.bind(func(): return Home.buy(career, id), "Bought. It's in your room."), career.can_afford(int(it.price)))
	heading("Pet daemon")
	line("A little daemon that follows you everywhere: around the city and into buildings.", ThemeUtil.DIM, 13)
	for id in Home.PETS:
		var pt: Dictionary = Home.PETS[id]
		var have: bool = Home.owns_pet(career, id)
		var active: bool = Home.pet(career) == id
		row("%s%s" % [pt.name, "  (with you)" if active else ""], "Call it" if have else "Adopt (%d Cr)" % int(pt.price), "Pet_" + String(id),
			_do.bind(func(): return Home.get_pet(career, id), "Your %s is with you." % pt.name), not active and (have or career.can_afford(int(pt.price))))
	if Home.pet(career) != "":
		row("Leave your pet at home", "Dismiss", "PetDismiss", _do.bind(func(): Home.dismiss_pet(career); return true, "Your pet stays home."))


func _do(action: Callable, text: String) -> void:
	var ok: bool = action.call()
	say(text if ok else "Can't do that.")
	if ok:
		changed.emit()
	rebuild()
