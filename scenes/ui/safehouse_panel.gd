class_name SafeHousePanel
extends NodePanel
## Your server (a private host you rent; the old "safe house"): save, heal and repair, your deck (load programs within
## memory), training with karma, and the heist board of leads you've found.


func _build() -> void:
	heading("Intel files")
	row("%d secrets on file. Sell them, blackmail people, or leak them." % Intel.dossier(career).size(), "Open intel files", "Intel",
		func(): intel_requested.emit())
	if not Trade.stock(career).is_empty():
		var parts: PackedStringArray = []
		for id in Trade.stock(career):
			parts.append("%s × %d" % [Trade.good(id).name, int(Trade.stock(career)[id])])
		line("Goods in storage (%d/%d): %s. Sell them at the Bazaar or Pawn // Data." % [Trade.used_space(career), Trade.space(career), ", ".join(parts)])
	heading("Your spray")
	line("Press T facing a wall anywhere in the city to spray it.", ThemeUtil.DIM, 13)
	var grid := GridContainer.new()
	grid.columns = 5
	for id in Graffiti.DESIGNS:
		var box := VBoxContainer.new()
		var tr := TextureRect.new()
		tr.texture = Graffiti.texture(id)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(64, 64)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		box.add_child(tr)
		var chosen: bool = Graffiti.player_design(career) == id
		var b := ThemeUtil.button(("▶ " if chosen else "") + String(Graffiti.DESIGNS[id].name), func(): career.flags["spray_design"] = id; changed.emit(); rebuild())
		b.name = "Spray_" + String(id)
		box.add_child(b)
		grid.add_child(box)
	body.add_child(grid)
	heading("Rest")
	if career.hardcore:
		line("Hardcore: your career saves itself after every run.", ThemeUtil.GOLD)
	else:
		for i in SaveGame.SLOTS:
			var d := SaveGame.describe(i)
			row("Slot %d: %s" % [i + 1, d if d != "" else "(empty)"], "Save here", "Save%d" % i, _save.bind(i))
	row("Body damage %d/10. Docs No Questions runs a remote neural repair through your rig." % career.body_damage, "Heal (%d Cr)" % career.heal_price(), "Heal",
		func(): _did(career.heal(), "Healed."), career.body_damage > 0 and career.can_afford(career.heal_price()))
	row("Persona damage %d/10. Repair the deck's damage." % career.persona_damage, "Repair (%d Cr)" % career.repair_price(), "Repair",
		func(): _did(career.repair(), "Repaired."), career.persona_damage > 0 and career.can_afford(career.repair_price()))
	heading("Deck · memory %d/%d" % [career.deck.programs.size(), career.deck.core])
	line("Core %d · Armor %d · Evasion %d · Mask %d · Sensors %d. Load programs up to your Core; buy more at the Harbour Exchange." % [
		career.deck.core, career.deck.armor, career.deck.evasion, career.deck.mask, career.deck.sensors])
	var ids := career.owned.keys()
	ids.sort()
	for id in ids:
		var loaded := career.is_loaded(id)
		var label := "%s %d%s" % [NodePanels.PROGRAMS.get(id, String(id)), career.owned[id], "   [LOADED]" if loaded else ""]
		if loaded:
			row(label, "Unload", "Prog_" + String(id), func(): _did(career.unload_program(id), "Unloaded."))
		else:
			row(label, "Load", "Prog_" + String(id), func(): _did(career.load_program(id), "Loaded."),
				career.deck.programs.size() < career.deck.core)
	heading("Training · %d karma" % career.karma)
	for stat in CareerRules.ATTRIBUTES + CareerRules.SKILLS:
		var cur: int = career.decker.get(stat)
		var is_skill := CareerRules.SKILLS.has(stat)
		var cost := CareerRules.skill_cost(cur + 1) if is_skill else CareerRules.attribute_cost(cur + 1)
		row("%s %d" % [DeckerCreator.NAMES[stat], cur], "Raise (%d karma)" % cost, "Train_" + String(stat),
			func(): _did(career.train(stat), "Trained."), career.karma >= cost and cur < CareerRules.RATING_MAX)
	heading("Heist board")
	if career.leads.is_empty():
		line("No leads yet. Runners leave them in dead drops and chat rooms.")
	for i in career.leads.size():
		var lead: Dictionary = career.leads[i]
		var job := JobBoard.heist_job(lead)
		var ok := job != null
		row("%s\n%s, size %d. Buyer: %s." % [lead.get("title", ""), lead.get("data", ""), int(lead.get("size", 1)), lead.get("buyer", "the fence")],
			"Plan this heist" if ok else "Host not open yet", "Heist_%d" % i, func(): job_taken.emit(job), ok)


func _save(slot: int) -> void:
	var err := SaveGame.save(career, slot)
	say("Saved to slot %d." % (slot + 1) if err == OK else "Could not save (%s)." % error_string(err))
	rebuild()


func _did(ok: bool, text: String) -> void:
	say(text if ok else "Can't do that.")
	if ok:
		changed.emit()
	rebuild()
