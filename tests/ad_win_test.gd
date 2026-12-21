# The win card's rewarded ad, pressed as a player would, with the simulated
# ad: the coins come again, the button says so, the next interstitial is
# spared, Next waits while the ad plays, and after 5 a day the button is gone.
# Run with:
#   Godot.exe --path . res://tests/ad_win_test.tscn
extends "res://scripts/game.gd"

var _frames := 0
var _failures := 0


func _ready() -> void:
	TSProfile.use_test_profile(40)
	TSProfile.coin_count = 10000
	TSProfile.ad_rewards_used = {}
	super()


func _process(delta: float) -> void:
	super(delta)
	_frames += 1
	if _frames == 10:
		_run()


func _check(label: String, cond: bool) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		_failures += 1


func _double_button() -> Button:
	for c in (_win_card["box"] as Node).get_children():
		if c is Button and (c as Button).text.contains("Double Coins"):
			return c
	return null


## The win card's coin count shows this.
func _shows(text: String) -> bool:
	return (_win_card["box"] as Node).find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text)


## The ads that come due over `wins` wins at `level`, from a fresh count.
func _ads_in(level: int, wins: int) -> int:
	current_level = level
	TSProfile.interstitial_win_count = 0
	var n := 0
	for i in wins:
		n += int(_roll_interstitial())
	return n


func _run() -> void:
	_debug_win()
	await get_tree().create_timer(7.0).timeout   # past the catch escape, the longest
	var b := _double_button()
	_check("the win card offers to double its coins (+%d)" % _win_coins, _win_card["root"].visible and b != null and b.text.contains(TSProfile.fmt_coins(_win_coins)))
	_win_ad_due = true
	var level := current_level
	var coins := TSProfile.coin_count
	b.pressed.emit()
	_check("the ad plays", Ads.is_busy() and b.disabled and b.text == "Ad playing...")
	_on_next_pressed()
	_check("Next waits while it plays", current_level == level and state == State.WON)
	await get_tree().create_timer(Ads.SIMULATED_SECONDS + 1.0).timeout
	_check("then the coins come again", TSProfile.coin_count == coins + _win_coins)
	_check("the button says so", b.disabled and b.text == "Coins doubled!")
	_check("and the next interstitial is spared", not _win_ad_due)
	_check("(due, so no pass is kept)", not TSProfile.interstitial_skip)
	_check("and there is no daily limit", TSProfile.ad_rewards_left("win_coins") > 1000)
	# A watched double with no interstitial due keeps a pass: the next due one is skipped.
	_close_cards()
	_start_level(level)
	_debug_win()
	await get_tree().create_timer(7.0).timeout   # past the catch escape, the longest
	_win_ad_due = false
	b = _double_button()
	b.pressed.emit()
	await get_tree().create_timer(Ads.SIMULATED_SECONDS + 1.0).timeout
	_check("with none due, the double keeps a pass", TSProfile.interstitial_skip)
	_check("the pass skips the next ad that comes due, and is used up", not _take_interstitial_skip(true) and not TSProfile.interstitial_skip)
	_check("then the following one is shown", _take_interstitial_skip(true))
	# An interstitial marks itself open while it is up, so a kill mid-ad is noticed.
	Ads.show_interstitial("Home")
	_check("an interstitial in progress is flagged open (%s)" % Ads.last_interstitial_source, TSProfile.interstitial_open and Ads.last_interstitial_source == "Home")
	await get_tree().create_timer(Ads.SIMULATED_SECONDS + 0.5).timeout
	_check("and closed again when it ends", not TSProfile.interstitial_open and not Ads.is_busy())
	# Should a remote file set a daily limit again (5 here), with them used there is no button.
	TSTunables.apply({"ad_win_coins_per_day": 5})
	TSProfile.ad_rewards_used = {"win_coins": 5}
	_close_cards()
	_start_level(level)
	_debug_win()
	await get_tree().create_timer(7.0).timeout   # past the catch escape, the longest
	_check("after five a day the card has no double button", _win_card["root"].visible and _double_button() == null)
	TSTunables.apply({"ad_win_coins_per_day": 1000000})
	# Remove Ads: no video, at once.
	TSProfile.ad_rewards_used = {}
	TSProfile.no_ads = true
	_close_cards()
	_start_level(level)
	_debug_win()
	while _double_button() == null:   # pressed as soon as it shows, mid-count
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	b = _double_button()
	coins = TSProfile.coin_count
	_check("with Remove Ads it is free", b != null and b.text.begins_with("Free"))
	b.pressed.emit()
	_check("and pays at once", TSProfile.coin_count == coins + _win_coins and not Ads.is_busy() and b.text == "Coins doubled!")
	await get_tree().create_timer(1.5).timeout
	_check("doubled mid-count, the count ends on the doubled coins (+%s)" % TSProfile.fmt_coins(_win_coins * 2), _shows("+" + TSProfile.fmt_coins(_win_coins * 2)))
	# A challenge: the bonus doubles too, even pressed before it has counted up.
	_close_cards()
	TSProfile.challenge_done_through = 0
	_start_challenge(level)
	_debug_win()
	while _double_button() == null:
		await get_tree().process_frame
	b = _double_button()
	coins = TSProfile.coin_count
	_check("a challenge's double offers its bonus too (+%s)" % TSProfile.fmt_coins(_win_coins + _win_prize), _win_prize > 0 and b.text.contains(TSProfile.fmt_coins(_win_coins + _win_prize)))
	b.pressed.emit()
	_check("and pays it", TSProfile.coin_count == coins + _win_coins + _win_prize)
	await get_tree().create_timer(2.0).timeout
	_check("the bonus plate ends on the doubled bonus (+%s)" % TSProfile.fmt_coins(_win_prize * 2), _shows("+" + TSProfile.fmt_coins(_win_prize * 2)))
	TSProfile.no_ads = false
	# How often: every 3rd win from level 25, for a payer every 5th from 60, none with No Ads.
	var was_level := current_level
	var was_payer := TSProfile.is_payer
	TSProfile.is_payer = false
	_check("no ads between levels before level 25", _ads_in(24, 15) == 0)
	_check("from 25, one every 3rd win", _ads_in(25, 15) == 5)
	_check("and still every 3rd past level 60", _ads_in(80, 15) == 5)
	TSProfile.is_payer = true
	_check("a payer sees none before level 60", _ads_in(59, 15) == 0)
	_check("then one every 5th win", _ads_in(60, 15) == 3)
	TSProfile.no_ads = true
	_check("and none at all with No Ads", _ads_in(80, 15) == 0)
	TSProfile.no_ads = false
	TSProfile.is_payer = was_payer
	current_level = was_level
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
