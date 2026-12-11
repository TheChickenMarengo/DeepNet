class_name BazaarPanel
extends NodePanel
## A market for goods (the Bazaar in the Harbour, Pawn // Data in the
## Tangle): buy low here, sell high somewhere else. Prices drift each run and
## move with the news. Your stock is kept on your server.


func market_id() -> String:
	return String(get_meta("node", ""))


func _build() -> void:
	var m := Trade.market(market_id())
	if m.is_empty():
		line("This stall is closed.")
		return
	line(String(m.get("blurb", "")), ThemeUtil.DIM)
	var clerks: Array = m.get("clerks", [])
	if not clerks.is_empty():
		line("%s (%s): \"%s\"" % [clerks[0][0], clerks[0][1], _greeting()], ThemeUtil.CYAN, 14)
	var news := Trade.market_news(career)
	if not news.is_empty():
		line("Market moves: " + ", ".join(news), ThemeUtil.AMBER, 14)
	heading("Your stock · %d/%d slots on your server" % [Trade.used_space(career), Trade.space(career)])
	var st := Trade.stock(career)
	if st.is_empty():
		line("Nothing in stock.")
	for id in st:
		var g := Trade.good(id)
		var deals := Trade.market_goods(market_id()).has(id)
		row("%s × %d" % [g.get("name", id), int(st[id])], ("Sell (%d Cr)" % Trade.sell_price(career, id, market_id())) if deals else "Not traded here",
			"SellGood_" + String(id), _sell.bind(String(id)), deals)
	heading("For sale")
	for id in Trade.market_goods(market_id()):
		var g := Trade.good(id)
		var p := Trade.buy_price(career, id, market_id())
		var base := float(g.base)
		var trend := " ▼ cheap" if p < base * 0.9 else (" ▲ dear" if p > base * 1.25 else "")
		row("%s%s%s\n%s" % [g.name, "  [GREY]" if g.get("grey", false) else "", trend, g.get("blurb", "")], "Buy (%d Cr)" % p, "BuyGood_" + String(id),
			_buy.bind(String(id)), career.can_afford(p) and Trade.used_space(career) < Trade.space(career))
	line("Grey goods sell well but draw attention: Halberd's patrols and the brand you bootlegged notice.", ThemeUtil.DIM, 12)


func _greeting() -> String:
	if market_id() == "sprawl_pawn":
		return "Buying? Selling? Either way I win. Go on."
	return "Welcome back, %s! Prices are personalised for you. I am not permitted to say how." % career.name


func _buy(id: String) -> void:
	if Trade.buy(career, id, market_id()):
		say("Bought: %s." % Trade.good(id).name)
		changed.emit()
	else:
		say("Can't buy that (Credits or space).")
	rebuild()


func _sell(id: String) -> void:
	var got := Trade.sell(career, id, market_id())
	say("Sold for %d Credits." % got if got > 0 else "They won't buy that.")
	if got > 0:
		changed.emit()
	rebuild()
