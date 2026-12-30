class_name TSExpeditions
extends RefCounted

## Expeditions: from the flag by the ship on Home, critters go off for a while
## and come back with coins, building materials or fuel.
##
## Each week (starting Wednesday, local midnight) one Collection set
## (TSSets.SETS, in turn) is the week's team: only its critters can go. There
## are three expeditions -- coins, materials and fuel -- each with LEVELS
## levels, each paying more than the last. Bringing one home opens the next, and
## any level open can go again, as often as a team can be sent, for the same pay.
## A level needs critters at least that level. Up to MAX_TEAM go together, and
## the expedition comes back sooner (speed()):
## - each critter after the first adds CRITTER_SPEED,
## - each level a critter has over the expedition's adds LEVEL_SPEED.
## A critter away on an expedition can't build, and one building can't go.
##
## Coins and materials can go from the start of each season; the fuel dig
## once the Fuel Tank (TSProfile.CAMP_FUEL_TANK, in the camp's first wave) is built.
## Fuel fills the tank by the ship: the season's trophy needs FUEL_GOAL of it
## (TSProfile.is_season_complete), and the tank starts empty on every new
## planet (TSProfile.take_voyage).

const KINDS := ["coins", "materials", "fuel"]
const NAMES := {"coins": "Treasure Hunt", "materials": "Supply Run", "fuel": "Fuel Dig"}
const ICONS := {"coins": "coin", "materials": "materials", "fuel": "fuel"}
const LEVELS := 5
const MAX_TEAM := 3
## How long each level takes with one critter at exactly its level.
const HOURS := [1.0, 2.0, 3.0, 4.0, 6.0]
const REWARDS := {
	"coins": [400, 800, 1300, 2000, 3000],
	"materials": [50, 100, 160, 240, 350],
	"fuel": [320, 660, 1020, 1400, 2160],
}
const CRITTER_SPEED := 0.25
const LEVEL_SPEED := 0.1
## Fuel the season's trophy needs.
const FUEL_GOAL := 10000
## Day 6 of unix time (1970-01-07) was a Wednesday.
const WEDNESDAY_DAY := 6


## Weeks since the first Wednesday, by the local calendar.
static func week_index() -> int:
	@warning_ignore("integer_division")
	var day := floori(float(TSClock.local_unix()) / 86400.0)
	return floori(float(day - WEDNESDAY_DAY) / 7.0)


## Seconds until next Wednesday's local midnight, when the week starts over.
static func seconds_to_reset() -> int:
	var next_day := (week_index() + 1) * 7 + WEDNESDAY_DAY
	return maxi(0, next_day * 86400 - TSClock.local_unix())


## This week's set: whose critters can go.
static func week_set() -> Dictionary:
	return TSSets.SETS[posmod(week_index(), TSSets.SETS.size())]


## A new week: every expedition back to level 1.
static func _roll_week() -> void:
	var w := week_index()
	if TSProfile.expedition_week != w:
		TSProfile.expedition_week = w
		TSProfile.expedition_done = {}


## After a clock set ahead (TSProfile.mend_clock): no expedition is out for
## longer than its whole trip, nor does this week's progress belong to a week to come.
static func mend(now: int) -> void:
	for kind: String in TSProfile.expedition_runs:
		var r: Dictionary = TSProfile.expedition_runs[kind]
		if int(r.get("start", 0)) > now:
			r["end"] = now + int(r["end"]) - int(r["start"])
			r["start"] = now
			r["week"] = mini(int(r["week"]), week_index())
	TSProfile.expedition_week = mini(TSProfile.expedition_week, week_index())


## How many of an expedition's levels have been collected this week.
static func levels_done(kind: String) -> int:
	_roll_week()
	return clampi(int(TSProfile.expedition_done.get(kind, 0)), 0, LEVELS)


## The highest level open (1..LEVELS): the one after the last brought home.
## Every level up to it can be sent, again and again, until the week starts over.
static func next_level(kind: String) -> int:
	return mini(levels_done(kind) + 1, LEVELS)


static func all_done(kind: String) -> bool:
	return levels_done(kind) >= LEVELS


static func is_level_open(kind: String, level: int) -> bool:
	return level >= 1 and level <= next_level(kind)


## The level to offer first: the highest one open that a critter can go on now
## (the highest open, if none can go at all).
static func best_level(kind: String) -> int:
	var top := next_level(kind)
	for level in range(top, 0, -1):
		if not eligible(level).is_empty():
			return level
	return top


## The expedition out now: {level, critters, start, end, week}, or {}.
static func run(kind: String) -> Dictionary:
	return TSProfile.expedition_runs.get(kind, {})


static func is_out(kind: String) -> bool:
	return not run(kind).is_empty()


static func seconds_left(kind: String) -> int:
	if not is_out(kind):
		return 0
	return maxi(0, int(run(kind)["end"]) - TSProfile._now_unix())


static func is_back(kind: String) -> bool:
	return is_out(kind) and seconds_left(kind) <= 0


## The expedition out (or back and not yet collected), if any: only one goes
## at a time. "" with none.
static func out_kind() -> String:
	for k: String in KINDS:
		if is_out(k):
			return k
	return ""


## Any expedition back and waiting to be collected.
static func any_back() -> bool:
	for k: String in KINDS:
		if is_back(k):
			return true
	return false


## Any expedition that could be sent now: none out, and a critter able to go
## on a level that's open.
static func any_ready() -> bool:
	if out_kind() != "":
		return false
	for k: String in KINDS:
		if is_open(k) and not is_out(k) and not eligible(best_level(k)).is_empty():
			return true
	return false


## The critters away on expeditions.
static func away() -> Array:
	var out: Array = []
	for k: String in KINDS:
		for c in run(k).get("critters", []):
			out.append(int(c))
	return out


static func is_away(c: int) -> bool:
	return away().has(c)


static func is_building(c: int) -> bool:
	for b in TSProfile.part_builds.values():
		if int(b["critter"]) == c:
			return true
	return false


## Why critter `c` can't go on a level-`level` expedition: "" if it can, else
## "locked" (not owned), "level", "away" or "building".
static func block(c: int, level: int) -> String:
	if not TSProfile.is_critter_unlocked(c):
		return "locked"
	if is_away(c):
		return "away"
	if is_building(c):
		return "building"
	if maxi(TSProfile.critter_level_of(c), 1) < level:
		return "level"
	return ""


## The week's critters able to go on a level-`level` expedition, highest level first.
static func eligible(level: int) -> Array:
	var out: Array = []
	for c: int in week_set()["critters"]:
		if block(c, level) == "":
			out.append(c)
	out.sort_custom(func(a: int, b: int) -> bool: return TSProfile.critter_level_of(a) > TSProfile.critter_level_of(b))
	return out


## How much faster than one critter at the level: 1 + CRITTER_SPEED for each
## critter after the first + LEVEL_SPEED for each level over the expedition's.
static func speed(level: int, team: Array) -> float:
	if team.is_empty():
		return 1.0
	var s := 1.0 + CRITTER_SPEED * float(team.size() - 1)
	for c in team:
		s += LEVEL_SPEED * float(maxi(0, TSProfile.critter_level_of(int(c)) - level))
	return s


## How long it takes, in seconds.
static func duration(level: int, team: Array) -> int:
	var base: float = HOURS[clampi(level, 1, LEVELS) - 1] * 3600.0
	return maxi(60, roundi(base / speed(level, team) * (1.0 - faster_percent() / 100.0)))


## Time off every expedition: SPEED_UP_PERCENT with Time Saver, and as much
## again with this season's Battle Pass.
const SPEED_UP_PERCENT := 10

static func faster_percent() -> int:
	var pct := 0
	if TSProfile.has_membership("time"):
		pct += SPEED_UP_PERCENT
	if TSProfile.battle_pass_active():
		pct += SPEED_UP_PERCENT
	return pct


## What a level pays, before play's boosts.
static func reward(kind: String, level: int) -> int:
	return int((REWARDS[kind] as Array)[clampi(level, 1, LEVELS) - 1])


## Whether an expedition can be run at all: the fuel dig needs the Fuel Tank built.
static func is_open(kind: String) -> bool:
	if not TSProfile.expeditions_open():
		return false   # not till next season (TSProfile.expeditions_season)
	return kind != "fuel" or TSProfile.is_part_fixed(TSProfile.CAMP_FUEL_TANK)


## Why the team can't go on level `level` (0: the highest open): "" if it can, else "level" (not open yet), "season" (not open till next season), "tank" (no Fuel Tank yet), "out",
## "empty", "team" (too many) or "critter" (one can't go).
static func send_block(kind: String, team: Array, level := 0) -> String:
	if not TSProfile.expeditions_open():
		return "season"
	if not is_open(kind):
		return "tank"
	if is_out(kind):
		return "out"
	if out_kind() != "":   # another one's out: one at a time
		return "busy"
	if team.is_empty():
		return "empty"
	if team.size() > MAX_TEAM:
		return "team"
	if level == 0:
		level = next_level(kind)
	if not is_level_open(kind, level):
		return "level"
	for c in team:
		if not (week_set()["critters"] as Array).has(int(c)) or block(int(c), level) != "":
			return "critter"
	return ""


## Sends the team off on one of the expedition's open levels (0: the highest).
static func send(kind: String, team: Array, level := 0) -> bool:
	if send_block(kind, team, level) != "":
		return false
	if level == 0:
		level = next_level(kind)
	var now := TSProfile._now_unix()
	var ids: Array = team.map(func(c: Variant) -> int: return int(c))
	TSProfile.expedition_runs[kind] = {"level": level, "critters": ids, "start": now, "end": now + duration(level, ids), "week": week_index()}
	TSAnalytics.design("Expedition:Send:" + kind.capitalize(), level)
	TSProfile.save()
	return true


## Time skips to bring an expedition back now, a minute (TSProfile.TIME_SKIP_SECONDS) each.
static func skips_to_finish(kind: String) -> int:
	return ceili(seconds_left(kind) / float(TSProfile.TIME_SKIP_SECONDS))


## Spends up to n time skips on an expedition out, a minute off each -- never
## more than it needs. Returns how many were used.
static func use_skips(kind: String, n: int) -> int:
	if not is_out(kind) or is_back(kind):
		return 0
	var used := mini(mini(n, TSProfile.time_skips), skips_to_finish(kind))
	if used <= 0:
		return 0
	TSProfile.time_skips -= used
	TSProfile.expedition_runs[kind]["end"] = int(TSProfile.expedition_runs[kind]["end"]) - used * TSProfile.TIME_SKIP_SECONDS
	TSAnalytics.design("Expedition:Speedup:TimeSkips", used)
	TSProfile.save()
	return used


## The rewarded ad's half hour (TSProfile.AD_SKIP_SECONDS) off an expedition out.
static func ad_skip(kind: String) -> bool:
	if not is_out(kind) or is_back(kind):
		return false
	TSProfile.expedition_runs[kind]["end"] = maxi(int(TSProfile.expedition_runs[kind]["end"]) - TSProfile.AD_SKIP_SECONDS, TSProfile._now_unix())
	TSAnalytics.design("Expedition:Speedup:Ad:" + kind.capitalize())
	TSProfile.save()
	return true


## Brings a returned expedition home: pays it (coins and materials boosted as
## play's are), marks its level done if it's still the week it set out, and
## frees its critters. Returns what it paid (0 if it isn't back).
static func collect(kind: String) -> int:
	if not is_back(kind):
		return 0
	var r := run(kind)
	var level := int(r["level"])
	var paid := reward(kind, level)
	match kind:
		"coins":
			paid = TSProfile.boost_earned_coins(paid)
			TSProfile.coin_count += paid
			TSAnalytics.earned("Expedition", "Coins", paid)
		"materials":
			paid = TSProfile.boost_earned_materials(paid)
			TSProfile.add_materials(paid)
			TSAnalytics.earned("Expedition", "Materials", 0, paid)
		"fuel":
			TSProfile.fuel += paid
	TSAnalytics.design("Expedition:Collect:" + kind.capitalize(), level)
	_roll_week()
	if int(r.get("week", -1)) == TSProfile.expedition_week:
		TSProfile.expedition_done[kind] = maxi(levels_done(kind), level)
	TSProfile.expedition_runs.erase(kind)
	if kind == "fuel":
		TSProfile._check_planet_complete()
	TSProfile.save()
	return paid


## The tank's fill, 0..1.
static func fuel_fraction() -> float:
	return clampf(float(TSProfile.fuel) / float(FUEL_GOAL), 0.0, 1.0)


static func fuel_full() -> bool:
	return TSProfile.fuel >= FUEL_GOAL


# -- the trail ---------------------------------------------------------------------

## The trail (TSTrailGame): while a team is out, the player can run along with
## it, tapping to jump, and pick up what it's out for -- TRAIL_PAY each.
## TRAIL_ROUNDS runs till the next recharge (TSProfile.RECHARGE_SECONDS), as
## the mine's bonus rounds go (and, like them, no limit in a
## debug build while TSProfile.mine_bonus_no_wait is on).
const TRAIL_ROUNDS := 3
const TRAIL_PAY := {"coins": 10, "materials": 1, "fuel": 7}


## Runs left before the reset.
static func trail_left() -> int:
	if not TSProfile.expeditions_open():   # next season
		return 0
	if TSProfile.mine_bonus_no_wait:
		return TRAIL_ROUNDS
	if TSProfile.recharge_slot(TSProfile.trail_at) != TSProfile.recharge_slot(TSProfile._now_unix()):
		TSProfile.trail_played = 0
	return maxi(TRAIL_ROUNDS - TSProfile.trail_played, 0)


## Seconds until the runs come back (0: there's one left).
static func trail_wait() -> int:
	if trail_left() > 0:
		return 0
	return TSProfile.recharge_wait()


## Can `kind`'s trail be run: its team is out and not yet back, and there's a run left.
static func trail_open(kind: String) -> bool:
	return is_out(kind) and not is_back(kind) and trail_left() > 0


## A run starts.
static func start_trail(kind: String) -> bool:
	if not trail_open(kind):
		return false
	TSProfile.trail_at = TSProfile._now_unix()
	TSProfile.trail_played += 1
	TSAnalytics.design("Expedition:Trail:" + kind.capitalize())
	TSProfile.record_quest_event("trail_run")
	TSProfile.record_quest_event("mini_game")
	return true


## One pickup on `kind`'s trail: pays it (coins and materials boosted as
## play's are) and returns what it paid.
static func trail_pay(kind: String) -> int:
	var paid := int(TRAIL_PAY.get(kind, 0))
	match kind:
		"coins":
			paid = TSProfile.boost_earned_coins(paid)
			TSProfile.coin_count += paid
		"materials":
			paid = TSProfile.boost_earned_materials(paid)
			TSProfile.add_materials(paid)
		"fuel":
			TSProfile.fuel += paid
			TSProfile._check_planet_complete()
	return paid


## A run over: what it all came to, for analytics, and saved.
static func end_trail(kind: String, picked: int) -> void:
	TSAnalytics.design("Expedition:TrailPicked:" + kind.capitalize(), picked)
	TSProfile.save()
