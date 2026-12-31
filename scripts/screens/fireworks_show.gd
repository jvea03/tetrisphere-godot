extends TSScreen

## The season's bonus game (TSBonusGame): this is New Year's Fireworks Show, and
## the other seasons' screens extend it (candy_catch.gd) with their own words,
## game, backdrop and fanfare. From
## PLAY on Home or straight after a level (it waits between two, like a
## challenge). Collect goes on to the next level (or Home after the first show,
## which is played from its tile there). A
## card with how it goes and what each star takes, then thirty seconds of
## linking rockets by colour over the camp's hills (TSFireworksGame), the
## player's critters watching, and the stars and their coins at the end.
## Leaving early pays the stars earned so far.

const CREW := 5
const CREW_SIZE := 92.0

var game: Control
var _back: Control
var _crew: Array[TSIcon] = []
var _hop: Array[float] = []
var _card: Control             # the start card
var _start_btn: Button
var _wait_label: Label
var _hud: Control
var _bar: ProgressBar
var _stars: Array[TSIcon] = []
var _ticks: Control
var _time_label: Label
var _result: Dictionary
var _coins := 0
var _running := false          # a show is on, not yet paid
var _first := false            # the player's first show, from the Home tile: back to Home after
var _tick := 0.0
var _cheering := false         # the fanfare at the end: everyone hopping and cheering
var _flash := 0.0              # the sky lit by the last burst, fading
var _flash_colour := 0


func build() -> void:
	TSProfile.ensure_loaded()
	_back = Control.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	add_child(_back)
	move_child(_back, 1)
	_build_crew()
	game = _make_game()
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	game.popped_one.connect(_on_popped)
	game.finished.connect(_on_finished)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE   # till a show is on
	add_child(game)
	move_child(game, _margin.get_index())   # under the header, over the crew
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_header(words()["title"], true)
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_card()
	resized.connect(_layout)
	_layout.call_deferred()


## Everything this game says.
func words() -> Dictionary:
	return {
		"game": "fireworks", "title": "Fireworks Show", "ribbon": "Light up the sky!", "go": "Start the show!",
		"how": "Swipe through 3 or more fireworks of the same color, then let go to set them off!",
		"ace": "Set off every single one for an Ace: 2 bonus stars!",
		"later": "The next show comes after a few more levels!", "over": "The New Year is here. See you next time!",
		"good": "What a show!", "count": "%d of %d fireworks",
	}


func _make_game() -> Control:
	return TSFireworksGame.new()


func _make_demo() -> Control:
	return Demo.new()


## One burst of the fanfare, in colour number `c`.
func _burst(at: Vector2, c: int) -> void:
	game._show._burst_firework(at, TSFireworks.FIREWORK_COLOURS[c], ["ring", "palm", "willow", "heart", "ring"][c])


## What an Ace writes across the sky.
func _salute() -> void:
	game.salute()


# -- the night ------------------------------------------------------------------

func _ground() -> float:
	return size.y - 190.0 - TSUI.safe_bottom()


func _layout() -> void:
	if not is_instance_valid(game):
		return
	var g := _ground()
	var top := TSUI.safe_top() + 250.0
	var wide := minf(size.x - TSUI.safe_left() - TSUI.safe_right(), MAX_COLUMN)
	game.sky = Rect2((size.x - wide) * 0.5 + 56.0, top, wide - 112.0, maxf(g - 130.0 - top, 260.0))
	game.ground = g + 30.0
	for k in _crew.size():
		var x := size.x * 0.5 + (k - (_crew.size() - 1) * 0.5) * minf(size.x / (_crew.size() + 0.6), 150.0)
		_crew[k].size = Vector2(CREW_SIZE, CREW_SIZE)
		_crew[k].position = Vector2(x - CREW_SIZE * 0.5, g + 2.0 + (14.0 if k % 2 == 0 else 34.0))
		_crew[k].set_meta("y", _crew[k].position.y)
	_back.queue_redraw()


## The hills, back to front: {base above the ground, wave height, waves across, phase, colour}.
const HILLS := [[118.0, 22.0, 1.3, 2.4, Color(0.25, 0.20, 0.46)], [62.0, 26.0, 1.0, 0.4, Color(0.33, 0.25, 0.52)], [8.0, 18.0, 1.4, 2.0, Color(0.24, 0.19, 0.42)]]
const SKY_TOP := Color(0.07, 0.08, 0.24)
const SKY_MID := Color(0.19, 0.15, 0.42)
const SKY_LOW := Color(0.55, 0.34, 0.60)


func _hill_y(band: Array, x: float) -> float:
	return _ground() - float(band[0]) + sin(x / maxf(size.x, 1.0) * TAU * float(band[2]) + float(band[3])) * float(band[1])


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var g := _ground()
	var t := Time.get_ticks_msec() / 1000.0
	var mid := g * 0.55
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, mid), Vector2(0, mid)]), PackedColorArray([SKY_TOP, SKY_TOP, SKY_MID, SKY_MID]))
	_back.draw_polygon(PackedVector2Array([Vector2(0, mid), Vector2(w, mid), Vector2(w, h), Vector2(0, h)]), PackedColorArray([SKY_MID, SKY_MID, SKY_LOW, SKY_LOW]))
	if _flash > 0.0:   # the sky lighting up with each burst
		_back.draw_rect(Rect2(0, 0, w, h), Color(TSFireworksGame.COLOURS[_flash_colour], 0.16 * _flash))
	# Stars, twinkling, and a few big sparkly ones.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for k in 80:
		var p := Vector2(rng.randf() * w, rng.randf() * g * 0.82)
		var tw := 0.55 + 0.45 * sin(t * rng.randf_range(1.2, 3.2) + k)
		var a := rng.randf_range(0.3, 0.85) * (1.0 - 0.6 * p.y / g)
		if k % 13 == 0:
			var arm := 6.0 + 3.0 * tw
			_back.draw_line(p - Vector2(arm, 0), p + Vector2(arm, 0), Color(1.0, 0.97, 0.86, a * tw), 2.0, true)
			_back.draw_line(p - Vector2(0, arm), p + Vector2(0, arm), Color(1.0, 0.97, 0.86, a * tw), 2.0, true)
		_back.draw_circle(p, rng.randf_range(1.0, 2.4), Color(1.0, 0.97, 0.88, a * tw), true, -1.0, true)
	# The moon, small and soft up in the corner, out of the show's way.
	var moon := Vector2(w - 70.0 - TSUI.safe_right(), TSUI.safe_top() + 226.0)
	TSShipScene.glow(_back, moon, 90.0, Color(1.0, 0.93, 0.74), 0.22)
	_back.draw_colored_polygon(TSFireworksGame.mark_points("moon", moon, 26.0), Color(1.0, 0.95, 0.80, 0.9))
	# A warm glow along the horizon.
	var glow_top := g - 260.0
	_back.draw_polygon(PackedVector2Array([Vector2(0, glow_top), Vector2(w, glow_top), Vector2(w, g), Vector2(0, g)]),
		PackedColorArray([Color(1.0, 0.62, 0.62, 0.0), Color(1.0, 0.62, 0.62, 0.0), Color(1.0, 0.66, 0.6, 0.3), Color(1.0, 0.66, 0.6, 0.3)]))
	for i in HILLS.size():
		var band: Array = HILLS[i]
		var edge := PackedVector2Array()
		for k in 41:
			var x := w * k / 40.0
			edge.append(Vector2(x, _hill_y(band, x)))
		if i == 0:
			_draw_pines(band)
		if i == 1:
			_draw_cabins(band, t)
		var pts := edge.duplicate()
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		_back.draw_colored_polygon(pts, band[4])
		_back.draw_polyline(edge, TSUI.INK, 4.0, true)
	_draw_lights(t)
	_draw_shadows()


## A soft shadow under each critter.
func _draw_shadows() -> void:
	for ic in _crew:
		var foot := ic.position + Vector2(ic.size.x * 0.5, ic.size.y * 0.92)
		var lift := float(ic.get_meta("y", ic.position.y)) - ic.position.y
		var sq := 1.0 - lift / 60.0
		_back.draw_set_transform(Vector2(foot.x, float(ic.get_meta("y", ic.position.y)) + ic.size.y * 0.92), 0.0, Vector2(1.0, 0.28))
		_back.draw_circle(Vector2.ZERO, 34.0 * sq, Color(0.08, 0.05, 0.18, 0.35 * sq), true, -1.0, true)
		_back.draw_set_transform(Vector2.ZERO)


## Pines along the far hill, dark against the glow.
func _draw_pines(band: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := -10.0
	while x < size.x + 20.0:
		var base := _hill_y(band, x) + 8.0
		var tall := rng.randf_range(36.0, 62.0)
		var half := tall * 0.34
		var c: Color = (band[4] as Color).darkened(0.12)
		for tier in 3:
			var top := base - tall * (1.0 - tier * 0.22) - 6.0
			var low := base - tall * (0.42 - tier * 0.2)
			var wide := half * (0.7 + tier * 0.3)
			var tri := PackedVector2Array([Vector2(x, top), Vector2(x + wide, low), Vector2(x - wide, low)])
			_back.draw_colored_polygon(tri, c)
			_back.draw_polyline(PackedVector2Array([tri[1], tri[0], tri[2]]), TSUI.INK, 3.0, true)
		x += rng.randf_range(26.0, 64.0) if rng.randf() > 0.25 else rng.randf_range(90.0, 140.0)


## The camp's cabins on the middle hill, their windows lit.
func _draw_cabins(band: Array, t: float) -> void:
	for spot: Array in [[0.10, 1.35, Color(0.93, 0.54, 0.50)], [0.23, 1.1, Color(0.56, 0.70, 0.93)], [0.78, 1.25, Color(0.98, 0.78, 0.42)], [0.91, 1.0, Color(0.62, 0.84, 0.62)]]:
		var x := size.x * float(spot[0])
		var s := float(spot[1])
		var base := _hill_y(band, x) + 2.0
		var wide := 50.0 * s
		var wall := 34.0 * s
		var body := Rect2(x - wide * 0.5, base - wall, wide, wall + 10.0)
		var roof := PackedVector2Array([Vector2(x - wide * 0.66, body.position.y + 2), Vector2(x, body.position.y - 26.0 * s), Vector2(x + wide * 0.66, body.position.y + 2)])
		var chimney := Rect2(x + wide * 0.18, body.position.y - 24.0 * s, 9.0 * s, 16.0 * s)
		_back.draw_rect(chimney.grow(2.0), TSUI.INK)
		_back.draw_rect(chimney, Color(0.44, 0.34, 0.50))
		_back.draw_rect(body.grow(2.0), TSUI.INK)
		_back.draw_rect(body, Color(0.40, 0.31, 0.50))
		_back.draw_colored_polygon(roof, spot[2] as Color)
		_back.draw_polyline(roof, TSUI.INK, 4.0, true)
		var win := Rect2(x - 8.0 * s, base - wall * 0.72, 16.0 * s, 14.0 * s)
		var warm := 0.85 + 0.15 * sin(t * 2.0 + x)
		TSShipScene.glow(_back, win.get_center(), 30.0 * s, Color(1.0, 0.82, 0.4), 0.45 * warm)
		_back.draw_rect(win.grow(2.0), TSUI.INK)
		_back.draw_rect(win, Color(1.0, 0.86, 0.48) * Color(warm, warm, warm))


## A string of party lights across the front hill, blinking in the show's colours.
func _draw_lights(t: float) -> void:
	var band: Array = HILLS[2]
	var posts := [0.04, 0.35, 0.65, 0.96]
	var tops: Array[Vector2] = []
	for p: float in posts:
		var x := size.x * p
		var foot := _hill_y(band, x) + 6.0
		var top := Vector2(x, foot - 62.0)
		_back.draw_line(Vector2(x, foot), top, TSUI.INK, 8.0, true)
		_back.draw_line(Vector2(x, foot), top + Vector2(0, 2), Color(0.58, 0.44, 0.40), 4.0, true)
		tops.append(top)
	var bulb := 0
	for i in tops.size() - 1:
		var a := tops[i]
		var b := tops[i + 1]
		var rope := PackedVector2Array()
		for k in 17:
			var f := k / 16.0
			rope.append(a.lerp(b, f) + Vector2(0.0, sin(f * PI) * 26.0))
		_back.draw_polyline(rope, TSUI.INK, 3.0, true)
		for k in range(2, 16, 2):
			var p := rope[k] + Vector2(0, 7)
			var c: Color = TSFireworksGame.COLOURS[bulb % TSFireworksGame.COLOURS.size()]
			var on := sin(t * 2.2 + bulb * 1.7) > -0.4
			if on:
				TSShipScene.glow(_back, p, 20.0, c, 0.55)
			_back.draw_circle(p, 7.5, TSUI.INK, true, -1.0, true)
			_back.draw_circle(p, 5.0, c if on else c.darkened(0.45), true, -1.0, true)
			_back.draw_circle(p + Vector2(-1.5, -1.5), 1.6, Color(1, 1, 1, 0.8 if on else 0.3), true, -1.0, true)
			bulb += 1


func _build_crew() -> void:
	var owned: Array = range(TSProfile.critter_unlocked.size()).filter(func(c: int) -> bool: return TSProfile.is_critter_unlocked(c))
	owned.shuffle()
	if not owned.has(TSProfile.avatar()):
		owned.push_front(TSProfile.avatar())
	else:
		owned.erase(TSProfile.avatar())
		owned.push_front(TSProfile.avatar())
	owned = owned.slice(0, CREW)
	for c: int in owned:
		var ic := TSIcon.make("critter", CREW_SIZE, c)
		add_child(ic)
		move_child(ic, _back.get_index() + 1)
		_crew.append(ic)
		_hop.append(0.0)


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_back.queue_redraw()
	var t := Time.get_ticks_msec() / 1000.0
	if _cheering:   # hopping again as soon as they land, out of step
		for k in _crew.size():
			if _hop[k] <= 0.0 and randf() < delta * 4.0:
				_hop[k] = 1.0
	for k in _crew.size():
		if _hop[k] > 0.0:
			_hop[k] = maxf(_hop[k] - delta * 2.6, 0.0)
			_crew[k].position.y = float(_crew[k].get_meta("y", 0.0)) - absf(sin(_hop[k] * PI)) * 30.0
		_crew[k].pivot_offset = Vector2(CREW_SIZE * 0.5, CREW_SIZE)
		_crew[k].rotation = sin(t * 1.6 + k * 1.3) * 0.06   # swaying along, looking up
	if _running:
		_time_label.text = str(ceili(game.seconds_left()))
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		if _card.visible:
			_refresh_card()


# -- the top of the show -----------------------------------------------------------

func _build_hud() -> void:
	_hud = TSUI.card(TSUI.CARD, 24, 14, 4)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := TSUI.hbox(14)
	_hud.add_child(row)
	row.add_child(TSIcon.make(TSBonusGame.GAMES[words()["game"]]["icon"], 52))
	# The share set off so far, a star over the place each one is won.
	var mid := TSUI.vbox(2)
	TSUI.expand(mid)
	_ticks = Control.new()
	_ticks.custom_minimum_size = Vector2(0, 38)
	mid.add_child(_ticks)
	_bar = TSUI.bar(TSUI.GOLD, 22)
	_bar.max_value = 1.0
	mid.add_child(_bar)
	row.add_child(mid)
	for k in 4:
		var s := TSIcon.make("star" if k < 3 else "crown", 36)
		_ticks.add_child(s)
		_stars.append(s)
	_ticks.resized.connect(func() -> void:
		for k in 4:
			var at: float = TSBonusGame.THRESHOLDS[k] if k < 3 else 1.0
			_stars[k].size = Vector2(36, 36)
			_stars[k].position = Vector2(clampf(_ticks.size.x * at - 18.0, 0.0, _ticks.size.x - 36.0), 0.0))
	var clock := TSUI.pill("30", TSUI.BUTTER, 32)
	clock.custom_minimum_size = Vector2(84, 0)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_label = clock.get_meta("label")
	row.add_child(clock)
	_hud.visible = false
	content.add_child(_hud)
	_light_stars(0)


func _light_stars(n: int) -> void:
	for k in 4:
		var on := n > k
		if on and _stars[k].modulate.a < 1.0:
			_stars[k].pivot_offset = _stars[k].size * 0.5
			_stars[k].scale = Vector2.ONE * 1.6
			_stars[k].create_tween().tween_property(_stars[k], "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			TSSfx.play("ding", 1.0 + 0.12 * k)
		_stars[k].modulate = Color.WHITE if on else Color(0.62, 0.58, 0.66, 0.4)


# -- the start card -----------------------------------------------------------------

func _build_card() -> void:
	content.add_child(TSUI.spacer(0, true))
	_card = TSUI.card(TSUI.CARD, 30, 24, 6)
	content.add_child(_card)
	content.add_child(TSUI.spacer(0, true))
	content.add_child(TSUI.spacer(150))
	var v := TSUI.vbox(14)
	_card.add_child(v)
	v.add_child(TSUI.ribbon(words()["ribbon"], TSUI.PINK, 36, 480))
	var demo := _make_demo()
	demo.custom_minimum_size = Vector2(0, 120)
	v.add_child(demo)
	v.add_child(TSUI.wrap(TSUI.label(words()["how"], 25, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var prizes := TSUI.hbox(10)
	prizes.alignment = BoxContainer.ALIGNMENT_CENTER
	prizes.add_child(TSIcon.make("star", 44))
	prizes.add_child(TSUI.label("=", 28))
	prizes.add_child(TSIcon.make("coin", 40))
	prizes.add_child(TSUI.label(TSProfile.fmt_coins(TSBonusGame.COINS_PER_STAR), 28))
	v.add_child(prizes)
	v.add_child(TSUI.wrap(TSUI.label(words()["ace"], 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	_start_btn = TSUI.button(words()["go"], TSUI.GREEN, 32, Vector2(0, 88))
	_start_btn.pressed.connect(_on_start)
	v.add_child(_start_btn)
	_wait_label = TSUI.wrap(TSUI.label("", 25, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_wait_label)
	_refresh_card()


func _refresh_card() -> void:
	var ready_now := TSBonusGame.ready_for(words()["game"])
	_start_btn.visible = ready_now
	_wait_label.visible = not ready_now
	if not ready_now:
		_wait_label.text = TSLang.t(words()["later" if TSBonusGame.is_live() else "over"])


func _on_start() -> void:
	if _running or not TSBonusGame.start(words()["game"]):
		_refresh_card()
		return
	_first = not TSBonusGame.first_done()
	_running = true
	_card.visible = false
	_hud.visible = true
	_bar.value = 0.0
	_light_stars(0)
	_layout()
	game.mouse_filter = Control.MOUSE_FILTER_STOP
	game.begin()


func _on_popped(n: int) -> void:
	_flash = 1.0
	_flash_colour = game.last_colour
	_bar.value = float(n) / maxi(game.total, 1)
	_light_stars(mini(TSBonusGame.stars_for(n, game.total), 4))
	_hop[n % _hop.size()] = 1.0


# -- the end ---------------------------------------------------------------------

func _on_finished(n: int, total: int) -> void:
	if not _running:
		return
	_running = false
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_label.text = "0"
	var stars := TSBonusGame.stars_for(n, total)
	TSBonusGame.finish()   # one finished: the Home tile is gone for good (pay saves)
	_coins = TSBonusGame.pay(stars)
	await _fanfare(stars > 3)
	if is_inside_tree():
		_show_result(n, total, stars)


func _show_result(n: int, total: int, stars: int) -> void:
	_result = TSUI.dialog(self, 580)
	var v: VBoxContainer = _result["box"]
	v.add_child(TSUI.ribbon("Ace!" if stars > 3 else words()["good"], TSUI.GOLD if stars > 3 else TSUI.PINK, 42, 500))
	var row := TSUI.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var shown: Array[TSIcon] = []
	for k in (3 + TSBonusGame.ACE_STARS if stars > 3 else 3):
		var s := TSIcon.make("star", 96 if stars > 3 else 124)
		s.modulate = Color.WHITE if k < stars else Color(0.62, 0.58, 0.66, 0.35)
		row.add_child(s)
		shown.append(s)
	v.add_child(row)
	v.add_child(TSUI.label(TSLang.t(words()["count"]) % [n, total], 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var pay := TSUI.hbox(10)
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	pay.add_child(TSIcon.make("coin", 56))
	pay.add_child(TSUI.label("+" + TSProfile.fmt_coins(_coins), 44))
	pay.visible = _coins > 0
	v.add_child(pay)
	if stars < 3:
		v.add_child(TSUI.wrap(TSUI.label(TSLang.t("%d more for the next star") % [TSBonusGame.needed(stars + 1, total) - n], 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var ok := TSUI.button("Collect" if _coins > 0 else "Done", TSUI.GREEN, 30)
	v.add_child(ok)
	ok.pressed.connect(func() -> void:
		ok.disabled = true
		var from := pay.get_global_rect()
		TSUI.conceal(_result["root"])
		if _coins > 0:
			wallet.receive(from, TSProfile.coin_count - _coins, TSProfile.coin_count)
		# On with the journey: the level the show was waiting in front of.
		get_tree().create_timer(1.0 if _coins > 0 else 0.3).timeout.connect(func() -> void:
			if is_inside_tree():
				SceneFlow.go(SceneFlow.HOME if _first else SceneFlow.GAME)))
	TSUI.juice(v)
	TSUI.reveal(_result["root"], _result["panel"])
	TSSfx.play("win")
	for k in shown.size():
		if k < stars:
			shown[k].pivot_offset = shown[k].custom_minimum_size * 0.5
			shown[k].scale = Vector2.ZERO
			var tw := shown[k].create_tween()
			tw.tween_interval(0.25 + 0.16 * k)
			tw.tween_callback(func() -> void: TSSfx.play("ding", 1.0 + 0.1 * k))
			tw.tween_property(shown[k], "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if stars >= 3:
		TSFX.confetti(_result["root"])


## The show's last hurrah: a sky full of bursts in every colour (and the year
## written up there after an Ace), the critters hopping and cheering. A tap
## anywhere skips on to the result.
func _fanfare(ace: bool) -> void:
	_cheering = true
	var skip := Control.new()
	skip.set_anchors_preset(Control.PRESET_FULL_RECT)
	skip.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(skip)
	var skipped := [false]
	skip.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			skipped[0] = true)
	TSSfx.play("shimmer")
	if ace:
		_salute()
	var length := 3.6 if ace else 3.0
	var time := 0.0
	var next := 0.0
	while time < length and not skipped[0] and is_inside_tree():
		await get_tree().process_frame
		time += get_process_delta_time()
		if time >= next and time < length - 1.0:
			next += 0.22
			var sky: Rect2 = game.sky
			var at := Vector2(randf_range(sky.position.x, sky.end.x), randf_range(sky.position.y, sky.position.y + sky.size.y * (0.4 if ace else 0.8)))
			var c := randi() % TSFireworks.FIREWORK_COLOURS.size()
			_burst(at, c)
			TSSfx.play("pop%d" % (randi() % 3), randf_range(0.9, 1.2))
			_flash = 1.0
			_flash_colour = c
	skip.queue_free()
	_cheering = false


## Leaving in the middle: what was earned so far is paid.
func _exit_tree() -> void:
	if _running:
		_running = false
		TSBonusGame.pay(TSBonusGame.stars_for(game.popped, game.total))


## The start card's picture: a finger's line through three of a colour, past
## one of another.
class Demo extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 2.6)
		queue_redraw()

	func _draw() -> void:
		draw_style_box(TSUI.sb(Color(0.16, 0.14, 0.38), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var w := size.x
		for k in 14:   # a few stars
			var p := Vector2(fmod(k * 97.0, maxf(w - 30.0, 1.0)) + 15.0, 12.0 + fmod(k * 41.0, size.y - 24.0))
			draw_circle(p, 1.6, Color(1.0, 0.97, 0.88, 0.35 + 0.3 * sin(_t * 2.4 + k)), true, -1.0, true)
		var spots := [Vector2(w * 0.14, 74.0), Vector2(w * 0.38, 42.0), Vector2(w * 0.62, 78.0), Vector2(w * 0.86, 44.0)]
		var colours := [2, 2, 1, 2]
		var path := PackedVector2Array([spots[0], spots[1], Vector2(w * 0.62, 30.0), spots[3]])
		var go := clampf(_t / 1.6, 0.0, 1.0) * 3.0
		var line := PackedVector2Array([path[0]])
		for k in 3:
			if go > k:
				line.append(path[k].lerp(path[k + 1], minf(go - k, 1.0)))
		if line.size() > 1:
			draw_polyline(line, TSUI.INK, 13.0, true)
			draw_polyline(line, TSFireworksGame.COLOURS[2], 8.0, true)
		for k in 4:
			var on: bool = colours[k] == 2 and go >= (k if k < 2 else 2.9)
			TSFireworksGame.draw_shell_art(self, spots[k], 22.0, colours[k], on, Time.get_ticks_msec() / 1000.0 + k)
		var tip := line[line.size() - 1]
		draw_circle(tip + Vector2(4, 10), 13.0, TSUI.INK, true, -1.0, true)
		draw_circle(tip + Vector2(4, 10), 10.0, Color(1.0, 0.9, 0.8), true, -1.0, true)
