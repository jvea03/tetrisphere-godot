extends TSScreen

## Home (Duckdoku's StartMenu): the avatar card (critter, collection level,
## Profile), the coins and building materials (a shortcut to the Shop) and
## Settings in the top-right corner, with the Camp level centred under them;
## the side tiles -- login streak, Daily Egg, Battle Pass, Eggsperience and any
## running sale -- down the left; behind it all, a crash site to drag around:
## a spaceship crash-landed on a planet, crewed by the critters you own; the
## chest tray; the level plate and PLAY. Pop-ups for Settings, Profile, a
## sale, a chest opening, skipping a chest timer, and leaderboard results,
## plus the first-time walkthroughs.

var play_btn: Button
var level_label: Label
var avatar_btn: Button
var avatar_icon: TSIcon
var collection_star: Label
var collection_bar: ProgressBar
var coin_pill: TSCoinPill
var side: VBoxContainer
var streak_btn: Button
var streak_badge: PanelContainer
var daily_btn: Button
var daily_dot: Panel
var pass_btn: Button
var pass_dot: Panel
var hunt_btn: Button
var hunt_dot: Panel
var snowball_btn: Button
var bonus_btn: Button          # the player's first of the season's bonus game (TSBonusGame.tile_due)
var daily_game_btn: Button     # the season's daily game, while one of today's goes is left (TSDailyGame.tile_due)
var mystery_btn: Button        # Tomorrow's Mystery Egg, on the left rail after Level 5
var snowball_dot: Panel
var inbox_btn: Button
var inbox_badge: Control
var sale_btn: Button
var sale_timer: Label
var tray: PanelContainer
var tutorial: TSTutorial
var _world: TSShipScene      # the crash site behind everything
var _gap: Control            # the open stretch of Home the crash site shows through
var _part: Dictionary        # the build / upgrade card for a camp spot or ship part
var _expeditions: TSExpeditionCard   # the flag's pop-up (TSExpeditions)
var _part_index := -1
var camp_badge: Button       # the Camp level, centred under the wallet
var camp_label: Label
var camp_bar: ProgressBar
var materials_pill: Button   # building materials, beside the coins
var materials_label: Label
const INBOX_SHOWN := 2   # messages on the inbox card at once: two long ones still fit a short phone
const VOYAGE := "res://scenes/voyage.tscn"   # the flight to a new planet, each new season

var _chest_slots: Array = [] # per slot: {btn, plate, art, pill, pill_label, band}
var _settings: Dictionary
const PRIVACY_URL := "https://jvea03.github.io/duckdoku-privacy/egg-escape.html"
const EXTREME_RED := Color(0.86, 0.22, 0.3)   # PLAY on an Extreme level
const CHALLENGE_PURPLE := Color(0.56, 0.38, 0.86)   # PLAY with a challenge level waiting
const BOSS_RED := Color(0.7, 0.2, 0.3)   # FIGHT! with a boss waiting (the boss sky's crimson)
const STORE_URL := "https://play.google.com/store/apps/details?id=com.jvea.eggescape"
var _review: Dictionary   # the rating ask, and the one-time reminders ask
var _inbox: Dictionary
var _invite: Dictionary
var _profile: Dictionary
var _sale: Dictionary
var _skip: Dictionary
var _mine: Dictionary   # the mine's haul, which an ad can double
var _chest: Dictionary
var _results: Dictionary
var _ad_wait: Dictionary
var _skip_slot := -1
var _chest_opening := false
var _chest_tweens: Array[Tween] = []
var _chest_rarity := ""
var _chest_coins := 0
var _chest_coins_before := -1
var _sale_coins_before := 0
var _board_day := ""
var _name_edit: LineEdit
var _avatar_choice := 0


func tab_id() -> String:
	return "home"


func build() -> void:
	TSProfile.record_login()
	_build_top_bar()
	content.add_child(TSUI.spacer(0, true))
	_build_showcase()
	_build_chest_tray()
	_build_play()
	_build_side_tiles()
	_build_dialogs()
	tutorial = TSTutorial.new()
	add_child(tutorial)

	var features := TSNav.features_unlocked()
	tray.visible = features
	pass_btn.visible = features
	hunt_btn.visible = features
	if features:
		TSHunt.roll()
	_refresh_side()
	Ads.begin_if_past_first_win()
	Online.catch_up()   # stars won offline, before the game was closed; and the inviter's news
	if TSProfile.invite_code != "":
		# `here`, not self: the reply can land after Home is gone (Play was tapped).
		var here: WeakRef = weakref(self)
		Online.fetch_invited_friends(func(ok: bool) -> void:
			var home: Variant = here.get_ref()
			if ok and Online.still_open(home):
				home._refresh_inbox())
	TSInbox.fetch(self, func() -> void:
		_refresh_inbox()
		TSProfile.verify_name()   # the file may rule a name out
		if TSProfile.must_name() and not tutorial.visible:
			_start_naming()   # asked on this visit, not the next
		_check_update())
	# Gifts sent to this player alone (the Firebase console).
	var gift_home: WeakRef = weakref(self)
	Online.check_gifts(func() -> void:
		var home: Variant = gift_home.get_ref()
		if Online.still_open(home):
			home._refresh_inbox())
	_check_update.call_deferred()
	# The leaderboards: finished boards placed (prizes). Stickers wait for the
	# player to open Ranks.
	TSProfile.resolve_board_results()
	TSProfile.verify_name()   # a name from before they were unique
	side.minimum_size_changed.connect(_fit_side, CONNECT_DEFERRED)   # a tile shown or hidden
	tray.item_rect_changed.connect(_fit_side, CONNECT_DEFERRED)
	_fit_side.call_deferred()
	# Off on the season's voyage first: walkthroughs, the sale and the board
	# results wait for Home on the new planet.
	var walkthrough := TSProfile.voyage_due() or _start_walkthrough()
	TSProfile.settle_boards()
	TSProfile.save()
	# Last season's Battle Pass rewards the player hadn't claimed, collected for
	# them as the season ended (TSProfile._collect_left_behind): say so first.
	var season_done := not walkthrough and not TSProfile.season_complete_pending.is_empty()
	var pass_left := not walkthrough and not TSProfile.battle_pass_auto_claimed.is_empty()
	var results := not walkthrough and not pass_left and not season_done and not TSProfile.pending_board_prizes.is_empty()
	var sale_up := not TSSales.current().is_empty() and not TSSales.popup_shown
	_setup_sale(walkthrough or results or pass_left or season_done)
	Billing.prices_updated.connect(_on_store_answered)
	if season_done:
		_open_season_complete.call_deferred()
	elif pass_left:
		_open_pass_collected.call_deferred()
	elif results:
		_open_board_results.call_deferred()
	elif walkthrough or sale_up:
		pass   # one pop-up at a time
	elif TSInbox.welcome_back_waiting():
		_show_mystery_day2.call_deferred()   # day 2+: crack the Mystery Egg, then claim the gift
	elif TSPrivacyRegion.needs_prompt() and not TSProfile.before_first_win():
		_open_analytics_consent.call_deferred()   # the UK and nearby: asked before any analytics, and only after Level 1 is won
	elif TSNav.notify_ask_due() and Notify.available():
		_open_notify_ask.call_deferred()
	elif OS.get_name() == "Android" and TSProfile.review_due():
		if Engine.has_singleton("EggReview"):
			_play_review.call_deferred()
		else:
			_open_review.call_deferred()
	elif OS.get_name() == "iOS" and TSProfile.review_due() and _ios_review_plugin() != null:
		_app_store_review.call_deferred()
	TSProfile.won_since_home = false
	var tick := Timer.new()
	tick.wait_time = 1.0
	tick.autostart = true
	tick.timeout.connect(_tick)
	add_child(tick)


func _tick() -> void:
	_update_node_area()
	# A build under way: its card counts down, and closes once it is done (its
	# node then shows a tick to collect it).
	if _part_index >= 0 and _part["root"].visible and TSProfile.is_part_building(_part_index):
		if TSProfile.is_part_build_done(_part_index):
			TSUI.conceal(_part["root"])
		else:
			_fill_part_card()
	_refresh_chest_tray()
	_refresh_sale_icon()
	_refresh_inbox()
	_refresh_mystery_badge()
	_tick_boards()
	if _mine.get("open", false):
		_next_mine_round()   # the rounds may just have come back
		_refresh_mine_bonus()
	if _sale["root"].visible and TSSales.current().is_empty():
		TSUI.conceal(_sale["root"])
	elif _sale["root"].visible and _sale.has("timer"):
		(_sale["timer"] as Label).text = "Ends in %s" % TSSales.format_left(TSSales.seconds_left())


# -- top bar ---------------------------------------------------------------------

func _build_top_bar() -> void:
	var row := TSUI.hbox(14)
	content.add_child(row)
	avatar_btn = Button.new()
	avatar_btn.focus_mode = Control.FOCUS_NONE
	avatar_btn.custom_minimum_size = Vector2(150, 150)
	var face := TSUI.sb(TSProfile.avatar_color(), 36, 3, 5, 6)
	for st in ["normal", "hover", "pressed", "focus"]:
		avatar_btn.add_theme_stylebox_override(st, face)
	avatar_btn.pressed.connect(_open_profile)
	row.add_child(avatar_btn)
	avatar_icon = TSIcon.make("critter", 110, TSProfile.avatar())
	avatar_icon.position = Vector2(20, 6)
	avatar_icon.size = Vector2(110, 110)
	avatar_btn.add_child(avatar_icon)
	var star := TSIcon.make("star", 48)
	star.position = Vector2(-6, 100)
	star.size = Vector2(48, 48)
	avatar_btn.add_child(star)
	collection_star = TSUI.label("1", 20, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	collection_star.position = Vector2(-6, 104)
	collection_star.size = Vector2(48, 44)
	avatar_btn.add_child(collection_star)
	collection_bar = TSUI.bar(TSUI.GOLD, 18)
	collection_bar.position = Vector2(46, 118)
	collection_bar.size = Vector2(92, 18)
	avatar_btn.add_child(collection_bar)
	_refresh_avatar()

	# Beside the avatar: coins and materials on one line with Settings in the
	# top-right corner, and the Camp level under them, in the screen's middle.
	var right := TSUI.vbox(10)
	TSUI.expand(right)
	row.add_child(right)
	var top := TSUI.hbox(10)
	top.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(top)
	coin_pill = TSCoinPill.new(true)
	coin_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_pill.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			SceneFlow.slide("res://scenes/shop.tscn", -1))
	top.add_child(coin_pill)
	_build_materials_pill(top)
	var cog := TSUI.icon_button("cog", 76)
	cog.pressed.connect(_open_settings)
	cog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(cog)
	# The inbox, always just under Settings: a count on it while messages wait.
	inbox_btn = TSUI.icon_button("mail", 76)
	inbox_btn.pressed.connect(_open_inbox)
	inbox_btn.size = Vector2(76, 76)
	inbox_btn.z_index = 2
	add_child(inbox_btn)   # its own, not the cog's child: pressing one doesn't squash the other
	var place := func() -> void:
		if is_instance_valid(cog) and is_instance_valid(inbox_btn):
			inbox_btn.global_position = cog.global_position + Vector2(0, 86)
	cog.item_rect_changed.connect(place, CONNECT_DEFERRED)
	place.call_deferred()
	inbox_badge = TSUI.pill("0", TSUI.CORAL, 18)
	inbox_badge.position = Vector2(50, -10)
	inbox_btn.add_child(inbox_badge)
	_build_camp_badge(right)


## Building materials: a crate and how many, beside the coins. Tapping it
## says where more come from.
func _build_materials_pill(parent: Control) -> void:
	materials_pill = Button.new()
	materials_pill.focus_mode = Control.FOCUS_NONE
	materials_pill.custom_minimum_size = Vector2(140, 58)
	materials_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var face := TSUI.sb(TSUI.CARD, 29, 3, 3, 6)
	for st in ["normal", "hover", "pressed", "focus"]:
		materials_pill.add_theme_stylebox_override(st, face)
	materials_pill.pressed.connect(func(): TSUI.note(self, materials_pill, "Building materials: win levels, open chests, climb the Battle Pass and empty the mine for more"))
	parent.add_child(materials_pill)
	var crate := TSIcon.make("materials", 42)
	crate.position = Vector2(8, 7)
	crate.size = Vector2(42, 42)
	crate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	materials_pill.add_child(crate)
	materials_label = TSUI.label("0", 24)
	materials_label.position = Vector2(50, 12)
	materials_label.size = Vector2(84, 32)
	materials_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	materials_pill.add_child(materials_label)


## The Camp level (TSProfile.camp_level): a tent, "Camp Lv 2" and a bar for
## the open wave's steps, centred on the screen under the coins. From Camp Lv 5
## it follows the ship instead: the ship, "Ship Lv 1" and a bar for its parts
## (TSProfile.ship_level), then "Complete!" once every part is at the top. Tapping it
## glides the world to the next thing to build. Shown once the build nodes are.
func _build_camp_badge(parent: Control) -> void:
	camp_badge = Button.new()
	camp_badge.focus_mode = Control.FOCUS_NONE
	camp_badge.custom_minimum_size = Vector2(250, 58)
	var face := TSUI.sb(TSUI.CARD, 29, 3, 3, 6)
	for st in ["normal", "hover", "pressed", "focus"]:
		camp_badge.add_theme_stylebox_override(st, face)
	camp_badge.pressed.connect(_on_camp_badge_pressed)
	# A spacer before it that keeps its middle on the screen's middle.
	var row := TSUI.hbox(0)
	parent.add_child(row)
	var lead := Control.new()
	row.add_child(lead)
	row.add_child(camp_badge)
	parent.resized.connect(func():
		# Measured within Home, not on screen: Home may be sliding in from a side.
		lead.custom_minimum_size.x = maxf(0.0, size.x * 0.5 - (parent.global_position.x - global_position.x) - camp_badge.custom_minimum_size.x * 0.5))
	for kind in ["camp", "ship"]:
		var ic := TSIcon.make("part", 44, TSProfile.CAMP_TENT) if kind == "camp" else TSIcon.make("ship", 44)
		ic.name = kind.capitalize() + "Icon"
		ic.position = Vector2(10, 6)
		ic.size = Vector2(44, 44)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		camp_badge.add_child(ic)
	camp_label = TSUI.label("", 22)
	camp_label.position = Vector2(60, 2)
	camp_label.size = Vector2(180, 30)
	camp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camp_badge.add_child(camp_label)
	camp_bar = TSUI.bar(TSUI.GREEN, 14)
	camp_bar.position = Vector2(62, 34)
	camp_bar.size = Vector2(172, 14)
	camp_bar.max_value = 1.0
	camp_bar.step = 0.0
	camp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camp_badge.add_child(camp_bar)
	_refresh_camp_badge()


func _refresh_materials() -> void:
	if materials_label != null:
		materials_label.text = TSProfile.fmt_wallet(TSProfile.materials)


func _refresh_camp_badge() -> void:
	if camp_badge == null:
		return
	camp_badge.visible = TSNav.collection_unlocked()
	materials_pill.visible = camp_badge.visible
	_refresh_materials()
	var ship := TSProfile.is_ship_open()
	(camp_badge.get_node("CampIcon") as Control).visible = not ship
	(camp_badge.get_node("ShipIcon") as Control).visible = ship
	if not ship:
		camp_label.text = "Camp Lv %d" % TSProfile.camp_level()
		camp_bar.value = TSProfile.camp_level_progress()
	elif not TSProfile.is_ship_complete():
		camp_label.text = "Ship Lv %d" % TSProfile.ship_level()
		camp_bar.value = TSProfile.ship_level_progress()
	else:
		camp_label.text = "Complete!"
		camp_bar.value = 1.0
	camp_bar.add_theme_stylebox_override("fill", TSUI.sb(TSUI.GOLD if ship and TSProfile.is_ship_complete() else TSUI.GREEN, 99, 0, 0, 0))


## Glides to the next camp spot (or, once the camp is done, the ship) with a
## step left.
## The Camp badge: a checklist of what finishes this Camp level -- each spot in
## the open wave, with its stage, ticked off once fully built -- and what the
## next level gives. It changes as the camp levels up. Its (i) button explains
## the camp (_show_camp_info). A row not done glides Home to that spot.
func _on_camp_badge_pressed() -> void:
	var card := TSUI.dialog(self, 600)
	var box: VBoxContainer = card["box"]
	var close := func() -> void:   # built afresh each time, so let it go once hidden
		TSUI.conceal(card["root"])
		get_tree().create_timer(0.4).timeout.connect((card["root"] as Node).queue_free)
	var top := TSUI.hbox(8)
	var info := TSUI.icon_button("info", 60, TSUI.CARD)
	info.pressed.connect(func():
		close.call()
		_show_camp_info())
	top.add_child(info)
	var ship := TSProfile.is_ship_open()
	var complete := ship and TSProfile.is_ship_complete()
	var ribbon := TSUI.ribbon("Your Ship" if ship else "Your Camp", TSUI.MINT, 40, 380.0)
	ribbon.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	top.add_child(ribbon)
	var x := TSUI.close_button()
	x.pressed.connect(close)
	top.add_child(x)
	box.add_child(top)
	var lv := TSProfile.camp_level()
	var heading := "Complete!" if complete else ("Ship Lv %d" % TSProfile.ship_level() if ship else "Camp Lv %d" % lv)
	box.add_child(TSUI.label(heading, 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	# Time til launch: when the season ends the ship flies on to a new planet and
	# a new camp starts. Ticks while the card is open.
	var clock := PanelContainer.new()
	clock.add_theme_stylebox_override("panel", TSUI.sb(Color.WHITE, 99, 2, 0, 12))
	clock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var clock_row := TSUI.hbox(6)
	clock.add_child(clock_row)
	clock_row.add_child(TSIcon.make("clock", 28))
	var left_label := TSUI.label("", 21, TSUI.INK)
	clock_row.add_child(left_label)
	var tick := func() -> void:
		left_label.text = "Time til launch: %s" % TSUI.fmt_duration(TSProfile.seconds_until_season_reset())
	tick.call()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(tick)
	clock.add_child(timer)
	box.add_child(clock)
	var bar := TSUI.bar(TSUI.GOLD if complete else TSUI.GREEN, 18)
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = TSProfile.ship_level_progress() if ship else TSProfile.camp_level_progress()
	box.add_child(bar)
	var list := TSUI.card(Color(1.0, 0.97, 0.9), 20, 12, 2)
	var rows := TSUI.vbox(6)
	list.add_child(rows)
	if complete:
		rows.add_child(TSUI.wrap(TSUI.label("Your camp and ship are complete! When the season ends, your ship flies on to the next planet.", 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	elif ship:
		var ship_lv := TSProfile.ship_level()
		rows.add_child(TSUI.label("To reach Ship Lv %d:" % (ship_lv + 1) if ship_lv < TSProfile.PART_MAX_LEVEL else "To complete your ship:", 24, TSUI.INK))
		for i in TSProfile.PART_COUNT:
			if TSProfile.is_camp(i):
				continue
			rows.add_child(_camp_check_row(i, func():
				close.call()
				_world.glide_to_part(i), ship_lv))
	else:
		rows.add_child(TSUI.label("To reach Camp Lv %d:" % (lv + 1), 24, TSUI.INK))
		for i: int in TSProfile.CAMP_WAVES[lv - 1]:
			if i == TSProfile.CAMP_FUEL_TANK:
				continue   # it doesn't count toward a camp level
			rows.add_child(_camp_check_row(i, func():
				close.call()
				_world.glide_to_part(i)))
		var gift := TSUI.hbox(8)
		gift.add_child(TSIcon.make("ship" if lv + 1 >= TSProfile.CAMP_MAX_LEVEL else "coin", 34))
		var what := "Opens your ship!" if lv + 1 >= TSProfile.CAMP_MAX_LEVEL else "+%d%% coins on every win" % ((lv + 1) * TSProfile.CAMP_COIN_BONUS_PERCENT)
		gift.add_child(TSUI.expand(TSUI.wrap(TSUI.label("Reward: %s (now +%d%%)" % [what, TSProfile.camp_coin_bonus_percent()], 20, TSFX.COL_GAIN))))
		rows.add_child(gift)
	box.add_child(list)
	TSUI.juice(box)
	TSUI.reveal(card["root"], card["panel"])


## One spot on the camp checklist: its picture, its name and stage, a pip for
## each level, and a tick once it's fully built (the row faded). A row still
## to do is a button that goes to the spot.
func _camp_check_row(i: int, go: Callable, target := 0) -> Control:
	# Done at `target` (a Ship level's step), or else at the top.
	var done := TSProfile.part_level_of(i) >= (target if target > 0 else TSProfile.part_max_level(i))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 70)
	var face := TSUI.sb(Color(0.86, 0.97, 0.88) if done else Color.WHITE, 16, 2, 3, 6)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, face)
	b.disabled = done
	if not done:
		b.pressed.connect(go)
	var row := TSUI.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10.0
	row.offset_right = -10.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	# Its picture on a round cream badge, like a sticker.
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", TSUI.sb(Color(1.0, 0.95, 0.84), 99, 2, 0, 3))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(TSIcon.make("part", 50, i))
	row.add_child(badge)
	var name_col := TSUI.vbox(0)
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	TSUI.expand(name_col)
	name_col.add_child(TSUI.label(TSProfile.part_name(i), 22, TSUI.INK))
	var sub := "Building..." if TSProfile.is_part_building(i) else ("Done!" if done else ("Not built yet" if TSProfile.part_level_of(i) == 0 else TSProfile.part_stage(i, TSProfile.part_level_of(i))))
	name_col.add_child(TSUI.label(sub, 16, TSUI.MUTED))
	row.add_child(name_col)
	var pips := TSUI.hbox(4)
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in TSProfile.part_max_level(i):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(16, 16)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", TSUI.sb(TSUI.GREEN if n < TSProfile.part_level_of(i) else Color(TSUI.INK, 0.1), 99, 2, 0, 0))
		pips.add_child(pip)
	row.add_child(pips)
	var mark: Control = TSIcon.make("check", 32) if done else TSUI.spacer(32)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	if done:
		row.modulate.a = 0.7
	return b


## The camp explained (the checklist's (i)): what it is, how it grows and what
## it gives -- with this camp's own numbers -- and the way to the next build.
func _show_camp_info() -> void:
	var card := TSUI.dialog(self, 600)
	var box: VBoxContainer = card["box"]
	box.add_child(TSUI.ribbon("Your Camp", TSUI.MINT, 40, 420.0))
	box.add_child(TSUI.halo(TSIcon.make("part", 110, TSProfile.CAMP_TENT), 170.0, TSUI.MINT, false))
	var lv := TSProfile.camp_level()
	var status := TSUI.hbox(10)
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.add_child(TSUI.label("Camp Lv %d" % lv, 30))
	box.add_child(status)
	if lv < TSProfile.CAMP_MAX_LEVEL:
		var bar := TSUI.bar(TSUI.GREEN, 18)
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = TSProfile.camp_level_progress()
		box.add_child(bar)
	var lines := [
		["part", "Your critters set up camp where they crash-landed. Spend coins and materials to build each spot -- a critter gets to work on it."],
		["star", "Finish every spot in a wave to raise your Camp level. Each spot builds up in stages."],
		["coin", "Every Camp level adds +%d%% to the coins you win. Yours: +%d%%." % [TSProfile.CAMP_COIN_BONUS_PERCENT, TSProfile.camp_coin_bonus_percent()]],
		["materials", "Materials come from winning levels and from your mine -- tap the cart to collect."],
		["ship", "At Camp Lv %d the camp is done and your ship opens to fix up. Each new season it flies you to a new planet -- and a new camp!" % TSProfile.CAMP_MAX_LEVEL],
	]
	for line in lines:
		var row := TSUI.hbox(12)
		var name_idx := str(line[0]).split(":")
		var ic := TSIcon.make(name_idx[0], 40, int(name_idx[1]) if name_idx.size() > 1 else (TSProfile.CAMP_TENT if name_idx[0] == "part" else 0))
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(ic)
		row.add_child(TSUI.expand(TSUI.wrap(TSUI.label(str(line[1]), 21))))
		box.add_child(row)
	var next := -1
	for i in TSProfile.PART_COUNT:
		if TSProfile.is_part_available(i) and not TSProfile.is_part_max_level(i) and TSProfile.part_build_block(i) != "season":
			next = i
			break
	var close := func() -> void:   # built afresh each time, so let it go once hidden
		TSUI.conceal(card["root"])
		get_tree().create_timer(0.4).timeout.connect((card["root"] as Node).queue_free)
	var buttons := TSUI.hbox(12)
	if next >= 0:
		var go := TSUI.expand(TSUI.button("Next Build", TSUI.GREEN, 26)) as Button
		go.pressed.connect(func():
			close.call()
			_world.glide_to_part(next))
		buttons.add_child(go)
	var ok := TSUI.expand(TSUI.button("Got it", TSUI.PINK, 26)) as Button
	ok.pressed.connect(close)
	buttons.add_child(ok)
	box.add_child(buttons)
	TSUI.juice(box)
	TSUI.reveal(card["root"], card["panel"])


## The platform under the mine cart, tapped: the season's new critters, the
## ones unlocked in colour, how many the season's trophy needs, and where to
## get them. Built afresh each time.
func _show_season_critters() -> void:
	var need := TSProfile.season_critters_needed()
	var have := mini(TSProfile.season_critters_owned(), need)
	var card := TSUI.dialog(self, 600)
	var box: VBoxContainer = card["box"]
	var close := func() -> void:
		TSUI.conceal(card["root"])
		get_tree().create_timer(0.4).timeout.connect((card["root"] as Node).queue_free)
	var top := TSUI.hbox(8)
	top.add_child(TSUI.spacer(60))   # balances the X, so the ribbon sits in the middle
	var ribbon := TSUI.ribbon("New Friends", TSUI.PINK, 40, 420.0)
	ribbon.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	top.add_child(ribbon)
	var x := TSUI.close_button()
	x.pressed.connect(close)
	top.add_child(x)
	box.add_child(top)
	var text := "Everyone is here! Finish building the camp and the ship%s for the season's trophy." % (", and fill the fuel tank," if TSProfile.expeditions_open() else "") if have >= need else "Unlock %d of this season's new critters to finish the camp. Each one takes a place on the platform." % need
	box.add_child(TSUI.wrap(TSUI.label(text, 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	box.add_child(TSUI.label("%d / %d" % [have, need], 34, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for c: int in TSProfile.season_new_critters(TSProfile.planet_season if TSProfile.planet_season > 0 else TSProfile.battle_pass_season_number()):
		var owned := TSProfile.is_critter_unlocked(c)
		var icon := TSIcon.make("critter", 76, c)
		icon.silhouette = not owned
		var tile := _got_item(icon, TSProfile.critter_name(c))
		tile.custom_minimum_size = Vector2(98, 0)
		grid.add_child(tile)
	box.add_child(grid)
	if have < need:
		box.add_child(TSUI.wrap(TSUI.label("Get them in the Battle Pass, or buy them with coins in the Collection.", 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var buttons := TSUI.hbox(12)
	if have < need:
		var sets := TSUI.expand(TSUI.button("Collection", TSUI.GREEN, 26)) as Button
		sets.pressed.connect(func(): SceneFlow.go("res://scenes/collection.tscn"))
		buttons.add_child(sets)
	else:
		var ok := TSUI.expand(TSUI.button("Yay!", TSUI.GREEN, 26)) as Button
		ok.pressed.connect(close)
		buttons.add_child(ok)
	box.add_child(buttons)
	TSUI.juice(box)
	TSUI.reveal(card["root"], card["panel"])


func _refresh_avatar() -> void:
	avatar_icon.set_icon("critter", TSProfile.avatar())
	var face := TSUI.sb(TSProfile.avatar_color(), 36, 3, 5, 6)
	for st in ["normal", "hover", "pressed", "focus"]:
		avatar_btn.add_theme_stylebox_override(st, face)
	collection_star.text = str(TSProfile.collection_level())
	collection_bar.max_value = TSProfile.collection_points_for_level(TSProfile.collection_level())
	collection_bar.value = TSProfile.collection_level_progress()


## The camp fills the screen, so Home's bars reach out to its edges.
func max_column() -> float:
	return INF


func _fit_safe() -> void:
	super()
	if is_instance_valid(side):
		side.position = Vector2(24 + TSUI.safe_left(), 196 + TSUI.safe_top())


# -- side tiles ------------------------------------------------------------------

func _build_side_tiles() -> void:
	side = TSUI.vbox(18)
	side.position = Vector2(24 + TSUI.safe_left(), 196 + TSUI.safe_top())
	side.z_index = 2
	add_child(side)
	streak_btn = _side_tile("flame", _open_streaks)
	streak_badge = TSUI.pill("0", TSUI.BUTTER, 18)
	streak_badge.position = Vector2(56, -12)
	streak_btn.add_child(streak_badge)
	mystery_btn = TSMysteryEgg.home_badge(false)
	mystery_btn.pressed.connect(_on_mystery_pressed)
	side.add_child(mystery_btn)
	daily_btn = _side_tile("calendar", _on_daily_pressed)
	daily_dot = TSUI.dot(daily_btn)
	pass_btn = _side_tile("pass", func(): SceneFlow.go("res://scenes/battle_pass.tscn"))
	pass_dot = TSUI.dot(pass_btn)
	hunt_btn = _side_tile("hunt", func(): SceneFlow.go("res://scenes/hunt.tscn"))
	hunt_dot = TSUI.dot(hunt_btn)
	snowball_btn = _side_tile(TSSnowball.words("icon"), func(): SceneFlow.go("res://scenes/snowball.tscn"))
	snowball_dot = TSUI.dot(snowball_btn)
	bonus_btn = _side_tile(TSBonusGame.icon(), func(): SceneFlow.go(TSBonusGame.scene()))
	TSUI.dot(bonus_btn).visible = true
	daily_game_btn = _side_tile(TSDailyGame.icon(), func(): SceneFlow.go(TSDailyGame.scene()))
	TSUI.dot(daily_game_btn).visible = true
	sale_btn = _side_tile("tag", _open_sale)
	var tag := TSUI.pill("SALE", TSUI.CORAL, 16)
	tag.position = Vector2(10, -16)
	sale_btn.add_child(tag)
	# The time left, on a little pill of its own so it reads over any ground.
	var timer_pill := TSUI.pill("", TSUI.CARD, 15)
	timer_pill.position = Vector2(4, 84)
	timer_pill.custom_minimum_size = Vector2(88, 0)
	sale_btn.add_child(timer_pill)
	sale_timer = timer_pill.get_meta("label")


## The side column shrinks to fit above the chest tray: on a short (16:9)
## screen, with every tile up (streak, Daily Egg, Battle Pass, Eggsperience,
## a message and a sale), the sale tile would otherwise sit on the tray.
func _fit_side() -> void:
	if not is_instance_valid(side) or not is_instance_valid(tray) or not tray.is_visible_in_tree():
		return
	var need := side.get_combined_minimum_size().y + (20.0 if sale_btn.visible else 0.0)   # the sale's timer hangs under its tile
	var room := tray.get_global_rect().position.y - 12.0 - side.global_position.y
	var s := clampf(room / maxf(need, 1.0), 0.6, 1.0)
	if not is_equal_approx(side.scale.x, s):
		side.scale = Vector2(s, s)
		_update_node_area()


## A round tile in Home's left-hand column.
func _side_tile(icon: String, on_press: Callable) -> Button:
	var b := TSUI.icon_button(icon, 96, TSUI.CARD)
	b.pressed.connect(on_press)
	side.add_child(b)
	return b


func _refresh_side() -> void:
	streak_badge.get_meta("label").text = str(TSProfile.login_streak_count)
	streak_btn.visible = not TSProfile.has_claimed_all_streak_rewards_today() and TSProfile.last_level > 5
	_refresh_mystery_badge()
	daily_btn.visible = TSNav.daily_unlocked() and not TSProfile.is_daily_completed_today()
	daily_dot.visible = daily_btn.visible and TSProfile.daily_streak_last_date != TSClock.date_string()
	pass_dot.visible = TSProfile.has_claimable_battle_pass_reward() or TSProfile.has_unclaimed_quests()
	hunt_dot.visible = TSHunt.has_alert()   # a new day, or a finished day's coins to collect on the event's page
	TSSnowball.roll()
	snowball_btn.visible = TSSnowball.show_tile()
	snowball_dot.visible = TSSnowball.has_alert()
	bonus_btn.visible = TSBonusGame.tile_due()
	daily_game_btn.visible = TSDailyGame.tile_due()
	for tile: Array in [[bonus_btn, TSBonusGame.icon()], [daily_game_btn, TSDailyGame.icon()]]:   # Home can be open as the season changes
		for i in (tile[0] as Button).find_children("*", "", true, false):
			if i is TSIcon and (i as TSIcon).icon != str(tile[1]):
				(i as TSIcon).set_icon(tile[1])
	_refresh_inbox()


func _mystery_badge_due() -> bool:
	if TSProfile.last_level <= 5:
		return false
	return TSInbox.welcome_back_tease_due() or TSInbox.welcome_back_waiting()


func _refresh_mystery_badge() -> void:
	if mystery_btn == null:
		return
	var due := _mystery_badge_due()
	mystery_btn.visible = due
	if not due:
		return
	var cracked := TSInbox.welcome_back_waiting()
	if bool(mystery_btn.get_meta("cracked", false)) != cracked:
		var fresh := TSMysteryEgg.home_badge(cracked)
		fresh.pressed.connect(_on_mystery_pressed)
		var at := mystery_btn.get_index()
		side.add_child(fresh)
		side.move_child(fresh, at)
		mystery_btn.queue_free()
		mystery_btn = fresh
		mystery_btn.set_meta("cracked", cracked)


func _on_mystery_pressed() -> void:
	if TSInbox.welcome_back_waiting():
		_show_mystery_day2()
	else:
		_open_inbox()


func _show_mystery_day2() -> void:
	if not is_inside_tree() or not TSInbox.welcome_back_waiting():
		return
	if get_node_or_null("MysteryDay2") != null:
		return
	var card := TSMysteryEgg.day2_reveal_card(_collect_mystery_gift)
	card.name = "MysteryDay2"
	card.z_index = 40
	add_child(card)


func _collect_mystery_gift() -> void:
	for m: Dictionary in TSInbox.welcome_back_gifts():
		if str(m.get("id", "")) == "welcome-back":
			var before := TSProfile.coin_count
			TSInbox.claim(m)
			_refresh_materials()
			_refresh_inbox()
			if TSProfile.coin_count != before and coin_pill != null:
				coin_pill.receive(play_btn.get_global_rect(), before, TSProfile.coin_count)
			break
	_refresh_mystery_badge()


var _campfire_payoff: Control


func _show_campfire_payoff() -> void:
	if not is_inside_tree() or _campfire_payoff != null:
		return
	_world.refresh_parts()
	_world.nodes_hushed = true   # the fire in plain view: its next + would sit right on it
	if play_btn != null and play_btn.get_parent() != null:
		play_btn.get_parent().visible = false
	var toast := TSUI.card(TSUI.PAPER, 24, 16, 4)
	toast.z_index = 25
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.offset_left = -280.0
	toast.offset_right = 280.0
	toast.offset_top = -340.0
	toast.offset_bottom = -165.0
	var v := TSUI.vbox(10)
	toast.add_child(v)
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(TSIcon.make("flame", 44))
	var col := TSUI.vbox(2)
	col.add_child(TSUI.label("Campfire Lit!", 26, TSUI.INK))
	col.add_child(TSUI.label("Your camp is coming alive!", 19, TSUI.MUTED))
	row.add_child(col)
	v.add_child(row)
	var btn := TSUI.button("Meet a New Friend", TSUI.GREEN, 26, Vector2(0, 62))
	btn.pressed.connect(func():
		TSProfile.camp_callout_seen = true
		TSProfile.save()
		if is_instance_valid(_campfire_payoff):
			_campfire_payoff.queue_free()
			_campfire_payoff = null
		if play_btn != null and play_btn.get_parent() != null:
			play_btn.get_parent().visible = true
		_on_to_collection())
	v.add_child(btn)
	add_child(toast)
	_campfire_payoff = toast


func _open_streaks() -> void:
	SceneFlow.go("res://scenes/streak.tscn")


func _on_daily_pressed() -> void:
	TSSession.daily_requested = true
	SceneFlow.go(SceneFlow.GAME)


# -- showcase, chest tray, play ----------------------------------------------------------

# The crash site (TSShipScene): a world bigger than the screen behind all of
# Home, crewed by the critters the player owns. The column keeps an open gap
# where the ship first shows. Home's own layers let touches through, so a
# drag on any empty part of the screen pans the world; buttons and cards
# still take their own.
func _build_showcase() -> void:
	var gap := TSUI.vbox(0)
	gap.custom_minimum_size = Vector2(0, 340)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(gap)
	_gap = gap
	_world = TSShipScene.new()
	add_child(_world)
	move_child(_world, 1)   # just over the paper, under everything else
	# Build nodes over the camp (and, once it is finished, the ship), from when
	# the Collection unlocks; they keep to the gap, clear of the side tiles.
	_world.nodes_enabled = TSNav.collection_unlocked()
	_world.part_tapped.connect(_open_part)
	_world.mine_tapped.connect(_collect_mine)
	_world.stage_tapped.connect(_show_season_critters)
	_world.expedition_tapped.connect(func(kind: String) -> void: _expeditions.open(kind))
	_world.present_tapped.connect(_open_present)
	gap.resized.connect(_update_node_area)
	_update_node_area.call_deferred()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(content.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A new season since the critters landed here: the ship flies on to the
	# next planet (the voyage cutscene), the first time they come in.
	if TSProfile.voyage_due():
		_fly_on.call_deferred()


## The open part of Home, in the crash site's space: the gap between the top
## bar and the chest tray, right of the side tiles.
func _update_node_area() -> void:
	if not is_instance_valid(_gap) or not is_instance_valid(_world):
		return
	var g := _gap.get_global_rect()
	var top := g.position.y
	if is_instance_valid(avatar_btn):
		top = minf(top, avatar_btn.get_global_rect().end.y + 12.0)
	var left := g.position.x
	if is_instance_valid(side):
		for t in side.get_children():
			if (t as Control).visible:
				left = maxf(left, (t as Control).get_global_rect().end.x + 12.0)
	var r := Rect2(Vector2(left, top), Vector2(g.end.x - left, g.end.y - top))
	r.position -= _world.get_global_rect().position
	_world.node_area = r


# -- the camp and ship build card ----------------------------------------------------

func _build_part_card() -> void:
	_part = TSUI.dialog(self, 560)
	var box: VBoxContainer = _part["box"]
	var title := TSUI.title("", 40)
	box.add_child(title)
	_part["title"] = title
	var row := TSUI.hbox(16)
	box.add_child(row)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(170, 170)
	row.add_child(tile)
	_part["tile"] = tile
	var art := TSIcon.make("part", 150)
	tile.add_child(art)
	_part["art"] = art
	var info := TSUI.vbox(8)
	TSUI.expand(info)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	_part["info"] = info
	var note := TSUI.wrap(TSUI.label("", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 500)
	box.add_child(note)
	_part["note"] = note
	# What the next step takes: coins, materials, time -- and who builds it.
	var costs := TSUI.hbox(22)
	costs.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(costs)
	_part["costs"] = costs
	var builder := TSUI.hbox(8)
	builder.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(builder)
	_part["builder"] = builder
	# While it builds: time skips, a minute off each -- one, or as many as it takes.
	var skips := TSUI.hbox(12)
	box.add_child(skips)
	_part["skips"] = skips
	var one := TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	one.pressed.connect(func(): _use_skips(1))
	skips.add_child(one)
	_part["skip_one"] = one
	var all := TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	all.pressed.connect(func(): _use_skips(TSProfile.time_skips_to_finish(_part_index)))
	skips.add_child(all)
	_part["skip_all"] = all
	var build_ad := TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)
	TSUI.ad_icon(build_ad)
	build_ad.pressed.connect(_on_build_ad)
	box.add_child(build_ad)
	_part["ad"] = build_ad
	var go := TSUI.button("", TSUI.GREEN, 28, Vector2(0, 76))
	go.pressed.connect(_on_part_pressed)
	box.add_child(go)
	_part["go"] = go
	var close := TSUI.button("Close", TSUI.GREY, 24, Vector2(0, 60))
	close.pressed.connect(func(): TSUI.conceal(_part["root"]))
	box.add_child(close)


## An expedition came home with `amount` of `kind`: into the wallet (fuel
## goes to the tank by the ship) -- and if that fuel completed the season,
## its card.
func _expedition_back(kind: String, amount: int) -> void:
	match kind:
		"coins":
			coin_pill.spend(TSProfile.coin_count - amount, TSProfile.coin_count)
			TSFX.sparkle_burst(self, coin_pill)
		"materials":
			_refresh_materials()
			TSFX.pop_coin_change(self, materials_pill, amount)
			TSFX.sparkle_burst(self, materials_pill)
	if not TSProfile.season_complete_pending.is_empty():
		_expeditions.close_card()
		_open_season_complete()


## Empties the mine under the ship into the materials pill. With nothing in it
## yet its popup still opens, for the bonus rounds left (or the wait for them).
func _collect_mine() -> void:
	var n := TSProfile.collect_mine()
	if n <= 0 and not TSProfile.expeditions_open():
		return   # no bonus rounds till next season: nothing to show
	if n > 0:
		TSSfx.play("coin")
		_refresh_materials()
		TSFX.pop_coin_change(self, materials_pill, n)
		TSFX.sparkle_burst(self, materials_pill)
	# Offer the ad that doubles it.
	_mine["n"] = n
	_mine["dug"] = 0   # what the bonus rounds have added since
	(_mine["body"] as Label).text = "+%d materials collected!" % n if n > 0 else "Nothing in the mine yet"
	var ad: Button = _mine["ad"]
	ad.disabled = false
	ad.visible = n > 0
	ad.text = TSAdReward.text("Double it (+%d)" % n)
	var game: TSMineGame = _mine["game"]
	game.stop()
	game.clear_pile()
	game.visible = false
	(_mine["art"] as Control).visible = true
	_mine["open"] = true
	_mine["again"] = 0
	_next_mine_round()   # right there if there's a round left, no button to find
	TSUI.reveal(_mine["root"], _mine["panel"])


## The line under the mine's game: the rounds left, or, with none, when to come
## back for more.
func _refresh_mine_bonus() -> void:
	var line: Label = _mine["bonus"]
	line.visible = TSProfile.expeditions_open()
	var wait := TSProfile.mine_bonus_wait()
	if wait > 0:
		line.text = TSLang.t("Come back in %s for more rounds!") % TSShipScene._short_time(wait)
	elif TSProfile.mine_room() <= 0:
		line.text = TSLang.t("The mine is used up for now!")
	else:
		line.text = TSLang.t("Rounds left: %s") % ("%d/%d" % [TSProfile.mine_bonus_left(), TSProfile.MINE_BONUS_ROUNDS])


## Seconds a missed round stays on show before the next one is ready.
const MINE_AGAIN_SECONDS := 1.4


## The next round, ready and waiting for its first tap, while the popup is open
## and there's one left: chop logs and break rocks, +1 material each from the
## mine (TSProfile.take_mine_piece), three rounds every four hours.
func _next_mine_round() -> void:
	var game: TSMineGame = _mine["game"]
	if not _mine.get("open", false) or game.playing or Time.get_ticks_msec() < int(_mine.get("again", 0)):
		return
	if TSProfile.mine_bonus_open():
		game.left = TSProfile.mine_room()
		game.ready_up()
		game.visible = true
		(_mine["art"] as Control).visible = false
	_refresh_mine_bonus()


## The round's first tap: only now is it used.
func _on_mine_bonus_started() -> void:
	if not TSProfile.start_mine_bonus():
		(_mine["game"] as TSMineGame).stop()
	_refresh_mine_bonus()


func _on_mine_bonus_broke(_total: int) -> void:
	var game: TSMineGame = _mine["game"]
	if not TSProfile.take_mine_piece():
		game.take_back()   # the mine filled up meanwhile: nothing for this one
		game.end_used_up()
		return
	game.left = TSProfile.mine_room()
	_refresh_materials()
	TSFX.pop_coin_change(self, materials_pill, 1)
	(_mine["body"] as Label).text = "+%d materials collected!" % _mine_got()
	if game.left <= 0:
		game.end_used_up()


## All this popup has given: the haul, the rounds before and the one on now.
func _mine_got() -> int:
	var game: TSMineGame = _mine["game"]
	return int(_mine["n"]) + int(_mine["dug"]) + (game.total if game.playing else 0)


func _on_mine_bonus_over(total: int) -> void:
	_mine["dug"] = int(_mine["dug"]) + total
	_refresh_mine_bonus()
	_mine["again"] = Time.get_ticks_msec() + int(MINE_AGAIN_SECONDS * 1000.0)
	get_tree().create_timer(MINE_AGAIN_SECONDS + 0.05).timeout.connect(_next_mine_round)


func _on_mine_ad() -> void:
	TSAdReward.watch(self, _mine["ad"], func(): TSProfile.double_mine_haul(), func():
		var ad: Button = _mine["ad"]
		ad.visible = false
		var n: int = _mine["n"]   # the haul again, beside any bonus rounds
		_mine["n"] = n * 2
		(_mine["body"] as Label).text = "+%d materials collected!" % _mine_got()
		TSSfx.play("coin")
		_refresh_materials()
		TSFX.pop_coin_change(self, materials_pill, n)
		TSFX.sparkle_burst(self, materials_pill), "mine_double")


## A node was tapped: a finished build is collected on the spot; anything else
## opens its card. The first-visit campfire lights on that tap (see below).
func _open_part(i: int) -> void:
	_part_index = i
	if TSProfile.is_part_build_done(i):
		_finish_build(i)
		return
	if _first_campfire_tap(i):
		return
	_fill_part_card()
	TSUI.reveal(_part["root"], _part["panel"])


## The Level 4 detour's first campfire: one tap lights it. Instant, not the
## usual 30 s, so the Home stop stays a reward beat rather than a wait.
func _first_campfire_tap(i: int) -> bool:
	if i != TSProfile.CAMP_FIRE or not TSNav.first_visit_due():
		return false
	if TSProfile.part_level_of(i) >= 1:
		_show_campfire_payoff()
		return true
	if TSProfile.part_build_block(i) != "":
		return false
	var camp_before := TSProfile.camp_level()
	var before := TSProfile.coin_count
	if not TSProfile.improve_part(i):
		return false
	coin_pill.spend(before, TSProfile.coin_count)
	_refresh_materials()
	_built(i, camp_before)
	if tutorial.visible:
		tutorial.gate_passed()
	_show_campfire_payoff()
	return true


## "45s", "2m 05s", "1h 20m".
static func fmt_time(seconds: int) -> String:
	if seconds < 60:
		return "%ds" % seconds
	if seconds < 3600:
		return "%dm %02ds" % [seconds / 60, seconds % 60]
	return "%dh %02dm" % [seconds / 3600, (seconds % 3600) / 60]


func _cost_chip(icon: String, text: String, short: bool) -> Control:
	var h := TSUI.hbox(6)
	h.add_child(TSIcon.make(icon, 36))
	h.add_child(TSUI.label(text, 24, TSUI.RED_DOT if short else TSUI.INK))
	return h


## The card for _part_index: what it is now and what the next step makes it;
## under way, who is building it, how long is left and Finish Now; otherwise
## what the step takes (coins, materials, time, a free critter) and the
## button -- Build / Fix / Upgrade, or why it can't start.
func _fill_part_card() -> void:
	var i := _part_index
	var level := TSProfile.part_level_of(i)
	var built := level >= 1
	var camp := TSProfile.is_camp(i)
	(_part["title"] as Label).text = TSProfile.part_name(i)
	var face := TSUI.sb(Color(1.0, 0.74, 0.82).lerp(Color.WHITE, 0.55) if built else Color(0.86, 0.84, 0.86), 30, 5, 4, 8)
	face.border_color = TSUI.INK if built else TSUI.RED_DOT
	(_part["tile"] as PanelContainer).add_theme_stylebox_override("panel", face)
	(_part["art"] as TSIcon).set_icon("part", i, "" if built else "broken")
	var info: VBoxContainer = _part["info"]
	for c in info.get_children():
		c.queue_free()
	if built:
		info.add_child(TSUI.pill(TSProfile.part_stage(i, level).to_upper(), TSUI.SKY, 18))
		info.add_child(TSUI.label("Lv %d/%d" % [level, TSProfile.part_max_level(i)], 24, TSFX.COL_GAIN))
	else:
		info.add_child(TSUI.pill("UNBUILT" if camp else "BROKEN", TSUI.RED_DOT, 18, Color.WHITE))
		info.add_child(TSUI.label(TSProfile.part_stage(i, 0), 22, TSUI.MUTED))
	info.add_child(_part_stars(level, TSProfile.part_max_level(i)))
	var note: Label = _part["note"]
	var go: Button = _part["go"]
	var costs: HBoxContainer = _part["costs"]
	var builder: HBoxContainer = _part["builder"]
	for c in costs.get_children() + builder.get_children():
		c.queue_free()
	go.disabled = false
	(_part["skips"] as Control).visible = TSProfile.is_part_building(i) and not TSProfile.is_part_build_done(i)
	if not Ads.is_busy():   # an ad is up: leave its button saying so
		_fill_ad_button(_part["ad"], "build")
		(_part["ad"] as Control).visible = (_part["ad"] as Control).visible and (_part["skips"] as Control).visible
	if TSProfile.is_part_max_level(i):
		note.text = "Fully upgraded!" + _season_critters_note()
		go.text = "Max Level"
		go.disabled = true
		TSUI.restyle(go, TSUI.GREY)
		return
	var next := TSProfile.part_stage(i, level + 1)
	if TSProfile.is_part_building(i):
		# Under way: who, how long, and Finish Now.
		var who := TSProfile.part_builder(i)
		builder.add_child(TSIcon.make("critter", 56, who))
		builder.add_child(TSUI.label("%s is building: %s" % [TSProfile.critter_name(who), next], 22))
		var left := TSProfile.part_build_seconds_left(i)
		costs.add_child(_cost_chip("clock", fmt_time(left) + " left", false))
		costs.add_child(_cost_chip("skip", "%d skips" % TSProfile.time_skips, false))
		note.text = "Each time skip takes a minute off. Earn them from chests, streaks, the Battle Pass and bundles." if TSProfile.time_skips == 0 else ""
		var need := TSProfile.time_skips_to_finish(i)
		var one: Button = _part["skip_one"]
		var all: Button = _part["skip_all"]
		TSUI.set_icon_text(one, "Skip 1 min")
		one.disabled = TSProfile.time_skips <= 0
		var use := mini(need, TSProfile.time_skips)
		TSUI.set_icon_text(all, ("Use %d to finish" % need) if TSProfile.time_skips >= need else ("Use all %d" % TSProfile.time_skips))
		all.disabled = use <= 0 or need <= 1
		var skip := TSProfile.part_build_skip_cost(i)
		go.text = "Finish Now  ·  %s coins" % TSProfile.fmt_coins(skip)
		TSUI.restyle(go, TSUI.GOLD)
		return
	var verb := "Upgrade" if built else ("Build" if camp else "Fix")
	note.text = ("Next: %s" % next) if built else ("Build it to store fuel from expeditions -- the ship needs a full tank this season." if i == TSProfile.CAMP_FUEL_TANK else "Build it to make camp more homely." if camp else "Fix it to get your ship flying again.")
	var cost := TSProfile.part_next_cost(i)
	var mats := TSProfile.part_next_materials(i)
	costs.add_child(_cost_chip("coin", TSProfile.fmt_coins(cost), TSProfile.coin_count < cost))
	costs.add_child(_cost_chip("materials", str(mats), TSProfile.materials < mats))
	costs.add_child(_cost_chip("clock", fmt_time(TSProfile.part_build_seconds(i)), false))
	var free := TSProfile.free_builders()
	if not free.is_empty():
		builder.add_child(TSIcon.make("critter", 44, int(free[0])))
	builder.add_child(TSUI.label("%d of %d critters free to build" % [free.size(), TSProfile.builder_count()], 20, TSUI.MUTED))
	match TSProfile.part_build_block(i):
		"":
			go.text = "%s  ·  %s" % [verb, fmt_time(TSProfile.part_build_seconds(i))]
			TSUI.restyle(go, TSUI.GREEN)
		"coins":
			go.text = "Get Coins  ·  need %s" % TSProfile.fmt_coins(cost - TSProfile.coin_count)
			TSUI.restyle(go, TSUI.GOLD)
		"materials":
			go.text = "Need %d more materials" % (mats - TSProfile.materials)
			go.disabled = true
			TSUI.restyle(go, TSUI.GREY)
			note.text = "Earn building materials by winning levels, opening chests and climbing the Battle Pass."
		"season":
			go.text = "Opens next season"
			go.disabled = true
			TSUI.restyle(go, TSUI.GREY)
			note.text = "The Fuel Tank and expeditions open next season, in %s." % TSUI.fmt_duration(TSProfile.seconds_until_season_reset())
		"builder":
			go.text = "Every critter is busy"
			go.disabled = true
			TSUI.restyle(go, TSUI.GREY)
			note.text = "Each critter builds one thing at a time. Wait for a build to finish, or get more critters in the Collection."
		_:
			go.disabled = true
			TSUI.restyle(go, TSUI.GREY)


## Five stars, one filled per fifth of the climb (all gold at max).
func _part_stars(level: int, most := TSProfile.PART_MAX_LEVEL) -> Control:
	var row := TSUI.hbox(2)
	var filled := ceili(5.0 * level / most)
	for k in 5:
		var s := TSIcon.make("star", 26)
		if k >= filled:
			s.tint = Color(0.86, 0.84, 0.84)
		row.add_child(s)
	return row


func _on_part_pressed() -> void:
	var i := _part_index
	var before := TSProfile.coin_count
	if TSProfile.is_part_building(i):
		# Finish Now: coins for the time left.
		if TSProfile.coin_count < TSProfile.part_build_skip_cost(i):
			TSUI.conceal(_part["root"])
			SceneFlow.slide("res://scenes/shop.tscn", -1)
			return
		var camp_before := TSProfile.camp_level()
		if TSProfile.skip_part_build(i):
			coin_pill.spend(before, TSProfile.coin_count)
			_built(i, camp_before)
		return
	match TSProfile.part_build_block(i):
		"coins":
			TSUI.conceal(_part["root"])
			SceneFlow.slide("res://scenes/shop.tscn", -1)
			return
		"":
			pass
		_:
			return
	var who := int(TSProfile.free_builders()[0])
	if not TSProfile.start_part_build(i):
		return
	coin_pill.spend(before, TSProfile.coin_count)
	_refresh_materials()
	TSSfx.play("tap")
	TSHaptics.light()
	TSUI.conceal(_part["root"])
	TSUI.note(self, materials_pill, "%s started on the %s!" % [TSProfile.critter_name(who), TSProfile.part_name(i).to_lower()])


## Time skips on the open card's build: n minutes off. If that finishes it,
## it is collected right away.
func _use_skips(n: int) -> void:
	var i := _part_index
	if TSProfile.use_time_skips(i, n) <= 0:
		return
	TSSfx.play("coin")
	TSFX.sparkle_burst(self, _part["skip_all"] if n > 1 else _part["skip_one"])
	if TSProfile.is_part_build_done(i):
		TSUI.conceal(_part["root"])
		_finish_build(i)
	else:
		_fill_part_card()


## The build card's rewarded ad: half an hour off the build under way.
func _on_build_ad() -> void:
	var i := _part_index
	if TSProfile.ad_rewards_left("build") <= 0 or not TSProfile.is_part_building(i):
		return
	TSAdReward.watch(self, _part["ad"], func():
		if TSProfile.ad_skip_build(i):
			TSProfile.use_ad_reward("build"),
	func():
		TSSfx.play("coin")
		TSFX.sparkle_burst(self, _part["ad"])
		if TSProfile.is_part_build_done(i) and _part_index == i:
			TSUI.conceal(_part["root"])
			_finish_build(i)
		elif _part["root"].visible:
			_fill_part_card(), "camp_speedup")

## A finished build, collected from its node: the part goes up a level.
func _finish_build(i: int) -> void:
	var camp_before := TSProfile.camp_level()
	if TSProfile.finish_part_build(i):
		_built(i, camp_before)


## A part has gone up a level (its build finished): the fanfare, the scene and
## badge catch up, and a new Camp level gets its banner.
func _built(i: int, camp_before: int) -> void:
	TSSfx.play("upgrade")
	TSHaptics.medium()
	var at := _world.get_global_rect().position + _world.node_screen_position(i)
	TSFX.sparkle_burst_at(self, Rect2(at - Vector2(50, 50), Vector2(100, 100)))
	_world.refresh_parts()
	_refresh_camp_badge()
	if not TSProfile.season_complete_pending.is_empty():
		TSUI.conceal(_part["root"])
		_open_season_complete()
		return
	var camp_now := TSProfile.camp_level()
	if camp_now > camp_before:
		TSUI.conceal(_part["root"])
		_camp_level_up(camp_before, camp_now)
		return
	if _part["root"].visible:
		_fill_part_card()


## A Camp level reached: a celebration. Confetti twice and a fanfare; a card
## with a gold "Camp Level Up!" ribbon over the camp's tent in a gold halo; the
## old level, an arrow, and the new one stamping in; then what it gives, row
## by row -- the bigger coin bonus, and the next wave's new spots (or, the
## camp finished, the ship). "Awesome!" closes it, the world glides to what
## opened, and the Camp badge bumps.
func _camp_level_up(old_lv: int, new_lv: int) -> void:
	var card := TSUI.dialog(self, 560)
	var box: VBoxContainer = card["box"]
	box.add_child(TSUI.ribbon("Camp Level Up!", TSUI.GOLD, 40, 440.0))
	box.add_child(TSUI.halo(TSIcon.make("part", 170, TSProfile.CAMP_TENT), 240.0, TSUI.GOLD, true, 6.0))
	var levels := TSUI.hbox(14)
	levels.alignment = BoxContainer.ALIGNMENT_CENTER
	var old_l := TSUI.label("Lv %d" % old_lv, 34, TSUI.MUTED)
	levels.add_child(old_l)
	levels.add_child(TSIcon.make("play", 40))
	var new_l := TSUI.title("Lv %d" % new_lv, 52)
	new_l.modulate.a = 0.0
	levels.add_child(new_l)
	box.add_child(levels)
	var glide_to := TSProfile.PART_ENGINE
	var gifts: Array = [["coin", "+%d%% coins on every win" % TSProfile.camp_coin_bonus_percent()]]
	if TSProfile.is_ship_open():
		gifts.append(["ship", "Camp complete -- your ship is open!"])
	else:
		var wave: Array = TSProfile.CAMP_WAVES[new_lv - 1]
		glide_to = int(wave[0])
		gifts.append(["part:%d" % glide_to, "%d new spots to build" % wave.size()])
	var gift_rows: Array = []
	for g in gifts:
		var row := TSUI.card(Color(1.0, 0.95, 0.8), 18, 10, 2)
		var h := TSUI.hbox(12)
		row.add_child(h)
		var parts := str(g[0]).split(":")
		h.add_child(TSIcon.make(parts[0], 44, int(parts[1]) if parts.size() > 1 else 0))
		h.add_child(TSUI.expand(TSUI.wrap(TSUI.label(str(g[1]), 24, TSUI.INK))))
		row.modulate.a = 0.0
		box.add_child(row)
		gift_rows.append(row)
	var ok := TSUI.button("Awesome!", TSUI.GREEN, 30, Vector2(0, 84))
	ok.modulate.a = 0.0
	ok.disabled = true
	box.add_child(ok)
	ok.pressed.connect(func():
		TSUI.conceal(card["root"])
		get_tree().create_timer(0.4).timeout.connect((card["root"] as Node).queue_free)
		_world.glide_to_part(glide_to)
		camp_badge.pivot_offset = camp_badge.size * 0.5
		var bump := camp_badge.create_tween()
		bump.tween_property(camp_badge, "scale", Vector2(1.18, 1.18), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bump.tween_property(camp_badge, "scale", Vector2.ONE, 0.25)
		TSFX.sparkle_burst(self, camp_badge))
	TSUI.juice(box)
	TSUI.reveal(card["root"], card["panel"])
	TSFX.confetti(self)
	TSSfx.play("popper")
	TSHaptics.heavy()
	# The new level stamps in, then each gift, then the button.
	var tw := new_l.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		new_l.pivot_offset = new_l.size * 0.5
		new_l.scale = Vector2(2.2, 2.2)
		old_l.modulate.a = 0.5
		TSSfx.play("upgrade")
		TSHaptics.medium())
	tw.tween_property(new_l, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(new_l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		TSFX.sparkle_burst(self, new_l)
		TSFX.confetti(self)
		TSSfx.play("popper"))
	for row: Control in gift_rows:
		tw.tween_interval(0.25)
		tw.tween_callback(func():
			row.pivot_offset = row.size * 0.5
			row.scale = Vector2(0.85, 0.85)
			TSSfx.play("coin"))
		tw.tween_property(row, "modulate:a", 1.0, 0.15)
		tw.parallel().tween_property(row, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.2)
	tw.tween_callback(func(): ok.disabled = false)
	tw.tween_property(ok, "modulate:a", 1.0, 0.2)


func _build_chest_tray() -> void:
	tray = TSUI.card(Color(1.0, 0.9, 0.78), 28, 12, 5)
	tray.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(tray)
	_dress_for_season(tray, true)
	var row := TSUI.hbox(10)
	tray.add_child(row)
	for i in TSChests.SLOT_COUNT:
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(106, 122)   # a touch smaller, so the camp shows more
		btn.flat = true
		btn.pressed.connect(_on_chest_slot_pressed.bind(i))
		var plate := Panel.new()
		plate.set_anchors_preset(Control.PRESET_FULL_RECT)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(plate)
		var art := TSIcon.make("chest", 78)
		art.position = Vector2(14, 3)
		art.size = Vector2(78, 78)
		btn.add_child(art)
		var pill := TSUI.pill("", Color(0.4, 0.36, 0.56), 15, Color.WHITE)
		pill.position = Vector2(12, 60)
		pill.custom_minimum_size = Vector2(82, 0)
		btn.add_child(pill)
		var band := TSUI.label("", 15, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		band.position = Vector2(0, 92)
		band.size = Vector2(106, 28)
		btn.add_child(band)
		row.add_child(btn)
		_chest_slots.append({"btn": btn, "plate": plate, "art": art, "pill": pill, "band": band})
	_refresh_chest_tray()


func _refresh_chest_tray() -> void:
	if _skip.has("root") and _skip["root"].visible and _skip_slot >= 0:
		_refresh_skip()
	for i in TSChests.SLOT_COUNT:
		var s: Dictionary = _chest_slots[i]
		var art: TSIcon = s["art"]
		var gold := false
		var variant := "common"
		var pill_text := ""
		var band := ""
		art.modulate = Color.WHITE
		if not TSChests.slot_open(i) and TSChests.is_empty(i):
			variant = "locked"
			band = "PASS SLOT"
		elif TSChests.is_empty(i):
			art.modulate = Color(1, 1, 1, 0.22 if i == TSChests.free_slot() else 0.12)
			band = ("%d/%d WINS" % [TSChests.WINS_PER_CHEST - TSChests.wins_to_next(), TSChests.WINS_PER_CHEST]) if i == TSChests.free_slot() else "EMPTY"
		else:
			variant = TSChests.rarity_of(i)
			if TSChests.is_ready(i):
				gold = true
				variant = "open"
				band = "OPEN!"
			elif TSChests.is_unlocking(i):
				gold = true
				pill_text = TSChests.format_countdown_short(TSChests.seconds_left(i))
				band = "OPENING"
			else:
				pill_text = TSChests.format_unlock_time(variant)
				band = "UNLOCK"   # tap to start its timer
		art.set_icon("chest", 0, variant)
		(s["plate"] as Panel).add_theme_stylebox_override("panel", TSUI.sb(TSUI.GOLD if gold else TSUI.CARD, 22, 3, 3, 0))
		(s["pill"] as Control).visible = pill_text != ""
		(s["pill"] as PanelContainer).get_meta("label").text = pill_text
		(s["band"] as Label).text = band


## The Keeper's face glaring off FIGHT!'s left end, bobbing, with a scowl.
func _keeper_badge() -> void:
	var badge := Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = Vector2(120, 124)
	badge.position = Vector2(12, 0)
	var born := Time.get_ticks_msec()
	badge.draw.connect(func() -> void:
		var t := float(Time.get_ticks_msec() - born) / 1000.0
		TSBoardView.draw_keeper_face(badge, Vector2(48, 66 + sin(t * 3.0) * 3.0), 1.7, "angry", sin(t * 1.5) * 0.08))
	play_btn.add_child(badge)
	var tick := badge.create_tween().set_loops()
	tick.tween_method(func(_v: float) -> void: badge.queue_redraw(), 0.0, 1.0, 1.0)


## Two of the bonus game's fireworks (candy hearts, clovers, eggs, butterflies) bobbing on PLAY's left.
func _show_badge() -> void:
	var badge := Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = Vector2(130, 124)
	badge.position = Vector2(8, 0)
	var kind := TSBonusGame.kind()
	badge.draw.connect(func() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		if kind == "four_leaf":
			TSFourLeafGame.draw_clover(badge, Vector2(38, 72 + sin(t * 2.6) * 4.0), 21.0, 4, TSFourLeafGame.COLOURS[2], -0.2)
			TSFourLeafGame.draw_clover(badge, Vector2(84, 50 + sin(t * 2.6 + 1.8) * 4.0), 26.0, 4, TSFourLeafGame.COLOURS[0], 0.2)
			return
		if kind == "butterfly_loop":
			for k in 2:
				TSButterflyLoopGame.draw_butterfly(badge, Vector2(38 + 46 * k, 72 - 20 * k + sin(t * 2.6 + 1.8 * k) * 4.0), 25.0 + 4.0 * k, TSButterflyLoopGame.COLOURS[1 + k], absf(sin(t * 5.0 + k)), 0.2 if k == 1 else -0.2)
			return
		if kind == "basket_rush":
			for k in 2:
				TSEggStackGame.draw_egg(badge, Vector2(38 + 46 * k, 70 - 16 * k + sin(t * 2.6 + 1.8 * k) * 4.0), 19.0 + 3.0 * k, TSBasketRushGame.COLOURS[k], k, 0.2 if k == 1 else -0.2)
			return
		if kind == "candy_catch":
			TSCandyCatchGame.draw_candy(badge, Vector2(40, 72 + sin(t * 2.6) * 4.0), 19.0, TSCandyCatchGame.COLOURS[1], -0.2)
			TSCandyCatchGame.draw_candy(badge, Vector2(84, 52 + sin(t * 2.6 + 1.8) * 4.0), 23.0, TSCandyCatchGame.COLOURS[0], 0.2)
			return
		TSFireworksGame.draw_shell_art(badge, Vector2(40, 72 + sin(t * 2.6) * 4.0), 19.0, 1, false, t)
		TSFireworksGame.draw_shell_art(badge, Vector2(84, 52 + sin(t * 2.6 + 1.8) * 4.0), 22.0, 2, false, t + 1.0))
	play_btn.add_child(badge)
	var tick := badge.create_tween().set_loops()
	tick.tween_method(func(_v: float) -> void: badge.queue_redraw(), 0.0, 1.0, 1.0)


## A tilted tag on PLAY's top-right corner (EXTREME).
func _play_tag(text: String) -> void:
	var tag := TSUI.pill(text, TSUI.INK, 22, Color.WHITE)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.offset_left = -150.0
	tag.offset_right = -10.0
	tag.offset_top = -20.0
	tag.rotation = 0.1
	tag.z_index = 2   # over the Christmas snow cap (z 1), which shares its corner
	play_btn.add_child(tag)


func _build_play() -> void:
	var group := TSUI.vbox(0)
	group.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(group)
	var plate := TSUI.card(TSUI.BUTTER, 22, 10, 2)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plate_row := TSUI.hbox(8)
	plate.add_child(plate_row)
	level_label = TSUI.label("", 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	plate_row.add_child(level_label)
	# The win streak beside the level, once it has started -- not beside a
	# challenge, which neither counts for it nor breaks it.
	var challenge_next := TSProfile.challenge_due() >= 0 or TSProfile.boss_due() >= 0 or (TSSession.has_saved_game and bool(TSSession.state.get("challenge", false)))
	if TSProfile.win_streak > 0 and TSProfile.win_streak_counts(TSProfile.last_level) and not challenge_next:
		plate_row.add_child(TSIcon.make("flame", 34))
		plate_row.add_child(TSUI.label(str(TSProfile.win_streak), 28, TSUI.CORAL))
	group.add_child(plate)
	play_btn = TSUI.button("PLAY", TSUI.PINK, 60, Vector2(460, 124), 10)
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	play_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	play_btn.add_theme_color_override("font_outline_color", TSUI.INK)
	play_btn.add_theme_constant_override("outline_size", 14)
	play_btn.pressed.connect(_on_play_pressed)
	group.add_child(play_btn)
	# A glossy shine across its top half, so it reads as the button to press.
	var shine := Panel.new()
	var gloss := StyleBoxFlat.new()
	gloss.bg_color = Color(1, 1, 1, 0.28)
	gloss.set_corner_radius_all(40)
	shine.add_theme_stylebox_override("panel", gloss)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.anchor_right = 1.0
	shine.offset_left = 22.0
	shine.offset_right = -22.0
	shine.offset_top = 12.0
	shine.offset_bottom = 40.0
	shine.show_behind_parent = false
	play_btn.add_child(shine)
	play_btn.move_child(shine, 0)
	if TSProfile.last_level <= 5:
		var glow := Panel.new()
		var gs := StyleBoxFlat.new()
		gs.draw_center = false
		gs.border_color = Color(TSUI.GOLD, 0.9)
		gs.set_border_width_all(6)
		gs.set_corner_radius_all(34)
		gs.shadow_color = Color(TSUI.GOLD, 0.65)
		gs.shadow_size = 14
		glow.add_theme_stylebox_override("panel", gs)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		glow.offset_left = -8.0
		glow.offset_right = 8.0
		glow.offset_top = -8.0
		glow.offset_bottom = 8.0
		play_btn.add_child(glow)
		play_btn.move_child(glow, 0)
	var level := TSProfile.last_level
	var resuming := TSSession.has_saved_game and not bool(TSSession.state.get("daily", false))
	if resuming:
		play_btn.text = "CONTINUE"
		level = int(TSSession.state.get("level", level))   # the parked ball's level
	level_label.text = "Level %d" % level
	# A challenge waiting (or parked) before the next level: "Challenge" above
	# a purple PLAY. An Extreme level says so too: deep red, EXTREME.
	var challenge := bool(TSSession.state.get("challenge", false)) if resuming else TSProfile.challenge_due() >= 0
	# A boss fight waiting (or parked) -- the game starts a challenge first if
	# both are due -- and level 11, the Keeper's lesson: "Boss Fight" (or
	# "Boss Level") over a deep red FIGHT!, said once.
	var boss := bool(TSSession.state.get("boss_fight", false)) if resuming else (not challenge and TSProfile.boss_due() >= 0)
	if boss or (not challenge and TSLevels.is_boss(level)):
		level_label.text = "Boss Fight" if boss else "Boss Level"
		TSUI.restyle(play_btn, BOSS_RED, 10)
		if not resuming:
			play_btn.text = "FIGHT!"
		_keeper_badge()
	elif challenge:
		level_label.text = "Challenge"
		TSUI.restyle(play_btn, CHALLENGE_PURPLE, 10)
	elif _show_next():
		level_label.text = "Bonus Game"
		TSUI.restyle(play_btn, TSBonusGame.play_color(), 10)
		play_btn.text = TSBonusGame.play_word()
		_show_badge()
	elif TSLevels.difficulty_for_level(level) >= TSLevels.DIFF_EXTREME:
		TSUI.restyle(play_btn, EXTREME_RED, 10)
		_play_tag("EXTREME")
	TSUI.breathe(play_btn)
	_dress_for_season(play_btn, false)
	content.add_child(TSUI.spacer(8))


## The season's bonus game waiting on PLAY: nothing parked, no challenge or boss fight
## ahead of it (they come first).
func _show_next() -> bool:
	return not TSSession.has_saved_game and TSProfile.challenge_due() < 0 and TSProfile.boss_due() < 0 and TSBonusGame.due_on_play() >= 0


## A win card closed past the interstitial gate, or an app killed mid-ad, owes
## an ad before the next level; No Ads owners never owe one.
func _on_play_pressed() -> void:
	if _show_next():   # the bonus game first; an ad owed waits for the next level
		SceneFlow.go(TSBonusGame.scene())
		return
	if TSProfile.interstitial_owed and not TSProfile.no_ads and not Ads.is_busy():
		play_btn.disabled = true
		TSUI.reveal(_ad_wait["root"], _ad_wait["panel"])
		Ads.interstitial_closed.connect(func():
			TSProfile.interstitial_owed = false
			TSProfile.save()
			if is_inside_tree():
				SceneFlow.go(SceneFlow.GAME), CONNECT_ONE_SHOT)
		Ads.show_interstitial("Home")
		return
	if TSProfile.interstitial_owed:
		if TSProfile.no_ads:
			TSProfile.interstitial_owed = false   # bought No Ads meanwhile
			TSProfile.save()
			TSAnalytics.event("ad_inter_owed_dropped", {"why": "no_ads"})
		else:
			# Ads is busy with something else: the ad stays owed for the next
			# PLAY rather than being wiped.
			TSAnalytics.event("ad_inter_owed_deferred", {"why": "busy"})
	SceneFlow.go(SceneFlow.GAME)


# -- chests ------------------------------------------------------------------------

func _on_chest_slot_pressed(i: int) -> void:
	var btn: Button = _chest_slots[i]["btn"]
	if not TSChests.slot_open(i) and TSChests.is_empty(i):
		TSUI.note(self, btn, "Battle Pass: a 4th slot + 2 unlocks at once")
		return
	if TSChests.is_empty(i):
		var n := TSChests.wins_to_next()
		TSUI.note(self, btn, "Win %d more level%s for a chest" % [n, "" if n == 1 else "s"])
		return
	if TSChests.is_ready(i):
		_open_chest(i)
		return
	if TSChests.is_unlocking(i):
		_open_skip(i)
		return
	if TSChests.start_unlock(i):
		TSUI.note(self, btn, "Unlocking -- %s" % TSChests.format_unlock_time(TSChests.rarity_of(i)))
		_refresh_chest_tray()
		tutorial.gate_passed()   # the walkthrough's "Tap it to start unlocking"
	else:
		var limit := TSChests.max_concurrent_unlocks()
		TSUI.note(self, btn, "One chest at a time" if limit == 1 else "Only %d chests at a time" % limit)


func _open_skip(i: int) -> void:
	_skip_slot = i
	(_skip["title"] as Label).text = "%s Chest" % TSChests.DISPLAY_NAMES[TSChests.rarity_of(i)]
	_refresh_skip()
	TSUI.reveal(_skip["root"], _skip["panel"])


func _refresh_skip() -> void:
	if not TSChests.is_unlocking(_skip_slot):
		TSUI.conceal(_skip["root"])
		return
	var cost := TSChests.skip_cost(_skip_slot)
	(_skip["body"] as Label).text = "Opens in %s. Open it now?" % TSChests.format_countdown(TSChests.seconds_left(_skip_slot))
	var b: Button = _skip["confirm"]
	b.text = "Open for %s coins" % TSProfile.fmt_coins(cost)
	b.disabled = TSProfile.coin_count < cost
	if not Ads.is_busy():   # an ad is up: leave its button saying so
		_fill_ad_button(_skip["ad"], "chest")
	var have := TSProfile.time_skips
	var need := TSChests.time_skips_to_finish(_skip_slot)
	(_skip["skips"] as Control).visible = have > 0
	TSUI.set_icon_text(_skip["skip_one"], "Skip 1 min")
	TSUI.set_icon_text(_skip["skip_all"], ("Use %d to finish" % need) if have >= need else ("Use all %d" % have))
	(_skip["skip_all"] as Button).disabled = need <= 1


## Time skips on the open chest: n minutes off. If that finishes it, its card
## closes and it is ready to open.
func _use_chest_skips(n: int) -> void:
	if TSChests.use_time_skips(_skip_slot, n) <= 0:
		return
	TSSfx.play("coin")
	TSFX.sparkle_burst(self, _skip["skip_all"] if n > 1 else _skip["skip_one"])
	_refresh_chest_tray()
	_refresh_skip()

## A chest's or a build's rewarded ad: half an hour off, so many a day.
func _fill_ad_button(b: Button, kind: String) -> void:
	var left := TSProfile.ad_rewards_left(kind)
	b.visible = left > 0
	b.disabled = false
	b.text = TSAdReward.text("-30 min  (%d left today)" % left)


func _on_chest_ad() -> void:
	var i := _skip_slot
	if TSProfile.ad_rewards_left("chest") <= 0 or not TSChests.is_unlocking(i):
		return
	TSAdReward.watch(self, _skip["ad"], func():
		if TSChests.ad_skip(i):
			TSProfile.use_ad_reward("chest"),
	func():
		TSSfx.play("coin")
		TSFX.sparkle_burst(self, _skip["ad"])
		_refresh_chest_tray()
		_refresh_skip(), "chest_speedup")


func _on_skip_confirmed() -> void:
	var before := TSProfile.coin_count
	if not TSChests.skip_unlock(_skip_slot):
		return
	TSUI.conceal(_skip["root"])
	coin_pill.spend(before, TSProfile.coin_count)
	_refresh_chest_tray()


func _open_chest(i: int) -> void:
	var before := TSProfile.coin_count
	var reward := TSChests.open(i)
	if reward.is_empty():
		return
	_refresh_chest_tray()
	_chest_coins_before = before
	coin_pill.label.text = TSProfile.fmt_coins(before)
	(_chest["title"] as Label).text = "%s Chest" % TSChests.DISPLAY_NAMES[reward["rarity"]]
	(_chest["mats"] as Label).text = "+%d" % int(reward.get("materials", 0))
	var got_skips := int(reward.get("skips", 0))
	(_chest["skips"] as Label).text = "+%d" % got_skips
	(_chest["skips"] as Control).visible = got_skips > 0
	(_chest["skip_icon"] as Control).visible = got_skips > 0
	(_chest["mats_row"] as Control).modulate.a = 0.0
	_refresh_materials()
	TSUI.reveal(_chest["root"], _chest["panel"])
	_play_chest_open(str(reward["rarity"]), int(reward["coins"]))


## The chest wobbles harder and harder, bursts open in a flash with a spray of
## coins, the amount counts up, and Collect appears. A tap skips to the end.
func _play_chest_open(rarity: String, coins: int) -> void:
	_chest_opening = true
	_chest_rarity = rarity
	_chest_coins = coins
	_chest_tweens.clear()
	var face: TSIcon = _chest["art"]
	var amount: Label = _chest["amount"]
	var done: Button = _chest["done"]
	face.set_icon("chest", 0, rarity)
	face.rotation = 0.0
	face.pivot_offset = face.size / 2.0
	amount.text = "+0 coins"
	amount.modulate.a = 0.0
	done.modulate.a = 0.0
	done.disabled = true
	var wob := face.create_tween()
	_chest_tweens.append(wob)
	wob.tween_interval(0.2)
	for k in 8:
		var amp := lerpf(0.05, 0.17, float(k) / 7.0)
		wob.tween_property(face, "rotation", amp * (1.0 if k % 2 == 0 else -1.0), 0.1).set_trans(Tween.TRANS_SINE)
	wob.tween_property(face, "rotation", 0.0, 0.05)
	await wob.finished
	if not _chest_opening:
		return
	TSSfx.play("upgrade")
	TSHaptics.medium()
	face.set_icon("chest", 0, "open")
	face.scale = Vector2(0.72, 0.72)
	var pop := face.create_tween()
	_chest_tweens.append(pop)
	pop.tween_property(face, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	TSFX.sparkle_burst(self, face)
	amount.modulate.a = 1.0
	var count := amount.create_tween()
	_chest_tweens.append(count)
	count.tween_method(func(v: float): amount.text = "+%s coins" % TSProfile.fmt_coins(int(round(v))), 0.0, float(coins), 0.6)
	count.tween_callback(_finish_chest_open)


func _finish_chest_open() -> void:
	if not _chest_opening:
		return
	_chest_opening = false
	for t in _chest_tweens:
		if t.is_valid():
			t.kill()
	_chest_tweens.clear()
	var face: TSIcon = _chest["art"]
	face.set_icon("chest", 0, "open")
	face.rotation = 0.0
	face.scale = Vector2.ONE
	(_chest["amount"] as Label).modulate.a = 1.0
	(_chest["amount"] as Label).text = "+%s coins" % TSProfile.fmt_coins(_chest_coins)
	(_chest["mats_row"] as Control).modulate.a = 1.0
	var done: Button = _chest["done"]
	done.disabled = false
	done.create_tween().tween_property(done, "modulate:a", 1.0, 0.2)


func _close_chest() -> void:
	_finish_chest_open()
	var from := (_chest["art"] as Control).get_global_rect()
	TSUI.conceal(_chest["root"])
	if _chest_coins_before >= 0:
		coin_pill.receive(from, _chest_coins_before, TSProfile.coin_count)
		_chest_coins_before = -1


# -- sales ----------------------------------------------------------------------------

func _setup_sale(walkthrough: bool) -> void:
	Billing.purchase_result.connect(_on_purchase_result)
	TSSales.roll()
	_refresh_sale_icon()
	if not TSSales.current().is_empty() and not TSSales.popup_shown and not walkthrough:
		_open_sale.call_deferred()


## The store's products arrived after Home opened: a sale that waited for them
## starts, its tile showing now and its pop-up on the next visit.
func _on_store_answered() -> void:
	if TSSales.roll():
		_refresh_sale_icon()


## Asks for a rating on the way back from a win, a few levels apart, with
## Google Play's own star sheet (the EggReview plugin) over Home -- no card or
## "do you like it?" before it, as Play's guidelines ask. Play decides whether
## it shows and never says if they rated, so it's simply counted as asked.
func _play_review() -> void:
	await _settled()
	if not is_inside_tree():
		return
	TSProfile.note_review_asked()
	Engine.get_singleton("EggReview").requestReview()



## The EggAnalytics iOS plugin, if this build's has the App Store rating sheet.
static func _ios_review_plugin() -> Object:
	if not Engine.has_singleton("EggAnalytics"):
		return null
	var p: Object = Engine.get_singleton("EggAnalytics")
	return p if p.has_method("requestReview") else null


## The same on iPhone and iPad: Apple's own rating sheet (SKStoreReviewController)
## after a win, at the same levels as Play's. Apple shows it at most three
## times a year and never says if they rated, so it's counted as asked.
func _app_store_review() -> void:
	await _settled()
	if not is_inside_tree():
		return
	TSProfile.note_review_asked()
	_ios_review_plugin().requestReview()

## Without the plugin: a button to the Play listing's review page, a later, or
## never. Counted as asked as it goes up, so Back is a later.
func _open_review() -> void:
	await _settled()
	if not is_inside_tree():
		return
	TSProfile.note_review_asked()
	var box: VBoxContainer = _review["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title("Enjoying Egg Escape?", 38))
	var art := TSIcon.make("milky", 150, 0, "rescued")
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	box.add_child(TSUI.wrap(TSUI.label("A quick rating on Google Play helps other puzzle fans find us. Thank you for playing!", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var rate := TSUI.button("Rate Egg Escape", TSUI.GREEN, 30, Vector2(0, 84))
	rate.pressed.connect(func():
		TSProfile.review_done = true
		TSProfile.save()
		TSUI.conceal(_review["root"])
		OS.shell_open(STORE_URL))
	box.add_child(rate)
	var row := TSUI.hbox(12)
	var later := TSUI.expand(TSUI.button("Maybe later", TSUI.GREY, 22, Vector2(0, 64))) as Button
	later.pressed.connect(func(): TSUI.conceal(_review["root"]))
	row.add_child(later)
	var never := TSUI.expand(TSUI.button("No thanks", TSUI.GREY, 22, Vector2(0, 64))) as Button
	never.pressed.connect(func():
		TSProfile.review_done = true
		TSProfile.save()
		TSUI.conceal(_review["root"]))
	row.add_child(never)
	box.add_child(row)
	TSUI.juice(box)
	TSUI.reveal(_review["root"], _review["panel"])


## After the Level 5 win: would they like a heads-up when a gift or chest is
## ready? Yes brings up Android 13's own prompt; on older phones, which need
## none, the reminders are simply on. Asked once. Early players hear about
## tomorrow's welcome-back gift; once Home's features are open, the chest /
## Daily Egg copy is used.
func _open_notify_ask() -> void:
	await _settled()
	if not is_inside_tree() or not TSNav.notify_ask_due():
		return
	TSProfile.notify_asked = true
	TSProfile.save()
	if Notify.has_permission():
		return
	var box: VBoxContainer = _review["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title(tr("NOTIFY_TITLE"), 38))
	var art := TSIcon.make("chest" if TSNav.features_unlocked() else "mail", 140, 0, "rare" if TSNav.features_unlocked() else "")
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	box.add_child(TSUI.wrap(TSUI.label(_notify_ask_body(), 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var yes_tr := tr("NOTIFY_YES")
	var yes := TSUI.button("Yes, remind me" if yes_tr == "" or yes_tr == "NOTIFY_YES" else yes_tr, TSUI.GREEN, 30, Vector2(0, 84))
	yes.pressed.connect(func():
		TSProfile.set_toggle("notifications_enabled", true)
		TSUI.conceal(_review["root"])
		Notify.request_permission())
	box.add_child(yes)
	var no := TSUI.button(tr("NOTIFY_NO"), TSUI.GREY, 22, Vector2(0, 64))
	no.pressed.connect(func(): TSUI.conceal(_review["root"]))
	box.add_child(no)
	TSUI.juice(box)
	TSUI.reveal(_review["root"], _review["panel"])


func _notify_ask_body() -> String:
	if not TSNav.features_unlocked():
		var early_tr := tr("NOTIFY_BODY_EARLY")
		if early_tr != "" and early_tr != "NOTIFY_BODY_EARLY":
			return early_tr
		return "We can remind you tomorrow when your welcome-back gift is ready."
	var when_en := "an expedition is back" if TSProfile.expeditions_open() else "a build is done"
	var body := "We can let you know when a chest is ready, %s or a new Daily Egg hatches." % when_en
	var when_key := "NOTIFY_WHEN_EXPEDITION" if TSProfile.expeditions_open() else "NOTIFY_WHEN_BUILD"
	var when_tr := tr(when_key)
	var body_tr := tr("NOTIFY_BODY")
	if body_tr != "" and body_tr != "NOTIFY_BODY" and body_tr.find("%s") >= 0 and when_tr != "" and when_tr != when_key:
		body = body_tr % when_tr
	return body


## The question asked in the UK, the EEA and Switzerland before any analytics
## is sent (TSPrivacyRegion). Two buttons of equal weight, because a consent
## that is easier to give than to refuse is not freely given. Either answer is
## saved and can be changed in Settings -> Share usage data.
func _open_analytics_consent() -> void:
	await _settled()
	if not is_inside_tree() or not TSPrivacyRegion.needs_prompt() or TSProfile.before_first_win():
		return
	var box: VBoxContainer = _review["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title(tr("CONSENT_TITLE"), 36))
	box.add_child(TSUI.wrap(TSUI.label(tr("CONSENT_BODY"), 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var row := TSUI.hbox(12)
	for choice in [[tr("CONSENT_NO"), false], [tr("CONSENT_YES"), true]]:
		var allowed: bool = choice[1]
		# The same look on both: neither is the nudged one.
		var b := TSUI.expand(TSUI.button(choice[0], TSUI.SKY, 26, Vector2(0, 72))) as Button
		b.pressed.connect(func():
			TSProfile.analytics_consent = "yes" if allowed else "no"
			TSProfile.analytics_enabled = allowed
			TSProfile.save()
			_apply_analytics(allowed)
			TSUI.conceal(_review["root"]))
		row.add_child(b)
	box.add_child(row)
	TSUI.juice(box)
	TSUI.reveal(_review["root"], _review["panel"])


## Starts or stops GameAnalytics (and Firebase on Android) to match a new answer.
func _apply_analytics(on: bool) -> void:
	TSAnalytics.sync_meta()
	var ga := TSAnalytics.ga()
	if ga == null:
		return
	if on:
		ga.enable_after_consent()
	else:
		ga.set_opt_out(true)


func _refresh_sale_icon() -> void:
	var running := not TSSales.current().is_empty()
	sale_btn.visible = running
	if running:
		sale_timer.text = TSSales.format_left(TSSales.seconds_left())


func _open_sale() -> void:
	var o := TSSales.current()
	if o.is_empty():
		_refresh_sale_icon()
		return
	var box: VBoxContainer = _sale["box"]
	for c in box.get_children():
		c.queue_free()
	var top := TSUI.hbox(8)
	box.add_child(top)
	top.add_child(TSUI.spacer(60))
	top.add_child(TSUI.expand(TSUI.title(str(o["name"]), 40)))
	var close := TSUI.close_button()
	close.pressed.connect(func(): TSUI.conceal(_sale["root"]))
	top.add_child(close)
	var timer := TSUI.label("Ends in %s" % TSSales.format_left(TSSales.seconds_left()), 22, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(timer)
	_sale["timer"] = timer
	var hero := TSUI.hbox(-30)
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(TSIcon.make("chest", 160, 0, "legendary"))
	hero.add_child(TSIcon.make("egg", 150, 10))
	box.add_child(hero)
	var got := TSSales.contents(o)
	var strip := TSUI.card(TSUI.SKY, 22, 12, 2)
	var row := TSUI.hbox(28)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(row)
	row.add_child(_stack("coin", TSProfile.fmt_coins(int(got.get("coins", 0)))))
	if int(got.get("bomb", 0)) > 0:
		row.add_child(_stack("bomb", "x%d" % int(got["bomb"])))
	if int(got.get("skips", 0)) > 0:
		row.add_child(_stack("skip", "x%d" % int(got["skips"])))
	box.add_child(strip)
	var buy_row := TSUI.hbox(16)
	buy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buy_row)
	var was := RichTextLabel.new()
	was.bbcode_enabled = true
	was.fit_content = true
	was.autowrap_mode = TextServer.AUTOWRAP_OFF
	was.custom_minimum_size = Vector2(90, 0)
	was.add_theme_font_override("normal_font", TSToon.hand_font())
	was.add_theme_font_size_override("normal_font_size", 24)
	was.add_theme_color_override("default_color", TSUI.MUTED)
	was.text = "[s]%s[/s]" % o["orig_price"]
	was.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_row.add_child(was)
	var live := Billing.price_of(str(o["product_id"]))
	var buy := TSUI.button(live if live != "" else str(o["price"]), TSUI.GREEN, 32, Vector2(240, 80))
	buy.pressed.connect(func():
		_sale_coins_before = TSProfile.coin_count
		Billing.purchase(str(o["product_id"])))
	buy_row.add_child(buy)
	TSUI.juice(box)
	TSSales.mark_popup_shown()
	TSUI.reveal(_sale["root"], _sale["panel"])


func _stack(icon: String, caption: String) -> Control:
	var v := TSUI.vbox(2)
	var ic := TSIcon.make(icon, 64)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	v.add_child(TSUI.label(caption, 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _on_purchase_result(product_id: String, success: bool) -> void:
	if not is_inside_tree() or not success or not product_id.begins_with("egg_popup_"):
		return
	var from := (_sale["panel"] as Control).get_global_rect()
	TSUI.conceal(_sale["root"])
	_refresh_sale_icon()
	coin_pill.receive(from, _sale_coins_before, TSProfile.coin_count)


# -- inbox ---------------------------------------------------------------------------

## The inbox under Settings: its count shows only while messages wait.
func _refresh_inbox() -> void:
	var waiting := TSInbox.active().size()
	inbox_badge.visible = waiting > 0
	inbox_badge.get_meta("label").text = str(waiting)


func _open_inbox() -> void:
	_fill_inbox()
	TSUI.reveal(_inbox["root"], _inbox["panel"])


## The first few messages waiting; the rest come up as these are collected.
func _fill_inbox() -> void:
	var box: VBoxContainer = _inbox["box"]
	for c in box.get_children():
		c.queue_free()
	var top := TSUI.hbox(8)
	box.add_child(top)
	top.add_child(TSUI.spacer(60))
	top.add_child(TSUI.expand(TSUI.title("Inbox", 40)))
	var close := TSUI.close_button()
	close.pressed.connect(func(): TSUI.conceal(_inbox["root"]))
	top.add_child(close)
	var waiting := TSInbox.active()
	for m: Dictionary in waiting.slice(0, INBOX_SHOWN):
		box.add_child(_inbox_card(m))
	if waiting.is_empty():
		box.add_child(TSUI.halo(TSIcon.make("mail", 90), 140.0, TSUI.SKY, false))
		box.add_child(TSUI.wrap(TSUI.label("No messages right now. News and gifts from us show up here!", 24, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	box.add_child(_invite_card())
	TSUI.juice(box)


func _inbox_card(m: Dictionary) -> Control:
	if str(m.get("id", "")) == "welcome-back-note":
		return TSMysteryEgg.inbox_card(func(): TSUI.conceal(_inbox["root"]))
	var card := TSUI.card(TSUI.PAPER, 22, 14, 2)
	var v := TSUI.vbox(8)
	card.add_child(v)
	v.add_child(TSUI.wrap(TSUI.label(str(m["title"]), 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	if str(m["body"]) != "":
		v.add_child(TSUI.wrap(TSUI.label(str(m["body"]), 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var rewards: Dictionary = m["rewards"]
	if not rewards.is_empty():
		var row := TSUI.hbox(24)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for key: String in rewards:
			row.add_child(_stack(TSInbox.REWARDS[key], TSProfile.fmt_coins(int(rewards[key])) if key == "coins" or key == "materials" else "x%d" % int(rewards[key])))
		v.add_child(row)
	var b := TSUI.button("OK" if rewards.is_empty() else "Collect", TSUI.SKY if rewards.is_empty() else TSUI.GREEN, 28)
	b.pressed.connect(func():
		b.disabled = true
		var from := b.get_global_rect()
		var before := TSProfile.coin_count
		TSInbox.claim(m)
		_refresh_materials()
		_refresh_inbox()
		if TSProfile.coin_count != before:
			coin_pill.receive(from, before, TSProfile.coin_count)
		if TSInbox.active().is_empty():
			TSUI.conceal(_inbox["root"])
		else:
			_fill_inbox())
	v.add_child(b)
	return card


# -- invite a friend (in the Inbox) ------------------------------------------------

const INVITE_PLAY_URL := "https://play.google.com/store/apps/details?id=com.jvea.eggescape"
const INVITE_IOS_URL := "https://apps.apple.com/app/id6819941762"
var _invite_note := ""   # the line under the code box after entering one ("That code wasn't found")


## The Inbox's standing card: friends counted so far, and the way in.
func _invite_card() -> Control:
	var card := TSUI.card(TSUI.BUTTER.lerp(Color.WHITE, 0.55), 22, 14, 2)
	var row := TSUI.hbox(12)
	card.add_child(row)
	var ic := TSIcon.make("clubs", 74)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	_bob(ic, 0.0)
	var v := TSUI.vbox(2)
	TSUI.expand(v)
	row.add_child(v)
	v.add_child(TSUI.label("Invite Friends", 28, TSUI.INK))
	var done := mini(TSProfile.invite_friends_done(), TSProfile.INVITE_TIERS.size())
	var sub := "%d of %d rewards" % [done, TSProfile.INVITE_TIERS.size()] if done > 0 else "Rewards when friends reach level %d" % TSProfile.INVITE_FRIEND_LEVEL
	if TSProfile.can_enter_invite_code():
		sub = "Got a friend's code? Enter it here!"
	v.add_child(TSUI.wrap(TSUI.label(sub, 20, TSUI.MUTED)))
	var b := TSUI.button("Open", TSUI.SKY, 26, Vector2(130, 64))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_open_invite)
	row.add_child(b)
	return card


func _open_invite() -> void:
	_invite_note = ""
	TSUI.conceal(_inbox["root"])
	_fill_invite()
	TSUI.reveal(_invite["root"], _invite["panel"])
	var here: WeakRef = weakref(self)
	Online.ensure_invite_code(func(_code: String) -> void:
		var home: Variant = here.get_ref()
		if not Online.still_open(home):
			return
		if home._invite["root"].visible:
			home._fill_invite()
		Online.fetch_invited_friends(func(ok: bool) -> void:
			var still: Variant = here.get_ref()
			if not ok or not Online.still_open(still):
				return
			still._refresh_inbox()
			if still._invite["root"].visible:
				still._fill_invite()))


func _close_invite() -> void:
	TSUI.conceal(_invite["root"])
	if not TSInbox.active().is_empty():
		_open_inbox()   # back to the Inbox, where a reward may now wait


## The invite card: this player's code and a way to send it, the five reward
## tiers on a track, the friends so far, and -- before level 10 -- a box for a
## friend's code.
func _fill_invite() -> void:
	var box: VBoxContainer = _invite["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_theme_constant_override("separation", 12)
	var top := TSUI.hbox(8)
	box.add_child(top)
	var crew := TSIcon.make("clubs", 60)
	crew.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(crew)
	_bob(crew, 0.0)
	top.add_child(TSUI.expand(TSUI.title("Invite Friends", 40)))
	var close := TSUI.close_button()
	close.pressed.connect(_close_invite)
	top.add_child(close)
	box.add_child(TSUI.wrap(TSUI.label("Share your code. Each friend who enters it and reaches level %d brings you a reward!" % TSProfile.INVITE_FRIEND_LEVEL,
		22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))

	# the code, as a ticket: a tile a letter, and Copy
	var plate := PanelContainer.new()
	var plate_sb := TSUI.sb(TSUI.PINK.lerp(Color.WHITE, 0.72), 24, 3, 4, 16)
	plate.add_theme_stylebox_override("panel", plate_sb)
	box.add_child(plate)
	var pv := TSUI.vbox(10)
	plate.add_child(pv)
	pv.add_child(TSUI.label("Your friend code", 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var code := TSProfile.invite_code
	if code != "":
		var tiles := TSUI.hbox(6)
		tiles.alignment = BoxContainer.ALIGNMENT_CENTER
		pv.add_child(tiles)
		for k in code.length():
			if k == 3:
				tiles.add_child(TSUI.spacer(12))
			var tile := PanelContainer.new()
			tile.add_theme_stylebox_override("panel", TSUI.sb(Color.WHITE, 14, 3, 4, 4))
			tile.custom_minimum_size = Vector2(62, 74)
			var ch := TSUI.title(code[k], 46)
			ch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tile.add_child(ch)
			tiles.add_child(tile)
		var copy := TSUI.button("Copy Invite", TSUI.GREEN, 28)
		copy.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(_invite_message(code))
			TSAnalytics.event("invite_copy")
			TSSfx.play("ding")
			copy.text = "Copied! Paste it to a friend"
			var back := copy.create_tween()   # the button's own: gone with it
			back.tween_interval(2.0)
			back.tween_property(copy, "text", "Copy Invite", 0.0))
		pv.add_child(copy)
	else:
		pv.add_child(TSUI.wrap(TSUI.label("Getting your code..." if Online.enabled() else "Go online to get your code.", 26, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))

	# the five tiers, on a track that fills with friends at level 10
	var done := TSProfile.invite_friends_done()
	var count := TSUI.pill("Friends at level %d:  %d / %d" % [TSProfile.INVITE_FRIEND_LEVEL, mini(done, TSProfile.INVITE_TIERS.size()), TSProfile.INVITE_TIERS.size()], TSUI.BUTTER, 22)
	count.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(count)
	var tiers := TSUI.hbox(8)
	tiers.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(tiers)
	for i in TSProfile.INVITE_TIERS.size():
		tiers.add_child(_invite_tier(i, done))
	box.add_child(_invite_track(tiers, done))

	# the friends so far
	var friends: Array = TSProfile.invite_friends
	var list_card := TSUI.card(TSUI.PAPER, 20, 12, 2)
	if not friends.is_empty() or not TSProfile.can_enter_invite_code():   # a newer player with nobody yet: room for the code box instead
		box.add_child(list_card)
	else:
		list_card.queue_free()
	var list := TSUI.vbox(8)
	list_card.add_child(list)
	if friends.is_empty():
		list.add_child(TSUI.wrap(TSUI.label("No friends yet. Your friends show up here once they enter your code.", 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	for f: Dictionary in friends.slice(0, 3):
		list.add_child(_invite_friend_row(f))
	if friends.size() > 3:
		list.add_child(TSUI.label("and %d more" % (friends.size() - 3), 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	# a friend's code, for a newer player
	if TSProfile.can_enter_invite_code():
		var enter_card := TSUI.card(TSUI.SKY.lerp(Color.WHITE, 0.6), 20, 12, 2)
		box.add_child(enter_card)
		var ev := TSUI.vbox(8)
		enter_card.add_child(ev)
		var head := TSUI.hbox(8)
		head.alignment = BoxContainer.ALIGNMENT_CENTER
		head.add_child(TSIcon.make("gift", 40))
		head.add_child(TSUI.label("Got a friend's code?", 24, TSUI.INK))
		ev.add_child(head)
		var row := TSUI.hbox(10)
		ev.add_child(row)
		var entry := LineEdit.new()
		entry.placeholder_text = "ABC 234"
		entry.max_length = 8
		entry.custom_minimum_size = Vector2(0, 68)
		entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
		entry.add_theme_font_override("font", TSToon.hand_font())
		entry.add_theme_font_size_override("font_size", 28)
		entry.add_theme_color_override("font_color", TSUI.INK)
		entry.add_theme_color_override("font_placeholder_color", TSUI.MUTED)
		entry.add_theme_stylebox_override("normal", TSUI.sb(Color.WHITE, 20, 3, 0, 16))
		entry.add_theme_stylebox_override("focus", TSUI.sb(Color.WHITE, 20, 3, 0, 16))
		TSUI.expand(entry)
		row.add_child(entry)
		var enter := TSUI.button("Enter", TSUI.SKY, 26, Vector2(130, 68))
		row.add_child(enter)
		ev.add_child(TSUI.wrap(TSUI.label(_invite_note if _invite_note != "" else "Enter it for a gift: %s coins and a bomb!" % TSProfile.fmt_coins(int(TSProfile.INVITE_WELCOME["coins"])), 20,
			TSUI.CORAL.darkened(0.25) if _invite_note != "" else TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
		var go := func() -> void:
			var typed := Online.clean_invite_code(entry.text)
			if typed == "":
				_invite_note = "A friend code is 6 letters and numbers."
				_fill_invite()
				return
			enter.disabled = true
			var here: WeakRef = weakref(self)
			Online.redeem_invite(typed, func(result: String) -> void:
				var home: Variant = here.get_ref()
				if not Online.still_open(home):
					return
				home._invite_note = {"ok": "", "own": "That's your own code!", "unknown": "That code wasn't found. Check it and try again.",
					"used": "You've already entered a friend's code.", "new_only": "Friend codes are for new players, in their first week.",
					"device": "A friend's code was already entered on this phone.", "unavailable": "Couldn't connect. Try again when you're online."}.get(result, "")
				if result == "ok":
					TSAnalytics.event("invite_redeem")
					home._refresh_inbox()
					TSUI.conceal(home._invite["root"])
					home._open_inbox()   # the welcome gift waits there
				else:
					home._fill_invite())
		enter.pressed.connect(go)
		entry.text_submitted.connect(func(_t: String) -> void: go.call())
	TSUI.juice(box)


## A gentle bob, for the art on the invite card.
func _bob(c: Control, phase: float) -> void:
	var tw := c.create_tween().set_loops()
	tw.tween_interval(phase)
	tw.tween_property(c, "rotation", 0.08, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "rotation", -0.08, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)


## One reward tier: its prize, gold for the last; green once earned (it waits
## in the Inbox), a check once collected, dimmed while still to come.
func _invite_tier(i: int, done: int) -> Control:
	var tier: Dictionary = TSProfile.INVITE_TIERS[i]
	var need := int(tier["friends"])
	var earned := done >= need
	var collected := TSProfile.inbox_done.has("invite-tier-%d" % (i + 1))
	var last := i == TSProfile.INVITE_TIERS.size() - 1
	var bg := TSUI.GREEN.lerp(Color.WHITE, 0.45) if earned else (TSUI.GOLD.lerp(Color.WHITE, 0.45) if last else Color.WHITE)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", TSUI.sb(bg, 18, 3, 3, 6))
	card.custom_minimum_size = Vector2(100, 112)
	var v := TSUI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	var rewards: Dictionary = tier["rewards"]
	var key: String = rewards.keys()[0]
	var ic := TSIcon.make("gift" if last else TSInbox.REWARDS[key], 60 if last else 52)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	if last and not earned:
		_bob(ic, 0.3)
	var amount := TSProfile.fmt_coins(int(rewards[key])) if key == "coins" or key == "materials" else "x%d" % int(rewards[key])
	v.add_child(TSUI.label(amount + ("+" if rewards.size() > 1 else ""), 18, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if collected:
		var mark := TSIcon.make("check", 28)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(mark)
	elif earned:
		v.add_child(TSUI.label("In Inbox!", 16, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	if not earned:
		card.modulate = Color(1, 1, 1, 0.8)
	return card


## The track under the tiers: a node a tier, numbered with the friends it
## needs, filled as far as the friends at level 10 reach.
func _invite_track(tiers: HBoxContainer, done: int) -> Control:
	var track := Control.new()
	track.custom_minimum_size = Vector2(0, 40)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.draw.connect(func() -> void:
		var xs: Array = []
		for c in tiers.get_children():
			var cc := c as Control
			xs.append(cc.global_position.x + cc.size.x * 0.5 - track.global_position.x)
		if xs.size() < 2:
			return
		var y := track.size.y * 0.5
		var a: float = xs[0]
		var b: float = xs[xs.size() - 1]
		track.draw_line(Vector2(a, y), Vector2(b, y), TSUI.INK, 12.0, true)
		track.draw_line(Vector2(a, y), Vector2(b, y), Color.WHITE, 6.0, true)
		var n := mini(done, xs.size())
		if n > 0:
			var reach: float = xs[n - 1] if n == xs.size() else lerpf(xs[n - 1], xs[n], 0.5)
			track.draw_line(Vector2(a, y), Vector2(reach, y), TSUI.GREEN.darkened(0.1), 6.0, true)
		var font := TSToon.hand_font()
		for k in xs.size():
			var on := k < done
			var at := Vector2(xs[k], y)
			track.draw_circle(at, 16.0, TSUI.INK)
			track.draw_circle(at, 13.0, TSUI.GREEN if on else Color.WHITE)
			var t := str(int(TSProfile.INVITE_TIERS[k]["friends"]))
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			track.draw_string(font, at + Vector2(-w * 0.5, 7.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TSUI.INK))
	tiers.sort_children.connect(track.queue_redraw)
	track.resized.connect(track.queue_redraw)
	return track


## A friend on the invite card: their critter and name, and a bar to level 10
## (a check once they count).
func _invite_friend_row(f: Dictionary) -> Control:
	var r := TSUI.hbox(10)
	var who := TSIcon.make("critter", 48, int(f.get("avatar", 0)))
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(who)
	r.add_child(TSUI.expand(TSLang.raw(TSUI.label(str(f.get("name", "?")), 22, TSUI.INK))))
	var lv := mini(int(f.get("level", 1)), TSProfile.INVITE_FRIEND_LEVEL)
	if lv >= TSProfile.INVITE_FRIEND_LEVEL:
		r.add_child(TSUI.label("Counted!", 20, TSUI.GREEN.darkened(0.45)))
		var ok := TSIcon.make("check", 36)
		ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ok)
		return r
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(170, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var frac := float(lv) / float(TSProfile.INVITE_FRIEND_LEVEL)
	bar.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, bar.size)
		bar.draw_style_box(TSUI.sb(Color.WHITE, 15, 3, 0, 0), rect)
		if frac > 0.0:
			bar.draw_style_box(TSUI.sb(TSUI.SKY, 12, 0, 0, 0), Rect2(Vector2(3, 3), Vector2(maxf((bar.size.x - 6.0) * frac, 24.0), bar.size.y - 6.0)))
		var font := TSToon.hand_font()
		var t := TSLang.t("Level %d/%d" % [lv, TSProfile.INVITE_FRIEND_LEVEL])
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		bar.draw_string(font, Vector2((bar.size.x - w) * 0.5, bar.size.y * 0.5 + 6.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TSUI.INK))
	r.add_child(bar)
	return r


## What Copy Invite puts on the clipboard: the code and the store link for
## this phone's platform.
func _invite_message(code: String) -> String:
	var link := INVITE_IOS_URL if OS.get_name() == "iOS" else INVITE_PLAY_URL
	return TSLang.t("Play Egg Escape with me! Enter my friend code %s in the game's Inbox for a free gift: %s" % [code, link])


# -- leaderboard results -------------------------------------------------------------

func _tick_boards() -> void:
	var today := TSClock.date_string()
	if _board_day == today:
		return
	var first := _board_day == ""
	_board_day = today
	if first:
		return
	TSProfile.settle_boards()
	TSProfile.save()
	if not TSProfile.pending_board_prizes.is_empty() and not _results["root"].visible:
		_open_board_results()


## The card for last season's unclaimed Battle Pass rewards, already in the
## player's wallet: what came in, and one button.
func _open_pass_collected() -> void:
	var got: Dictionary = TSProfile.battle_pass_auto_claimed
	if got.is_empty():
		return
	var d := TSUI.dialog(self, 600)
	var box: VBoxContainer = d["box"]
	box.add_child(TSUI.ribbon("Battle Pass Rewards", TSUI.LILAC, 38, 480.0))
	box.add_child(TSUI.wrap(TSUI.label("Last season ended with rewards you hadn't claimed, so we collected them for you!", 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 12)
	for pair in [["coins", "coin"], ["materials", "materials"], ["skips", "skip"], ["bomb", "bomb"], ["pass_tickets", "ticket"]]:
		var n := int(got.get(pair[0], 0))
		if n > 0:
			grid.add_child(_stack(pair[1], TSProfile.fmt_coins(n) if pair[0] == "coins" or pair[0] == "materials" else "x%d" % n))
	for c in got.get("critters", []):
		grid.add_child(_got_item(TSIcon.make("critter", 64, int(c)), TSProfile.critter_name(int(c))))
	for p in got.get("parts", []):
		grid.add_child(_got_item(TSIcon.make("part", 64, int(p)), TSProfile.part_name(int(p))))
	for st in got.get("stickers", []):
		grid.add_child(_got_item(TSIcon.make("sticker", 64, 0, str(st)), TSStickers.sticker_name(str(st))))
	var center := CenterContainer.new()
	center.add_child(grid)
	box.add_child(center)
	var ok := TSUI.button("Great!", TSUI.GREEN, 30, Vector2(0, 80))
	ok.pressed.connect(func() -> void:
		TSProfile.battle_pass_auto_claimed = {}
		TSProfile.save()
		_refresh_materials()
		TSUI.conceal(d["root"])
		d["root"].queue_free.call_deferred())
	box.add_child(ok)
	TSUI.juice(box)
	TSUI.reveal(d["root"], d["panel"])
	TSSfx.play("popper")


const SEASON_TINTS := {"autumn": Color(1.0, 0.84, 0.62), "christmas": Color(0.8, 0.92, 1.0), "newyear": Color(0.86, 0.8, 1.0), "valentine": Color(1.0, 0.84, 0.9)}


## A season card's plate. The four 2026 tints stay put; a later theme uses the
## colour on its pack.
func _season_tint(theme: String) -> Color:
	if SEASON_TINTS.has(theme):
		return SEASON_TINTS[theme]
	var from_pack := TSSeasons.tint_for(theme)
	return from_pack if from_pack.a > 0.0 else TSUI.CARD


## A season completed (TSProfile.season_complete_pending): its trophy, the
## critter that joins the crew, and the lasting bonus.
func _open_season_complete() -> void:
	var done: Dictionary = TSProfile.season_complete_pending
	if done.is_empty():
		return
	var theme := str(done.get("theme", "autumn"))
	var d := TSUI.dialog(self, 600)
	var box: VBoxContainer = d["box"]
	box.add_child(TSUI.ribbon("Season Complete!", TSUI.GOLD, 38, 480.0))
	box.add_child(TSUI.wrap(TSUI.label(("You built the %s all the way up -- every site and the whole ship%s" % [TSProfile.season_title(theme), " -- and filled the fuel tank" if TSProfile.expeditions_open() else ""]) + (", and found %d of its new critters!" % TSProfile.season_critters_needed() if TSProfile.season_critters_needed() > 0 else "!"), 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var row := TSUI.hbox(30)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var plate := TSUI.card(_season_tint(theme), 24, 12, 4)
	var pv := TSUI.vbox(2)
	plate.add_child(pv)
	var cup := TSIcon.make("trophy", 110)
	cup.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pv.add_child(cup)
	pv.add_child(TSUI.label(TSProfile.season_title(theme), 20, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(plate)
	var critter := int(done.get("critter", -1))
	if critter >= 0:
		row.add_child(_got_item(TSIcon.make("critter", 120, critter), "%s joins you!" % TSProfile.critter_name(critter)))
	elif int(done.get("coins", 0)) > 0:
		row.add_child(_stack("coin", "+" + TSProfile.fmt_coins(int(done["coins"]))))
	box.add_child(row)
	box.add_child(TSUI.wrap(TSUI.label("+%d%% coins and materials, for good!" % TSProfile.SEASON_TROPHY_BONUS_PERCENT + ("" if TSProfile.season_bonus_percent() <= TSProfile.SEASON_TROPHY_BONUS_PERCENT else " (now +%d%% in all)" % TSProfile.season_bonus_percent()), 24, TSFX.COL_GAIN, HORIZONTAL_ALIGNMENT_CENTER)))
	var ok := TSUI.button("Hooray!", TSUI.GREEN, 30, Vector2(0, 80))
	ok.pressed.connect(func() -> void:
		TSProfile.season_complete_pending = {}
		TSProfile.save()
		_refresh_materials()
		TSUI.conceal(d["root"])
		d["root"].queue_free.call_deferred())
	box.add_child(ok)
	TSUI.juice(box)
	TSUI.reveal(d["root"], d["panel"])
	TSSfx.play("popper")
	TSHaptics.medium()


## The trophy hint's width, the Profile card's inside. A flow gives a wrapping
## label no width of its own: without one it stands a letter to a line.
const TROPHY_HINT_WIDTH := 500.0


## Under "Fully upgraded!" once the planet is built: the new critters its
## season's trophy still needs, if any.
func _season_critters_note() -> String:
	var need := TSProfile.season_critters_needed()
	var have := TSProfile.season_critters_owned()
	if not TSProfile.is_planet_complete() or TSProfile.has_planet_trophy() or have >= need:
		return ""
	return " Unlock %d more of this season's new critters for its trophy (%d/%d)." % [need - have, have, need]


## The profile's trophies: one plate a season completed, or how to win one.
func _fill_trophies() -> void:
	var flow: HFlowContainer = _profile.get("trophies")
	if flow == null:
		return
	for c in flow.get_children():
		c.queue_free()
	var need := TSProfile.season_critters_needed()
	if need > 0 and not TSProfile.has_planet_trophy():
		flow.add_child(TSUI.wrap(TSUI.label("This season's trophy: build every site and the whole ship%s, and unlock %d of the season's new critters (%d/%d)." % [", fill the fuel tank" if TSProfile.expeditions_open() else "", need, mini(TSProfile.season_critters_owned(), need), need], 18, TSUI.MUTED), TROPHY_HINT_WIDTH))
	if TSProfile.season_trophies.is_empty():
		flow.add_child(TSUI.wrap(TSUI.label("Build every site and the whole ship on a season's planet%s, to win its trophy, a critter, and +%d%% coins and materials for good." % [", and fill its fuel tank" if TSProfile.expeditions_open() else "", TSProfile.SEASON_TROPHY_BONUS_PERCENT], 18, TSUI.MUTED), TROPHY_HINT_WIDTH))
		return
	for t in TSProfile.season_trophies:
		var theme := str((t as Dictionary).get("theme", "autumn"))
		var tile := TSUI.card(_season_tint(theme), 16, 8, 2)
		var h := TSUI.hbox(6)
		tile.add_child(h)
		h.add_child(TSIcon.make("trophy", 40))
		h.add_child(TSUI.label(TSProfile.season_title(theme), 18))
		flow.add_child(tile)


func _got_item(art: Control, caption: String) -> Control:
	var v := TSUI.vbox(2)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(art)
	v.add_child(TSUI.label(caption, 18, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _open_board_results() -> void:
	var prizes: Array = TSProfile.pending_board_prizes
	if prizes.is_empty():
		return
	var box: VBoxContainer = _results["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title("Leaderboard Results", 38))
	box.add_child(TSUI.wrap(TSUI.label("The board has reset. Here is where you finished:", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var total := 0
	for p in prizes:
		total += int(p["coins"])
		var row := TSUI.card(TSUI.CARD, 20, 12, 2)
		var h := TSUI.hbox(12)
		row.add_child(h)
		var place := TSUI.label(str(int(p["place"])), 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
		place.custom_minimum_size = Vector2(56, 56)
		h.add_child(TSFX.medal_plate(int(p["place"]), place))
		var info := TSUI.vbox(0)
		TSUI.expand(info)
		info.add_child(TSUI.label(str(p["board"]), 24))
		info.add_child(TSUI.label("Finished #%d · %s" % [int(p["place"]), str(p["score"])], 18, TSUI.MUTED))
		h.add_child(info)
		h.add_child(TSIcon.make("coin", 34))
		h.add_child(TSUI.label("+%s" % TSProfile.fmt_coins(int(p["coins"])), 24, TSFX.COL_GAIN))
		box.add_child(row)
	var collect := TSUI.button("Collect %s coins" % TSProfile.fmt_coins(total), TSUI.GREEN, 30, Vector2(0, 84))
	collect.pressed.connect(func():
		collect.disabled = true
		var from := collect.get_global_rect()
		var before := TSProfile.coin_count
		TSProfile.claim_board_prizes()
		TSUI.conceal(_results["root"])
		coin_pill.receive(from, before, TSProfile.coin_count))
	box.add_child(collect)
	TSUI.juice(box)
	TSUI.reveal(_results["root"], _results["panel"])


# -- dialogs ------------------------------------------------------------------------

func _build_dialogs() -> void:
	_settings = TSUI.dialog(self, 560)
	_profile = TSUI.dialog(self, 560)
	_sale = TSUI.dialog(self, 600)
	_skip = TSUI.dialog(self, 520)
	_chest = TSUI.dialog(self, 520)
	_results = TSUI.dialog(self, 600)
	_ad_wait = TSUI.dialog(self, 480)
	_mine = TSUI.dialog(self, 520)
	_review = TSUI.dialog(self, 540)
	_inbox = TSUI.dialog(self, 600)
	_invite = TSUI.dialog(self, 620)

	# the mine's haul, and its rewarded ad
	var mbox: VBoxContainer = _mine["box"]
	mbox.add_child(TSUI.title("Mine", 40))
	var mine_art := TSUI.halo(TSIcon.make("materials", 110), 190)
	mbox.add_child(mine_art)
	_mine["art"] = mine_art
	var mine_body := TSUI.label("", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	mbox.add_child(mine_body)
	_mine["body"] = mine_body
	var mine_game := TSMineGame.new()
	mine_game.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mine_game.visible = false
	mine_game.started.connect(_on_mine_bonus_started)
	mine_game.broke.connect(_on_mine_bonus_broke)
	mine_game.finished.connect(_on_mine_bonus_over)
	mbox.add_child(mine_game)
	_mine["game"] = mine_game
	var mine_bonus := TSUI.label("", 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	mine_bonus.add_theme_stylebox_override("normal", TSUI.sb(TSUI.BUTTER, 99, 2, 0, 14))
	mine_bonus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mbox.add_child(mine_bonus)
	_mine["bonus"] = mine_bonus
	var mine_ad := TSUI.button("", TSUI.SKY, 26)
	TSUI.ad_icon(mine_ad)
	mine_ad.pressed.connect(_on_mine_ad)
	mbox.add_child(mine_ad)
	_mine["ad"] = mine_ad
	var mine_done := TSUI.button("Done", TSUI.GREY, 26)
	mine_done.pressed.connect(func():
		if not Ads.is_busy():
			_mine["open"] = false
			(_mine["game"] as TSMineGame).stop()
			TSUI.conceal(_mine["root"]))
	mbox.add_child(mine_done)
	_mine["done"] = mine_done

	# skip a chest timer
	var sbox: VBoxContainer = _skip["box"]
	var stitle := TSUI.title("Chest", 40)
	sbox.add_child(stitle)
	_skip["title"] = stitle
	var sbody := TSUI.wrap(TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	sbox.add_child(sbody)
	_skip["body"] = sbody
	var confirm := TSUI.button("Open", TSUI.GREEN, 28)
	confirm.pressed.connect(_on_skip_confirmed)
	sbox.add_child(confirm)
	_skip["confirm"] = confirm
	var chest_ad := TSUI.button("", TSUI.SKY, 26)
	TSUI.ad_icon(chest_ad)
	chest_ad.pressed.connect(_on_chest_ad)
	sbox.add_child(chest_ad)
	_skip["ad"] = chest_ad
	# Time skips, a minute off each: one, or as many as it takes.
	var chest_skips := TSUI.hbox(12)
	sbox.add_child(chest_skips)
	_skip["skips"] = chest_skips
	var one_skip := TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	one_skip.pressed.connect(func(): _use_chest_skips(1))
	chest_skips.add_child(one_skip)
	_skip["skip_one"] = one_skip
	var all_skips := TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	all_skips.pressed.connect(func(): _use_chest_skips(TSChests.time_skips_to_finish(_skip_slot)))
	chest_skips.add_child(all_skips)
	_skip["skip_all"] = all_skips
	var wait := TSUI.button("Wait", TSUI.GREY, 26)
	wait.pressed.connect(func(): TSUI.conceal(_skip["root"]))
	sbox.add_child(wait)

	# chest opening
	var cbox: VBoxContainer = _chest["box"]
	var ctitle := TSUI.title("Chest", 40)
	cbox.add_child(ctitle)
	_chest["title"] = ctitle
	var art := TSIcon.make("chest", 220)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cbox.add_child(art)
	_chest["art"] = art
	var amount := TSUI.outlined(TSUI.label("+0 coins", 40, TSUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 10)
	cbox.add_child(amount)
	_chest["amount"] = amount
	var mats_row := TSUI.hbox(8)
	mats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mats_row.add_child(TSIcon.make("materials", 44))
	var mats := TSUI.label("", 28)
	mats_row.add_child(mats)
	var skip_icon := TSIcon.make("skip", 44)
	mats_row.add_child(skip_icon)
	var skips := TSUI.label("", 28)
	mats_row.add_child(skips)
	_chest["skips"] = skips
	_chest["skip_icon"] = skip_icon
	cbox.add_child(mats_row)
	_chest["mats"] = mats
	_chest["mats_row"] = mats_row
	var done := TSUI.button("Collect", TSUI.GREEN, 30)
	done.pressed.connect(_close_chest)
	cbox.add_child(done)
	_chest["done"] = done
	(_chest["panel"] as Control).gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and _chest_opening:
			_finish_chest_open())

	# waiting on an interstitial
	var abox: VBoxContainer = _ad_wait["box"]
	abox.add_child(TSUI.title("Ad break", 38))
	var ad_icon := TSIcon.make("ad", 120)
	ad_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	abox.add_child(ad_icon)
	abox.add_child(TSUI.label("Your level starts in a moment...", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	_build_settings()
	_build_profile()
	_build_part_card()
	_expeditions = TSExpeditionCard.new()
	add_child(_expeditions)
	_expeditions.build(self)
	_expeditions.collected.connect(_expedition_back)
	TSUI.juice(self)


func _build_settings() -> void:
	var box: VBoxContainer = _settings["box"]
	box.add_child(TSUI.title("Settings", 44))
	var help := TSUI.card(Color(1.0, 0.95, 0.86), 20, 14, 0)
	help.visible = false
	help.add_child(TSUI.wrap(TSUI.label(TSUI.HOW_TO_PLAY, 20), 480))
	var help_btn := TSUI.expand(TSUI.button("How to Play", TSUI.SKY, 26, Vector2(0, 64))) as Button
	help_btn.pressed.connect(func(): help.visible = not help.visible)
	# The walkthroughs again: Home's start now, the rest where they first showed.
	var tips := TSUI.expand(TSUI.button("Replay Tips", TSUI.SKY, 26, Vector2(0, 64))) as Button
	tips.pressed.connect(func():
		TSProfile.replay_tips()
		TSUI.conceal(_settings["root"])
		_start_walkthrough.call_deferred())
	var help_row := TSUI.hbox(12)
	help_row.add_child(help_btn)
	help_row.add_child(tips)
	box.add_child(help_row)
	box.add_child(help)
	box.add_child(TSUI.volume_row("music", "Music", "music"))
	box.add_child(TSUI.volume_row("sound", "Sound Effects", "sfx"))
	box.add_child(_language_row())
	var rows := [["vibrate", "Haptics", "haptics_enabled"]]
	if Notify.available():
		rows.append(["clock", "Reminders", "notifications_enabled"])
	if TSTunables.get_bool("analytics_enabled"):
		rows.append(["help", "Share usage data", "analytics_enabled"])
	for row in rows:
		box.add_child(_toggle_row(row[0], row[1], row[2]))
	var restore := TSUI.expand(TSUI.button("Restore Purchases", TSUI.LILAC, 22, Vector2(0, 64))) as Button
	restore.pressed.connect(func():
		restore.disabled = true
		restore.text = "Restoring..."
		var asked: WeakRef = weakref(restore)
		Billing.restore_finished.connect(func(restored: Array):
			var b := asked.get_ref() as Button
			if b == null:
				return
			b.disabled = false
			b.text = "Restored: No Ads Pass" if Billing.NO_ADS in restored else ("No Ads Pass already active" if TSProfile.no_ads else "Nothing to restore"), CONNECT_ONE_SHOT)
		Billing.restore_purchases())
	# The privacy policy, opened in the phone's browser (Play wants it
	# reachable from inside the app as well as from the store listing).
	var privacy := TSUI.expand(TSUI.button("Privacy Policy", TSUI.CARD, 22, Vector2(0, 64))) as Button
	privacy.pressed.connect(func(): OS.shell_open(PRIVACY_URL))
	var links := TSUI.hbox(12)
	links.add_child(restore)
	links.add_child(privacy)
	box.add_child(links)
	# Where a privacy law asks for it, a way back to the ad consent choices.
	if Ads.privacy_options_required():
		var choices := TSUI.button("Ad Privacy Choices", TSUI.CARD, 22, Vector2(0, 64))
		choices.pressed.connect(Ads.show_privacy_options)
		box.add_child(choices)
	if OS.is_debug_build():
		box.add_child(_debug_card())
	var close := TSUI.button("Close", TSUI.PINK, 28)
	close.pressed.connect(func(): TSUI.conceal(_settings["root"]))
	box.add_child(close)
	var version := "Version %s" % str(ProjectSettings.get_setting("application/config/version", "0.1"))
	box.add_child(TSUI.label(version, 18, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))




## Debug builds only (Settings): Level Warp -- pick a level and Home reopens
## on it -- and Restart Progress, which (on a second tap) moves the save
## aside and starts the game over as a new player.
func _debug_card() -> Control:
	var card := TSUI.card(Color(0.9, 0.9, 0.96), 20, 14, 0)
	var v := TSUI.vbox(10)
	card.add_child(v)
	v.add_child(TSUI.label("Debug", 26, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var row := TSUI.hbox(8)
	v.add_child(row)
	row.add_child(TSUI.label("Lv", 22))
	var level := LineEdit.new()
	level.text = str(TSProfile.last_level)
	level.alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	level.custom_minimum_size = Vector2(110, 60)
	level.add_theme_font_size_override("font_size", 26)
	var step := func(by: int) -> void:
		level.text = str(maxi(int(level.text) + by, 1))
	for b in [["-10", -10], ["-1", -1]]:
		var btn := TSUI.button(b[0], TSUI.CARD, 20, Vector2(58, 60), 4)
		btn.pressed.connect(step.bind(int(b[1])))
		row.add_child(btn)
	row.add_child(level)
	for b in [["+1", 1], ["+10", 10]]:
		var btn := TSUI.button(b[0], TSUI.CARD, 20, Vector2(58, 60), 4)
		btn.pressed.connect(step.bind(int(b[1])))
		row.add_child(btn)
	var warp := TSUI.expand(TSUI.button("Warp", TSUI.GREEN, 24, Vector2(0, 60), 4)) as Button
	warp.pressed.connect(func():
		TSProfile.debug_warp(maxi(int(level.text), 1))
		SceneFlow.go(SceneFlow.HOME))
	row.add_child(warp)
	var reset := TSUI.button("Restart Progress", TSUI.CORAL, 24, Vector2(0, 64), 4)
	var armed := [false]
	reset.pressed.connect(func():
		if not armed[0]:
			armed[0] = true
			reset.text = "Tap again: erase all progress"
			return
		TSProfile.debug_reset_progress()
		reset.disabled = true
		reset.text = "Progress cleared -- restarting..."
		if OS.has_feature("pc"):
			OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_tree().create_timer(0.8).timeout.connect(func(): get_tree().quit()))
	v.add_child(reset)
	return card


## Settings' languages: a tap switches and opens Home afresh.
func _language_row() -> Control:
	var langs: Array = TSLang.NAMES.keys()
	var row := TSUI.tabs(TSLang.NAMES.values(), func(i: int) -> void:
		if langs[i] == TSLang.current:
			return
		TSProfile.language = langs[i]
		TSProfile.save()
		TSLang.apply()
		SceneFlow.go(SceneFlow.HOME), 22)
	for b: Button in row.get_meta("buttons"):
		TSLang.raw(b)
	TSUI.style_tabs(row, langs.find(TSLang.current))
	var col := TSUI.vbox(4)
	col.add_child(TSUI.label("Language", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(row)
	return col


func _toggle_row(icon: String, text: String, prop: String) -> Control:
	var row := TSUI.hbox(12)
	row.add_child(TSIcon.make(icon, 48))
	row.add_child(TSUI.expand(TSUI.label(text, 26)))
	var on: bool = TSProfile.get_toggle(prop)
	var b := TSUI.button("On" if on else "Off", TSUI.MINT if on else TSUI.GREY, 24, Vector2(120, 60), 4)
	b.pressed.connect(func():
		var now: bool = not TSProfile.get_toggle(prop)
		TSProfile.set_toggle(prop, now)
		TSProfile.save()
		TSSfx.apply_settings()
		b.text = "On" if now else "Off"
		TSUI.restyle(b, TSUI.MINT if now else TSUI.GREY, 4)
		if prop == "haptics_enabled" and now:
			TSHaptics.light()
		if prop == "notifications_enabled" and now:
			Notify.request_permission()
		if prop == "analytics_enabled":
			_apply_analytics(now))
	row.add_child(b)
	return row


func _open_settings() -> void:
	TSUI.reveal(_settings["root"], _settings["panel"])


func _build_profile() -> void:
	var box: VBoxContainer = _profile["box"]
	box.add_child(TSUI.title("Profile", 44))
	var preview := TSIcon.make("critter", 120, TSProfile.avatar())
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(preview)
	_profile["preview"] = preview
	if TSNav.collection_unlocked():
		var go := TSUI.button("Pick a critter in the Collection", TSUI.SKY, 22, Vector2(0, 60))
		go.pressed.connect(func(): SceneFlow.slide("res://scenes/collection.tscn", -1))
		box.add_child(go)
	else:
		box.add_child(TSUI.wrap(TSUI.label("Reach level %d to pick your critter in the Collection" % TSNav.COLLECTION_UNLOCK_LEVEL, 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	box.add_child(TSUI.label("STATS", 20, TSUI.MUTED))
	var stats := GridContainer.new()
	stats.columns = 4
	stats.add_theme_constant_override("h_separation", 10)
	stats.add_theme_constant_override("v_separation", 10)
	box.add_child(stats)
	_profile["stats"] = stats
	box.add_child(TSUI.label("SEASON TROPHIES", 20, TSUI.MUTED))
	var trophies := HFlowContainer.new()
	trophies.add_theme_constant_override("h_separation", 10)
	trophies.add_theme_constant_override("v_separation", 10)
	box.add_child(trophies)
	_profile["trophies"] = trophies
	box.add_child(TSUI.label("NAME", 20, TSUI.MUTED))
	_name_edit = LineEdit.new()
	_name_edit.max_length = TSProfile.NAME_MAX_LENGTH
	_name_edit.custom_minimum_size = Vector2(0, 64)
	_name_edit.add_theme_font_override("font", TSToon.hand_font())
	_name_edit.add_theme_font_size_override("font_size", 28)
	_name_edit.add_theme_color_override("font_color", TSUI.INK)
	_name_edit.add_theme_stylebox_override("normal", TSUI.sb(Color.WHITE, 18, 3, 0, 14))
	_name_edit.add_theme_stylebox_override("focus", TSUI.sb(Color.WHITE, 18, 3, 0, 14))
	box.add_child(_name_edit)
	box.add_child(TSUI.label("RING COLOUR", 20, TSUI.MUTED))
	var swatches := TSUI.hbox(10)
	swatches.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(swatches)
	_profile["swatches"] = swatches
	var save := TSUI.button("Save", TSUI.GREEN, 28)
	save.pressed.connect(_on_profile_save)
	box.add_child(save)
	var cancel := TSUI.button("Cancel", TSUI.GREY, 24, Vector2(0, 60))
	cancel.pressed.connect(func(): TSUI.conceal(_profile["root"]))
	box.add_child(cancel)


func _refresh_swatches() -> void:
	var row: HBoxContainer = _profile["swatches"]
	for c in row.get_children():
		c.queue_free()
	for i in TSProfile.AVATAR_COLORS.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(64, 64)
		var face := TSUI.sb(TSProfile.AVATAR_COLORS[i], 99, 5 if i == _avatar_choice else 2, 0, 0)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, face)
		b.pressed.connect(func():
			_avatar_choice = i
			_refresh_swatches())
		row.add_child(b)


## The Profile's stats: four across, each an icon, a number and what it is.
func _fill_stats() -> void:
	_fill_trophies()
	var grid: GridContainer = _profile["stats"]
	for c in grid.get_children():
		c.queue_free()
	var mins := int(TSProfile.lifetime_seconds / 60.0)
	@warning_ignore("integer_division")
	var time := ("%dh %dm" % [mins / 60, mins % 60]) if mins >= 60 else ("%dm" % mins)
	var rows := [
		["play", str(TSProfile.last_level), "Level"],
		["heart", TSProfile.fmt_coins(TSProfile.lifetime_of("flawless")), "Flawless"],
		["flame", str(TSProfile.win_streak_best), "Best streak"],
		["star", TSProfile.fmt_coins(TSProfile.lifetime_of("stars")), "Stars"],
		["swap", TSProfile.fmt_coins(TSProfile.lifetime_of("clear")), "Pieces popped"],
		["calendar", TSProfile.fmt_coins(TSProfile.lifetime_of("daily_puzzle")), "Daily Eggs"],
		["chest", TSProfile.fmt_coins(TSProfile.lifetime_of("chest")), "Chests"],
		["clock", time, "Time played"],
	]
	for r in rows:
		var tile := TSUI.card(TSUI.CARD, 16, 8, 2)
		tile.custom_minimum_size = Vector2(118, 0)
		var v := TSUI.vbox(0)
		tile.add_child(v)
		var top := TSUI.hbox(6)
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_child(TSIcon.make(r[0], 30))
		top.add_child(TSUI.label(r[1], 26))
		v.add_child(top)
		v.add_child(TSUI.label(r[2], 16, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		grid.add_child(tile)


func _open_profile() -> void:
	_fill_stats()
	_name_edit.text = TSProfile.player_name
	_avatar_choice = TSProfile.avatar_index
	(_profile["preview"] as TSIcon).set_icon("critter", TSProfile.avatar())
	_refresh_swatches()
	TSUI.reveal(_profile["root"], _profile["panel"])


func _on_profile_save() -> void:
	var new_name := _name_edit.text.strip_edges()
	if not TSFilter.is_clean(new_name):
		TSUI.note(self, _name_edit, "That name isn't allowed -- please choose another")
		return
	TSProfile.avatar_index = _avatar_choice
	TSProfile.save()
	TSProfile.push_boards()   # the boards show the new critter
	_refresh_avatar()
	# Left blank or unchanged, the name stays; a new one is checked (names are unique).
	if new_name == "" or new_name == TSProfile.player_name:
		TSUI.conceal(_profile["root"])
		return
	TSProfile.choose_name(new_name, func(problem: String) -> void:
		if problem != "":
			TSUI.note(self, _name_edit, problem)
			return
		_refresh_avatar()
		TSUI.conceal(_profile["root"]))


# -- walkthroughs -----------------------------------------------------------------------

func _start_home_tutorial() -> void:
	await _settled()
	if not is_inside_tree():
		return
	tutorial.finished.connect(func():
		TSProfile.home_tutorial_seen = true
		TSProfile.starter_chest_given = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	# A free Common chest to start with, for the player to unlock themselves --
	# unless they already have one (the walkthrough was cut short before). A
	# replay (Settings' Replay Tips) skips it.
	var slot := -1
	if not TSProfile.starter_chest_given:
		slot = _tutorial_chest_slot()
		if slot < 0:
			slot = TSChests.give(TSChests.COMMON)
			_refresh_chest_tray()
	var steps: Array = []
	if slot >= 0 and not TSChests.is_unlocking(slot) and not TSChests.is_ready(slot):
		var chest_rect := func() -> Rect2: return (_chest_slots[slot]["btn"] as Control).get_global_rect()
		steps.append({"rect": chest_rect, "text": "A free chest! Tap it to start unlocking.", "gate": true})
		steps.append({"rect": tray.get_global_rect, "text": "It opens in %s. Win 3 levels to earn another chest." % TSChests.format_unlock_time(TSChests.COMMON)})
	else:
		steps.append({"rect": tray.get_global_rect, "text": "Win 3 levels to earn another chest."})
	steps.append({"rect": pass_btn.get_global_rect, "text": "The Battle Pass! Hearts left when you win become stars, and stars win prizes."})
	steps.append({"rect": hunt_btn.get_global_rect, "text": "The 7-Day Eggsperience! Finish three quests a day for coins."})
	tutorial.start(steps)


## The slot holding the walkthrough's chest: the first with any chest in it.
func _tutorial_chest_slot() -> int:
	for i in TSChests.SLOT_COUNT:
		if not TSChests.is_empty(i):
			return i
	return -1


## The first visit to Home (a player already past the camp's unlock has had
## it explained): where the story is going.
## The first of Home's one-time walkthroughs still to see, if any: the story
## first. After level 4 the camp comes right behind it, and then the Collection
## (TSNav.first_visit_due); later, the chests and pass, and the Daily Egg.
func _start_walkthrough() -> bool:
	if not TSProfile.ship_story_seen:
		_start_ship_story()
	elif TSNameCard.is_open(self):
		return true
	elif TSProfile.must_name():
		_start_naming()
	elif TSNav.first_visit_due():
		if TSProfile.part_level_of(TSProfile.CAMP_FIRE) >= 1 and not TSProfile.camp_callout_seen:
			_show_campfire_payoff()
		elif TSProfile.camp_callout_seen:
			_on_to_collection()
		else:
			_start_camp_callout()
	elif TSNav.features_unlocked() and not TSProfile.home_tutorial_seen:
		_start_home_tutorial()
	elif daily_btn.visible and not TSProfile.daily_callout_seen:
		_start_daily_callout()
	elif _world.nodes_enabled and not TSProfile.camp_callout_seen:
		_start_camp_callout()
	else:
		return false
	return true


## On the leaderboards without a name: that first (the card only has Save),
## then on to whatever else is new here.
func _start_naming() -> void:
	await _settled()
	if not is_inside_tree() or not TSProfile.must_name() or TSNameCard.is_open(self):
		return
	TSNameCard.open(self, func() -> void:
		_refresh_avatar()
		_start_walkthrough.call_deferred())


func _start_ship_story() -> void:
	await _settled()
	if not is_inside_tree():
		return
	tutorial.finished.connect(func():
		TSProfile.ship_story_seen = true
		TSProfile.save()
		_start_walkthrough.call_deferred(), CONNECT_ONE_SHOT)   # and on to whatever else is new here
	var spot := func() -> Rect2:
		var ship: Rect2 = _world.ship_screen_rect()
		return Rect2(_world.get_global_rect().position + ship.position, ship.size)
	tutorial.start([
		{"rect": spot, "text": "Our ship crash-landed! Rescue critters to earn materials, then rebuild the camp and fix the ship!", "next": "Let's Go!"},
	])


func _start_daily_callout() -> void:
	await _settled()
	if not is_inside_tree():
		return
	tutorial.finished.connect(func():
		TSProfile.daily_callout_seen = true
		TSProfile.save(), CONNECT_ONE_SHOT)
	tutorial.start([{"rect": daily_btn.get_global_rect, "text": "The Daily Egg! Crack a new one every day for coins and a streak."}])


## The first visit once the camp's nodes appear: the world glides to the
## campfire and the walkthrough points at its plus.
func _start_camp_callout() -> void:
	await _settled()
	if not is_inside_tree():
		return
	_world.glide_to_part(TSProfile.CAMP_FIRE)
	# Spotlight the plus where the glide ends, not where it is on its way.
	var waited := 0.0
	while waited < 3.0 and is_inside_tree() and _world.is_gliding():
		await get_tree().process_frame
		waited += get_process_delta_time()
	await get_tree().create_timer(0.2).timeout
	if not is_inside_tree():
		return
	tutorial.finished.connect(func():
		if TSNav.first_visit_due() and TSProfile.part_level_of(TSProfile.CAMP_FIRE) < 1 and not tutorial.ended_by_skip:
			_start_camp_callout.call_deferred()
			return
		TSProfile.camp_callout_seen = true
		TSProfile.save()
		if TSNav.first_visit_due():
			if TSProfile.part_level_of(TSProfile.CAMP_FIRE) >= 1:
				_show_campfire_payoff()
			else:
				_on_to_collection.call_deferred()
	, CONNECT_ONE_SHOT)
	var plus := func() -> Rect2:
		var at: Vector2 = _world.get_global_rect().position + _world.node_screen_position(TSProfile.CAMP_FIRE)
		return Rect2(at - Vector2(48, 48), Vector2(96, 96))
	if TSNav.first_visit_due():
		tutorial.start([{"rect": plus, "text": "Tap + to light your campfire! You already have enough materials.", "gate": true}])
	else:
		tutorial.start([{"rect": plus, "text": "Tap a plus to build your camp! Reach Camp Lv 5 to open your ship."}])


## The first visit's last stop: the Collection, which runs its own walkthrough.
func _on_to_collection() -> void:
	await _settled()
	if is_inside_tree() and TSNav.first_visit_due():
		SceneFlow.slide("res://scenes/collection.tscn", -1)


## Android back: close whatever is open; with nothing open, Home quits.
func on_back_requested() -> bool:
	if is_instance_valid(_update_card):
		return true   # Update Required can't be closed
	if _chest["root"].visible:
		_close_chest()
		return true
	if _expeditions.is_open():
		_expeditions.close_card()
		return true
	if _invite["root"].visible:
		_close_invite()
		return true
	for d in [_sale, _skip, _settings, _profile, _results, _part, _mine, _review, _inbox]:
		if d["root"].visible:
			TSUI.conceal(d["root"])
			return true
	return false


## Off to the voyage once Home's own fade-in has finished (SceneFlow ignores
## a scene change asked for mid-transition).
func _fly_on() -> void:
	while SceneFlow.in_flight:
		await get_tree().process_frame
	if is_inside_tree():
		SceneFlow.go(VOYAGE)


## Waits until Home is in place: a couple of frames for the layout, and any
## slide in from a tab finished -- a walkthrough's spotlight is measured on
## screen, and mid-slide Home is still a screen's width off to the side.
func _settled() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	while SceneFlow.in_flight and is_inside_tree():
		await get_tree().process_frame


## A present tapped at the crash site (it shakes: TSShipScene), and now and
## then something inside -- coins fly to the wallet, or materials to theirs.
func _open_present(at: Vector2) -> void:
	TSHaptics.light()
	var before := TSProfile.coin_count
	var gift := TSProfile.open_present()
	if gift.is_empty():
		return
	TSSfx.play("popper")
	var r := Rect2(at - Vector2(30, 30), Vector2(60, 60))
	if gift.has("coins"):
		coin_pill.receive(r, before, TSProfile.coin_count)
		_present_note(at, "+%s coins!" % TSProfile.fmt_coins(TSProfile.coin_count - before))
	else:
		_refresh_materials()
		_present_note(at, "+%d materials!" % int(gift["materials"]))


func _present_note(at: Vector2, text: String) -> void:
	var lbl := TSUI.outlined(TSUI.label(text, 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 8)
	lbl.top_level = true
	lbl.z_index = 30
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size = Vector2(300, 40)
	lbl.global_position = at - Vector2(150, 70)
	add_child(lbl)
	var t := lbl.create_tween()
	t.tween_property(lbl, "global_position:y", lbl.global_position.y - 50.0, 1.0).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(lbl, "modulate:a", 0.0, 1.0).set_delay(0.5)
	t.tween_callback(lbl.queue_free)


## On a Christmas planet Home's big pieces dress for it: a lumpy cap of snow
## along `c`'s top edge, and (with `lights`) a string of twinkling coloured
## bulbs hanging under it. Drawn over `c`, never taking its taps.
func _dress_for_season(c: Control, lights: bool) -> void:
	if TSShipScene.theme_name() != "christmas":
		return
	var snow := Control.new()
	snow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow.z_index = 1
	c.add_child(snow)
	var t0 := Time.get_ticks_msec()
	snow.draw.connect(func() -> void:
		var w := c.size.x
		# Rounded mounds of snow sitting on the top edge, a drip here and there.
		var cap := PackedVector2Array()
		var lumps := maxi(4, int(w / 70.0))
		var span := (w - 24.0) / float(lumps)
		for k in lumps:
			var cx := 12.0 + span * (float(k) + 0.5)
			var h := 13.0 if k % 2 == 0 else 9.0
			for j in 9:
				var a := PI + PI * float(j) / 8.0
				cap.append(Vector2(cx + cos(a) * span * 0.56, 2.0 + sin(a) * h))
		for k in lumps * 2 + 1:   # the underside, hugging the edge
			var x := w - 12.0 - (w - 24.0) * float(k) / float(lumps * 2)
			cap.append(Vector2(x, 6.0 + (7.0 if k % 4 == 1 else 0.0)))
		snow.draw_colored_polygon(cap, Color(0.99, 0.99, 1.0))
		var rim := cap.duplicate()
		rim.append(cap[0])
		snow.draw_polyline(rim, Color(TSUI.INK, 0.6), 2.5, true)
		if lights:
			var bulbs := [Color(1.0, 0.36, 0.42), Color(1.0, 0.84, 0.36), Color(0.42, 0.78, 1.0), Color(0.5, 0.88, 0.56)]
			var n := maxi(6, int(w / 46.0))
			var prev := Vector2(24, -4)
			var t := float(Time.get_ticks_msec() - t0) / 1000.0
			for k in n:
				var x := 24.0 + (w - 48.0) * float(k) / float(n - 1)
				var p := Vector2(x, -4.0 + absf(sin(float(k) * PI * 0.5)) * 5.0)   # draped over the snow
				snow.draw_line(prev, p, Color(TSUI.INK, 0.6), 2.0, true)
				prev = p
				var on := 0.6 + 0.4 * sin(t * 3.0 + float(k) * 1.9)
				snow.draw_circle(p + Vector2(0, 6), 6.0, Color(bulbs[k % bulbs.size()], on), true, -1.0, true))
	c.resized.connect(snow.queue_redraw)
	if lights:
		var timer := Timer.new()   # the bulbs twinkle
		timer.wait_time = 0.1
		timer.autostart = true
		timer.timeout.connect(snow.queue_redraw)
		snow.add_child(timer)


var _update_card: Control = null

## This build is older than the inbox file's minimum for its platform
## (min_version_android, min_version_ios): a card over
## everything that can't be closed, with a button to the store.
func _check_update() -> void:
	if is_instance_valid(_update_card) or not TSInbox.update_required():
		return
	_show_update_card()


func _show_update_card() -> void:
	var d := TSUI.dialog(self, 580)
	d["root"].z_index = 200
	_update_card = d["root"]
	var box: VBoxContainer = d["box"]
	box.add_child(TSUI.ribbon("Update Required", TSUI.PINK, 38, 460.0))
	box.add_child(TSUI.halo(TSIcon.make("milky", 150, 0, "rescued"), 220.0))
	box.add_child(TSUI.wrap(TSUI.label("A new version of Egg Escape is out! Please update to keep playing -- your progress is safe.", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 520))
	var go := TSUI.button("Update Now", TSUI.GREEN, 32, Vector2(0, 86))
	go.pressed.connect(func() -> void:
		if OS.get_name() == "iOS":
			OS.shell_open("itms-apps://apps.apple.com/app/id6819941762")
		elif OS.shell_open("market://details?id=com.jvea.eggescape") != OK:
			OS.shell_open("https://play.google.com/store/apps/details?id=com.jvea.eggescape"))
	box.add_child(go)
	TSUI.reveal(d["root"], d["panel"])
