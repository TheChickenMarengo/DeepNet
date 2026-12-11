class_name ArenaPanel
extends NodePanel
## The Arena: live streams of runners fighting IC (replayed from real runs,
## the promoters say). Bet on the runner or the IC; the fight is simulated
## with the real fight rules. Three bets a run.

const BETS_PER_RUN := 3
const STAKES := [50, 200, 500]
const RUNNERS := ["NEON_WIDOW", "BITROT", "KESTREL", "ZERO_DAY", "MOTH", "STATIC_MARY"]
const IC := ["res://data/ic_watcher.tres", "res://data/ic_shredder.tres", "res://data/ic_neuroburn.tres"]

var dice := Dice.new()
var _stake := 50
var _log := ""


func bets_left() -> int:
	return BETS_PER_RUN - int((career.flags.get("arena_bets", {}) as Dictionary).get(str(career.runs), 0))


## Tonight's card: [runner handle, runner skill, IC path, IC rating].
func card() -> Array:
	var d := Dice.new(absi(hash("arena" + str(career.runs) + str(bets_left()))) % 9999 + 1)
	return [RUNNERS[d.d6() % RUNNERS.size()], 3 + d.d6() % 4, IC[1 + d.d6() % 2], 3 + d.d6() % 3]


func _build() -> void:
	line("STREAM_AI: \"Welcome to the Arena! Real runs, real IC, replayed for your entertainment. Bets are final. Feelings are not refunded.\"", ThemeUtil.CYAN, 14)
	if _log != "":
		line(_log, ThemeUtil.INK, 14)
	var c := card()
	var ic: ICDef = load(c[2])
	heading("Next fight: %s (skill %d) vs %s (rating %d)" % [c[0], c[1], ic.display_name, c[3]])
	if bets_left() <= 0:
		line("No more bets tonight. Come back after your next run.")
		return
	var row_box := HBoxContainer.new()
	for s in STAKES:
		var b := ThemeUtil.button("Stake %d" % s, func(): _stake = s; rebuild())
		b.name = "Stake%d" % s
		b.disabled = s == _stake
		row_box.add_child(b)
	body.add_child(row_box)
	var odds := payouts(c)
	row("Bet %d on the runner (pays ×%.1f)" % [_stake, odds[0]], "Back the runner", "BetRunner", _bet.bind(true), career.can_afford(_stake))
	row("Bet %d on the IC (pays ×%.1f)" % [_stake, odds[1]], "Back the IC", "BetIC", _bet.bind(false), career.can_afford(_stake))
	line("%d bets left this run." % bets_left(), ThemeUtil.DIM, 12)


const MARGIN := 0.9      # the house keeps 10%
const ODDS_SAMPLES := 40


## The bookmaker's chance for the runner, from simulated rematches.
static func runner_chance(card: Array) -> float:
	var wins := 0
	for s in ODDS_SAMPLES:
		if simulate(card[1], load(card[2]), card[3], Dice.new(9000 + s)):
			wins += 1
	return clampf(float(wins) / ODDS_SAMPLES, 0.05, 0.95)


## What each side pays per Credit staked, [runner, IC]: favourites pay little.
static func payouts(card: Array) -> Array:
	var p := runner_chance(card)
	return [snappedf(clampf(MARGIN / p, 1.05, 10.0), 0.1), snappedf(clampf(MARGIN / (1.0 - p), 1.05, 10.0), 0.1)]


## Simulates the fight with the real rules: true if the runner wins.
static func simulate(skill: int, ic: ICDef, rating: int, d: Dice) -> bool:
	var dk := DeckerDef.new()
	dk.computer = skill
	dk.reaction = skill
	dk.intelligence = skill
	dk.willpower = skill
	var deck := CareerRules.starting_deck(&"balanced")
	var host: HostDef = load("res://data/host_rustjaw.tres")
	var who := ICInstance.new(ic, rating, &"entry")
	var f: Array[ICInstance] = [who]
	var e := Encounter.new(d, dk, deck, host, SecurityTally.new([]), ConditionTrack.new(10), ConditionTrack.new(10), f)
	e.start()
	var guard := 0
	while not e.is_over() and guard < 100:
		guard += 1
		e.player_action(&"attack", who, e.pool_remaining())
	return e.outcome == &"cleared"


func _bet(on_runner: bool) -> void:
	if not career.spend(_stake):
		return
	var c := card()
	var bets: Dictionary = career.flags.get("arena_bets", {})
	bets[str(career.runs)] = int(bets.get(str(career.runs), 0)) + 1
	career.flags["arena_bets"] = bets
	var odds := payouts(c)
	var runner_won := simulate(c[1], load(c[2]), c[3], dice)
	var won := runner_won == on_runner
	var pay := int(round(_stake * float(odds[0] if on_runner else odds[1])))
	if won:
		career.credits += pay
	_log = "%s %s! %s" % [c[0], "takes it" if runner_won else "goes down", ("You win %d Credits." % pay) if won else "You lose your stake."]
	changed.emit()
	rebuild()
	say(_log)
