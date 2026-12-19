class_name TSAnalytics
extends RefCounted

## Firebase Analytics on Android and iOS (the EggAnalytics plugin, one per
## platform with the same methods): Firebase's own first_open, plus a few game
## events Google Ads imports as conversions, so the install campaigns learn
## which installs turn into players. Elsewhere (the editor, tests, desktop)
## Firebase does nothing.
##
## Every event here also goes to GameAnalytics (the GA autoload,
## scripts/meta/game_analytics.gd) on both Android and iOS, as levels,
## first-run steps and design events. Both follow the same rules: the
## Settings switch, the kill switch and, where the law asks first, the
## player's yes (TSPrivacyRegion). The IDs are the Egg Escape
## Firebase project's Android and iOS apps (Project settings > Your apps; the
## iOS key is Cloud console > Credentials > "iOS key"): client IDs every copy
## of the app carries, not secrets.

const API_KEY := "AIzaSyDQl6mbpdOcKRZ18pWDE7SzssjGYpxW_-k"
const APP_ID := "1:261470909369:android:38d287eea0687404e43c68"
const IOS_API_KEY := "AIzaSyDXKbGVxg4lnmRyfxeellVWpwdqykfSlMI"
const IOS_APP_ID := "1:261470909369:ios:365fbf047205bf41e43c68"
const PROJECT_ID := "egg-escape-196b6"
const SENDER_ID := "261470909369"

static var _plugin: Object
static var recent: Array = []   # the last events sent, as [name, params], newest last (for tests)
static var _load_began := -1    # Time.get_ticks_msec() as the cutscene handed over to level 1


static func _ready_plugin() -> Object:
	if _plugin == null and APP_ID != "" and Engine.has_singleton("EggAnalytics") and _allowed():
		_plugin = Engine.get_singleton("EggAnalytics")
		if OS.get_name() == "iOS":
			_plugin.start(IOS_API_KEY, IOS_APP_ID, PROJECT_ID, SENDER_ID)
		else:
			_plugin.start(API_KEY, APP_ID, PROJECT_ID, SENDER_ID)
	return _plugin


## The Meta SDK (Android: EggMeta + the EggAnalytics plugin's setMeta; iOS: the
## FacebookCore Swift package + the same setMeta) runs only while analytics are
## allowed, the same rule as Firebase: it is told on every change, and on every
## event as a backstop. On iOS the advertising ID also needs a yes on the tracking
## prompt, so a change in that answer is passed on too. Never starts the plugin itself.
## On Android, setMeta returns at once. The plugin waits until after the next
## frame, then initializes the SDK on a background thread, and still logs the
## install and the app activation once that finishes. logMetaEvent holds its
## event until that init finishes.
static var _meta_on := false
static var _meta_att := false


static func sync_meta() -> void:
	var os_name := OS.get_name()
	if _plugin == null or (os_name != "Android" and os_name != "iOS") or not _plugin.has_method("setMeta"):
		return
	var want := _allowed()
	var att := true
	if os_name == "iOS":
		att = _plugin.has_method("attAuthorized") and bool(_plugin.attAuthorized())
	if want != _meta_on or (want and att != _meta_att):
		_meta_on = want
		_meta_att = att
		_plugin.setMeta(want)


## The few events that also go to Meta (Android and iOS, while the Meta SDK is
## on: same consent rule as Firebase), so Meta's install campaign can learn
## which installs become players and later optimize for them. Meta's standard
## names where there is one: the first lesson done is fb_mobile_tutorial_completion,
## levels 5/10/20 are fb_mobile_level_achieved (fb_level), and valuable_player
## (level 10 or 3 rewarded ads, once per player) is a custom event. Only the
## level number or the reason goes with them. Returns [name, params] or [].
static func meta_event_for(name: String, params: Dictionary) -> Array:
	match name:
		"tutorial_complete":
			return ["fb_mobile_tutorial_completion", {"fb_success": 1}]
		"level_5_won", "level_10_won", "level_20_won":
			return ["fb_mobile_level_achieved", {"fb_level": int(name.split("_")[1])}]
		"valuable_player":
			return ["valuable_player", {"why": str(params.get("why", ""))}]
	return []


static func _to_meta(name: String, params: Dictionary) -> void:
	# Firebase's tutorial_complete still fires on every level-1 win. Meta's
	# standard tutorial event is once per player.
	if name == "tutorial_complete" and TSProfile.meta_tutorial_sent:
		return
	if _plugin == null or not _meta_on or not _plugin.has_method("logMetaEvent"):
		return
	var m := meta_event_for(name, params)
	if m.is_empty():
		return
	if name == "tutorial_complete":
		TSProfile.meta_tutorial_sent = true
		TSProfile.save()
	_plugin.logMetaEvent(m[0], m[1])


## Starts Firebase as the game opens, so its first_open counts every install,
## and the Meta SDK with it (where allowed), so Meta counts every app open, not
## only sessions that reach a level or another event.
static func start() -> void:
	_ready_plugin()
	sync_meta()


static func event(name: String, params := {}) -> void:
	recent.append([name, params])
	if recent.size() > 20:
		recent.pop_front()
	var p := _ready_plugin()
	sync_meta()
	if p != null and _allowed():
		p.logEvent(name, params)
	_to_meta(name, params)
	_to_ga(name, params)


## Firebase may run: a player's phone, the kill switch, the Settings switch and
## the consent.
static func _allowed() -> bool:
	return not is_test_device() and TSTunables.get_bool("analytics_enabled") and TSPrivacyRegion.analytics_allowed()


static var test_device_override := -1   # tests: 0 a player's phone, 1 a test device; -1 asks the plugin
static var _test_device := -1


## Google's automated test phones (Play's pre-launch report and the runs on each
## new version) and Android emulators aren't players, so nothing is reported from
## them: not to Firebase, Meta or GameAnalytics. The Android plugin knows them
## (isTestDevice) and has already stopped Firebase's own events on one.
static func is_test_device() -> bool:
	if test_device_override >= 0:
		return test_device_override == 1
	if _test_device < 0:
		var p: Object = Engine.get_singleton("EggAnalytics") if Engine.has_singleton("EggAnalytics") else null
		var named := OS.get_name() == "Android" and is_test_model(OS.get_model_name())
		_test_device = 1 if named or (p != null and p.has_method("isTestDevice") and bool(p.isTestDevice())) else 0
	return _test_device == 1


## Google's test phones and the Android emulator by model name, as the plugin
## also checks: 1.4.0 still reported "OnePlus8Pro" and "sdk_gphone64_arm64" to
## GameAnalytics, so the game checks the name itself too.
static func is_test_model(model: String) -> bool:
	return model == "OnePlus8Pro" or model.begins_with("sdk_gphone")


## The GameAnalytics autoload, or null (looked up rather than named, so this
## class still compiles where autoloads are not loaded).
static func ga() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GA") if tree != null else null


## The economy, as GameAnalytics resource events (its Resources dashboard):
## coins and materials spent on `item_type`/`item_id` ("Camp"/"Engine",
## "Critter"/"Unlock") and earned from `source_type`/`source_id` ("Level"/"Win",
## "Chest"/"Rare"). GameAnalytics only, under the same rules as the rest.
static func spent(item_type: String, item_id: String, coins: int, materials := 0) -> void:
	var g := ga()
	if g == null or not g.enabled:
		return
	g.resource("Sink", item_type, item_id, coins, "Coins")
	g.resource("Sink", item_type, item_id, materials, "Materials")


static func earned(source_type: String, source_id: String, coins: int, materials := 0) -> void:
	var g := ga()
	if g == null or not g.enabled:
		return
	g.resource("Source", source_type, source_id, coins, "Coins")
	g.resource("Source", source_type, source_id, materials, "Materials")


## A GameAnalytics design event ("Camp:Build:Engine", "Critter:Unlock:Rare").
static func design(event_id: String, value = null) -> void:
	var g := ga()
	if g != null and g.enabled:
		g.design(event_id, value)


## Firebase-only events, for Google Ads to bid on.
const FIREBASE_ONLY := ["ad_rewarded_earned", "valuable_player"]

## Firebase's event names, as GameAnalytics design ids ("ad_inter_owed" ->
## "Ad:Interstitial:Owed"). Levels go as progression events instead.
const GA_NAMES := {
	"ad_inter_due": "Ad:Interstitial:Due",
	"ad_inter_owed": "Ad:Interstitial:Owed",
	"ad_inter_bought_off": "Ad:Interstitial:BoughtOff",
	"ad_inter_skip_pass": "Ad:Interstitial:SkipPass",
	"ad_inter_owed_dropped": "Ad:Interstitial:OwedDropped:NoAds",
	"ad_inter_owed_deferred": "Ad:Interstitial:OwedDeferred:Busy",
	"intro_start": "FirstRun:Intro:Start",
	"cutscene_start": "FirstRun:Cutscene:Start",
	"tutorial_complete": "Tutorial:Level1:Done",
	"first_session_end": "FirstRun:SessionEnd",
}


static func _to_ga(name: String, params: Dictionary) -> void:
	var g := ga()
	if g == null or not g.enabled:
		return
	match name:
		"level_start":
			g.progression("Start", _ga_kind(str(params.get("kind", ""))), "Level_%03d" % int(params.get("level", "0")))
		"level_end":
			var kind := _ga_kind(str(params.get("kind", "")))
			g.progression("Complete" if str(params.get("success", "0")) == "1" else "Fail", kind, "Level_%03d" % int(params.get("level", "0")), int(params.get("hearts_left", 0)))
			g.design("Level:Seconds:" + kind, int(params.get("seconds", 0)))
			g.design("Level:Drops:" + kind, int(params.get("drops", 0)))
			if params.has("pieces_left"):
				# A win's spare pieces, level by level (and summed up per kind).
				g.design("Win:PiecesLeft:%s:Level_%03d" % [kind, int(params.get("level", "0"))], int(params["pieces_left"]))
		"level_quit":
			var qkind := _ga_kind(str(params.get("kind", "")))
			var qid := "%s:%s:Level_%03d" % [qkind, str(params.get("how", "")).capitalize(), int(params.get("level", "0"))]
			g.design("Level:Quit:" + qid, int(params.get("seconds", 0)))
			g.design("Level:QuitDrops:" + qid, int(params.get("drops", 0)))
		"intro_end":
			g.design("FirstRun:Intro:" + str(params.get("how", "")).capitalize(), int(params.get("seconds", 0)))
		"cutscene_skip", "cutscene_complete":
			g.design("FirstRun:Cutscene:" + ("Skip" if name == "cutscene_skip" else "Complete"), int(params.get("seconds", 0)))
		"level_complete":
			g.design("Level:Complete:Level_%03d" % int(params.get("level", "0")))
		"level_loaded":
			g.design("FirstRun:Level1Loaded", float(params.get("seconds", 0.0)))
		"tutorial_step", "tutorial_skip":
			# "Tutorial:L1:Aim" / "Tutorial:Skip:L1:Aim", value the step index.
			var step_name := str(params.get("name", "card"))
			if step_name == "":
				step_name = "card"
			var head := "Tutorial:Skip" if name == "tutorial_skip" else "Tutorial"
			g.design("%s:L%s:%s" % [head, str(params.get("level", "0")), step_name.capitalize()], int(params.get("step", 0)))
		_:
			if name.begins_with("tutorial_step_"):
				g.design("Tutorial:Step:" + name.trim_prefix("tutorial_step_"), int(params.get("level", "0")))
			elif GA_NAMES.has(name):
				g.design(GA_NAMES[name], params.get("level", null))
			elif FIREBASE_ONLY.has(name):
				pass # GameAnalytics has its own (Ad:Rewarded:Earned, the progression events)
			elif name.begins_with("level_") and name.ends_with("_won"):
				pass # Firebase's Google Ads conversions; GameAnalytics has the progression event
			else:
				g.design("Event:" + name)


## "level" -> "Level", "daily" -> "Daily", "challenge" -> "Challenge".
static func _ga_kind(kind: String) -> String:
	return kind.capitalize() if kind != "" else "Level"


## A user property: every report can be split by it.
static func user_property(name: String, value: String) -> void:
	var p := _ready_plugin()
	if p != null:
		p.setUserProperty(name, value)


## A new player's way through the crash cutscene. intro_start / intro_end stay
## (existing dashboards). cutscene_start, cutscene_skip and cutscene_complete
## are the funnel names beside them. "skip" is the Skip button, Back, or a tap
## after the first second and before the story ends; "tap" is a tap on the
## last caption; "auto" is the story running out. level_loaded is how long the
## next egg took to appear after that.
## Firebase's own first_open is not sent from here: that name is reserved.
static func intro_start() -> void:
	event("intro_start")
	event("cutscene_start")


static func intro_end(how: String, seconds: float) -> void:
	var secs := roundi(seconds)
	event("intro_end", {"how": how, "seconds": secs})
	if how == "skip":
		event("cutscene_skip", {"seconds": secs})
	else:
		event("cutscene_complete", {"how": how, "seconds": secs})
	_load_began = Time.get_ticks_msec()


## GameAnalytics mirror of Firebase's automatic first_open. Once per new
## install, and only when analytics may run. Not named first_open, so Firebase
## does not receive a reserved event.
static func note_first_open() -> void:
	if not TSProfile._loaded or TSProfile.first_open_noted or not TSProfile.cutscene_after_win:
		return
	if not _allowed():
		return
	TSProfile.first_open_noted = true
	TSProfile.save()
	design("FirstRun:Open")


## The install's first time in the background or closing. Once. Older saves
## (cutscene_after_win false) are not a first session.
static func end_first_session() -> void:
	if not TSProfile._loaded or TSProfile.first_session_ended or not TSProfile.cutscene_after_win:
		return
	TSProfile.first_session_ended = true
	TSProfile.save()
	event("first_session_end", {
		"level": str(TSProfile.last_level),
		"won_level_1": "1" if TSProfile.last_level > 1 else "0",
		"tutorial": "1" if TSProfile.tutorial_seen else "0",
	})


## Sent once, as the game screen is ready after the cutscene; nothing otherwise.
static func level_loaded() -> void:
	if _load_began < 0:
		return
	event("level_loaded", {"seconds": snappedf((Time.get_ticks_msec() - _load_began) / 1000.0, 0.1)})
	_load_began = -1


## A walkthrough step shown (tutorial_step): step is its index, name its id
## ("aim", "drop", "slide", or "card"), level the egg it is on. Both go to
## Firebase and to GameAnalytics, so the hands-on lesson can be compared with
## the old card lesson. level_start, level_end and tutorial_complete are unchanged.
static func tutorial_step(index: int, step_name: String, level: int) -> void:
	var params := {"step": index, "name": step_name, "level": str(level)}
	event("tutorial_step", params)
	# tutorial_step_1, tutorial_step_2, ... so a funnel can split steps without
	# dropping the original tutorial_step event.
	event("tutorial_step_%d" % (index + 1), params)


## Skip on a walkthrough step. The button is the one the walkthrough already
## has (immediately on a card, after a few seconds on a gated step).
static func tutorial_skip(index: int, step_name: String, level: int) -> void:
	event("tutorial_skip", {"step": index, "name": step_name, "level": str(level)})


## An egg begun (Firebase's level_start), fresh or retried: a player who
## starts a level and never ends it is where churn shows, and starts per
## level count the attempts. Also keeps the max_level user property, the
## furthest level reached, for splitting any report by progress.
## level and success go as text: they are custom dimensions, and Analytics
## shows a number sent to a dimension as "(not set)" (1.3.1 sent numbers).
static func level_start(level: int, kind: String) -> void:
	event("level_start", {"level_name": "%s_%d" % [kind, level], "level": str(level), "kind": kind})
	user_property("max_level", str(TSProfile.last_level))


## A level left mid-play (level_quit): how ("home" from the pause menu,
## "background" when the app was put away), the play time, pieces dropped and
## hearts left by then. GameAnalytics gets it as Level:Quit:<kind>:<How>:Level_NNN
## valued in seconds, and Level:QuitDrops:... valued in drops.
static func level_quit(level: int, kind: String, how: String, seconds := 0.0, drops := 0, hearts := 0) -> void:
	event("level_quit", {"level_name": "%s_%d" % [kind, level], "level": str(level), "kind": kind, "how": how,
		"seconds": roundi(seconds), "drops": drops, "hearts_left": hearts})


## An early level's play-time mark (game.gd TIME_MARKS), GameAnalytics only:
## Level:Time:Level_NNN:<seconds>s.
static func level_time_mark(level: int, seconds: int) -> void:
	design("Level:Time:Level_%03d:%ds" % [level, seconds])


## A level won or lost (Firebase's level_end), with how long it took (play
## time, cards and pauses aside), the pieces dropped, the hearts left and --
## on a win with a piece counter -- the pieces left on it (pieces_left, -1 for
## none); and the first level won (tutorial_complete: past the first lesson).
## level_10_won is once per player on Android and iOS (this script and the
## profile save). Meta's fb_mobile_level_achieved for level 10 follows it, so
## that is once too. A win while analytics are off does not consume the flag.
## Level 5 and level 20 still fire on every win.
static func level_end(level: int, won: bool, kind: String, seconds := 0.0, drops := 0, hearts := 0, pieces_left := -1) -> void:
	var params := {"level_name": "%s_%d" % [kind, level], "level": str(level), "kind": kind, "success": "1" if won else "0",
		"seconds": roundi(seconds), "drops": drops, "hearts_left": hearts}
	if won and pieces_left >= 0:
		params["pieces_left"] = pieces_left
	event("level_end", params)
	if won and kind == "level" and level >= 1 and level <= 10:
		event("level_complete", {"level": str(level), "level_name": "level_%d" % level})
	if won and kind == "level":
		if level == 1:
			# Google Ads imports this name as the Level 1 win. Do not rename it.
			event("tutorial_complete")
		elif level == 10:
			if not TSProfile.level_10_won_sent and _allowed():
				TSProfile.level_10_won_sent = true
				TSProfile.save()
				event("level_10_won")
			valuable_player("level_10")
		elif level in [5, 20]:
			event("level_%d_won" % level)


## A rewarded ad watched to the end (ad_rewarded_earned, with how many this
## player has watched in all). The 3rd makes a valuable player.
const VALUABLE_REWARDED := 3


static func rewarded_earned() -> void:
	TSProfile.rewarded_earned_count += 1
	TSProfile.save()
	event("ad_rewarded_earned", {"count": str(TSProfile.rewarded_earned_count)})
	if TSProfile.rewarded_earned_count >= VALUABLE_REWARDED:
		valuable_player("rewarded_ads")


## valuable_player, once per player: the first of winning level 10 or watching
## the 3rd rewarded ad ("why"). One event for both, so there are enough of them
## for a Google Ads campaign to bid on (store/ads/README.md).
static func valuable_player(why: String) -> void:
	if TSProfile.valuable_player_sent:
		return
	TSProfile.valuable_player_sent = true
	TSProfile.save()
	event("valuable_player", {"why": why})


## JSON text to a value, or null if it is not JSON, logging nothing. For text
## from the network or disk: a Wi-Fi sign-in page or a server's HTML error page
## read with JSON.parse_string becomes an engine error ("Parse JSON failed")
## that the error reporter sends to GameAnalytics.
static func parse_json(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null
