class_name MarketPanel
extends NodePanel
## The Harbour Exchange: programs, deck upgrades, and a fence for stolen data.


func _build() -> void:
	heading("Programs")
	for id in NodePanels.PROGRAMS:
		var have: int = career.owned.get(id, 0)
		var next := have + 1
		if next > career.deck.core:
			line("%s %d (maximum for your Core)" % [NodePanels.PROGRAMS[id], have])
			continue
		var price := CareerRules.upgrade_price(have, next)
		row("%s%s" % [NodePanels.PROGRAMS[id], (" %d" % have) if have > 0 else " (not owned)"],
			"%s %d (%d Cr)" % ["Upgrade to" if have > 0 else "Buy at", next, price], "Buy_" + String(id),
			func(): _did(career.buy_program(id, next), "Bought."), career.can_afford(price))
	heading("Deck upgrades")
	var core_price := CareerRules.core_price(career.deck.core + 1, career.decker.electronics)
	row("Core %d → %d (more memory, higher limits)" % [career.deck.core, career.deck.core + 1], "Upgrade (%d Cr)" % core_price, "Core",
		func(): _did(career.raise_core(), "Core upgraded."), career.can_afford(core_price) and career.deck.core < CareerRules.RATING_MAX)
	for stat in [&"armor", &"evasion", &"mask", &"sensors"]:
		var cur: int = career.deck.get(stat)
		var price2 := CareerRules.stat_price(cur + 1, career.decker.electronics)
		row("%s %d → %d" % [String(stat).capitalize(), cur, cur + 1], "Upgrade (%d Cr)" % price2, "Stat_" + String(stat),
			func(): _did(career.raise_stat(stat), "Upgraded."), career.can_afford(price2) and cur < career.deck.core)
	heading("Avatar licence")
	var lv := career.licence()
	var names := PersonaLook.LICENCES.map(func(l): return l[0])
	if lv + 1 < Career.LICENCE_PRICES.size():
		var price3: int = Career.LICENCE_PRICES[lv + 1]
		row("You hold a %s licence. %s lets your persona show more of its look (brighter glow, more trails and pulses). People judge you on sight." % [
			names[lv], names[lv + 1]], "Buy %s (%d Cr)" % [names[lv + 1], price3], "Licence",
			func(): _did(career.buy_licence(), "Licence upgraded. The DeepNet sees you differently now."), career.can_afford(price3))
	else:
		line("You hold a Charter licence: your persona shows everything.", ThemeUtil.GOLD)
	heading("The fence")
	if career.loot().is_empty():
		line("Nothing to sell. Data from your own heists goes here.")
	for i in career.loot().size():
		var item: Dictionary = career.loot()[i]
		var p := career.loot_price(item)
		row("%s (grade %d)" % [item.label, int(item.grade)], "Sell (%d Cr)" % p, "Sell_%d" % i,
			func(): say("Sold for %d Credits." % career.sell_loot(i)); changed.emit(); rebuild())


func _did(ok: bool, text: String) -> void:
	say(text if ok else "Can't do that.")
	if ok:
		changed.emit()
	rebuild()
