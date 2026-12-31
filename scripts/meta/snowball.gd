class_name TSSnowball
extends RefCounted

## The Snowball Fight: a weekday team event in the Christmas season, and in New
## Year's, dressed as the Confetti Clash (LOOKS). Every week (Monday to Friday,
## local time) while such a Battle Pass season runs, the player joins Team Gingerbread (id "red") or Team Snowman
## ("green"); every piece they pop in a level throws a snowball for their team.
## The two teams' totals race on a tug-of-war bar. The player's own throws pay
## milestone prizes along the way, and when Friday ends everyone who threw at
## least MIN_TO_PLACE gets the team prize -- more for the winning side. A week
## the season ends before Friday has no fight. (Weekends are for double stars:
## TSProfile.star_multiplier.)
##
## A team's score is what its real players threw: the sum of its Top
## Throwers board this week (refresh_totals), with the player's own throws
## counted as they are now rather than as their row last said.
##
## Snowballs come from every piece popped in a level, and from the Giant
## Snowball the event screen offers every six hours (blast).

const LENGTH_DAYS := 5                   # Monday to Friday (_weekday: Monday is 0)
const TEAMS := ["red", "green"]
const TEAM_NAMES := {"red": "Team Gingerbread", "green": "Team Snowman"}
const TEAM_COLORS := {"red": Color(1.0, 0.46, 0.48), "green": Color(0.42, 0.8, 0.5)}
## The player's own milestones: {at, coins} or {at, bombs}.
const MILESTONES := [
	{"at": 150, "coins": 500},
	{"at": 400, "bombs": 1},
	{"at": 800, "coins": 1000},
	{"at": 1500, "bombs": 2},
	{"at": 2500, "coins": 2500},
]
const MIN_TO_PLACE := 100                # throws to share in the team prize
const WIN_COINS := 3000
const LOSE_COINS := 1000
## The Giant Snowball: once every BLAST_COOLDOWN seconds the player mashes a
## button for BLAST_SECONDS; it throws BLAST_MIN to BLAST_MAX snowballs for
## their team, more the faster they tap (BLAST_TAPS taps for the most).
const BLAST_COOLDOWN := 6 * 3600
const BLAST_SECONDS := 3.0
const BLAST_MIN := 5
const BLAST_MAX := 15
const BLAST_TAPS := 18   # 6 taps a second over BLAST_SECONDS

static var week := -1                    # the week joined (TSProfile's week index); -1 none
static var team := ""
static var thrown := 0
static var claimed: Array = []           # milestone indexes claimed
## A finished fight's result, waiting to be shown and paid:
## {"team", "won", "coins", "bombs", "mine", "theirs"}; empty when none.
static var result := {}
## Snowballs thrown in a week's fight that can't be joined yet, as the last one
## isn't settled (offline, or its scores are on their way): they join it with
## the player. Week -1 for none.
static var held := 0
static var held_week := -1
## Set to force the event on (captures, tests), whatever the date.
static var force_live := false
## When the last Giant Snowball was thrown (TSClock seconds); 0 never.
static var blast_at := 0.0
## Each team's score as last asked (board id -> snowballs: the sum of its
## board), kept in the save so a fight settled offline has the last known one.
static var totals := {}
## What the player's own row on their board said when last written online.
static var row := 0
## Online.board_sum(board, done) unless a test swaps it.
static var sum_players: Callable
const TOTALS_EVERY := 30.0               # seconds between asking for the scores
static var _totals_at := -1.0e9
static var _settling := false


static func to_save() -> Dictionary:
	return {"week": week, "team": team, "thrown": thrown, "claimed": claimed.duplicate(), "result": result.duplicate(), "blast_at": blast_at,
		"totals": totals.duplicate(), "row": row, "held": held, "held_week": held_week}


static func from_save(data: Dictionary) -> void:
	week = int(data.get("week", -1))
	team = str(data.get("team", ""))
	thrown = int(data.get("thrown", 0))
	claimed = (data.get("claimed", []) as Array).duplicate()
	result = (data.get("result", {}) as Dictionary).duplicate()
	blast_at = float(data.get("blast_at", 0.0))
	totals = (data.get("totals", {}) as Dictionary).duplicate()
	row = int(data.get("row", 0))
	held = int(data.get("held", 0))
	held_week = int(data.get("held_week", -1))


# -- the season's look -------------------------------------------------------------
# The same event in each season that has one: Christmas's Snowball Fight and New
# Year's Confetti Clash. Only the words, colours, critters and scene change; the
# teams' ids ("red" on the left, "green" on the right), boards and prizes don't.
const LOOKS := {
	"snow": {
		"title": "Snowball Fight", "icon": "snowball", "teams": TEAM_NAMES, "colors": TEAM_COLORS,
		"critters": {"red": "Ginger", "green": "Snowman"},
		"next": "The next Snowball Fight starts on Monday. Pop pieces Monday to Friday to throw snowballs for your team!",
		"last": "That was the last Snowball Fight of the season. Thanks for playing!",
		"how": "How to earn snowballs",
		"how_play": "Play any level: every piece you pop throws 1 snowball for your team.",
		"how_giant": "Giant Snowball: mash the Giant Snowball button for %d-%d snowballs, once every %d hours.",
		"giant": "Giant Snowball",
		"giant_landed": "Giant Snowball! +%d snowballs for %s",
		"giant_ready": "Tap, then mash as fast as you can for %d seconds: %d-%d snowballs.",
		"giant_wait": "Rolling a new one. You can throw a Giant Snowball every %d hours.",
		"top": "Who's thrown the most snowballs for each team this week. Each team's top 3 win coins when it ends!",
		"yours": "Your snowballs",
		"join": "Throw %d snowballs by Friday night to join in.",
		"won": "%s won the Snowball Fight!",
		"behind": "Your team is behind -- throw more snowballs!",
		"prize": "Snowball Fight Top Throwers", "count": "%s snowballs",
	},
	"party": {
		"title": "Confetti Clash", "icon": "confetti_ball",
		"teams": {"red": "Team Firework", "green": "Team Party"},
		"colors": {"red": Color(0.56, 0.56, 1.0), "green": Color(1.0, 0.54, 0.76)},
		"critters": {"red": "Firework", "green": "Party"},
		"next": "The next Confetti Clash starts on Monday. Pop pieces Monday to Friday to throw confetti balls for your team!",
		"last": "That was the last Confetti Clash of the season. Thanks for playing!",
		"how": "How to earn confetti balls",
		"how_play": "Play any level: every piece you pop throws 1 confetti ball for your team.",
		"how_giant": "Giant Confetti Ball: mash the Giant Confetti Ball button for %d-%d confetti balls, once every %d hours.",
		"giant": "Giant Confetti Ball",
		"giant_landed": "Giant Confetti Ball! +%d confetti balls for %s",
		"giant_ready": "Tap, then mash as fast as you can for %d seconds: %d-%d confetti balls.",
		"giant_wait": "Stuffing a new one. You can throw a Giant Confetti Ball every %d hours.",
		"top": "Who's thrown the most confetti balls for each team this week. Each team's top 3 win coins when it ends!",
		"yours": "Your confetti balls",
		"join": "Throw %d confetti balls by Friday night to join in.",
		"won": "%s won the Confetti Clash!",
		"behind": "Your team is behind -- throw more confetti balls!",
		"prize": "Confetti Clash Top Throwers", "count": "%s confetti balls",
	},
}


## The look a season's theme gives the event; "" for a season without one.
static func look_for(theme: String) -> String:
	if TSSeasons.wants_sleigh(theme):
		return "snow"
	return "party" if TSSeasons.wants_fireworks(theme) else ""


## The look now: this season's, or, once it's over, that of the result waiting.
static func look() -> String:
	var now := look_for(TSProfile.season_theme())
	return now if now != "" else str(result.get("look", "snow"))


## The look of the fight in week `w`: its Friday's season's (a fight runs only
## in a season that lasts to its Friday).
static func look_of_week(w: int) -> String:
	var friday := (w * 7 - 3 + LENGTH_DAYS - 1) * 86400 + 43200
	var l := look_for(str(TSProfile.season_rewards(TSProfile.battle_pass_season_number(friday)).get("theme", "")))
	return l if l != "" else "snow"


static func words(key: String, l := "") -> String:
	return str(LOOKS[_known(l)][key])


static func team_name(t: String, l := "") -> String:
	return str(LOOKS[_known(l)]["teams"].get(t, "your team"))


static func team_color(t: String, l := "") -> Color:
	return LOOKS[_known(l)]["colors"][t]


## The critter (its index) that fights for a team.
static func team_critter(t: String, l := "") -> int:
	var key := str(LOOKS[_known(l)]["critters"][t])
	for i in TSProfile.CRITTERS.size():
		if TSProfile.critter_key(i) == key:
			return i
	return 0


static func _known(l: String) -> String:
	return l if LOOKS.has(l) else look()


# -- the calendar ------------------------------------------------------------------

static func _day() -> int:
	@warning_ignore("integer_division")
	return TSClock.local_unix() / 86400


static func _weekday() -> int:
	return (_day() + 3) % 7


static func _week_now() -> int:
	@warning_ignore("integer_division")
	return (_day() + 3) / 7


## Whether a fight is on now: Monday to Friday in a season that has one.
static func is_live() -> bool:
	if force_live:
		return true
	return TSNav.features_unlocked() and look_for(TSProfile.season_theme()) != "" and _weekday() < LENGTH_DAYS \
		and _season_lasts_to_friday(0) and _season_had_monday()


## Whether this season (its look) is still on the Friday of the week `weeks`
## from this one: a fight gets all five days or doesn't start.
static func _season_lasts_to_friday(weeks: int) -> bool:
	var friday := TSClock.now() + (weeks * 7 + LENGTH_DAYS - 1 - _weekday()) * 86400
	var then := look_for(str(TSProfile.season_rewards(TSProfile.battle_pass_season_number(int(friday))).get("theme", "")))
	return then != "" and then == look_for(TSProfile.season_theme())


## New Year's season opens on a Tuesday (29 Dec 2026), and its first Confetti
## Clash waits for the Monday after (4 Jan 2027): it runs whole weeks only. The
## Christmas fight starts with its season, whatever the day.
static func _season_had_monday() -> bool:
	if look_for(TSProfile.season_theme()) != "party":
		return true
	var monday := TSClock.now() - _weekday() * 86400
	return look_for(str(TSProfile.season_rewards(TSProfile.battle_pass_season_number(int(monday))).get("theme", ""))) == "party"


## Whether another fight starts next Monday.
static func another_next_week() -> bool:
	return _season_lasts_to_friday(1)


## Seconds into this week's fight (from Monday's local midnight).
static func elapsed() -> int:
	return TSClock.local_unix() - (_day() - _weekday()) * 86400 if _weekday() < LENGTH_DAYS else 0


static func seconds_left() -> int:
	return maxi(LENGTH_DAYS * 86400 - elapsed(), 0)


## How far through the fight, 0..1.
static func fraction() -> float:
	return clampf(float(elapsed()) / float(LENGTH_DAYS * 86400), 0.0, 1.0)


# -- joining and throwing ------------------------------------------------------------

## Settles a finished fight (its result waits to be shown) and joins this
## week's -- on a team picked at random, then balanced (_balance), and kept
## all week. A fight ends only on the network's word for the date (TSClock.sure):
## a phone's clock set to another day must not end it, or lose its throws.
static func roll() -> void:
	var now_week := _week_now()
	if week > now_week:
		# Joined with the clock ahead. The fight on now is the one they meant;
		# before Monday (or just flown west, back into Sunday) it waits.
		if is_live() and TSClock.sure():
			week = now_week
			thrown += _take_held()
			row = 0
			totals = {}
			TSProfile.save()
			push_board(true)
		return
	if week >= 0 and (week != now_week or _weekday() >= LENGTH_DAYS) and not TSClock.sure() and not force_live:
		return
	if week >= 0 and (week != now_week or (_weekday() >= LENGTH_DAYS and not force_live)):
		# The final scores first (the last known ones if they can't be had).
		if _settling:
			return
		_settling = true
		refresh_totals(true, func() -> void:
			_settling = false
			if week >= 0:
				_settle()
				roll())
		return
	if is_live() and week != now_week:
		week = now_week
		team = TEAMS[randi() % 2]
		thrown = _take_held()
		row = 0
		totals = {}
		claimed = []
		TSProfile.save()
		_balance()
	refresh_totals()   # the scores, at most every TOTALS_EVERY seconds


## Teams are kept even: a player who has just joined (by the coin flip, so
## there's a team at once) asks how many players are on each team's Top
## Throwers board this week, and -- if both counts come back, differ, and they
## haven't thrown a snowball yet -- moves to the smaller team. A tie, or no
## answer (offline, boards closed), keeps the coin flip. `count_players` is
## Online.board_size(board, done) unless a test swaps it.
static var count_players: Callable


static func _balance() -> void:
	var w := week
	var counts := {}
	var ask: Callable = count_players if count_players.is_valid() else Callable(Online, "board_size")
	for t: String in TEAMS:
		ask.call(board(t), func(n: int) -> void:
			counts[t] = n
			if counts.size() == TEAMS.size():
				_join_smaller(w, counts))


static func _join_smaller(w: int, counts: Dictionary) -> void:
	if w != week or thrown > 0 or team == "":
		return
	var red := int(counts.get("red", -1))
	var green := int(counts.get("green", -1))
	if red < 0 or green < 0 or red == green:
		return
	var smaller := "red" if red < green else "green"
	if smaller != team:
		team = smaller
		TSProfile.save()


## Each piece popped in a level throws a snowball.
static func note_pieces(n: int) -> void:
	if n <= 0 or not is_live():
		return
	roll()
	if _throw(n):
		push_board()


## Adds throws to the fight on now, or holds them until it can be joined.
## Whether they went in.
static func _throw(n: int) -> bool:
	if week == _week_now():
		thrown += n
		return true
	if held_week != _week_now():
		held = 0
	held_week = _week_now()
	held += n
	return false


static func _take_held() -> int:
	var n := held if held_week == _week_now() else 0
	held = 0
	held_week = -1
	return n


## After a clock set ahead (TSProfile.mend_clock): the Giant Snowball isn't put off.
static func mend() -> void:
	blast_at = minf(blast_at, TSClock.now())


# -- top throwers ------------------------------------------------------------------
# Each team has its own online board each week, "snowball_M<week>_<team>"
# ("M" for these Monday-to-Friday fights). firestore.rules allows that write
# from Sunday 10:00 UTC through Saturday 13:00 UTC — Monday to Friday in every
# timezone from UTC+14 to UTC-12, plus an hour of slack — up to the phone's
# own 100,000 clamp. A snowball_W row, from the weekend fights before this, is
# rejected. The Top Throwers tab can show either team's best without a team
# field on the row.

const PUSH_EVERY := 60.0                 # seconds between row writes while playing
## Coins for each team's top three throwers, paid once the fight's over
## (through TSProfile's board results: placed online, on a board of at least
## TSProfile.BOARD_MIN_FOR_PRIZES players, collected on Home).
const TOP_COINS := [5000, 3000, 2000]
static var _pushed_at := -1.0e9


static func board(t: String) -> String:
	return Online.board_id("snowball", "M%d_%s" % [week, t])


## Writes the player's row on their team's board: at most once a minute
## while they pop pieces, or now (`now`).
static func push_board(now := false) -> void:
	if team == "" or thrown <= 0 or week < 0:
		return
	var t := Time.get_unix_time_from_system()
	if not now and absf(t - _pushed_at) < PUSH_EVERY:
		return
	_pushed_at = t
	Online.push(board(team), mini(thrown, 100000))
	if Online.enabled() and not Online.fake():
		row = mini(thrown, 100000)


## A team's top throwers this week, best first: the board's rows (minus
## anyone the player blocked), with the player's own row on their team.
static func standings(t: String) -> Array:
	var rows: Array = Online.entries(board(t)).filter(func(e: Dictionary) -> bool: return not e.get("is_player", false) and not TSProfile.blocked_players.has(e.get("uid", "")))
	if t == team:
		rows.append({"uid": Online.uid, "name": TSProfile.player_name, "avatar": TSProfile.avatar(), "stars": thrown, "is_player": true})
	rows.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]) or (int(a["stars"]) == int(b["stars"]) and a.get("is_player", false) and not b.get("is_player", false)))
	return rows


## Whether the Giant Snowball is ready to throw.
static func blast_ready() -> bool:
	return is_live() and blast_wait() <= 0


## Seconds until the Giant Snowball is ready again.
static func blast_wait() -> int:
	return maxi(int(blast_at + BLAST_COOLDOWN - TSClock.now()), 0)


## How many snowballs a Giant Snowball mashed `taps` times throws.
static func blast_amount(taps: int) -> int:
	return clampi(BLAST_MIN + roundi(float(taps) * float(BLAST_MAX - BLAST_MIN) / float(BLAST_TAPS)), BLAST_MIN, BLAST_MAX)


## Throws the Giant Snowball: its snowballs go to the player's team and the
## cooldown starts. Returns how many it threw (0 if it wasn't ready).
static func blast(taps: int) -> int:
	if not blast_ready():
		return 0
	roll()
	var n := blast_amount(taps)
	var went_in := _throw(n)
	blast_at = TSClock.now()
	TSProfile.save()
	if went_in:
		push_board(true)
	return n


## Asks for both teams' scores (at most every TOTALS_EVERY seconds, unless
## `force`), then done() -- also when they can't be had, keeping the last.
static func refresh_totals(force := false, done := Callable()) -> void:
	var now := Time.get_unix_time_from_system()
	if week < 0 or (not force and absf(now - _totals_at) < TOTALS_EVERY):
		if done.is_valid():
			done.call()
		return
	_totals_at = now
	var w := week
	var left := [TEAMS.size()]
	var ask: Callable = sum_players if sum_players.is_valid() else Callable(Online, "board_sum")
	for t: String in TEAMS:
		var b := board(t)
		ask.call(b, func(n: int) -> void:
			if n >= 0 and w == week:
				totals[b] = n
			left[0] -= 1
			if left[0] == 0 and done.is_valid():
				done.call())


## What a team has thrown this week: its board's sum, with the player's own
## throws as they are now in place of what their row last said.
static func team_total(t: String) -> int:
	var n := int(totals.get(board(t), 0))
	if t == team:
		n = maxi(n - row, 0) + thrown
	return n


static func rival() -> String:
	return "green" if team == "red" else "red"


static func winning() -> bool:
	return team_total(team) >= team_total(rival())


## A team's share of all the snowballs thrown, 0..1 (0.5 before any).
static func share(t: String) -> float:
	var a := team_total(t)
	var b := team_total("green" if t == "red" else "red")
	return 0.5 if a + b == 0 else float(a) / float(a + b)


# -- milestones --------------------------------------------------------------------

static func milestone_reached(i: int) -> bool:
	return thrown >= int(MILESTONES[i]["at"])


static func milestone_claimed(i: int) -> bool:
	return claimed.has(i)


static func claimable_count() -> int:
	var n := 0
	for i in MILESTONES.size():
		n += int(milestone_reached(i) and not milestone_claimed(i))
	return n


## Pays a reached milestone, once. Returns what it paid ("+500 coins").
static func claim(i: int) -> String:
	if not milestone_reached(i) or milestone_claimed(i):
		return ""
	claimed.append(i)
	var got := _pay(MILESTONES[i])
	TSProfile.save()
	return got


static func _pay(m: Dictionary) -> String:
	if m.has("bombs"):
		TSProfile.add_boosters("bomb", int(m["bombs"]))
		return "+%d bomb%s" % [int(m["bombs"]), "" if int(m["bombs"]) == 1 else "s"]
	var coins := TSProfile.boost_earned_coins(int(m["coins"]))
	TSProfile.coin_count += coins
	TSProfile.note_coins(words("title"), coins)
	return "+%s coins" % TSProfile.fmt_coins(coins)


## The fight just over: who won, and what the player gets -- the team prize
## if they threw enough, and any milestones they left unclaimed. Paid now;
## `result` keeps it to show.
static func _settle() -> void:
	var was := look_of_week(week)
	var mine := team_total(team)
	var theirs := team_total(rival())
	var won := mine >= theirs
	var coins := 0
	var bombs := 0
	if thrown >= MIN_TO_PLACE:
		coins += WIN_COINS if won else LOSE_COINS
	for i in MILESTONES.size():
		if milestone_reached(i) and not milestone_claimed(i):
			coins += int(MILESTONES[i].get("coins", 0))
			bombs += int(MILESTONES[i].get("bombs", 0))
	if coins > 0:
		coins = TSProfile.boost_earned_coins(coins)
		TSProfile.coin_count += coins
		TSProfile.note_coins(words("title", was), coins)
	if bombs > 0:
		TSProfile.add_boosters("bomb", bombs)
	result = {"team": team, "won": won, "coins": coins, "bombs": bombs, "mine": mine, "theirs": theirs, "thrown": thrown, "look": was}
	# Top Throwers: the team's board is placed online like the other boards,
	# and a top-3 place pays TOP_COINS (only if the row was written online).
	var joined := board(team)
	if not TSProfile.boards_joined.has(joined):
		joined = Online.board_id("snowball", "W%d_%s" % [week, team])   # a weekend fight, from the version before
	if thrown > 0 and TSProfile.boards_joined.has(joined):
		TSProfile.pending_board_results.append({"period": "snowball", "board": joined, "stars": thrown, "team": team, "look": was})
	week = -1
	team = ""
	thrown = 0
	row = 0
	totals = {}
	claimed = []
	TSProfile.save()


## Shown (and cleared) by the screen.
static func take_result() -> Dictionary:
	var r := result
	if not r.is_empty():
		result = {}
		TSProfile.save()
	return r


## Home shows the tile while a fight is on, or a result waits.
static func show_tile() -> bool:
	return is_live() or not result.is_empty()


static func has_alert() -> bool:
	return claimable_count() > 0 or not result.is_empty() or (is_live() and week != _week_now()) or blast_ready()
