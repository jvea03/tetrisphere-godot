extends Node

## Ad service (autoload "Ads"), ported from Duckdoku. The game asks for a
## rewarded or an interstitial ad and gets a callback; which SDK -- if any --
## sits behind that is this script's business.
##
## Backends:
##  - simulated (default): a fake ad that "plays" for SIMULATED_SECONDS and
##    always rewards. Editor, desktop, and any device build without the AdMob
##    plugin. Callers show their own progress bar while `simulated` is true.
##  - AdMob (Android/iOS): used only when an AdMob plugin is installed at
##    res://addons/admob and a backend script exists at ADMOB_BACKEND_PATH
##    (Duckdoku's scripts/ads/AdmobBackend.gd can be copied across). Loaded
##    with load() at runtime so the project parses without the addon.
##
## Only Google's public TEST ad units are here. Tetrisphere needs its own
## AdMob app and ad units before a release build; Duckdoku's belong to
## Duckdoku's store listing and must not be reused.

signal rewarded_result(earned: bool)
signal rewarded_shown(placement: String)   # a rewarded ad really went on screen
signal interstitial_closed()
signal interstitial_started(source: String)   # an interstitial really went on screen

const SIMULATED_SECONDS := 2.5

const AD_UNITS_TEST := {
	"android": {
		"rewarded": "ca-app-pub-3940256099942544/5224354917",
		"interstitial": "ca-app-pub-3940256099942544/1033173712",
	},
	"ios": {
		"rewarded": "ca-app-pub-3940256099942544/1712485313",
		"interstitial": "ca-app-pub-3940256099942544/4411468910",
	},
}

## Tetrisphere's own ad units, from its AdMob app "Egg Escape: Puzzle Break"
## (its app id is under Project Settings > admob/general). Release builds use
## them when set, unless tetrisphere/test_ads is on (Android only; for a build you will tap
## through yourself -- tapping your own live ads breaks AdMob policy); debug
## builds always use the test units above.
const AD_UNITS_LIVE := {
	"android": {"rewarded": "ca-app-pub-6257234803503517/3961072448", "interstitial": "ca-app-pub-6257234803503517/2647990771"},   # Egg Escape: Puzzle Break (AdMob app ~7700172757)
	"ios": {"rewarded": "ca-app-pub-6257234803503517/8642232686", "interstitial": "ca-app-pub-6257234803503517/8915810831"},   # Egg Escape: Puzzle Break, iOS (AdMob app ~5835361087)
}

const ADMOB_BACKEND_PATH := "res://scripts/ads/AdmobBackend.gd"
const ADMOB_ADDON_MARKER := "res://addons/admob/plugin.cfg"

var simulated: bool = true
## Set while a pre-win show_interstitial closes without an ad, so GameAnalytics
## does not record that close as a no-fill.
var quiet_interstitial := false
var _begun := false
var last_interstitial_source := ""   # "Level" or "Home", see show_interstitial
var last_interstitial_filled := false   # false: none was loaded, it closed at once
var last_rewarded_placement := ""   # the name passed to the show_rewarded in progress
var last_rewarded_shown := false   # true once that ad was actually on screen
var last_rewarded_fail_reason := ""   # GameAnalytics ad_fail_show_reason when it never appeared
var _backend: Node = null
var _busy: bool = false


func _ready() -> void:
	if (OS.has_feature("android") or OS.has_feature("ios")) \
			and FileAccess.file_exists(ADMOB_ADDON_MARKER) and ResourceLoader.exists(ADMOB_BACKEND_PATH):
		var script: GDScript = load(ADMOB_BACKEND_PATH)
		if script != null:
			_backend = script.new()
			add_child(_backend)
			_backend.rewarded_result.connect(_finish_rewarded)
			_backend.rewarded_shown.connect(_on_rewarded_shown)
			_backend.rewarded_show_failed.connect(_on_rewarded_show_failed)
			_backend.interstitial_closed.connect(_finish_interstitial)
			_backend.setup(_units())
			simulated = false
	# Consent and the ad SDK start in begin_if_past_first_win, after Level 1
	# is won. A new player never sees the ad-consent form on the way there.


## The ad units to use: the live ones in a release build once they are set,
## Google's test units otherwise.
func _units() -> Dictionary:
	var os := "ios" if OS.has_feature("ios") else "android"
	var live: Dictionary = AD_UNITS_LIVE[os]
	# tetrisphere/test_ads is Android's closed-test switch only: iOS has no test
	# track, so its release builds always show live ads (debug builds show test ads).
	var test := OS.is_debug_build() or (os == "android" and bool(ProjectSettings.get_setting("tetrisphere/test_ads", false)))
	if not test and str(live["rewarded"]) != "" and str(live["interstitial"]) != "":
		return live
	return AD_UNITS_TEST[os]


## Whether Settings must offer the player a way to change their ad privacy
## choices (only where a privacy law asks for it, and only with real ads).
func privacy_options_required() -> bool:
	return _backend != null and _backend.privacy_options_required()


func show_privacy_options() -> void:
	if _backend != null:
		_backend.show_privacy_options()


func is_busy() -> bool:
	return _busy


## Emits rewarded_shown(placement) when the ad is actually on screen, then
## rewarded_result(true) once the reward is earned, or false if it was closed
## early or never appeared. A failure to load or show leaves last_rewarded_shown
## false and sets last_rewarded_fail_reason. Exactly one rewarded_result per
## call that starts. `placement` is a short stable name for analytics
## ("win_double", "extra_heart"); omitted, it is reported as "unknown".
func show_rewarded(placement: String = "") -> void:
	if _busy:
		return
	_busy = true
	last_rewarded_placement = placement
	last_rewarded_shown = false
	last_rewarded_fail_reason = ""
	if simulated:
		# The editor's stand-in is on screen at once (the caller's own bar)
		# and always pays, the same as the design events already record.
		_on_rewarded_shown()
		get_tree().create_timer(SIMULATED_SECONDS).timeout.connect(func(): _finish_rewarded(true))
		return
	_backend.show_rewarded()


## Emits interstitial_closed() when it is gone -- at once if none loaded, so the
## caller never waits on an ad that is not there. `source` says where it was
## shown from ("Level" after a win, "Home" for one owed from a closed win
## card), for Analytics. While one is on screen TSProfile.interstitial_open is
## saved as true, so an app killed mid-ad is noticed at the next launch.
## Starts the ad SDK (and, where the law asks, Google's consent form). No-op
## until Level 1 has been won, and no-op when this build has no AdMob backend.
func begin_if_past_first_win() -> void:
	if _begun or _backend == null:
		return
	if not TSProfile._loaded or TSProfile.before_first_win():
		return
	_begun = true
	if _backend.has_method("begin"):
		_backend.begin()


func show_interstitial(source: String = "Level") -> void:
	if TSProfile._loaded and TSProfile.before_first_win():
		# Nothing was requested. Close at once so Home or a win card does not
		# wait, and do not report it as an ad.
		quiet_interstitial = true
		interstitial_closed.emit()
		quiet_interstitial = false
		return
	if _busy:
		return
	_busy = true
	last_interstitial_source = source
	last_interstitial_filled = simulated or _backend.interstitial_loaded()
	if not last_interstitial_filled:
		_finish_interstitial()
		return
	TSProfile.interstitial_open = true
	TSProfile.note_interstitial_shown()
	interstitial_started.emit(source)
	if simulated:
		get_tree().create_timer(SIMULATED_SECONDS).timeout.connect(_finish_interstitial)
		return
	_backend.show_interstitial()


func _on_rewarded_shown() -> void:
	last_rewarded_shown = true
	rewarded_shown.emit(last_rewarded_placement)


func _on_rewarded_show_failed(reason: String) -> void:
	last_rewarded_fail_reason = reason


func _finish_rewarded(earned: bool) -> void:
	_busy = false
	if earned:
		TSAnalytics.rewarded_earned()
	rewarded_result.emit(earned)


func _finish_interstitial() -> void:
	_busy = false
	if TSProfile.interstitial_open:
		TSProfile.interstitial_open = false
		TSProfile.save()
	interstitial_closed.emit()
