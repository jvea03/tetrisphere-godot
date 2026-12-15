class_name TSExpeditionCard
extends Node

## Home's Expeditions pop-up (TSExpeditions), opened from the flag by the ship
## or the fuel tank: this week's set, a tab for each expedition -- coins,
## materials, fuel -- and on each its level, what it pays, and either the
## team picker and Send, the team out with the time left, or Collect.

## An expedition came home: `kind` paid `amount`.
signal collected(kind: String, amount: int)

const TAB_NAMES := ["Coins", "Materials", "Fuel"]
const TILE := Vector2(118, 150)

var _d: Dictionary
var _tabs: PanelContainer
var _dots: Array = []
var _week: Label
var _body: VBoxContainer
var _kind := "coins"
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
	box.add_child(TSUI.title("Expeditions", 40))
	_week = TSUI.wrap(TSUI.label("", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 560)
	box.add_child(_week)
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


## Opens on `kind`'s tab -- or, for "", on one that's back, else one that
## can go, else the first.
func open(kind := "") -> void:
	if kind == "":
		kind = TSExpeditions.KINDS[0]
		for k: String in TSExpeditions.KINDS:
			if TSExpeditions.is_back(k):
				kind = k
				break
		if not TSExpeditions.is_back(kind):
			for k: String in TSExpeditions.KINDS:
				if TSExpeditions.is_open(k) and not TSExpeditions.is_out(k) and not TSExpeditions.all_done(k) and not TSExpeditions.eligible(TSExpeditions.next_level(k)).is_empty():
					kind = k
					break
	_pick(kind)
	TSUI.reveal(_d["root"], _d["panel"])


func close_card() -> void:
	TSUI.conceal(_d["root"])


## The next view picks a team by itself -- until the player changes it.
func _reset_team() -> void:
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
	return "%s %s %s %s %d %d" % [_locked(), _kind, TSExpeditions.is_out(_kind), TSExpeditions.is_back(_kind), TSExpeditions.levels_done(_kind), TSExpeditions.week_index()]


func _tick() -> void:
	if not is_open():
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


func _fill_header() -> void:
	var s := TSExpeditions.week_set()
	_week.text = "This week's team: the %s set. New expeditions in %s." % [str(s["name"]), TSUI.fmt_duration(TSExpeditions.seconds_to_reset())]
	for i in TSExpeditions.KINDS.size():
		(_dots[i] as Control).visible = TSExpeditions.is_back(TSExpeditions.KINDS[i])


func _fill() -> void:
	_state = _state_key()
	_time_label = null
	_bar = null
	_send = null
	_skip_one = null
	_skip_all = null
	_ad = null
	_fill_header()
	for c in _body.get_children():
		c.queue_free()
	_tabs.visible = not _locked()
	_week.visible = _tabs.visible
	if _locked():
		_locked_view()
		return
	var kind := _kind
	var done := TSExpeditions.levels_done(kind)
	var level := mini(TSExpeditions.next_level(kind), TSExpeditions.LEVELS)
	var out := TSExpeditions.is_out(kind)
	if out:
		level = int(TSExpeditions.run(kind)["level"])
	# The expedition: its picture, name, level pips and what it pays.
	var head := TSUI.hbox(16)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(head)
	head.add_child(TSIcon.make(TSExpeditions.ICONS[kind], 84))
	var hv := TSUI.vbox(4)
	head.add_child(hv)
	hv.add_child(TSUI.label(str(TSExpeditions.NAMES[kind]), 32))
	var pips := TSUI.hbox(6)
	hv.add_child(pips)
	for n in TSExpeditions.LEVELS:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(30, 14)
		var col := TSUI.MINT if n < done else (TSUI.BUTTER if n == level - 1 and not TSExpeditions.all_done(kind) else TSUI.GREY)
		pip.add_theme_stylebox_override("panel", TSUI.sb(col, 99, 2, 0, 0))
		pips.add_child(pip)
	pips.add_child(TSUI.label("Lv %d" % level if not TSExpeditions.all_done(kind) else "All done!", 22, TSUI.MUTED))
	if kind == "fuel" and not TSExpeditions.is_open(kind) and not out:
		_body.add_child(TSUI.wrap(TSUI.label("Build the Fuel Tank by the ship first -- it's one of your camp's first spots. Then dig for the fuel your ship needs this season.", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 560))
		return
	if kind == "fuel":
		_fuel_tank()
	if TSExpeditions.all_done(kind) and not out:
		_body.add_child(TSUI.wrap(TSUI.label("All %d levels done this week! New expeditions in %s." % [TSExpeditions.LEVELS, TSUI.fmt_duration(TSExpeditions.seconds_to_reset())], 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER), 560))
		return
	var pay := TSUI.hbox(8)
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(pay)
	pay.add_child(TSUI.label("Brings back", 24, TSUI.MUTED))
	pay.add_child(TSIcon.make(TSExpeditions.ICONS[kind], 36))
	pay.add_child(TSUI.label("+%s" % TSProfile.fmt_coins(TSExpeditions.reward(kind, level)), 28))
	if out:
		_out_view(kind)
	else:
		_pick_view(kind, level)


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
	row.add_child(TSUI.label("%d / %d" % [mini(TSProfile.fuel, TSExpeditions.FUEL_GOAL), TSExpeditions.FUEL_GOAL], 24))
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
	var team := TSUI.hbox(10)
	team.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(team)
	for c in r["critters"]:
		team.add_child(TSIcon.make("critter", 84, int(c)))
	if TSExpeditions.is_back(kind):
		_body.add_child(TSUI.label("They're back!", 30, TSFX.COL_GAIN, HORIZONTAL_ALIGNMENT_CENTER))
		var go := TSUI.button("Collect", TSUI.GREEN, 30, Vector2(0, 76))
		go.pressed.connect(_collect)
		_body.add_child(go)
		TSUI.juice(go)
		return
	_bar = TSUI.bar(TSUI.MINT, 22)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_body.add_child(_bar)
	_time_label = TSUI.label("", 26, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_body.add_child(_time_label)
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


## Not out: the week's critters to pick a team from, how long it'll take, and Send.
func _pick_view(kind: String, level: int) -> void:
	var s := TSExpeditions.week_set()
	_body.add_child(TSUI.wrap(TSUI.label("Send up to %d %s critters at Lv %d or higher. More critters, and higher levels, get back sooner." % [TSExpeditions.MAX_TEAM, str(s["name"]), level], 20, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 560))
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
	_time_label = TSUI.label("", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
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
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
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
	_send.disabled = TSExpeditions.send_block(_kind, _team) != ""
	TSUI.restyle(_send, TSUI.GREEN if not _send.disabled else TSUI.GREY)


func _on_send() -> void:
	if not TSExpeditions.send(_kind, _team):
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
