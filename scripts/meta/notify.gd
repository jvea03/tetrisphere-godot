extends Node

## Local notifications (autoload "Notify"): a few reminders scheduled as the
## game goes to the background, and all cancelled when it comes back -- a
## chest or a build finishing, tomorrow's Daily Egg (or, before it unlocks, the
## next critter to rescue), and a nudge after three days away. None land in
## the night: one due then waits for the morning. Also an expedition coming
## back. Android through the EggNotify plugin (addons/EggNotify); iOS through
## the EggAnalytics plugin's notify* methods (ios_plugins/egganalytics);
## elsewhere this does nothing.

const CHEST := 1
const BUILD := 2
const DAILY := 3
const COMEBACK := 4
const EXPEDITION := 5
const QUIET_FROM := 21          # no reminders from 9 pm ...
const QUIET_TO := 9             # ... until 9 am, local time
const DAILY_HOUR := 18          # the daily reminder's hour
const COMEBACK_SECONDS := 3 * 86400
const MIN_SECONDS := 5 * 60     # anything sooner isn't worth a reminder

var _plugin: Object = null
## iOS: the methods live on EggAnalytics with a "notify" prefix.
var _ios := false


func _ready() -> void:
	if Engine.has_singleton("EggNotify"):
		_plugin = Engine.get_singleton("EggNotify")
	elif OS.get_name() == "iOS" and Engine.has_singleton("EggAnalytics"):
		var p: Object = Engine.get_singleton("EggAnalytics")
		if p.has_method("notifySchedule"):   # a build older than the iOS reminders has none
			_plugin = p
			_ios = true
	_call("cancelAll")


## A plugin method by its Android name (cancelAll, schedule, hasPermission,
## requestPermission); on iOS the same with a "notify" prefix.
func _call(method: String, args: Array = []) -> Variant:
	if _plugin == null:
		return null
	if _ios:
		method = "notify" + method[0].to_upper() + method.substr(1)
	return _plugin.callv(method, args)


func available() -> bool:
	return _plugin != null


func has_permission() -> bool:
	return _plugin != null and bool(_call("hasPermission"))


## The system prompt: Android 13+ (older phones need none), and iOS (asked
## once; after that only the Settings app can change it).
func request_permission() -> void:
	_call("requestPermission")


func _notification(what: int) -> void:
	match what:
		# The only safe time to touch the plugin. Home, and Back on Home
		# (moveTaskToBack), both pause the activity, and Godot runs this on
		# the GL thread from that onPause, while the singleton is still alive.
		NOTIFICATION_APPLICATION_PAUSED:
			_arm_reminders()
		NOTIFICATION_APPLICATION_RESUMED:
			_call("cancelAll")
		NOTIFICATION_EXIT_TREE:
			# _terminate() frees plugin singletons before the tree emits
			# EXIT_TREE (java_godot_lib_jni.cpp: unregister_plugins_singletons,
			# then main_loop_end). A release export does not check the freed
			# object, so cancelAll/schedule here is a use-after-free on the
			# same teardown as the Android mutex abort. Reminders were armed
			# on pause: Back on Home calls moveTaskToBack, which pauses, so
			# it still arms them. Drop the reference so nothing else calls
			# the singleton on the way out.
			_plugin = null


## cancelAll + the reminders that should fire while we are away. No-op without
## the plugin (editor, desktop, an older iOS build, or after shutdown dropped it).
func _arm_reminders() -> void:
	if _plugin == null:
		return
	_call("cancelAll")
	if TSProfile.notifications_enabled and has_permission():
		for r in reminders():
			_call("schedule", [int(r["id"]), TSLang.t(str(r["title"])), TSLang.t(str(r["body"])), int(r["seconds"])])


## What would be scheduled now: [{id, title, body, seconds}].
static func reminders() -> Array:
	var out: Array = []
	var day := TSClock.local_unix() % 86400
	var chest := 0
	for i in TSChests.SLOT_COUNT:
		if TSChests.is_unlocking(i):
			var s := TSChests.seconds_left(i)
			if s > 0 and (chest == 0 or s < chest):
				chest = s
	if chest >= MIN_SECONDS:
		out.append(_entry(CHEST, "Your chest is ready! 🎁", "Come open it and grab your coins.", chest, day))
	var build := 0
	for i in TSProfile.PART_COUNT:
		if TSProfile.is_part_building(i):
			var s := TSProfile.part_build_seconds_left(i)
			if s > 0 and (build == 0 or s < build):
				build = s
	if build >= MIN_SECONDS:
		out.append(_entry(BUILD, "Your build is finished! 🏕️", "The critters are done building. Come see your camp!", build, day))
	# The first expedition team to come home.
	var trip := 0
	for k: String in TSExpeditions.KINDS:
		var s := TSExpeditions.seconds_left(k)
		if s > 0 and (trip == 0 or s < trip):
			trip = s
	if trip >= MIN_SECONDS:
		out.append(_entry(EXPEDITION, "Your expedition is back! 🧭", "Your critters are home with their haul. Come collect it!", trip, day))
	# Today's 6 pm if the Daily Egg is still to crack and it's not yet 6,
	# otherwise tomorrow's.
	var to_daily := DAILY_HOUR * 3600 - day
	if to_daily < MIN_SECONDS or (TSNav.daily_unlocked() and TSProfile.is_daily_completed_today()):
		to_daily += 86400
	# A new player's first day: tomorrow's 6 pm, for the welcome-back gift (TSInbox).
	if TSProfile.first_play_date != "" and TSProfile.days_since_first_play() == 0:
		out.append(_entry(DAILY, "Your welcome-back gift is ready! 🎁", "Coins, Bombs and Any Pieces are waiting in your Inbox.", 86400 - day + DAILY_HOUR * 3600, day))
	elif TSNav.daily_unlocked() and TSProfile.login_streak_count >= 2:
		out.append(_entry(DAILY, "Keep your %d-day streak going! 🔥" % TSProfile.login_streak_count, "A new Daily Egg is waiting to be cracked.", to_daily, day))
	elif TSNav.daily_unlocked():
		out.append(_entry(DAILY, "A new Daily Egg is here! 🥚", "Crack today's egg for coins and a streak.", to_daily, day))
	else:
		out.append(_entry(DAILY, "A critter is still stuck in its egg! 🥚", "Come back and rescue the next one.", to_daily, day))
	out.append(_entry(COMEBACK, "The critters miss you! 💛", "Your camp is waiting -- come rescue the next critter.", COMEBACK_SECONDS, day))
	return out


## A reminder `seconds` from now, moved on to the morning if it would land in
## the night (`day`: seconds since local midnight now).
static func _entry(id: int, title: String, body: String, seconds: int, day: int) -> Dictionary:
	var hour := ((day + seconds) % 86400) / 3600
	if hour >= QUIET_FROM or hour < QUIET_TO:
		var into := (day + seconds) % 86400
		var wait := QUIET_TO * 3600 - into
		if wait < 0:
			wait += 86400
		seconds += wait
	return {"id": id, "title": title, "body": body, "seconds": seconds}
