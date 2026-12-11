extends GutTest
## Goods trading: market lists, prices that drift and react to news, stock, grey goods.

var c: Career


func before_each():
	c = Career.new()
	c.credits = 10000


func test_markets_deal_in_different_things():
	var bazaar := Trade.market_goods("harbour_bazaar")
	var pawn := Trade.market_goods("sprawl_pawn")
	assert_false(bazaar.has("fake_ids"), "the Bazaar is licensed: no grey goods")
	assert_true(pawn.has("fake_ids"))
	assert_gt(bazaar.size(), 8)


func test_buy_and_sell_with_a_spread():
	var g := "meme_skin"
	assert_gt(Trade.buy_price(c, g, "harbour_bazaar"), Trade.sell_price(c, g, "harbour_bazaar"))
	var before := c.credits
	assert_true(Trade.buy(c, g, "harbour_bazaar"))
	assert_eq(Trade.used_space(c), 1)
	var got := Trade.sell(c, g, "harbour_bazaar")
	assert_gt(got, 0)
	assert_lt(c.credits, before, "flipping in the same market loses money")
	assert_eq(Trade.used_space(c), 0)


func test_space_is_limited():
	for i in Trade.SPACE:
		assert_true(Trade.buy(c, "meme_skin", "harbour_bazaar"))
	assert_false(Trade.buy(c, "meme_skin", "harbour_bazaar"))


func test_prices_drift_between_runs_and_markets():
	var seen := {}
	for r in 10:
		c.runs = r
		seen[Trade.price(c, "chrome_wings", "harbour_bazaar")] = true
	assert_gt(seen.size(), 3)
	for r in 20:
		var d := Trade.drift("chrome_wings", "harbour_bazaar", r)
		assert_between(d, Trade.DRIFT_MIN, Trade.DRIFT_MAX)


func test_a_leak_crashes_the_brand_and_lifts_rivals():
	var before := Trade.price(c, "synapse_boost", "harbour_bazaar")
	Intel.add_fact(c, "vosk_seizures", "t")
	Intel.leak(c, "vosk_seizures")
	assert_lt(Trade.price(c, "synapse_boost", "harbour_bazaar"), before)
	assert_false(Trade.market_news(c).is_empty())
	c.runs += Trade.NEWS_RUNS
	assert_eq(Trade.news_mult(c, "synapse_boost"), 1.0, "the news fades")


func test_grey_sales_draw_heat():
	for i in 3:
		Trade.buy(c, "fake_ids", "sprawl_pawn")
	for i in 3:
		Trade.sell(c, "fake_ids", "sprawl_pawn")
	assert_eq(Intel.heat(c, "halberd"), 1)
	assert_eq(Intel.heat(c, "deed_registry"), 1)


func test_cant_sell_where_its_not_traded():
	Trade.buy(c, "fake_ids", "sprawl_pawn")
	assert_eq(Trade.sell(c, "fake_ids", "harbour_bazaar"), 0)


func test_bazaar_panel_buys():
	var p: BazaarPanel = NodePanels.make(&"bazaar", {"id": &"harbour_bazaar", "label": "The Bazaar"}, c)
	add_child_autofree(p)
	await wait_process_frames(1)
	(p.find_child("BuyGood_meme_skin", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_eq(int(Trade.stock(c).get("meme_skin", 0)), 1)
	assert_not_null(p.find_child("SellGood_meme_skin", true, false))
