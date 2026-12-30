class_name TSExpeditionCard
extends Node

## Home's Expeditions pop-up (TSExpeditions), opened from the flag by the ship
## or the fuel tank: this week's set, a tab for each expedition -- coins,
## materials, fuel -- and on each its level, what it pays, and either the
## team picker and Send, the team out with the time left, or Collect.

## An expedition came home, or a run on its trail ended: `kind` paid `amount`.
signal collected(kind: String, amount: int)

const TAB_NAMES := ["Coins", "Materials", "Fuel"]
const TILE := Vector2(118, 150)
## Each expedition's colour: its badge, and the pill with what it brings back.
const TINTS := {"coins": Color(1.0, 0.93, 0.66), "materials": Color(0.9, 0.84, 0.74), "fuel": Color(1.0, 0.85, 0.72)}

var _d: Dictionary
var _tabs: PanelContainer
var _dots: Array = []
var _week: Label              # this week's set, over the critters to pick from
var _week_time: Label         # and when the next week's set comes
var _info: Dictionary
var _info_text: Label
var _trail: TSTrailGame       # while a team is out: the run along with it
var _trail_line: Label
var _trail_again := 0         # ticks msec: the next run waits till then
var _body: VBoxContainer
var _kind := "coins"
var _level := 0          # the level picked, of those open; 0: the card's own pick
var _team: Array = []
var _auto_team := true   # _team is the card's own pick, not yet changed by the player
var _state := ""             # what the body shows, so the tick rebuilds it only when that changes
var _time_label: Label       # the live parts of the body, updated each tick
var _bar: ProgressBar
var _send: Button
var _skip_one: Button        # while one is out: time skips and the ad's half hour
var _skip_all: Button
var _ad: Button


func build(parent: Control) -> void:
	_d = TSUI.dialog(parent, 640)
	var box: VBoxContainer = _d["box"]
	# the title, and an info button with how expeditions work
	var head := TSUI.hbox(8)
	box.add_child(head)
	head.add_child(TSUI.spacer(56, false))
	var title := TSUI.title("Expeditions", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var info := TSUI.icon_button("info", 56, TSUI.CARD)
	info.pressed.connect(_open_info)
	head.add_child(info)
	_info = TSUI.dialog(parent, 560)
	var ibox: VBoxContainer = _info["box"]
	ibox.add_child(TSUI.title("Expeditions", 36))
	_info_text = TSUI.wrap(TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 480)
	ibox.add_child(_info_text)
	var ok := TSUI.button("Got it!", TSUI.GREEN, 26, Vector2(0, 64))
	ok.pressed.connect(func() -> void: TSUI.conceal(_info["root"]))
	ibox.add_child(ok)
	_tabs = TSUI.tabs(TAB_NAMES, func(i: int) -> void: _pick(TSExpeditions.KINDS[i]))
	box.add_child(_tabs)
	for b: Button in _tabs.get_meta("buttons"):
		_dots.append(TSUI.dot(b, 22.0))
	_body = TSUI.vbox(12)
	box.add_child(_body)
	var close := TSUI.button("Close", TSUI.GREY, 24, Vector2(0, 60))
	close.pressed.connect(close_card)
	box.add_child(close)
	TSUI.juice(box)
	var tick := Timer.new()
	tick.wait_time = 1.0
	tick.autostart = true
	tick.timeout.connect(_tick)
	add_child(tick)


func is_open() -> bool:
	return (_d["root"] as Control).visible


## Opens on `kind`'s tab -- or, for "", on one that's back, else the one that's
## out, else one that can go, else the first.
func open(kind := "") -> void:
	if kind == "":
		kind = TSExpeditions.KINDS[0]
		var best := -1
		for k: String in TSExpeditions.KINDS:
			var rank := 0
			if TSExpeditions.is_back(k):
				rank = 3
			elif TSExpeditions.is_out(k):
				rank = 2
			elif TSExpeditions.is_open(k) and not TSExpeditions.eligible(TSExpeditions.best_level(k)).is_empty():
				rank = 1
			if rank > best:
				best = rank
				kind = k
	_pick(kind)
	TSUI.reveal(_d["root"], _d["panel"])


func close_card() -> void:
	_cut_run()
	TSUI.conceal(_d["root"])


## The next view picks a level and a team by itself -- until the player changes them.
func _reset_team() -> void:
	_level = 0
	_team = []
	_auto_team = true


func _pick(kind: String) -> void:
	_kind = kind
	_reset_team()
	_state = ""
	TSUI.style_tabs(_tabs, TSExpeditions.KINDS.find(kind))
	_fill()


## Locked till next season (TSProfile.expeditions_season) -- unless one went
## out before the lock, which still comes home and is collected as usual.
func _locked() -> bool:
	if TSProfile.expeditions_open():
		return false
	for k: String in TSExpeditions.KINDS:
		if TSExpeditions.is_out(k) or TSExpeditions.is_back(k):
			return false
	return true


func _state_key() -> String:
	return "%s %s %s %s %s %d %d" % [_locked(), _kind, TSExpeditions.out_kind(), TSExpeditions.is_out(_kind), TSExpeditions.is_back(_kind), TSExpeditions.levels_done(_kind), TSExpeditions.week_index()]


func _tick() -> void:
	if not is_open():
		return
	if is_instance_valid(_trail) and _trail.playing:   # a run under way is finished first, though the team is back
		if is_instance_valid(_time_label):
			_time_label.text = "Back in %s" % _dur(TSExpeditions.seconds_left(_kind))
		return
	if _state_key() != _state:
		_reset_team()
		_fill()
		return
	if _locked():
		if is_instance_valid(_time_label):
			_time_label.text = "Opens in %s" % TSUI.fmt_duration(TSProfile.seconds_until_season_reset())
		return
	_fill_header()
	if TSExpeditions.is_out(_kind) and is_instance_valid(_time_label):
		var r := TSExpeditions.run(_kind)
		var total := maxi(1, int(r["end"]) - int(r["start"]))
		_time_label.text = "Back in %s" % _dur(TSExpeditions.seconds_left(_kind))
		_bar.value = 1.0 - float(TSExpeditions.seconds_left(_kind)) / float(total)
		_update_skips()
		if is_instance_valid(_trail) and not _trail.playing:
			_next_run()


func _fill_header() -> void:
	var s := TSExpeditions.week_set()
	if is_instance_valid(_week):
		_week.text = "This week: the %s set" % str(s["name"])
		_week_time.text = "New expeditions in %s" % TSUI.fmt_duration(TSExpeditions.seconds_to_reset())
	for i in TSExpeditions.KINDS.size():
		(_dots[i] as Control).visible = TSExpeditions.is_back(TSExpeditions.KINDS[i])


func _fill() -> void:
	_state = _state_key()
	_time_label = null
	_week = null
	_week_time = null
	_cut_run()
	_trail = null
	_trail_line = null
	_bar = null
	_send = null
	_skip_one = null
	_skip_all = null
	_ad = null
	_fill_header()
	for c in _body.get_children():
		c.queue_free()
	_tabs.visible = not _locked()
	if _locked():
		_locked_view()
		return
	var kind := _kind
	var done := TSExpeditions.levels_done(kind)
	if not TSExpeditions.is_level_open(kind, _level):
		_level = TSExpeditions.best_level(kind)
	var level := _level
	var out := TSExpeditions.is_out(kind)
	if out:
		level = int(TSExpeditions.run(kind)["level"])
	# The expedition: its picture, name, levels to pick from and what it pays.
	var head := TSUI.hbox(16)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(head)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", TSUI.sb(TINTS[kind], 99, 3, 4, 10))
	badge.add_child(TSIcon.make(TSExpeditions.ICONS[kind], 76))
	head.add_child(badge)
	var hv := TSUI.vbox(4)
	head.add_child(hv)
	hv.add_child(TSUI.label(str(TSExpeditions.NAMES[kind]), 32))
	var pips := TSUI.hbox(6)
	hv.add_child(pips)
	var can_pick := not out and TSExpeditions.is_open(kind)
	for n in range(1, TSExpeditions.LEVELS + 1):
		pips.add_child(_level_button(n, n == level, n <= done, can_pick))
	pips.add_child(TSUI.label(("Lv %d again!" if level <= done else "Lv %d") % level, 22, TSUI.MUTED))
	if kind == "fuel" and not TSExpeditions.is_open(kind) and not out:
		_body.add_child(TSUI.wrap(TSUI.label("Build the Fuel Tank by the ship first -- it's one of your camp's first spots. Then dig for the fuel your ship needs this season.", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 560))
		return
	if kind == "fuel":
		_fuel_tank()
	var pay_pill := PanelContainer.new()
	var pay_sb := TSUI.sb(Color(TINTS[kind], 0.55), 99, 2, 0, 6)
	pay_sb.content_margin_left = 22
	pay_sb.content_margin_right = 22
	pay_pill.add_theme_stylebox_override("panel", pay_sb)
	pay_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(pay_pill)
	var pay := TSUI.hbox(8)
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	pay_pill.add_child(pay)
	pay.add_child(TSUI.label("Brings back", 24, TSUI.MUTED))
	pay.add_child(TSIcon.make(TSExpeditions.ICONS[kind], 36))
	pay.add_child(TSUI.label("+%s" % TSProfile.fmt_coins(TSExpeditions.reward(kind, level)), 28))
	if out:
		_out_view(kind)
	elif TSExpeditions.out_kind() != "":
		_busy_view(TSExpeditions.out_kind())
	else:
		_pick_view(kind, level)


## A level to pick: mint once brought home (it can go again), butter for the
## next one, a padlock on those not open yet, and a green ring on the one picked.
func _level_button(n: int, picked: bool, done: bool, can_pick: bool) -> Button:
	var open_now := done or TSExpeditions.is_level_open(_kind, n)
	var b := Button.new()
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	var face := TSUI.sb(TSUI.MINT if done else (TSUI.BUTTER if open_now else TSUI.GREY), 99, 6 if picked else 2, 0, 0)
	if picked:
		face.border_color = Color(0.3, 0.7, 0.36)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, face)
	var mark: Control = TSUI.label(str(n), 26, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER) if open_now else TSIcon.make("lock", 26)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(mark)
	b.add_child(middle)
	b.disabled = not (open_now and can_pick)
	b.pressed.connect(func() -> void:
		TSSfx.play("tap")
		if n != _level:
			_reset_team()
			_level = n
			_fill())
	return b


## Not open yet: a padlocked flag, when they open, and what they'll bring.
func _locked_view() -> void:
	var pic := TSIcon.make("lock", 96)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(pic)
	_body.add_child(TSUI.label("Opens next season!", 32, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	_time_label = TSUI.label("Opens in %s" % TSUI.fmt_duration(TSProfile.seconds_until_season_reset()), 24, TSUI.CORAL, HORIZONTAL_ALIGNMENT_CENTER)
	_body.add_child(_time_label)
	_body.add_child(TSUI.wrap(TSUI.label("Send your critters off on expeditions to bring back coins, building materials and fuel for your ship -- and build the Fuel Tank to store it.", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 560))


## The tank: how much fuel there is, out of what the season's trophy needs.
func _fuel_tank() -> void:
	var card := TSUI.card(Color(1.0, 0.95, 0.86), 20, 12, 3)
	_body.add_child(card)
	var v := TSUI.vbox(6)
	card.add_child(v)
	var row := TSUI.hbox(8)
	v.add_child(row)
	row.add_child(TSUI.label("Fuel tank", 24))
	row.add_child(TSUI.spacer(0, true))
	row.add_child(TSUI.label("%s / %s" % [TSProfile.fmt_coins(mini(TSProfile.fuel, TSExpeditions.FUEL_GOAL)), TSProfile.fmt_coins(TSExpeditions.FUEL_GOAL)], 24))
	var bar := TSUI.bar(Color(1.0, 0.62, 0.25), 22)
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = TSExpeditions.fuel_fraction()
	v.add_child(bar)
	var days := TSProfile.days_to_voyage()
	var text := "Full! The ship is fuelled for this season." if TSExpeditions.fuel_full() else "Fill it before lift-off in %d day%s to win this season's trophy. Fuel doesn't carry over to the next planet." % [days, "" if days == 1 else "s"]
	v.add_child(TSUI.wrap(TSUI.label(text, 20, TSUI.MUTED), 540))


## Out: the team, and the time left -- or, back, Collect.
func _out_view(kind: String) -> void:
	var r := TSExpeditions.run(kind)
	if TSExpeditions.is_back(kind):
		var team := TSUI.hbox(10)
		team.alignment = BoxContainer.ALIGNMENT_CENTER
		_body.add_child(team)
		for c in r["critters"]:
			team.add_child(TSIcon.make("critter", 84, int(c)))
		_body.add_child(TSUI.label("They're back!", 30, TSFX.COL_GAIN, HORIZONTAL_ALIGNMENT_CENTER))
		var go := TSUI.button("Collect", TSUI.GREEN, 30, Vector2(0, 76))
		go.pressed.connect(_collect)
		_body.add_child(go)
		TSUI.juice(go)
		return
	# Out on the trail: run along with the team (TSTrailGame).
	_trail = TSTrailGame.new()
	_trail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_trail.setup(kind, r["critters"])
	_trail.started.connect(_on_trail_started)
	_trail.picked.connect(_on_trail_picked)
	_trail.finished.connect(_on_trail_over)
	_body.add_child(_trail)
	_trail_line = _pill(TSUI.BUTTER, 22)
	_body.add_child(_trail_line)
	_next_run()
	# when they're back: a clock, the time left, and a bar filling up
	var when := TSUI.card(Color(1.0, 0.98, 0.93), 22, 12, 3)
	_body.add_child(when)
	var wh := TSUI.hbox(12)
	when.add_child(wh)
	var clock := TSIcon.make("clock", 48)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wh.add_child(clock)
	var wv := TSUI.vbox(6)
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wh.add_child(wv)
	_time_label = TSUI.label("", 26)
	wv.add_child(_time_label)
	_bar = TSUI.bar(TSUI.MINT, 20)
	_bar.max_value = 1.0
	_bar.step = 0.0
	wv.add_child(_bar)
	# Speed it up: time skips, a minute off each -- one, or as many as it takes --
	# and a rewarded ad's half hour.
	var skips := TSUI.hbox(12)
	_body.add_child(skips)
	_skip_one = TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	_skip_one.pressed.connect(func() -> void: _use_skips(1))
	skips.add_child(_skip_one)
	_skip_all = TSUI.with_icon(TSUI.expand(TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)) as Button, "skip")
	_skip_all.pressed.connect(func() -> void: _use_skips(TSExpeditions.skips_to_finish(_kind)))
	skips.add_child(_skip_all)
	_ad = TSUI.button("", TSUI.SKY, 22, Vector2(0, 64), 4)
	TSUI.ad_icon(_ad)
	_ad.pressed.connect(_on_ad)
	_body.add_child(_ad)
	var left := TSProfile.ad_rewards_left("expedition")
	_ad.visible = left > 0
	_ad.text = TSAdReward.text("-30 min  (%d left today)" % left)
	TSUI.juice(skips)
	TSUI.juice(_ad)
	_tick()


## Another expedition's out: one at a time. Its team, and a button over to it.
func _busy_view(other: String) -> void:
	var card := TSUI.card(Color(0.95, 0.93, 1.0), 22, 14, 0)
	_body.add_child(card)
	var v := TSUI.vbox(8)
	card.add_child(v)
	var team := TSUI.hbox(8)
	team.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(team)
	for c in TSExpeditions.run(other)["critters"]:
		team.add_child(TSIcon.make("critter", 72, int(c)))
	var back := TSExpeditions.is_back(other)
	var text := ("Your team is back from the %s! Collect it to send the next one." if back else "Your team is out on the %s. One expedition at a time!") % TSLang.t(str(TSExpeditions.NAMES[other]))
	v.add_child(TSUI.wrap(TSUI.label(text, 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 540))
	var go := TSUI.button("Collect" if back else "See them", TSUI.GREEN if back else TSUI.SKY, 28, Vector2(0, 72))
	go.pressed.connect(func() -> void:
		TSSfx.play("tap")
		_pick(other))
	_body.add_child(go)
	TSUI.juice(go)


## Not out: the week's critters to pick a team from, how long it'll take, and Send.
func _pick_view(kind: String, level: int) -> void:
	var s := TSExpeditions.week_set()
	var wk := TSUI.card(Color(0.95, 0.93, 1.0), 20, 10, 0)
	_body.add_child(wk)
	var wv := TSUI.vbox(0)
	wk.add_child(wv)
	_week = TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	wv.add_child(_week)
	var wt := TSUI.hbox(6)
	wt.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.add_child(wt)
	wt.add_child(TSIcon.make("clock", 24))
	_week_time = TSUI.label("", 20, TSUI.MUTED)
	wt.add_child(_week_time)
	_fill_header()
	if _auto_team:
		_team = TSExpeditions.eligible(level).slice(0, TSExpeditions.MAX_TEAM)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(grid)
	for c: int in s["critters"]:
		grid.add_child(_tile(c, level))
	_time_label = _pill(Color(1.0, 0.98, 0.93), 24)
	_body.add_child(_time_label)
	_send = TSUI.button("Send", TSUI.GREEN, 30, Vector2(0, 76))
	_send.pressed.connect(_on_send)
	_body.add_child(_send)
	TSUI.juice(_send)
	_update_send(level)


func _tile(c: int, level: int) -> Control:
	var why := TSExpeditions.block(c, level)
	var picked := _team.has(c)
	var b := Button.new()
	b.custom_minimum_size = TILE
	b.focus_mode = Control.FOCUS_NONE
	var face := TSUI.sb(Color(0.86, 0.96, 0.86) if picked else (TSUI.CARD if why == "" else Color(0.92, 0.9, 0.9)), 20, 5 if picked else 3, 3, 6)
	face.border_color = Color(0.3, 0.7, 0.36) if picked else TSUI.INK
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, face)
	var v := TSUI.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var icon := TSIcon.make("critter", 80, c)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.silhouette = why == "locked"
	if why != "" and why != "locked":
		icon.modulate = Color(1, 1, 1, 0.5)
	v.add_child(icon)
	var text: String = {"": "Lv %d" % TSProfile.critter_level_of(c), "locked": "Not owned", "level": "Lv %d" % TSProfile.critter_level_of(c), "away": "Away", "building": "Building"}[why]
	var l := TSUI.label(text, 20, TSUI.RED_DOT if why == "level" else (TSUI.MUTED if why != "" else TSUI.INK), HORIZONTAL_ALIGNMENT_CENTER)
	TSLang.fit(l, TILE.x - 14.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	if picked:   # a tick in the corner
		var tick := PanelContainer.new()
		tick.add_theme_stylebox_override("panel", TSUI.sb(Color(0.3, 0.7, 0.36), 99, 3, 0, 3))
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ck := TSIcon.make("check", 22)
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.add_child(ck)
		tick.position = Vector2(TILE.x - 26, -8)
		b.add_child(tick)
	b.pressed.connect(func() -> void:
		if why != "":
			TSSfx.play("tap")
			return
		_auto_team = false
		if _team.has(c):
			_team.erase(c)
		elif _team.size() < TSExpeditions.MAX_TEAM:
			_team.append(c)
		else:
			return
		TSSfx.play("tap")
		_fill())
	return b


func _update_send(level: int) -> void:
	if _team.is_empty():
		_time_label.text = "Pick who goes" if not TSExpeditions.eligible(level).is_empty() else "No %s critters at Lv %d free this week" % [str(TSExpeditions.week_set()["name"]), level]
	else:
		_time_label.text = "Takes %s" % _dur(TSExpeditions.duration(level, _team))
	_send.disabled = TSExpeditions.send_block(_kind, _team, _level) != ""
	TSUI.restyle(_send, TSUI.GREEN if not _send.disabled else TSUI.GREY)


func _on_send() -> void:
	if not TSExpeditions.send(_kind, _team, _level):
		return
	TSSfx.play("upgrade")
	_reset_team()
	_fill()


func _collect() -> void:
	var kind := _kind
	var paid := TSExpeditions.collect(kind)
	if paid <= 0:
		return
	TSSfx.play("coin")
	_reset_team()
	_fill()
	collected.emit(kind, paid)


## "45m", "1h 05m", "1m 30s" under two minutes: how long an expedition takes.
static func _dur(seconds: int) -> String:
	if seconds < 120:
		return "%dm %02ds" % [seconds / 60, seconds % 60] if seconds >= 60 else "%ds" % seconds
	if seconds < 3600:
		return "%dm" % ceili(seconds / 60.0)
	return "%dh %02dm" % [seconds / 3600, (seconds % 3600) / 60]


## The skip buttons for the time left: "Skip 1 min", and "Use N to finish" (or
## "Use all N" when short), with how many skips there are.
func _update_skips() -> void:
	if not is_instance_valid(_skip_one):
		return
	var have := TSProfile.time_skips
	var need := TSExpeditions.skips_to_finish(_kind)
	TSUI.set_icon_text(_skip_one, "Skip 1 min  (%d)" % have)
	_skip_one.disabled = have <= 0
	TSUI.set_icon_text(_skip_all, ("Use %d to finish" % need) if have >= need else ("Use all %d" % have))
	_skip_all.disabled = mini(need, have) <= 0 or need <= 1


func _use_skips(n: int) -> void:
	if TSExpeditions.use_skips(_kind, n) <= 0:
		return
	TSSfx.play("coin")
	TSFX.sparkle_burst(get_parent() as Control, _skip_all if n > 1 else _skip_one)
	_tick()


## The rewarded ad: half an hour off the expedition out.
func _on_ad() -> void:
	var kind := _kind
	if TSProfile.ad_rewards_left("expedition") <= 0 or not TSExpeditions.is_out(kind) or TSExpeditions.is_back(kind):
		return
	TSAdReward.watch(get_parent() as Control, _ad, func() -> void:
		if TSExpeditions.ad_skip(kind):
			TSProfile.use_ad_reward("expedition"),
	func() -> void:
		TSSfx.play("coin")
		if is_instance_valid(_ad):
			TSFX.sparkle_burst(get_parent() as Control, _ad)
		_state = ""
		_tick(), "expedition_speedup")


## A line of text in a rounded pill, centred.
func _pill(color: Color, px: int) -> Label:
	var l := TSUI.label("", px, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_stylebox_override("normal", TSUI.sb(color, 99, 2, 0, 14))
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


## How expeditions work: this week's set, who can go, and the trail.
func _open_info() -> void:
	var s := TSExpeditions.week_set()
	var level := maxi(_level, 1)
	_info_text.text = "\n\n".join([
		TSLang.t("Send up to %d %s critters at Lv %d or higher. More critters, and higher levels, get back sooner." % [TSExpeditions.MAX_TEAM, str(s["name"]), level]),
		TSLang.t("Finish a level to open the next one. Tap any level you've finished to send a team again, as often as you like. Levels start over each week."),
		TSLang.t("While a team is out, tap the trail to run along with it: tap to hop, hold to jump higher, clear the rocks and logs, pick up what it's out for, and make it to the finish line in 30 seconds. It gets harder as you go! %d runs every 4 hours." % TSExpeditions.TRAIL_ROUNDS),
	])
	TSSfx.play("tap")
	TSUI.reveal(_info["root"], _info["panel"])


# -- the trail ---------------------------------------------------------------------

## The next run, ready for its first tap -- or, with none left, the team
## jogging on the spot and when to come back.
func _next_run() -> void:
	if not is_instance_valid(_trail) or _trail.playing or Time.get_ticks_msec() < _trail_again:
		return
	if TSExpeditions.trail_open(_kind):
		if not _trail.waiting:
			_trail.ready_up()
	elif not _trail.waiting:
		_trail.idle()
	_refresh_trail_line()


func _refresh_trail_line() -> void:
	if not is_instance_valid(_trail_line):
		return
	var what := TSLang.t({"coins": "coins", "materials": "materials", "fuel": "fuel"}[_kind])
	if _trail.playing:
		_trail_line.text = "+%s %s" % [TSProfile.fmt_coins(_trail_paid), what]
	elif TSExpeditions.trail_left() <= 0:
		_trail_line.text = TSLang.t("Come back in %s for more runs!") % TSShipScene._short_time(TSExpeditions.trail_wait())
	else:
		_trail_line.text = TSLang.t("Tap to hop, hold to jump high! Runs left: %s") % ("%d/%d" % [TSExpeditions.trail_left(), TSExpeditions.TRAIL_ROUNDS])


var _trail_paid := 0


## The run's first tap: only now is it used.
func _on_trail_started() -> void:
	if not TSExpeditions.start_trail(_kind):
		_trail.stop()
		_trail.idle()
	_trail_paid = 0
	_refresh_trail_line()


func _on_trail_picked(_total: int) -> void:
	_trail_paid += TSExpeditions.trail_pay(_kind)
	_refresh_trail_line()


## A run left half way (the card closed, another tab): it ends there, and what
## it picked up is saved and shown on Home.
func _cut_run() -> void:
	if not is_instance_valid(_trail):
		return
	var going := _trail.playing
	_trail.stop()
	if going:
		TSExpeditions.end_trail(_trail.kind, _trail.total)
		if _trail_paid > 0:
			collected.emit(_trail.kind, _trail_paid)


func _on_trail_over(total: int) -> void:
	TSExpeditions.end_trail(_kind, total)
	if is_instance_valid(_trail_line):
		_trail_line.text = "+%s %s" % [TSProfile.fmt_coins(_trail_paid), TSLang.t({"coins": "coins", "materials": "materials", "fuel": "fuel"}[_kind])]
	if _trail_paid > 0:
		collected.emit(_kind, _trail_paid)   # Home's pills catch up
	_trail_again = Time.get_ticks_msec() + 1600
	get_tree().create_timer(1.65).timeout.connect(_next_run)
