# GameAnalytics (the GA autoload, scripts/meta/game_analytics.gd): off on a
# test's throwaway profile; forced on, the game's TSAnalytics events arrive as
# GameAnalytics sessions, progression and design events, a purchase as a
# business event in USD cents; where the law asks first (TSPrivacyRegion)
# nothing runs until a yes, a no stands, and Settings -> Share usage data turns
# it off and on. Nothing goes over the network (the client is held as if the
# server had refused it). Run with:
#   Godot.exe --headless --path . res://tests/ga_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(40)
	_run.call_deferred()


func _events(category: String) -> Array:
	return GA._queue.filter(func(e: Dictionary) -> bool: return e["category"] == category)


func _has(category: String, event_id: String) -> bool:
	return _events(category).any(func(e: Dictionary) -> bool: return str(e.get("event_id", "")) == event_id)


func _last(category: String) -> Dictionary:
	var list := _events(category)
	return list[-1] if not list.is_empty() else {}


## Google's test phones and emulators report nothing, whatever the switches say.
func _test_test_devices() -> void:
	TSPrivacyRegion.override = 0
	TSProfile.analytics_consent = "yes"
	TSProfile.analytics_enabled = true
	TSAnalytics.test_device_override = 1
	GA.set_opt_out(true)
	GA.enable_after_consent()
	_check("a test device runs no GameAnalytics", not GA.enabled)
	_check("nor Firebase and Meta", not TSAnalytics._allowed())
	TSAnalytics.test_device_override = 0
	GA.enable_after_consent()
	_check("the same settings on a player's phone do", GA.enabled and TSAnalytics._allowed())
	TSAnalytics.test_device_override = -1
	_check("without the Android plugin no device is a test device", not TSAnalytics.is_test_device())


func _run() -> void:
	_check("off on a test's throwaway profile", not GA.enabled)

	# Forced on, as a phone outside the regulated countries; never sent.
	GA._forced_platform = "android"
	GA._dead = true   # flush() then never posts
	TSPrivacyRegion.override = 0
	TSProfile.analytics_consent = ""
	TSProfile.analytics_enabled = true
	GA.enable_after_consent()
	_check("on for a phone where no consent is asked", GA.enabled)
	_check("a session opens: a user event and Session:Start", not _events("user").is_empty() and _has("design", "Session:Start"))
	_check("the forced test reports to the sandbox, never a real game", GA._sandbox() and GA._game_key() == GA.GAME_KEY_SANDBOX)

	TSAnalytics.level_start(12, "level")
	_check("a level start is a progression Start", _has("progression", "Start:Level:Level_012"))
	TSAnalytics.level_end(12, true, "level", 83.4, 21, 2)
	var done := _last("progression")
	_check("a win is a Complete with the attempt and the hearts left as score (%s)" % done, str(done.get("event_id", "")) == "Complete:Level:Level_012" and int(done.get("attempt_num", 0)) == 1 and int(done.get("score", -1)) == 2)
	_check("with the play time and drops as design events", _has("design", "Level:Seconds:Level") and _has("design", "Level:Drops:Level"))
	_check("no pieces left without a counter", not _has("design", "Win:PiecesLeft:Level:Level_012"))
	TSAnalytics.level_start(13, "level")
	TSAnalytics.level_end(13, true, "level", 60.0, 15, 3, 4)
	var spare := _last("design")
	_check("a win with a counter sends its pieces left, level by level (%s)" % spare, str(spare.get("event_id", "")) == "Win:PiecesLeft:Level:Level_013" and int(spare.get("value", -1)) == 4)
	TSAnalytics.level_start(41, "challenge")
	TSAnalytics.level_end(41, false, "challenge", 120.0, 30, 0)
	_check("a challenge lost is a Fail under Challenge", _has("progression", "Fail:Challenge:Level_041"))
	TSAnalytics.event("ad_inter_owed", {"level": 33})
	var owed := _last("design")
	_check("the interstitial events keep Duckdoku's names (%s)" % owed, str(owed.get("event_id", "")) == "Ad:Interstitial:Owed" and int(owed.get("value", 0)) == 33)
	TSAnalytics.intro_start()
	_check("the cutscene is a first-run step", _has("design", "FirstRun:Intro:Start"))
	TSAnalytics.tutorial_step(0, "aim", 1)
	TSAnalytics.tutorial_skip(1, "drop", 1)
	_check("a lesson step and a skip are their own design events", _has("design", "Tutorial:L1:Aim") and _has("design", "Tutorial:Skip:L1:Drop"))

	Billing.purchase_result.emit("egg_coins_5000", true)
	var buy := _last("business")
	_check("a purchase is a business event in USD cents (%s)" % buy, str(buy.get("event_id", "")) == "IAP:egg_coins_5000" and int(buy.get("amount", 0)) == 99 and str(buy.get("currency", "")) == "USD")
	Billing.purchase_result.emit("egg_coins_5000", false)
	_check("a failed purchase is not", _events("business").size() == 1)
	# The No Ads pass is $4.99 until 6 Dec 2026 00:00 UTC, then $7.99. Pinned
	# here on the unix clock (not TSClock, which the economy checks below hold
	# on 15 Nov), so both sides are checked whatever day this runs.
	var was_price := TSProfile.no_ads_price_unix
	var at := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 6, "hour": 0, "minute": 0, "second": 0})
	TSProfile.no_ads_price_unix = float(at) - 1.0
	Billing.purchase_result.emit(Billing.NO_ADS, true)
	var early := _last("business")
	_check("a No Ads pass bought before 6 Dec reports $4.99 (%s)" % early, str(early.get("event_id", "")) == "IAP:egg_no_ads_pass" and int(early.get("amount", 0)) == 499 and str(early.get("currency", "")) == "USD")
	TSProfile.no_ads_price_unix = float(at)
	Billing.purchase_result.emit(Billing.NO_ADS, true)
	var later := _last("business")
	_check("and from 6 Dec 2026 UTC reports $7.99 (%s)" % later, str(later.get("event_id", "")) == "IAP:egg_no_ads_pass" and int(later.get("amount", 0)) == 799)
	Billing.purchase_result.emit(Billing.NO_ADS, false)
	_check("a failed No Ads purchase is not reported", _events("business").size() == 3)
	TSProfile.no_ads_price_unix = was_price
	_check("every event carries the platform and who sees ads", GA._queue.all(func(e: Dictionary) -> bool: return e["platform"] == "android" and e["custom_01"] in ["free", "payer", "noads"]))

	# The economy: coins and materials in and out, as resource events.
	# Held on 15 Nov 2026 (autumn), whatever today is. The build events name
	# a part by its own name; the check uses part_name, which is that name on
	# the autumn camp and a season's work site otherwise (a Yule Log Fire once
	# Christmas has started).
	var was_clock := TSClock.offset
	TSClock.offset = Time.get_unix_time_from_datetime_string("2026-11-15T12:00:00") - Time.get_unix_time_from_system()
	TSProfile.planet_season = 0
	TSProfile.planet_theme = "autumn"
	TSProfile.coin_count = 10000000
	TSProfile.materials = 1000000
	var critter := -1
	for i in TSProfile.CRITTER_COUNT:
		if not TSProfile.is_critter_unlocked(i) and not TSProfile.is_critter_hidden(i) and not TSProfile.is_critter_pass_exclusive(i):
			critter = i
			break
	var price := TSProfile.critter_unlock_cost(critter)
	TSProfile.unlock_critter(critter)
	var spend := _last("resource")
	_check("buying a critter is a coin sink (%s)" % spend, str(spend.get("event_id", "")) == "Sink:Coins:Critter:Unlock" and int(spend.get("amount", 0)) == price)
	_check("and a design event by its rarity", _events("design").any(func(e: Dictionary) -> bool: return str(e["event_id"]).begins_with("Critter:Unlock:")))
	var part := -1
	for i in TSProfile.PART_COUNT:
		if TSProfile.part_build_block(i) == "":
			part = i
			break
	var part_id := TSProfile.part_name(part).replace(" ", "")
	TSProfile.start_part_build(part)
	_check("a build spends coins and materials on its part (%s)" % part_id, _has("resource", "Sink:Coins:Camp:" + part_id) and _has("resource", "Sink:Materials:Camp:" + part_id))
	_check("and says which part and level", _has("design", "Camp:Build:" + part_id))
	TSProfile.skip_part_build(part)
	_check("finishing it says so", _has("design", "Camp:Built:" + part_id))
	var before := _events("resource").size()
	TSProfile.add_stars(2)
	_check("a win's coins are a source", _events("resource").size() > before and _has("resource", "Source:Coins:Level:Win"))
	TSClock.offset = was_clock

	# Events that waited on disk come back as the server takes them.
	TSAnalytics.level_end(12, true, "level", 30.0, 9, 2)
	GA._push({"category": "session_end", "length": 30})
	var waited := JSON.stringify(GA._queue)
	var count: int = GA._queue.size()
	GA._save_queue()
	GA._queue.clear()
	GA._load_queue()
	_check("saved events reload exactly as they were, whole numbers whole", GA._queue.size() == count and JSON.stringify(GA._queue) == waited)
	GA._pending = "events"
	GA._sending = count
	GA._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), PackedByteArray())
	GA._queue.clear()
	GA._load_queue()
	_check("and once sent they are not sent again at the next launch", GA._queue.is_empty())

	# The UK and nearby: nothing until a yes.
	GA.set_opt_out(true)
	_check("opting out stops it and drops what waited", not GA.enabled and GA._queue.is_empty())
	TSPrivacyRegion.override = 1
	TSProfile.analytics_enabled = true
	TSProfile.analytics_consent = ""
	_check("a regulated phone is asked first", TSPrivacyRegion.needs_prompt() and not TSPrivacyRegion.analytics_allowed())
	GA.enable_after_consent()
	_check("and sends nothing before an answer", not GA.enabled)
	TSAnalytics.level_start(13, "level")
	_check("(not even queued)", GA._queue.is_empty())
	TSProfile.analytics_consent = "yes"
	GA.enable_after_consent()
	_check("a yes starts it at once", GA.enabled and _has("design", "Session:Start"))
	TSProfile.analytics_consent = "no"
	TSPrivacyRegion.override = 0
	_check("a no stands wherever the player goes", not TSPrivacyRegion.analytics_allowed() and not TSPrivacyRegion.needs_prompt())

	# Settings -> Share usage data.
	TSProfile.set_toggle("analytics_enabled", true)
	_check("turning it on in Settings undoes the no", TSProfile.get_toggle("analytics_enabled") and TSProfile.analytics_consent == "yes")
	TSProfile.set_toggle("analytics_enabled", false)
	_check("and off turns it off", not TSProfile.get_toggle("analytics_enabled") and not TSPrivacyRegion.analytics_allowed())
	TSTunables.apply({"analytics_enabled": false})
	TSProfile.set_toggle("analytics_enabled", true)
	TSProfile.analytics_consent = ""
	TSPrivacyRegion.override = 1
	_check("the kill switch: no question asked", not TSPrivacyRegion.needs_prompt())
	TSTunables.apply({"analytics_enabled": true})
	_test_test_devices()

	_check("os versions the server refuses go as 0", GA.clean_os_version("18.1") == "18.1" and GA.clean_os_version("36.S918BXXU5CXK1") == "0")
	_check("the region comes from the locale's country", TSPrivacyRegion.country_of("en_GB") == "GB" and TSPrivacyRegion.country_of("zh_Hans_CN") == "CN" and TSPrivacyRegion.country_of("fr") == "")

	GA.set_opt_out(true)
	TSPrivacyRegion.override = -1
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
