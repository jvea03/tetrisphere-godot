# Season packs reproduce the hard-coded calendar. Every day from the first
# season through 22 Feb 2027 (the last day of season 4) resolves to the same
# season, theme and pass rewards as the old formula, and so does every day
# past the last pack. A pack that leaves fields out takes them from the
# default pack, and a later start date can make the season before it longer
# than 28 days. Run with:
#   Godot.exe --headless --path . res://tests/seasons_test.tscn
extends Node

const DAYS := 28
const CALENDAR := ["2026-10-16", "2026-12-01"]
## What the landing cutscene scatters on the ground today (voyage.gd _dress):
## trees everywhere, snow instead of leaves at Christmas, fireworks at New Year.
const ARRIVAL := {
	"autumn": ["trees", "leaves"],
	"christmas": ["trees", "snow"],
	"newyear": ["trees", "leaves", "fireworks"],
	"valentine": ["trees", "leaves"],
}

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	_test_authored()
	_test_matches_the_old_formula()
	_test_past_the_last_pack()
	_test_bounds()
	_test_looks()
	_test_banners()
	_test_missing_fields_and_uneven_gap()
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _unix(date: String) -> int:
	return int(Time.get_unix_time_from_datetime_string("%sT00:00:00" % date))


func _old_starts() -> Array:
	var out: Array = []
	for d in CALENDAR:
		out.append(_unix(d))
	return out


func _old_end(n: int) -> int:
	var starts := _old_starts()
	if n < starts.size():
		return int(starts[n])
	return int(starts[starts.size() - 1]) + (n - starts.size() + 1) * DAYS * 86400


func _old_start(n: int) -> int:
	return int(_old_starts()[0]) if n <= 1 else _old_end(n - 1)


func _old_number(now: int) -> int:
	var starts := _old_starts()
	var n := 1
	for i in starts.size():
		if now >= int(starts[i]):
			n = i + 1
	var last := int(starts[starts.size() - 1])
	if now >= last:
		@warning_ignore("integer_division")
		n = starts.size() + (now - last) / (DAYS * 86400)
	return n


func _old_rewards(n: int) -> Dictionary:
	var row: Dictionary = TSProfile.BATTLE_PASS_SEASON_REWARDS[(n - 1) % TSProfile.BATTLE_PASS_SEASON_REWARDS.size()]
	# Season 4 gained the two Valentine stickers the plan left as a nice-to-have.
	# They are the only difference from the hard-coded row.
	if n == 4:
		row = row.duplicate(true)
		row["free_stickers"] = {10: "love"}
		row["paid_stickers"] = {5: "rose"}
	return row


## "" when every instant in [start, until) agrees with the old formula, else
## the first instant that doesn't, and why.
func _mismatch(start: int, until: int) -> String:
	var t := start
	while t < until:
		for at in [t, t + 12 * 3600, t + 86400 - 1]:
			if at >= until:
				continue
			var n := TSProfile.battle_pass_season_number(at)
			var want := _old_number(at)
			if n != want:
				return "at %d season %d, the old formula says %d" % [at, n, want]
			var got: Dictionary = TSProfile.season_rewards(n)
			var old: Dictionary = _old_rewards(n)
			if got != old:
				return "season %d rewards %s, old row %s" % [n, str(got), str(old)]
			if str(got.get("theme", "")) != str(old.get("theme", "")):
				return "season %d theme %s" % [n, str(got.get("theme", ""))]
		t += 86400
	return ""


func _test_authored() -> void:
	var text := FileAccess.get_file_as_string("res://seasons/default.json")
	_check("sixteen season packs and the default pack load",
		TSSeasons.authored_count() == 16 and text.contains('"planet": "New"') and text.contains('"after_last": "generic"'))


func _test_matches_the_old_formula() -> void:
	var from := _unix("2026-10-16")
	var until := _unix("2027-02-23")
	var days := (until - from) / 86400
	var why := _mismatch(from, until)
	_check("every day from 2026-10-16 through 2027-02-22 matches the old season, theme and rewards (%d days)%s" % [days, "" if why == "" else ": " + why], why == "")
	var before := _unix("2026-10-15")
	_check("the day before the calendar is still season 1, as it was",
		TSProfile.battle_pass_season_number(before) == _old_number(before) and str(TSProfile.season_rewards(1)["theme"]) == "autumn")


func _test_past_the_last_pack() -> void:
	# 23 Feb 2027 is Lucky Clover, not a repeat of Harvest Feast.
	var s5 := TSProfile.season_rewards(5)
	_check("23 Feb 2027 is Lucky Clover, not the autumn wrap",
		TSProfile.battle_pass_season_number(_unix("2027-02-23")) == 5 and str(s5["theme"]) == "lucky_clover" and str(s5["name"]) == "Lucky Clover")
	# The day season 16 ends, the next season is generic: no 2026 premium critter.
	var after := _unix("2028-01-25")
	var n := TSProfile.battle_pass_season_number(after)
	var rewards := TSProfile.season_rewards(n)
	var paid: Array = (rewards.get("paid_critters", {}) as Dictionary).values()
	_check("past the last pack is a generic season with no 2026 premium critters",
		n == 17 and str(rewards.get("theme", "")) == "horizon" and paid.is_empty() and not paid.has(52) and str(rewards.get("name", "")) == "New Horizons")


func _test_bounds() -> void:
	var ok := true
	var why := ""
	for n in range(1, 10):
		if TSProfile._season_start(n) != _old_start(n) or TSProfile._season_end(n) != _old_end(n):
			ok = false
			why = "season %d starts %d (want %d) ends %d (want %d)" % [n, TSProfile._season_start(n), _old_start(n), TSProfile._season_end(n), _old_end(n)]
			break
	_check("season starts and ends for 1-9 match the old calendar%s" % ("" if why == "" else ": " + why), ok)
	_check("season 1 still runs through to 1 Dec, not 28 days",
		TSSeasons.end_of(1) - TSSeasons.start_of(1) == _unix("2026-12-01") - _unix("2026-10-16"))


func _test_looks() -> void:
	var voyage = load("res://scripts/screens/voyage.gd")
	var ok := true
	var why := ""
	for n in range(1, 5):
		var theme := str(_old_rewards(n)["theme"])
		var got: Dictionary = TSSeasons.pack(n)
		var look: Dictionary = TSShipScene.THEMES[theme]
		var hazard: Dictionary = voyage.HAZARDS[theme]
		if got["planet"] != voyage.PLANET_NAMES[theme]:
			ok = false
			why = "season %d planet %s" % [n, str(got["planet"])]
		elif not _same_background(got["background"], look):
			ok = false
			why = "season %d background" % n
		elif not _same_hazard(got["hazard"], hazard):
			ok = false
			why = "season %d hazard %s" % [n, str(got["hazard"])]
		elif got["antics"] != TSShipScene.ANTICS.keys():
			ok = false
			why = "season %d antics %s" % [n, str(got["antics"])]
		elif got["sites"] != theme or got["arrival"] != ARRIVAL[theme]:
			ok = false
			why = "season %d sites %s arrival %s" % [n, str(got["sites"]), str(got["arrival"])]
		elif got["music"] != ("christmas" if theme == "christmas" else "default"):
			ok = false
			why = "season %d music %s" % [n, str(got["music"])]
		elif got["banner"] != "res://icons/battle_pass_banner_%s.png" % theme:
			ok = false
			why = "season %d banner %s" % [n, str(got["banner"])]
		elif (got["teams"] as Dictionary) != TSSnowball.LOOKS.get(TSSnowball.look_for(theme), {}).get("teams", {}):
			ok = false
			why = "season %d teams %s" % [n, str(got["teams"])]
		elif TSProfile.critter_key(int(got["rewards"]["paid_critters"][1])) != _paid_name(theme):
			ok = false
			why = "season %d premium critter" % n
		if not ok:
			break
	_check("seasons 1-4 carry today's planet, palette, hazard, antics, camp set, music and teams%s" % ("" if why == "" else ": " + why), ok)


func _paid_name(theme: String) -> String:
	match theme:
		"autumn":
			return "Camper"
		"christmas":
			return "Santa"
		"newyear":
			return "Firework"
		"valentine":
			return "Cupid"
	return ""


func _same_background(got: Dictionary, look: Dictionary) -> bool:
	return got["ground"] == look["ground"] and is_equal_approx(float(got["tint"]), float(look["tint"])) \
		and got["fall"] == look["fall"] and got["scatter"] == look["scatter"] and got["leaves"] == look["leaves"]


func _same_hazard(got: Dictionary, look: Dictionary) -> bool:
	return got["kind"] == look["kind"] and got["name"] == look["name"] and got["hit"] == look["hit"] \
		and got["tail"] == look["tail"] and got["burst"] == look["burst"]


func _test_banners() -> void:
	var was := TSClock.offset
	var plain := "res://icons/battle_pass_banner.png"
	var xmas := "res://icons/battle_pass_banner_christmas.png"
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-10-20T12:00:00") - Time.get_unix_time_from_system()
	var autumn_path := TSProfile.season_banner().resource_path
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-12-15T12:00:00") - Time.get_unix_time_from_system()
	var xmas_path := TSProfile.season_banner().resource_path
	TSClock.offset = Time.get_unix_time_from_datetime_string("2027-01-10T12:00:00") - Time.get_unix_time_from_system()
	var newyear_path := TSProfile.season_banner().resource_path
	TSClock.offset = Time.get_unix_time_from_datetime_string("2027-02-01T12:00:00") - Time.get_unix_time_from_system()
	var valentine_path := TSProfile.season_banner().resource_path
	TSClock.offset = was
	_check("the banner is still Christmas's own file in season 2, and the generic one in the other three",
		autumn_path == plain and xmas_path == xmas and newyear_path == plain and valentine_path == plain)


func _test_missing_fields_and_uneven_gap() -> void:
	# A pack after the last real one (not id 5, which is Lucky Clover now).
	var start16 := TSSeasons.start_of(16)
	var gap := start16 + 31 * 86400
	TSSeasons.add_pack({
		"id": 17,
		"start": Time.get_date_string_from_unix_time(gap),
		"theme": "spring",
		"hazard": {"name": "a beach ball"},
	})
	var pack: Dictionary = TSSeasons.pack(17)
	var rewards: Dictionary = pack["rewards"]
	var filled: bool = pack["theme"] == "spring" \
		and pack["planet"] == "New" \
		and str(pack["hazard"]["kind"]) == "asteroid" \
		and str(pack["hazard"]["name"]) == "a beach ball" \
		and str(pack["hazard"]["hit"]) == "BONK! An asteroid hit the ship!" \
		and (rewards["paid_critters"] as Dictionary).is_empty() \
		and (rewards["free_critters"] as Dictionary).is_empty() \
		and (rewards["paid_parts"] as Dictionary).is_empty() \
		and not rewards.has("free_stickers") \
		and str(rewards["theme"]) == "spring" \
		and pack["music"] == "default" \
		and pack["sites"] == "autumn" \
		and (pack["teams"] as Dictionary).is_empty() \
		and pack["antics"] == TSShipScene.ANTICS.keys() \
		and pack["arrival"] == ["trees", "leaves"] \
		and pack["banner"] == "res://icons/battle_pass_banner.png" \
		and pack["background"]["ground"] == TSShipScene.THEMES["autumn"]["ground"] \
		and pack["planet"] != "Autumn"
	var after := TSProfile.season_rewards(18)
	var long: bool = TSProfile.battle_pass_season_number(gap - 1) == 16 \
		and TSProfile.battle_pass_season_number(gap) == 17 \
		and TSSeasons.end_of(16) == gap \
		and TSSeasons.end_of(16) - TSSeasons.start_of(16) == 31 * 86400 \
		and TSSeasons.end_of(17) - TSSeasons.start_of(17) == DAYS * 86400 \
		and TSProfile.battle_pass_season_number(gap + DAYS * 86400) == 18 \
		and str(after.get("theme", "")) == "horizon" \
		and (after.get("paid_critters", {}) as Dictionary).is_empty() \
		and TSProfile.season_rewards(1) == _old_rewards(1)
	TSSeasons.reload()
	var back: bool = TSSeasons.authored_count() == 16 \
		and TSProfile.battle_pass_season_number(_unix("2027-02-23")) == 5 \
		and str(TSProfile.season_rewards(5)["theme"]) == "lucky_clover" \
		and TSSeasons.end_of(16) - TSSeasons.start_of(16) == DAYS * 86400
	_check("a pack that leaves fields out takes the default pack's, not season 1's look", filled)
	_check("its start 31 days after season 16 makes season 16 that long, and the season after it stays generic", long)
	_check("removing the test pack puts 23 Feb back on Lucky Clover", back)
