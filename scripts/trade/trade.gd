class_name Trade
extends RefCounted
## Buying and selling goods: software, avatar skins, fabricator files, media
## and data. Prices differ by market and drift each run; the news moves them
## (a leak crashes a brand, a bounty makes security dear). Your stock lives on
## your server. All state is in career.flags.
##
## flags["stock"]        good id -> count
## flags["price_mods"]   key -> [multiplier, until run]   key: brand entity or "kind:<kind>"

const GOODS := "res://data/net/goods.json"
const SPACE := 20               # stock slots on your server
const SPREAD := 0.12            # markets buy below and sell above their price
const DRIFT_MIN := 0.7
const DRIFT_MAX := 1.4
const NEWS_RUNS := 3

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(GOODS)) == OK:
			_data = j.data
	return _data


static func goods() -> Dictionary:
	return data().get("goods", {})


static func markets() -> Dictionary:
	return data().get("markets", {})


static func good(id: String) -> Dictionary:
	return goods().get(id, {})


static func market(id: String) -> Dictionary:
	return markets().get(id, {})


## What a market deals in, cheapest first.
static func market_goods(market_id: String) -> Array:
	var m := market(market_id)
	var out := []
	for id in goods():
		var g: Dictionary = goods()[id]
		if g.get("grey", false) and not m.get("grey", false):
			continue
		if m.get("rates", {}).has(g.kind):
			out.append(id)
	out.sort_custom(func(a, b): return float(goods()[a].base) < float(goods()[b].base))
	return out


## This run's swing for a good at a market (0.7–1.4), the same all run.
static func drift(good_id: String, market_id: String, runs: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d" % [good_id, market_id, runs])   # string hashes run in order: mix them
	return lerpf(DRIFT_MIN, DRIFT_MAX, rng.randf())


## News effects still running for a good.
static func news_mult(c: Career, good_id: String) -> float:
	var g := good(good_id)
	var mods: Dictionary = c.flags.get("price_mods", {})
	var m := 1.0
	for key in [String(g.get("brand", "")), "kind:" + String(g.get("kind", ""))]:
		if key != "" and mods.has(key) and int(mods[key][1]) > c.runs:
			m *= float(mods[key][0])
	return m


## The market's middle price.
static func price(c: Career, good_id: String, market_id: String) -> int:
	var g := good(good_id)
	var rate := float(market(market_id).get("rates", {}).get(g.get("kind", ""), 1.0))
	return maxi(1, int(round(float(g.base) * rate * drift(good_id, market_id, c.runs) * news_mult(c, good_id))))


static func buy_price(c: Career, good_id: String, market_id: String) -> int:
	return int(ceil(price(c, good_id, market_id) * (1.0 + SPREAD)))


static func sell_price(c: Career, good_id: String, market_id: String) -> int:
	# Data Brokerage haggles a little more out of every sale.
	var haggle := 0.02 * c.decker.data_brokerage
	return int(floor(price(c, good_id, market_id) * (1.0 - SPREAD + haggle)))


static func stock(c: Career) -> Dictionary:
	if not c.flags.has("stock"):
		c.flags["stock"] = {}
	return c.flags["stock"]


## Your storage: the base plus what your home's server tier adds.
static func space(c: Career) -> int:
	return SPACE + Home.extra_space(c)


static func used_space(c: Career) -> int:
	var n := 0
	for k in stock(c):
		n += int(stock(c)[k])
	return n


static func buy(c: Career, good_id: String, market_id: String) -> bool:
	if not market_goods(market_id).has(good_id) or used_space(c) >= space(c):
		return false
	if not c.spend(buy_price(c, good_id, market_id)):
		return false
	stock(c)[good_id] = int(stock(c).get(good_id, 0)) + 1
	return true


## Sells one. Grey goods draw attention: Halberd patrols and the brand you
## bootlegged notice (heat). Returns the Credits made, 0 if it can't sell.
static func sell(c: Career, good_id: String, market_id: String) -> int:
	if int(stock(c).get(good_id, 0)) <= 0 or not market_goods(market_id).has(good_id):
		return 0
	var got := sell_price(c, good_id, market_id)
	stock(c)[good_id] = int(stock(c)[good_id]) - 1
	if stock(c)[good_id] <= 0:
		stock(c).erase(good_id)
	c.credits += got
	var g := good(good_id)
	if g.get("grey", false):
		var sales := int(c.flags.get("grey_sales", 0)) + 1
		c.flags["grey_sales"] = sales
		if sales % 3 == 0:
			Intel.add_heat(c, "halberd", 1)
			Intel.add_heat(c, String(g.get("brand", "")), 1)
	return got


## The news moves markets: called when a company's dirt goes public.
static func scandal(c: Career, entity: String) -> void:
	_mod(c, entity, 0.55)
	for r in Lore.entity(entity).get("rivals", []):
		_mod(c, String(r), 1.3)


## A bounty makes everyone nervous: security software costs more.
static func security_scare(c: Career) -> void:
	_mod(c, "halberd", 1.3)
	_mod(c, "kind:software", 1.15)


static func _mod(c: Career, key: String, mult: float) -> void:
	var mods: Dictionary = c.flags.get("price_mods", {})
	mods[key] = [mult, c.runs + NEWS_RUNS]
	c.flags["price_mods"] = mods


## What's moving, for the feed and the panel: [text].
static func market_news(c: Career) -> Array:
	var out := []
	var mods: Dictionary = c.flags.get("price_mods", {})
	for key in mods:
		if int(mods[key][1]) <= c.runs:
			continue
		var who := String(key).trim_prefix("kind:") + " goods" if String(key).begins_with("kind:") else String(Lore.entity(key).get("name", key))
		out.append("%s %s" % [who, "CRASHING" if float(mods[key][0]) < 1.0 else "UP"])
	return out
