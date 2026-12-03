# GameAnalytics native ads events (category "ads") and the purchase design
# events that carry how many ads this player had seen. Consent off, the
# Settings switch, the kill switch and a test device send nothing, the same
# gate as every other event. An old save loads the new counters as 0.
# Nothing goes over the network (the client is held as if the server had
# refused it). Run with:
#   Godot.exe --headless --path . res://tests/ga_ads_test.tscn
extends Node

var _failures := 0


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(40)
	_run.call_deferred()


func _ads(action: String, ad_type: String, placement: String) -> Array:
	return GA._queue.filter(func(e: Dictionary) -> bool:
		return str(e.get("category", "")) == "ads" and str(e.get("ad_action", "")) == action \
			and str(e.get("ad_type", "")) == ad_type and str(e.get("ad_placement", "")) == placement)


func _one_ad(action: String, ad_type: String, placement: String, reason: String = "") -> bool:
	var list := _ads(action, ad_type, placement)
	if list.size() != 1:
		return false
	var ev: Dictionary = list[0]
	if str(ev.get("ad_sdk_name", "")) != "admob":
		return false
	if str(ev.get("custom_01", "")) not in ["free", "payer", "noads"]:
		return false
	if action == "failed_show":
		return str(ev.get("ad_fail_show_reason", "")) == reason
	return not ev.has("ad_fail_show_reason")


func _design(event_id: String) -> Dictionary:
	for ev in GA._queue:
		if str(ev.get("category", "")) == "design" and str(ev.get("event_id", "")) == event_id:
			return ev
	return {}


func _design_count(event_id: String) -> int:
	var n := 0
	for ev in GA._queue:
		if str(ev.get("category", "")) == "design" and str(ev.get("event_id", "")) == event_id:
			n += 1
	return n


func _enable() -> void:
	GA._forced_platform = "android"
	GA._dead = true
	TSPrivacyRegion.override = 0
	TSProfile.analytics_consent = "yes"
	TSProfile.analytics_enabled = true
	TSAnalytics.test_device_override = -1
	TSTunables.apply({"analytics_enabled": true})
	GA.enable_after_consent()


func _run() -> void:
	_check("off on a test's throwaway profile", not GA.enabled)

	# Where the law asks first: nothing, not even queued, until a yes.
	GA.set_opt_out(true)
	TSPrivacyRegion.override = 1
	TSProfile.analytics_enabled = true
	TSProfile.analytics_consent = ""
	GA._forced_platform = "android"
	GA._dead = true
	GA.enable_after_consent()
	Ads.rewarded_shown.emit("win_double")
	Ads.rewarded_result.emit(true)
	Ads.interstitial_started.emit("Level")
	Ads.interstitial_closed.emit()
	_check("consent off sends no ads event", not GA.enabled and GA._queue.is_empty())

	TSProfile.analytics_consent = "yes"
	_enable()
	_check("a yes starts it", GA.enabled)
	TSProfile.rewarded_earned_count = 0
	TSProfile.interstitials_shown_count = 0
	TSProfile.purchase_count = 0
	TSProfile.is_payer = false
	TSProfile.no_ads = false

	# Rewarded: show as the simulated ad appears, reward when it finishes.
	var earned_before := TSProfile.rewarded_earned_count
	Ads.show_rewarded("win_double")
	_check("a rewarded show is an ads event", _one_ad("show", "rewarded_video", "win_double"))
	_check("and not a reward until it is earned", _ads("reward_received", "rewarded_video", "win_double").is_empty() and _design_count("Ad:Rewarded:Earned") == 0)
	await get_tree().create_timer(Ads.SIMULATED_SECONDS + 0.6).timeout
	_check("earning it is reward_received, and the old Earned event", _one_ad("reward_received", "rewarded_video", "win_double") and _design_count("Ad:Rewarded:Earned") == 1)
	_check("and the lifetime rewarded count goes up by one", TSProfile.rewarded_earned_count == earned_before + 1)

	# Closed early, after it was on screen: the old Skipped event, no failed_show.
	Ads.last_rewarded_placement = "extra_heart"
	Ads.last_rewarded_shown = true
	Ads.last_rewarded_fail_reason = ""
	Ads.rewarded_shown.emit("extra_heart")
	Ads._finish_rewarded(false)
	_check("a skip after show keeps Ad:Rewarded:Skipped and sends no failed_show", _one_ad("show", "rewarded_video", "extra_heart") and _ads("failed_show", "rewarded_video", "extra_heart").is_empty() and _design_count("Ad:Rewarded:Skipped") == 1)
	_check("a skip does not count as earned", TSProfile.rewarded_earned_count == earned_before + 1)

	# Never appeared.
	Ads.last_rewarded_placement = "chest_speedup"
	Ads.last_rewarded_shown = false
	Ads.last_rewarded_fail_reason = "no_fill"
	Ads._finish_rewarded(false)
	_check("a rewarded no-fill is failed_show", _one_ad("failed_show", "rewarded_video", "chest_speedup", "no_fill"))
	_check("and still the old Skipped design event", _design_count("Ad:Rewarded:Skipped") == 2)
	Ads.last_rewarded_placement = "camp_speedup"
	Ads.last_rewarded_shown = false
	Ads.last_rewarded_fail_reason = "internal_error"
	Ads._finish_rewarded(false)
	_check("a rewarded ad that will not show is internal_error", _one_ad("failed_show", "rewarded_video", "camp_speedup", "internal_error"))
	Ads.last_rewarded_placement = "login_double"
	Ads.last_rewarded_shown = false
	Ads.last_rewarded_fail_reason = "not-a-reason"
	Ads._finish_rewarded(false)
	_check("a reason the server would refuse becomes unknown", _one_ad("failed_show", "rewarded_video", "login_double", "unknown"))
	Ads.rewarded_shown.emit("")
	_check("an empty placement is unknown", _one_ad("show", "rewarded_video", "unknown"))

	# Interstitial: show when it starts, failed_show only when nothing loaded.
	var shown_before := TSProfile.interstitials_shown_count
	Ads.show_interstitial("Level")
	_check("an interstitial show is an ads event and the old Shown event", _one_ad("show", "interstitial", "Level") and _design_count("Ad:Interstitial:Shown:Level") == 1)
	_check("and counts as shown", TSProfile.interstitials_shown_count == shown_before + 1)
	await get_tree().create_timer(Ads.SIMULATED_SECONDS + 0.6).timeout
	_check("closing it keeps Ad:Interstitial:Closed and sends no failed_show", _design_count("Ad:Interstitial:Closed:Level") == 1 and _ads("failed_show", "interstitial", "Level").is_empty())
	var shown_after := TSProfile.interstitials_shown_count
	Ads.last_interstitial_source = "Home"
	Ads.last_interstitial_filled = false
	Ads._busy = true
	Ads._finish_interstitial()
	_check("a no-fill is failed_show and the old NoFill event", _one_ad("failed_show", "interstitial", "Home", "no_fill") and _design_count("Ad:Interstitial:NoFill:Home") == 1)
	_check("a no-fill does not count as shown", TSProfile.interstitials_shown_count == shown_after)

	# Purchases: the counts at that moment, and whether it is the first.
	TSProfile.rewarded_earned_count = 4
	TSProfile.interstitials_shown_count = 11
	TSProfile.is_payer = false
	TSProfile.purchase_count = 0
	TSProfile.record_purchase()
	Billing.purchase_result.emit("egg_coins_16000", true)
	var total := _design("Purchase:AdsBefore:egg_coins_16000")
	var rewarded := _design("Purchase:RewardedBefore:2-4")
	var inters := _design("Purchase:InterBefore:10-24")
	_check("the purchase total is rewarded plus interstitials (%s)" % int(total.get("value", -1)), int(total.get("value", -1)) == 15)
	_check("the rewarded band carries the exact count (%s)" % int(rewarded.get("value", -1)), int(rewarded.get("value", -1)) == 4)
	_check("the interstitial band carries the exact count (%s)" % int(inters.get("value", -1)), int(inters.get("value", -1)) == 11)
	_check("the first purchase says so", not _design("Purchase:First:Yes").is_empty() and _design("Purchase:First:No").is_empty())
	var buy := GA._queue.filter(func(e: Dictionary) -> bool: return str(e.get("event_id", "")) == "IAP:egg_coins_16000")
	_check("and the business event is unchanged", buy.size() == 1 and int(buy[0].get("amount", 0)) == 299)
	var designs_before := GA._queue.filter(func(e: Dictionary) -> bool: return str(e.get("category", "")) == "design" and str(e.get("event_id", "")).begins_with("Purchase:")).size()
	var business_before := GA._queue.filter(func(e: Dictionary) -> bool: return str(e.get("category", "")) == "business").size()
	Billing.purchase_result.emit("egg_coins_16000", false)
	var designs_after := GA._queue.filter(func(e: Dictionary) -> bool: return str(e.get("category", "")) == "design" and str(e.get("event_id", "")).begins_with("Purchase:")).size()
	var business_after := GA._queue.filter(func(e: Dictionary) -> bool: return str(e.get("category", "")) == "business").size()
	_check("a failed purchase adds no companion event", designs_after == designs_before and business_after == business_before)
	TSProfile.record_purchase()
	Billing.purchase_result.emit("egg_bundle_mega", true)
	_check("the next purchase is not the first", not _design("Purchase:First:No").is_empty())
	_check("and names its own product with the same counts", int(_design("Purchase:AdsBefore:egg_bundle_mega").get("value", -1)) == 15)
	# An older payer, whose save never stored a count: the next buy is not their first.
	TSProfile.is_payer = true
	TSProfile.purchase_count = 0
	TSProfile.record_purchase()
	_check("an old payer's count starts past the first", TSProfile.purchase_count == 2 and not TSProfile.purchase_was_first())
	Billing.purchase_result.emit("egg_coins_5000", true)
	_check("so that buy is Purchase:First:No", _design_count("Purchase:First:No") == 2)

	# Settings -> Share usage data off, the kill switch, a test device.
	GA.set_opt_out(true)
	Ads.rewarded_shown.emit("win_double")
	Ads.interstitial_started.emit("Home")
	_check("turning analytics off drops the queue and sends nothing more", not GA.enabled and GA._queue.is_empty())
	TSTunables.apply({"analytics_enabled": false})
	TSPrivacyRegion.override = 0
	TSProfile.analytics_consent = "yes"
	TSProfile.analytics_enabled = true
	GA.enable_after_consent()
	Ads.rewarded_shown.emit("mine_double")
	_check("the kill switch sends nothing", not GA.enabled and GA._queue.is_empty())
	TSTunables.apply({"analytics_enabled": true})
	TSAnalytics.test_device_override = 1
	GA.enable_after_consent()
	Ads.rewarded_result.emit(true)
	_check("a test device sends nothing", not GA.enabled and GA._queue.is_empty())
	TSAnalytics.test_device_override = -1

	_old_save()

	GA.set_opt_out(true)
	TSPrivacyRegion.override = -1
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


## A save that predates the counters: the keys are absent, so they load as 0.
## A save that has them loads those numbers. The real profile, if any, is put back.
func _old_save() -> void:
	var main := "user://profile.cfg"
	var backup := "user://profile.cfg.ga-ads-backup"
	var had := FileAccess.file_exists(main)
	if had:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(main), ProjectSettings.globalize_path(backup))
	for extra in ["user://profile.cfg.bak", "user://profile.cfg.tmp"]:
		if FileAccess.file_exists(extra):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(extra))
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "coin_count", 123)
	cfg.set_value("profile", "name", "OldSave")
	_reload(cfg)
	_check("an old save loads rewarded ads earned as 0", TSProfile.rewarded_earned_count == 0)
	_check("an old save loads interstitials shown as 0", TSProfile.interstitials_shown_count == 0)
	_check("an old save loads the purchase count as 0", TSProfile.purchase_count == 0)
	_check("and still loads the coins it did store", TSProfile.coin_count == 123)
	cfg.set_value("profile", "rewarded_earned_count", 6)
	cfg.set_value("profile", "interstitials_shown_count", 8)
	cfg.set_value("profile", "purchase_count", 2)
	_reload(cfg)
	_check("a save that stored the counters loads them", TSProfile.rewarded_earned_count == 6 and TSProfile.interstitials_shown_count == 8 and TSProfile.purchase_count == 2)
	TSProfile.persist = false
	if FileAccess.file_exists(main):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(main))
	if had:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(backup), ProjectSettings.globalize_path(main))


func _reload(cfg: ConfigFile) -> void:
	cfg.save_encrypted_pass("user://profile.cfg", TSProfile.SAVE_KEY)
	TSProfile.persist = true
	TSProfile._loaded = false
	TSProfile.ensure_loaded()
