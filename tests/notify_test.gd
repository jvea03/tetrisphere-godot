# The reminders scheduled as the game goes to the background
# (scripts/meta/notify.gd): night-time ones move to 9 am, a chest unlocking
# gets one, a quick chest doesn't, and the daily one's words follow the Daily
# Egg's unlock and the streak. A scene, like the other tests, so the Online
# autoload exists before profile.gd is compiled. Run with:
#   Godot.exe --headless --path . res://tests/notify_test.tscn
extends Node

const N := preload("res://scripts/meta/notify.gd")

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _find(list: Array, id: int) -> Dictionary:
	for r in list:
		if int(r["id"]) == id:
			return r
	return {}


func _ready() -> void:
	var h := 3600
	_check("a daytime reminder stays put", int(N._entry(1, "", "", h, 10 * h)["seconds"]) == h)
	_check("11 pm moves to 9 am", int(N._entry(1, "", "", h, 22 * h)["seconds"]) == 11 * h)
	_check("3 am moves to 9 am", int(N._entry(1, "", "", 2 * h, h)["seconds"]) == 8 * h)

	TSProfile.use_test_profile(3)
	TSProfile.first_play_date = "2026-01-01"   # not a first-day player (see the welcome-back check below)
	TSChests.slots = [{}, {}, {}, {}]
	var early := N.reminders()
	_check("no chest, no chest reminder", _find(early, N.CHEST).is_empty())
	_check("before the Daily Egg: the next critter", str(_find(early, N.DAILY).get("title", "")).contains("critter"))
	_check("the three-day nudge", int(_find(early, N.COMEBACK).get("seconds", 0)) >= N.COMEBACK_SECONDS)

	var slot := TSChests.give(TSChests.RARE)
	TSChests.start_unlock(slot)
	var chest := _find(N.reminders(), N.CHEST)
	_check("an unlocking rare chest gets one", not chest.is_empty() and int(chest["seconds"]) >= TSChests.seconds_left(slot))
	TSChests.slots = [{}, {}, {}, {}]
	slot = TSChests.give(TSChests.COMMON)
	TSChests.start_unlock(slot)
	_check("a five-minute chest gets none", _find(N.reminders(), N.CHEST).is_empty() or TSChests.seconds_left(slot) >= N.MIN_SECONDS)

	TSProfile.expedition_runs = {}
	_check("no expedition out, no expedition reminder", _find(N.reminders(), N.EXPEDITION).is_empty())
	var now := TSProfile._now_unix()
	TSProfile.expedition_runs = {"coins": {"end": now + 3 * h}, "materials": {"end": now + 2 * h}}
	var trip := _find(N.reminders(), N.EXPEDITION)
	_check("the first team home gets one", not trip.is_empty() and int(trip["seconds"]) >= 2 * h - 5 and int(trip["seconds"]) < 3 * h - 5 + 12 * h)
	TSProfile.expedition_runs = {"fuel": {"end": now - 60}}
	_check("one already back gets none", _find(N.reminders(), N.EXPEDITION).is_empty())
	TSProfile.expedition_runs = {"fuel": {"end": now + 2 * h}}

	TSProfile.last_level = TSNav.DAILY_UNLOCK_LEVEL
	TSProfile.login_streak_count = 4
	_check("a streak names its days", str(_find(N.reminders(), N.DAILY).get("title", "")).contains("4-day"))
	TSProfile.login_streak_count = 1
	_check("otherwise the Daily Egg", str(_find(N.reminders(), N.DAILY).get("title", "")).contains("Daily Egg"))
	TSProfile.first_play_date = TSClock.date_string()
	var back := _find(N.reminders(), N.DAILY)
	_check("a new player's first day: tomorrow's welcome-back gift", str(back.get("title", "")).contains("welcome-back") and int(back["seconds"]) > 86400 - TSClock.local_unix() % 86400)
	TSProfile.notify_asked = false
	TSProfile.last_level = 5
	_check("reminders ask is not due on the level 4 Home visit", not TSNav.notify_ask_due())
	TSProfile.last_level = 6
	_check("reminders ask is due after the level 5 win", TSNav.notify_ask_due())
	TSProfile.notify_asked = true
	TSProfile.first_play_date = "2026-01-01"
	for r in N.reminders():
		var at := (TSClock.local_unix() % 86400 + int(r["seconds"])) % 86400 / 3600
		_check("%d lands in waking hours" % int(r["id"]), at >= N.QUIET_TO and at < N.QUIET_FROM)

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
