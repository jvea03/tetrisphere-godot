# level_10_won is once per player (Google Ads), and Meta's tutorial event is
# once. Main already maps those Firebase events to Meta (meta_event_for);
# this checks the once-flags. Off-device, TSAnalytics.recent is what would
# be sent. Run with:
#   godot --headless --path . res://tests/level_events_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(1)
	_run.call_deferred()


func _count(name: String) -> int:
	var n := 0
	for e in TSAnalytics.recent:
		if e[0] == name:
			n += 1
	return n


func _param(name: String, key: String) -> Variant:
	for i in range(TSAnalytics.recent.size() - 1, -1, -1):
		if TSAnalytics.recent[i][0] == name:
			return TSAnalytics.recent[i][1].get(key, null)
	return null


func _firebase_name_ok(name: String) -> bool:
	if name.length() < 1 or name.length() > 40:
		return false
	if name.begins_with("firebase_") or name.begins_with("google_") or name.begins_with("ga_"):
		return false
	var reserved := ["ad_click", "ad_impression", "app_remove", "error", "first_open", "in_app_purchase", "session_start", "screen_view", "user_engagement"]
	if reserved.has(name):
		return false
	var first := name.unicode_at(0)
	if not ((first >= 65 and first <= 90) or (first >= 97 and first <= 122)):
		return false
	for i in name.length():
		var c := name.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
		if not ok:
			return false
	return true


func _reset_flags() -> void:
	TSProfile.level_10_won_sent = false
	TSProfile.meta_tutorial_sent = false
	TSProfile.valuable_player_sent = false
	TSProfile.rewarded_earned_count = 0
	TSAnalytics.recent.clear()


func _allow() -> void:
	TSPrivacyRegion.override = 0
	TSAnalytics.test_device_override = 0
	TSProfile.analytics_enabled = true
	TSProfile.analytics_consent = ""


func _run() -> void:
	_check("level_10_won is a Firebase event name", _firebase_name_ok("level_10_won"))
	_check("valuable_player is a Firebase event name", _firebase_name_ok("valuable_player"))
	var mapped := TSAnalytics.meta_event_for("level_10_won", {})
	_check("Meta still maps level 10 to fb_mobile_level_achieved", mapped.size() == 2 and mapped[0] == "fb_mobile_level_achieved" and int(mapped[1]["fb_level"]) == 10)
	var tutorial := TSAnalytics.meta_event_for("tutorial_complete", {})
	_check("Meta still maps the lesson to fb_mobile_tutorial_completion", tutorial.size() == 2 and tutorial[0] == "fb_mobile_tutorial_completion")

	_allow()
	_reset_flags()
	TSAnalytics.level_end(10, false, "level")
	TSAnalytics.level_end(10, true, "daily")
	TSAnalytics.level_end(10, true, "challenge")
	_check("a loss, a daily and a challenge do not count as level 10", _count("level_10_won") == 0 and not TSProfile.level_10_won_sent)

	_reset_flags()
	TSAnalytics.level_end(10, true, "level")
	_check("the first allowed level-10 win sends level_10_won once", _count("level_10_won") == 1 and TSProfile.level_10_won_sent)
	_check("and valuable_player with why level_10", _count("valuable_player") == 1 and str(_param("valuable_player", "why")) == "level_10")
	var after_first := TSAnalytics.recent.size()
	TSAnalytics.level_end(10, true, "level")
	TSAnalytics.level_end(10, true, "level")
	_check("replays do not send level_10_won or valuable_player again", _count("level_10_won") == 1 and _count("valuable_player") == 1 and TSAnalytics.recent.size() == after_first + 4)
	_check("those replays still send level_complete", _count("level_complete") == 3)

	_reset_flags()
	TSAnalytics.level_end(1, true, "level")
	TSAnalytics.level_end(1, true, "level")
	_check("tutorial_complete still fires on every level-1 win", _count("tutorial_complete") == 2)
	_check("and each of those wins sends level_complete", _count("level_complete") == 2)
	var named_first_open := false
	for e in TSAnalytics.recent:
		if e[0] == "first_open":
			named_first_open = true
	_check("first_open is not sent as a custom event", not named_first_open)

	_reset_flags()
	TSAnalytics.level_end(5, true, "level")
	TSAnalytics.level_end(5, true, "level")
	_check("level_5_won still fires on every win", _count("level_5_won") == 2)

	_reset_flags()
	TSAnalytics.rewarded_earned()
	TSAnalytics.rewarded_earned()
	TSAnalytics.rewarded_earned()
	_check("the 3rd rewarded ad sends valuable_player why rewarded_ads", _count("valuable_player") == 1 and str(_param("valuable_player", "why")) == "rewarded_ads")
	TSAnalytics.recent.clear()
	TSAnalytics.level_end(10, true, "level")
	_check("level 10 after that still sends level_10_won, not a second valuable_player", _count("level_10_won") == 1 and _count("valuable_player") == 0)

	# A win before consent does not consume the one level_10_won.
	_reset_flags()
	TSPrivacyRegion.override = 1
	TSProfile.analytics_consent = ""
	TSProfile.analytics_enabled = true
	_check("a regulated phone with no answer is not allowed", not TSPrivacyRegion.analytics_allowed())
	TSAnalytics.level_end(10, true, "level")
	_check("before Allow, level_10_won is not sent and the flag stays clear", _count("level_10_won") == 0 and not TSProfile.level_10_won_sent)
	TSAnalytics.recent.clear()
	TSProfile.analytics_consent = "yes"
	TSAnalytics.level_end(10, true, "level")
	_check("the next allowed win sends level_10_won once", _count("level_10_won") == 1 and TSProfile.level_10_won_sent)
	TSAnalytics.recent.clear()
	TSAnalytics.level_end(10, true, "level")
	_check("and a replay after that does not", _count("level_10_won") == 0)

	TSProfile.last_level = 15
	_reset_flags()
	TSProfile.last_level = 15
	_check("a pre-flag save past level 10 is already sent", TSProfile.note_legacy_analytics_flags(false, false) and TSProfile.level_10_won_sent and TSProfile.meta_tutorial_sent)
	TSAnalytics.recent.clear()
	_allow()
	TSAnalytics.level_end(10, true, "level")
	_check("so a replay on that save does not emit level_10_won", _count("level_10_won") == 0)
	TSProfile.last_level = 10
	_reset_flags()
	TSProfile.last_level = 10
	TSProfile.note_legacy_analytics_flags(false, false)
	_check("level 10 not yet won is not backfilled (the tutorial is)", not TSProfile.level_10_won_sent and TSProfile.meta_tutorial_sent)
	TSProfile.last_level = 1
	_reset_flags()
	TSProfile.last_level = 1
	_check("a brand-new save backfills nothing", not TSProfile.note_legacy_analytics_flags(false, false) and not TSProfile.level_10_won_sent and not TSProfile.meta_tutorial_sent)
	TSProfile.last_level = 40
	TSProfile.level_10_won_sent = false
	TSProfile.meta_tutorial_sent = false
	_check("keys this version wrote are not backfilled over", not TSProfile.note_legacy_analytics_flags(true, true) and not TSProfile.level_10_won_sent and not TSProfile.meta_tutorial_sent)

	_roundtrip()

	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _roundtrip() -> void:
	var paths := ["user://profile.cfg", "user://profile.cfg.bak", "user://profile.cfg.tmp"]
	var kept := {}
	for path in paths:
		if FileAccess.file_exists(path):
			kept[path] = FileAccess.get_file_as_bytes(path)
	var was_persist := TSProfile.persist
	TSProfile.persist = true
	TSProfile.last_level = 11
	TSProfile.level_10_won_sent = false
	TSProfile.meta_tutorial_sent = true
	TSProfile.valuable_player_sent = true
	TSProfile.save()
	TSProfile.level_10_won_sent = true
	TSProfile.meta_tutorial_sent = false
	TSProfile.valuable_player_sent = false
	TSProfile._loaded = false
	TSProfile.ensure_loaded()
	_check("a restart keeps won-but-not-sent", not TSProfile.level_10_won_sent and TSProfile.meta_tutorial_sent and TSProfile.valuable_player_sent)
	TSAnalytics.recent.clear()
	_allow()
	TSAnalytics.level_end(10, true, "level")
	_check("that restart still sends level_10_won once when allowed", _count("level_10_won") == 1 and TSProfile.level_10_won_sent)
	TSProfile._loaded = false
	TSProfile.level_10_won_sent = false
	TSProfile.ensure_loaded()
	TSAnalytics.recent.clear()
	TSAnalytics.level_end(10, true, "level")
	_check("and a second launch does not send it again", TSProfile.level_10_won_sent and _count("level_10_won") == 0)
	TSProfile.persist = was_persist
	for path in paths:
		if kept.has(path):
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(kept[path])
				f.close()
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
