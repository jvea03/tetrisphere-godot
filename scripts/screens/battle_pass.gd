extends TSScreen

## The Battle Pass (Duckdoku's BattlePassScreen): 30 tiers, a free reward and
## a premium reward on each, climbed with stars (the hearts left on a win,
## plus quests). Tap a reached, unclaimed reward to collect it. A second tab
## holds the Daily and Weekly quests. The premium track is a real-money
## product through Billing (simulated here); a tier can be bought for coins.

const BANNER := preload("res://icons/battle_pass_banner.png")
const COL_PREMIUM := Color(1.0, 0.94, 0.8)
const COL_PREMIUM_RIM := Color(0.74, 0.56, 1.0)

var _timer: Label
var _progress_label: Label
var _progress: ProgressBar
var _tier_now: PanelContainer   # the tier reached, left of the bar
var _tier_next: PanelContainer  # the one it's filling toward, right of it
var _tier_buy: Button
var _tabs: PanelContainer
var _quest_tabs: PanelContainer
var _pass_content: VBoxContainer
var _quest_content: VBoxContainer
var _tier_list: VBoxContainer
var _tier_scroll: ScrollContainer
var _quest_list: VBoxContainer
var _buy_btn: Button
var _collecting := false       # the bottom button is Collect All (else Buy Tier)
var _skip_count: Button         # at the top: Tier Skips held, tapped to use one
var _ticket_count: Button       # and Pass Tickets, out of what Premium takes
var _gift: Dictionary           # the card either opens
var _purchased: Label
var _buy: Dictionary
var _info: Dictionary
var _weekly := false
var _dots: Array = []
var _acc := 0.0
var _bonus: Dictionary            # the Bonus Chest opening dialog
var _bonus_opening := false
var _bonus_tweens: Array = []
var _bonus_reward: Dictionary = {}
var _bonus_coins_before := -1


func build() -> void:
	add_header("Battle Pass", true, true, _open_info)
	var timer_pill := TSUI.pill("", TSUI.CARD, 22)
	_timer = timer_pill.get_meta("label")
	var top_row := TSUI.hbox(10)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_skip_count = _counter("tier_skip", "Tier Skips")
	_skip_count.pressed.connect(_open_skips)
	top_row.add_child(_skip_count)
	timer_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(timer_pill)
	if TSProfile.star_multiplier() > 1:
		top_row.add_child(TSUI.pill("%dx Stars Weekend!" % TSProfile.star_multiplier(), TSUI.BUTTER, 22))
	_ticket_count = _counter("ticket", "Pass Tickets")
	_ticket_count.custom_minimum_size.x = 150.0   # room for "10/10"
	_ticket_count.pressed.connect(_open_tickets)
	top_row.add_child(_ticket_count)
	content.add_child(top_row)
	# The season's banner: the critters' autumn feast, its title in the sky
	# over them, inked round like the cards.
	var banner := _season_banner()
	var rim := Panel.new()
	var rim_style := TSUI.sb(Color.TRANSPARENT, 30, TSUI.BORDER)
	rim_style.draw_center = false
	rim.add_theme_stylebox_override("panel", rim_style)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.add_child(rim)
	var title := TSUI.vbox(0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 6.0
	banner.add_child(title)
	title.add_child(TSUI.outlined(TSUI.label("Season %d" % TSProfile.battle_pass_season_number(), 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 10))
	title.add_child(TSUI.outlined(TSUI.label(TSProfile.season_name(), 30, Color(1.0, 0.95, 0.74), HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 12))
	content.add_child(banner)
	_progress_label = TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(_progress_label)
	_progress = TSUI.bar(TSUI.GOLD, 30)
	var prow := TSUI.hbox(8)
	_tier_now = _tier_badge("")
	prow.add_child(_tier_now)
	prow.add_child(TSUI.expand(_progress))
	_tier_next = _tier_badge("")
	prow.add_child(_tier_next)
	content.add_child(prow)
	_tabs = TSUI.tabs(["Battle Pass", "Quests"], _on_main_tab)
	content.add_child(_tabs)
	for b in _tabs.get_meta("buttons"):
		_dots.append(TSUI.dot(b))

	_pass_content = TSUI.vbox(10)
	_pass_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_pass_content)
	var heads := TSUI.hbox(8)
	heads.add_child(TSUI.spacer(70))
	for pair in [["FREE", TSUI.CARD, ""], ["PREMIUM", COL_PREMIUM_RIM, "crown"]]:
		var cell := CenterContainer.new()
		TSUI.expand(cell)
		var pill := TSUI.pill(pair[0], pair[1], 22, TSUI.INK if pair[0] == "FREE" else Color.WHITE)
		var line := TSUI.hbox(4)
		if pair[2] != "":
			line.add_child(TSIcon.make(pair[2], 34))
		line.add_child(pill)
		cell.add_child(line)
		heads.add_child(cell)
	_pass_content.add_child(heads)
	_tier_list = TSUI.vbox(10)
	_tier_scroll = TSUI.scroll(_tier_list)
	_pass_content.add_child(_tier_scroll)

	_quest_content = TSUI.vbox(10)
	_quest_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_quest_content.visible = false
	content.add_child(_quest_content)
	_quest_tabs = TSUI.tabs(["Daily", "Weekly"], _on_quest_tab, 22)
	_quest_content.add_child(_quest_tabs)
	for b in _quest_tabs.get_meta("buttons"):
		_dots.append(TSUI.dot(b))
	_quest_list = TSUI.vbox(10)
	_quest_content.add_child(TSUI.scroll(_quest_list))

	_tier_buy = TSUI.button("Buy next tier", TSUI.BUTTER, 24, Vector2(0, 64))
	_tier_buy.pressed.connect(_on_tier_buy)
	content.add_child(_tier_buy)
	_buy_btn = TSUI.button("Unlock Premium  ·  %s" % _price(), COL_PREMIUM_RIM, 30, Vector2(0, 84))
	_buy_btn.pressed.connect(_open_buy)
	content.add_child(_buy_btn)
	_purchased = TSUI.label("Premium unlocked for this season", 24, COL_PREMIUM_RIM.darkened(0.3), HORIZONTAL_ALIGNMENT_CENTER)
	content.add_child(_purchased)
	_build_dialogs()
	_refresh()
	_build_quests()
	_scroll_to_tier.call_deferred(_focus_tier())   # open where the player is


func _process(delta: float) -> void:
	_acc += delta
	if _acc >= 1.0:
		_acc = 0.0
		_refresh_timer()


func _price() -> String:
	var live := Billing.price_of("egg_battle_pass")
	return live if live != "" else TSProfile.BATTLE_PASS_PRICE_LABEL


func _refresh() -> void:
	_refresh_timer()
	var tier := TSProfile.battle_pass_tier()
	var count := TSProfile.BATTLE_PASS_TIER_COUNT
	var per_tier := TSProfile.battle_pass_tier_cost(mini(tier + 1, count))
	_progress.max_value = maxi(per_tier, 1)
	(_tier_now.get_meta("label") as Label).text = str(tier)
	(_tier_next.get_meta("label") as Label).text = str(mini(tier + 1, count))
	_tier_next.modulate.a = 1.0 if tier < count else 0.0
	if tier >= count:
		# Pass complete: the bar fills toward the next Bonus Chest instead.
		_progress.max_value = TSProfile.BONUS_CHEST_STARS
		_progress.value = TSProfile.battle_pass_bonus_progress()
		_progress_label.text = "%d / %d stars to a Bonus Chest" % [TSProfile.battle_pass_bonus_progress(), TSProfile.BONUS_CHEST_STARS]
	else:
		_progress.value = TSProfile.battle_pass_tier_progress()
		_progress_label.text = "%d / %d stars to Tier %d" % [TSProfile.battle_pass_tier_progress(), per_tier, tier + 1]
	# One button along the bottom: Collect All while any tier reward or quest is
	# waiting, and Buy Tier once there's nothing to collect.
	_collecting = TSProfile.has_claimable_battle_pass_reward() or TSProfile.has_unclaimed_quests()
	if _collecting:
		_tier_buy.visible = true
		_tier_buy.text = "Collect All"
		_tier_buy.disabled = false
		TSUI.restyle(_tier_buy, TSUI.GREEN)
	elif tier >= count or not TSProfile.battle_pass_open():
		_tier_buy.visible = false
	else:
		TSUI.restyle(_tier_buy, TSUI.BUTTER)
		var cost := TSProfile.battle_pass_tier_buy_cost()
		_tier_buy.visible = true
		_tier_buy.text = "Buy Tier %d  ·  %s coins" % [tier + 1, TSProfile.fmt_coins(cost)]
		_tier_buy.disabled = TSProfile.coin_count < cost
	_buy_btn.visible = not TSProfile.battle_pass_purchased
	_purchased.visible = TSProfile.battle_pass_purchased
	_refresh_counters()
	_build_tiers()
	_refresh_dots()


## A counter for the top row: the currency's icon and how many are held.
func _counter(icon: String, hint: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = hint
	b.custom_minimum_size = Vector2(124, 58)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, TSUI.sb(TSUI.CARD, 29, 3, 3, 6))
	var row := TSUI.hbox(6)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var art := TSIcon.make(icon, 40)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var count := TSUI.label("0", 24)
	row.add_child(count)
	b.set_meta("label", count)
	b.set_meta("dot", TSUI.dot(b))
	return b


## The counts, and a dot on one that can be used now.
func _refresh_counters() -> void:
	(_skip_count.get_meta("label") as Label).text = str(TSProfile.tier_skips)
	(_ticket_count.get_meta("label") as Label).text = "%d/%d" % [TSProfile.pass_tickets, TSProfile.PASS_TICKETS_FOR_PREMIUM]
	(_skip_count.get_meta("dot") as Control).visible = TSProfile.can_use_tier_skip()
	(_ticket_count.get_meta("dot") as Control).visible = TSProfile.can_redeem_pass_tickets()


func _open_skips() -> void:
	var text := "Each one moves your pass up a whole tier. Look out for them in gifts in your inbox."
	if TSProfile.can_use_tier_skip():
		text = "Use one to move up to Tier %d right now?" % (TSProfile.battle_pass_tier() + 1)
	elif TSProfile.tier_skips > 0:
		text = "You're at the top tier! Your Tier Skips keep for next season."
	_open_gift("tier_skip", "Tier Skips", "x%d" % TSProfile.tier_skips, text, "Use 1" if TSProfile.can_use_tier_skip() else "", func() -> void:
		if TSProfile.use_tier_skip():
			TSSfx.play("upgrade")
			TSFX.sparkle_burst(self, _progress)
			_refresh())


func _open_tickets() -> void:
	var need := TSProfile.PASS_TICKETS_FOR_PREMIUM
	var text := "Collect %d to unlock the Premium Pass for free. Find them on the pass's tiers, and in gifts in your inbox. They keep from season to season." % need
	if TSProfile.battle_pass_purchased:
		text = "Premium is already on this season. Your tickets keep for the next one."
	elif TSProfile.can_redeem_pass_tickets():
		text = "Use %d to unlock this season's Premium Pass?" % need
	_open_gift("ticket", "Pass Tickets", "%d / %d" % [TSProfile.pass_tickets, need], text, "Use %d" % need if TSProfile.can_redeem_pass_tickets() else "", func() -> void:
		if TSProfile.redeem_pass_tickets():
			TSSfx.play("popper")
			TSFX.confetti(self)
			_refresh())


## A counter's card: what it is, how many, and (with `action`) a button to use it.
func _open_gift(icon: String, title: String, count: String, text: String, action: String, use: Callable) -> void:
	var box: VBoxContainer = _gift["box"]
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.add_child(TSUI.title(title, 40))
	var art := TSIcon.make(icon, 110)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	box.add_child(TSUI.label(count, 34, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(TSUI.wrap(TSUI.label(text, 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 480))
	if action != "":
		var go := TSUI.button(action, TSUI.GREEN, 28, Vector2(0, 80))
		go.pressed.connect(func() -> void:
			TSUI.conceal(_gift["root"])
			use.call())
		box.add_child(go)
	var ok := TSUI.button("Not now" if action != "" else "Got it", TSUI.GREY if action != "" else TSUI.PINK, 24, Vector2(0, 64))
	ok.pressed.connect(func() -> void: TSUI.conceal(_gift["root"]))
	box.add_child(ok)
	TSUI.juice(box)
	TSUI.reveal(_gift["root"], _gift["panel"])


## A round tier number plate, gold, for the progress row.
func _tier_badge(text: String) -> PanelContainer:
	var p := TSUI.pill(text, TSUI.GOLD, 24)
	p.custom_minimum_size = Vector2(54, 54)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


func _refresh_timer() -> void:
	_timer.text = "%s left" % TSUI.fmt_duration(TSProfile.battle_pass_seconds_remaining())


func _refresh_dots() -> void:
	var daily := TSProfile.has_unclaimed_daily_quests()
	var weekly := TSProfile.has_unclaimed_weekly_quests()
	(_dots[0] as Control).visible = TSProfile.has_claimable_battle_pass_reward()
	(_dots[1] as Control).visible = daily or weekly
	(_dots[2] as Control).visible = daily
	(_dots[3] as Control).visible = weekly


func _on_main_tab(i: int) -> void:
	TSUI.style_tabs(_tabs, i)
	_pass_content.visible = i == 0
	_quest_content.visible = i == 1


func _on_quest_tab(i: int) -> void:
	TSUI.style_tabs(_quest_tabs, i)
	_weekly = i == 1
	_build_quests()


# -- tiers --------------------------------------------------------------------------

func _build_tiers() -> void:
	for c in _tier_list.get_children():
		_tier_list.remove_child(c)   # gone at once, so the rows line up with their tiers
		c.queue_free()
	var current := TSProfile.battle_pass_tier()
	for tier in range(1, TSProfile.BATTLE_PASS_TIER_COUNT + 1):
		var row := TSUI.hbox(8)
		var badge := TSUI.card(TSUI.GOLD if tier <= current else TSUI.CARD, 18, 4, 2)
		if tier == current + 1:
			# The tier being climbed now: a pink rim, so the eye finds it.
			var here := TSUI.sb(TSUI.PINK.lerp(Color.WHITE, 0.55), 18, 5, 2, 4)
			here.border_color = TSUI.PINK.darkened(0.25)
			badge.add_theme_stylebox_override("panel", here)
		badge.custom_minimum_size = Vector2(62, 96)
		badge.add_child(TSUI.label(str(tier), 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(badge)
		row.add_child(_reward_card(tier, current, TSProfile.battle_pass_free_reward(tier), false))
		row.add_child(_reward_card(tier, current, TSProfile.battle_pass_paid_reward(tier), true))
		_tier_list.add_child(row)
	_tier_list.add_child(_bonus_row(current))
	TSUI.juice(_tier_list)


## Under the last tier: the Bonus Chest, earned again every BONUS_CHEST_STARS
## stars once the pass is complete -- coins and materials, doubled with the
## premium track. Open while any wait; else the stars to the next; locked
## until the last tier.
func _bonus_row(current: int) -> Control:
	var count := TSProfile.BATTLE_PASS_TIER_COUNT
	var done := current >= count
	var ready := TSProfile.battle_pass_bonus_ready()
	var row := TSUI.hbox(8)
	var badge := TSUI.card(TSUI.GOLD if done else TSUI.CARD, 18, 4, 2)
	badge.custom_minimum_size = Vector2(62, 96)
	badge.add_child(TSUI.label("+", 34, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(badge)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := TSUI.sb(COL_PREMIUM if TSProfile.battle_pass_purchased else TSUI.CARD, 22, 5 if ready > 0 else 3, 2, 8)
	face.border_color = TSUI.GOLD_DARK if ready > 0 else TSUI.INK
	card.add_theme_stylebox_override("panel", face)
	var h := TSUI.hbox(12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(h)
	h.add_child(TSIcon.make("chest", 64, 0, "legendary" if TSProfile.battle_pass_purchased else "rare"))
	var words := TSUI.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(TSUI.label("Bonus Chest" if ready <= 1 else "Bonus Chest x%d" % ready, 26))
	var note := "Every %d stars after Tier %d" % [TSProfile.BONUS_CHEST_STARS, count] if not done else "Every %d stars" % TSProfile.BONUS_CHEST_STARS
	if done and ready <= 0:
		note = "%d / %d stars" % [TSProfile.battle_pass_bonus_progress(), TSProfile.BONUS_CHEST_STARS]
	var every := TSUI.label(note, 19, TSUI.INK.lightened(0.25))
	TSLang.fit(every, 250.0)
	words.add_child(every)
	h.add_child(words)
	var reward := TSProfile.battle_pass_bonus_reward(TSProfile.battle_pass_purchased)
	h.add_child(_item("coin", 0, "x%s" % TSProfile.fmt_coins(int(reward["coins"]))))
	h.add_child(_item("materials", 0, "x%s" % TSProfile.fmt_coins(int(reward["materials"]))))
	if ready > 0:
		var open := TSUI.button("Open", TSUI.GREEN, 22, Vector2(88, 60), 4)
		open.pressed.connect(func() -> void: _open_bonus(open))
		h.add_child(open)
	elif not done:
		h.add_child(TSIcon.make("lock", 34))
	row.add_child(card)
	return row


## Opens one waiting Bonus Chest, the way Home opens a chest: it wobbles
## harder and harder, bursts open with a flash and sparkles, the coins count
## up, the materials appear, and Collect sends the coins to the wallet. A tap
## skips to the end.
func _open_bonus(_anchor: Control) -> void:
	var before := TSProfile.coin_count
	var reward := TSProfile.claim_battle_pass_bonus()
	if reward.is_empty():
		return
	_bonus_show(reward, 1, before)


## The opening dialog for `chests` Bonus Chests (one, or Collect All's lot),
## paying `reward` in all; `before` is the wallet's count to fly the coins from.
func _bonus_show(reward: Dictionary, chests: int, before: int) -> void:
	_bonus_reward = reward
	_bonus_coins_before = before
	wallet.label.text = TSProfile.fmt_coins(before)   # the coins fly in on Collect
	(_bonus["title"] as Label).text = "Bonus Chest" if chests <= 1 else "%d Bonus Chests" % chests
	var ready := TSProfile.battle_pass_bonus_ready()
	(_bonus["left"] as Label).text = ("%d more to open" % ready) if ready > 0 else ""
	(_bonus["mats"] as Label).text = "+%s" % TSProfile.fmt_coins(int(reward.get("materials", 0)))
	(_bonus["mats_row"] as Control).modulate.a = 0.0
	_refresh()
	TSUI.reveal(_bonus["root"], _bonus["panel"])
	_play_bonus_open()


func _play_bonus_open() -> void:
	_bonus_opening = true
	_bonus_tweens.clear()
	var face: TSIcon = _bonus["art"]
	var amount: Label = _bonus["amount"]
	var done: Button = _bonus["done"]
	var look := "legendary" if TSProfile.battle_pass_purchased else "rare"
	face.set_icon("chest", 0, look)
	face.rotation = 0.0
	face.scale = Vector2.ONE
	face.pivot_offset = face.size / 2.0
	amount.text = "+0 coins"
	amount.modulate.a = 0.0
	done.modulate.a = 0.0
	done.disabled = true
	var wob := face.create_tween()
	_bonus_tweens.append(wob)
	wob.tween_interval(0.2)
	for k in 8:
		var amp := lerpf(0.05, 0.17, float(k) / 7.0)
		wob.tween_property(face, "rotation", amp * (1.0 if k % 2 == 0 else -1.0), 0.1).set_trans(Tween.TRANS_SINE)
	wob.tween_property(face, "rotation", 0.0, 0.05)
	await wob.finished
	if not _bonus_opening:
		return
	TSSfx.play("upgrade")
	TSHaptics.medium()
	face.set_icon("chest", 0, "open")
	face.scale = Vector2(0.72, 0.72)
	var pop := face.create_tween()
	_bonus_tweens.append(pop)
	pop.tween_property(face, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	TSFX.sparkle_burst(self, face)
	amount.modulate.a = 1.0
	var coins := int(_bonus_reward.get("coins", 0))
	var count := amount.create_tween()
	_bonus_tweens.append(count)
	count.tween_method(func(v: float): amount.text = "+%s coins" % TSProfile.fmt_coins(int(round(v))), 0.0, float(coins), 0.6)
	count.tween_callback(_finish_bonus_open)


func _finish_bonus_open() -> void:
	if not _bonus_opening:
		return
	_bonus_opening = false
	for t in _bonus_tweens:
		if t.is_valid():
			t.kill()
	_bonus_tweens.clear()
	var face: TSIcon = _bonus["art"]
	face.set_icon("chest", 0, "open")
	face.rotation = 0.0
	face.scale = Vector2.ONE
	(_bonus["amount"] as Label).modulate.a = 1.0
	(_bonus["amount"] as Label).text = "+%s coins" % TSProfile.fmt_coins(int(_bonus_reward.get("coins", 0)))
	var mats := _bonus["mats_row"] as Control
	mats.create_tween().tween_property(mats, "modulate:a", 1.0, 0.2)
	var done: Button = _bonus["done"]
	done.disabled = false
	done.create_tween().tween_property(done, "modulate:a", 1.0, 0.2)


func _close_bonus() -> void:
	_finish_bonus_open()
	var from := (_bonus["art"] as Control).get_global_rect()
	TSUI.conceal(_bonus["root"])
	if _bonus_coins_before >= 0:
		wallet.receive(from, _bonus_coins_before, TSProfile.coin_count)
		_bonus_coins_before = -1


func _build_bonus_dialog() -> void:
	_bonus = TSUI.dialog(self, 520, COL_PREMIUM)
	var box: VBoxContainer = _bonus["box"]
	var title := TSUI.title("Bonus Chest", 40)
	box.add_child(title)
	_bonus["title"] = title
	var art := TSIcon.make("chest", 220, 0, "rare")
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art)
	_bonus["art"] = art
	var amount := TSUI.outlined(TSUI.label("+0 coins", 40, TSUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER), TSUI.INK, 10)
	box.add_child(amount)
	_bonus["amount"] = amount
	var mats_row := TSUI.hbox(8)
	mats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mats_row.add_child(TSIcon.make("materials", 44))
	var mats := TSUI.label("", 28)
	mats_row.add_child(mats)
	box.add_child(mats_row)
	_bonus["mats"] = mats
	_bonus["mats_row"] = mats_row
	var left := TSUI.label("", 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(left)
	_bonus["left"] = left
	var done := TSUI.button("Collect", TSUI.GREEN, 30)
	done.pressed.connect(_close_bonus)
	box.add_child(done)
	_bonus["done"] = done
	(_bonus["panel"] as Control).gui_input.connect(func(e: InputEvent):
		if ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)) and _bonus_opening:
			_finish_bonus_open())


func _reward_card(tier: int, current: int, reward: Dictionary, premium: bool) -> Control:
	var reached := tier <= current
	var claimed: bool = bool((TSProfile.battle_pass_paid_claimed if premium else TSProfile.battle_pass_free_claimed)[tier - 1])
	var claimable := TSProfile.can_claim_battle_pass_paid(tier) if premium else TSProfile.can_claim_battle_pass_free(tier)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := TSUI.sb(COL_PREMIUM if premium else TSUI.CARD, 22, 5 if claimable else 3, 2, 8)
	face.border_color = TSUI.GOLD_DARK if claimable else (COL_PREMIUM_RIM if premium else TSUI.INK)
	card.add_theme_stylebox_override("panel", face)
	if claimed:
		card.modulate = Color(1, 1, 1, 0.5)
	var stack := MarginContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stack)
	var h := TSUI.hbox(12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(h)
	if reward.has("critter"):
		h.add_child(_item("critter", int(reward["critter"]), TSProfile.critter_name(int(reward["critter"]))))
	if reward.has("part"):
		h.add_child(_item("part", int(reward["part"]), TSProfile.part_name(int(reward["part"]))))
	if reward.has("sticker"):
		h.add_child(_item("sticker", 0, "Sticker", str(reward["sticker"])))
	if int(reward.get("coins", 0)) > 0:
		h.add_child(_item("coin", 0, "x%s" % TSProfile.fmt_coins(int(reward["coins"]))))
	if int(reward.get("materials", 0)) > 0:
		h.add_child(_item("materials", 0, "x%s" % TSProfile.fmt_coins(int(reward["materials"]))))
	if int(reward.get("skips", 0)) > 0:
		h.add_child(_item("skip", 0, "x%d" % int(reward["skips"])))
	if int(reward.get("bomb", 0)) > 0:
		h.add_child(_item("bomb", 0, "x%d" % int(reward["bomb"])))
	if int(reward.get("pass_tickets", 0)) > 0:
		h.add_child(_item("ticket", 0, "Ticket"))
	if (not premium and not reached) or (premium and not TSProfile.battle_pass_purchased):
		var lock := TSIcon.make("lock", 28)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_END
		lock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		stack.add_child(lock)
	if claimed:
		var tick := TSIcon.make("check", 34)
		tick.size_flags_horizontal = Control.SIZE_SHRINK_END
		tick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		stack.add_child(tick)
	if claimable:
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.gui_input.connect(func(e: InputEvent):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				_claim(tier, premium, h))
	return card


func _item(icon: String, idx: int, caption: String, var_name := "") -> Control:
	var v := TSUI.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := TSIcon.make(icon, 56, idx, var_name)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := TSUI.label(caption, 19, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size.x = 64
	TSLang.fit(l, 104.0)
	v.add_child(l)
	return v


func _claim(tier: int, premium: bool, anchor: Control) -> void:
	var before := TSProfile.coin_count
	var from := anchor.get_global_rect()
	var reward := TSProfile.claim_battle_pass_paid(tier) if premium else TSProfile.claim_battle_pass_free(tier)
	if reward.is_empty():
		return
	TSSfx.play("upgrade")
	if TSProfile.coin_count > before:
		wallet.receive(from, before, TSProfile.coin_count)
	else:
		TSFX.sparkle_burst_at(self, from)
	_refresh()


func _on_tier_buy() -> void:
	if _collecting:
		_collect_all()
		return
	var before := TSProfile.coin_count
	if not TSProfile.purchase_battle_pass_tier():
		return
	wallet.spend(before, TSProfile.coin_count)
	TSSfx.play("upgrade")
	TSFX.sparkle_burst(self, _tier_buy)
	_refresh()


## Collect All: the finished quests first (their stars may reach new tiers),
## then every reached tier's reward on both tracks, then any Bonus Chests --
## opened together in the chest animation, whose Collect flies all the coins in.
func _collect_all() -> void:
	var before := TSProfile.coin_count
	var got := TSProfile.claim_all_quests()
	got += TSProfile.claim_all_battle_pass(false)
	# Waiting Bonus Chests open together, in the chest animation.
	if TSProfile.battle_pass_bonus_ready() > 0:
		var chests := 0
		var total := {"coins": 0, "materials": 0}
		var coins_was := TSProfile.coin_count
		var mats_was := TSProfile.materials
		while TSProfile.battle_pass_bonus_ready() > 0 and not TSProfile.claim_battle_pass_bonus().is_empty():
			chests += 1
		total["coins"] = TSProfile.coin_count - coins_was   # as paid, coin boosts and all
		total["materials"] = TSProfile.materials - mats_was
		if got > 0:
			TSFX.confetti(self)
		_bonus_show(total, chests, before)   # Collect flies every coin in, the tiers' too
		_build_quests()
		return
	if got <= 0:
		_refresh()
		return
	TSSfx.play("upgrade")
	if TSProfile.coin_count > before:
		wallet.receive(_tier_buy.get_global_rect(), before, TSProfile.coin_count)
	TSFX.confetti(self)
	_refresh()
	_build_quests()


# -- quests ------------------------------------------------------------------------

func _build_quests() -> void:
	for c in _quest_list.get_children():
		c.queue_free()
	if not _weekly:
		for q in TSProfile.daily_quest_rows():
			_quest_list.add_child(_quest_row(q))
	else:
		for group in TSProfile.weekly_quest_groups():
			var ago: int = group["weeks_ago"]
			_quest_list.add_child(TSUI.label("This week" if ago == 0 else ("Last week" if ago == 1 else "%d weeks ago" % ago), 22, COL_PREMIUM_RIM.darkened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
			for q in group["rows"]:
				_quest_list.add_child(_quest_row(q))
	TSUI.juice(_quest_list)
	_refresh_dots()


func _quest_row(q: Dictionary) -> Control:
	var card := TSUI.card(TSUI.CARD, 22, 14, 2)
	var row := TSUI.hbox(10)
	card.add_child(row)
	var done: bool = q["done"]
	var claimed: bool = q["claimed"]
	var name_lbl := TSUI.wrap(TSUI.label(q["name"], 24, TSUI.MUTED if claimed else TSUI.INK))
	TSUI.expand(name_lbl)
	row.add_child(name_lbl)
	var pts := TSUI.hbox(4)
	pts.add_child(TSIcon.make("star", 30))
	pts.add_child(TSUI.label("+%d" % int(q["stars"]), 22))
	row.add_child(pts)
	if done and not claimed:
		var b := TSUI.button("Collect", TSUI.GREEN, 22, Vector2(130, 56), 4)
		b.pressed.connect(func():
			if TSProfile.claim_quest(q["week_key"], q["index"]) < 0:
				return
			TSSfx.play("upgrade")
			TSFX.sparkle_burst(self, b)
			_refresh()
			_build_quests())
		row.add_child(b)
	else:
		row.add_child(TSUI.label("Collected" if claimed else "%d/%d" % [int(q["progress"]), int(q["target"])], 22, TSUI.MUTED))
	if claimed:
		card.modulate = Color(1, 1, 1, 0.6)
	return card


# -- buying the pass --------------------------------------------------------------------

func _build_dialogs() -> void:
	_info = TSUI.dialog(self, 600)   # filled by _open_info
	_buy = TSUI.dialog(self, 600)
	_gift = TSUI.dialog(self, 560)
	_build_bonus_dialog()


## The info button: how the pass works, then what Premium adds this season
## (and, if it isn't owned, a way to get it). Built each time it opens, so
## it names this season's rewards.
func _open_info() -> void:
	var box: VBoxContainer = _info["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title("How the Battle Pass Works", 34))
	box.add_child(TSUI.wrap(TSUI.label("1. Win levels to earn stars -- one for every heart you have left, and 2 more when you ace a level (win it on your first try). Quests give more.\n2. Stars climb the tiers.\n3. Tap a reached tier's reward to collect it.\n4. Past the last tier, every %d stars fills a Bonus Chest." % TSProfile.BONUS_CHEST_STARS, 22), 540))
	var prem := PanelContainer.new()
	prem.add_theme_stylebox_override("panel", TSUI.sb(COL_PREMIUM, 22, 3, 0, 16))
	var pv := TSUI.vbox(8)
	prem.add_child(pv)
	var ph := TSUI.hbox(8)
	ph.add_child(TSIcon.make("crown", 40))
	ph.add_child(TSUI.label("Premium Pass" + ("  ·  Yours!" if TSProfile.battle_pass_purchased else ""), 28))
	pv.add_child(ph)
	var body := ""
	for l in _premium_lines():
		body += "•  " + l + "\n"
	pv.add_child(TSUI.wrap(TSUI.label(body.strip_edges(), 20), 520))
	box.add_child(prem)
	if not TSProfile.battle_pass_purchased:
		var get_it := TSUI.button("Unlock Premium  ·  %s" % _price(), COL_PREMIUM_RIM, 26, Vector2(0, 72))
		get_it.pressed.connect(func():
			TSUI.conceal(_info["root"])
			_open_buy())
		box.add_child(get_it)
	var ok := TSUI.button("Got it", TSUI.PINK, 26)
	ok.pressed.connect(func(): TSUI.conceal(_info["root"]))
	box.add_child(ok)
	TSUI.juice(box)
	TSUI.reveal(_info["root"], _info["panel"])


## What Premium adds this season, one line each (the info popup and the
## Buy dialog share them).
func _premium_lines() -> PackedStringArray:
	var season := TSProfile.season_rewards()
	var lines := PackedStringArray()
	lines.append("A bigger reward on every tier: more coins or building materials, bombs, and more time skips every 5th tier.")
	for t in season["paid_critters"]:
		var c := int(season["paid_critters"][t])
		lines.append("%s at tier %d%s." % [TSProfile.critter_name(c), t, " -- only here" if TSProfile.is_critter_pass_exclusive(c) else ""])
	for t in season["paid_parts"]:
		lines.append("A free %s fix or upgrade at tier %d." % [TSProfile.part_name(int(season["paid_parts"][t])).to_lower(), t])
	var stickers := PackedStringArray()
	for t in season.get("paid_stickers", {}):
		stickers.append("%s (tier %d)" % [str(season["paid_stickers"][t]).capitalize(), t])
	if not stickers.is_empty():
		lines.append("Stickers to send on the leaderboards: %s." % ", ".join(stickers))
	lines.append("A 4th chest slot, with two chests unlocking at once.")
	lines.append("Chests unlock %d%% faster." % TSChests.TIMER_DISCOUNT_PERCENT)
	lines.append("Expeditions come back %d%% sooner." % TSExpeditions.SPEED_UP_PERCENT)
	lines.append("+%d%% on every coin you earn, all season." % TSProfile.BATTLE_PASS_COIN_BONUS_PERCENT)
	lines.append("Bonus Chests after the last tier hold %dx the coins and materials." % TSProfile.BONUS_CHEST_PREMIUM_TIMES)
	return lines


func _open_buy() -> void:
	var box: VBoxContainer = _buy["box"]
	for c in box.get_children():
		c.queue_free()
	box.add_child(TSUI.title("Premium Pass", 44))
	var body := ""
	for l in _premium_lines():
		body += "•  " + l + "\n"
	box.add_child(TSUI.wrap(TSUI.label(body.strip_edges(), 22), 540))
	var tier := TSProfile.battle_pass_tier()
	if tier > 0:
		var coins := 0
		var bombs := 0
		var mats := 0
		var skips := 0
		for t in range(1, tier + 1):
			var r := TSProfile.battle_pass_paid_reward(t)
			coins += int(r.get("coins", 0))
			bombs += int(r.get("bomb", 0))
			mats += int(r.get("materials", 0))
			skips += int(r.get("skips", 0))
		box.add_child(TSUI.wrap(TSUI.label("You are on tier %d, so buying now unlocks right away: %s coins, %d bombs, %d building materials and %d time skips." % [tier, TSProfile.fmt_coins(coins), bombs, mats, skips], 22, TSFX.COL_GAIN, HORIZONTAL_ALIGNMENT_CENTER), 540))
	var confirm := TSUI.button("Buy Pass  ·  %s" % _price(), COL_PREMIUM_RIM, 30, Vector2(0, 84))
	confirm.pressed.connect(func():
		TSUI.conceal(_buy["root"])
		Billing.purchase_result.connect(func(id: String, ok: bool):
			if id == "egg_battle_pass" and is_inside_tree():
				if not ok and not Billing.available():
					TSUI.note(self, _buy_btn, "The store isn't available yet -- check back soon!")
				_refresh(), CONNECT_ONE_SHOT)
		Billing.purchase("egg_battle_pass"))
	box.add_child(confirm)
	var later := TSUI.button("Not now", TSUI.GREY, 24, Vector2(0, 60))
	later.pressed.connect(func(): TSUI.conceal(_buy["root"]))
	box.add_child(later)
	TSUI.juice(box)
	TSUI.reveal(_buy["root"], _buy["panel"])


func on_back_requested() -> bool:
	if _bonus["root"].visible:
		_close_bonus()
		return true
	for d in [_buy, _info, _gift]:
		if d["root"].visible:
			TSUI.conceal(d["root"])
			return true
	return false


## The banner across the top, dressed for the season: the autumn picture, or
## for a holiday season the drawn scene (TSHolidayBanner: Christmas, New
## Year's, Valentine's), its corners rounded by the panel it sits in. Both
## share the picture's proportions.
func _season_banner() -> Control:
	var theme := TSProfile.season_theme()
	if TSHolidayBanner.serves(theme):
		var frame := Panel.new()
		frame.add_theme_stylebox_override("panel", TSUI.sb(TSHolidayBanner.sky_color(theme), 30, 0))
		frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.custom_minimum_size = Vector2(0, roundf((TSUI.WIDTH - 48.0) * float(BANNER.get_height()) / float(BANNER.get_width())))
		var art := TSHolidayBanner.new()
		art.holiday = theme
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(art)
		return frame
	var picture := TextureRect.new()
	picture.texture = BANNER
	picture.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## The tier the pass opens on: the first with a reward still waiting to be
## claimed -- so none is ever out of sight above -- or else the most recent
## one unlocked.
func _focus_tier() -> int:
	var current := TSProfile.battle_pass_tier()
	for tier in range(1, current + 1):
		if TSProfile.can_claim_battle_pass_free(tier) or TSProfile.can_claim_battle_pass_paid(tier):
			return tier
	return clampi(current, 1, TSProfile.BATTLE_PASS_TIER_COUNT)


## Scrolls the tier list so `tier`'s row is at the top (as far as the list
## goes), once the rows have been laid out.
func _scroll_to_tier(tier: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or tier - 1 >= _tier_list.get_child_count():
		return
	var row := _tier_list.get_child(tier - 1) as Control
	_tier_scroll.scroll_vertical = int(row.position.y)
