extends TSScreen

## The Fireworks Show (TSFireworksShow), the New Year season's bonus game: a
## card with how it goes and what each star takes, then thirty seconds of
## linking rockets by colour over the camp's hills (TSFireworksGame), the
## player's critters watching, and the stars and their coins at the end.
## Leaving early pays the stars earned so far.

const CREW := 5
const CREW_SIZE := 92.0

var game: TSFireworksGame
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
var _tick := 0.0


func build() -> void:
	TSProfile.ensure_loaded()
	_back = Control.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	add_child(_back)
	move_child(_back, 1)
	_build_crew()
	game = TSFireworksGame.new()
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	game.popped_one.connect(_on_popped)
	game.finished.connect(_on_finished)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE   # till a show is on
	add_child(game)
	move_child(game, _margin.get_index())   # under the header, over the crew
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_header("Fireworks Show", true)
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hud()
	_build_card()
	resized.connect(_layout)
	_layout.call_deferred()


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


func _draw_back() -> void:
	var w := size.x
	var h := size.y
	var top := Color(0.13, 0.12, 0.33)
	var low := Color(0.47, 0.33, 0.62)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, low, low]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for k in 70:
		var p := Vector2(rng.randf() * w, rng.randf() * h * 0.75)
		_back.draw_circle(p, rng.randf_range(1.0, 2.6), Color(1.0, 0.97, 0.88, rng.randf_range(0.25, 0.75)), true, -1.0, true)
	var g := _ground()
	for band: Array in [[g - 62.0, 26.0, 1.0, 0.4, Color(0.36, 0.28, 0.56)], [g - 8.0, 18.0, 1.4, 2.0, Color(0.27, 0.22, 0.46)]]:
		var pts := PackedVector2Array()
		for k in 41:
			var x := w * k / 40.0
			pts.append(Vector2(x, float(band[0]) + sin(x / maxf(w, 1.0) * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		var edge := pts.duplicate()
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		_back.draw_colored_polygon(pts, band[4])
		_back.draw_polyline(edge, TSUI.INK, 4.0, true)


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
	for k in _crew.size():
		if _hop[k] > 0.0:
			_hop[k] = maxf(_hop[k] - delta * 2.6, 0.0)
			_crew[k].position.y = float(_crew[k].get_meta("y", 0.0)) - absf(sin(_hop[k] * PI)) * 30.0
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
	row.add_child(TSIcon.make("fireworks", 52))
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
			var at: float = TSFireworksShow.THRESHOLDS[k] if k < 3 else 1.0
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
	v.add_child(TSUI.ribbon("Light up the sky!", TSUI.PINK, 36, 480))
	var demo := Demo.new()
	demo.custom_minimum_size = Vector2(0, 120)
	v.add_child(demo)
	v.add_child(TSUI.wrap(TSUI.label("Swipe through 3 or more fireworks of the same color, then let go to set them off!", 25, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var prizes := TSUI.hbox(10)
	prizes.alignment = BoxContainer.ALIGNMENT_CENTER
	prizes.add_child(TSIcon.make("star", 44))
	prizes.add_child(TSUI.label("=", 28))
	prizes.add_child(TSIcon.make("coin", 40))
	prizes.add_child(TSUI.label(TSProfile.fmt_coins(TSFireworksShow.COINS_PER_STAR), 28))
	v.add_child(prizes)
	v.add_child(TSUI.wrap(TSUI.label("Set off every single one for an Ace: 2 bonus stars!", 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	_start_btn = TSUI.button("Start the show!", TSUI.GREEN, 32, Vector2(0, 88))
	_start_btn.pressed.connect(_on_start)
	v.add_child(_start_btn)
	_wait_label = TSUI.wrap(TSUI.label("", 25, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_wait_label)
	_refresh_card()


func _refresh_card() -> void:
	var ready_now := TSFireworksShow.ready()
	_start_btn.visible = ready_now
	_wait_label.visible = not ready_now
	if not ready_now:
		_wait_label.text = TSLang.t("Next show in %s") % [TSUI.fmt_duration(TSFireworksShow.wait())] if TSFireworksShow.is_live() else TSLang.t("The New Year is here. See you next time!")


func _on_start() -> void:
	if _running or not TSFireworksShow.start():
		_refresh_card()
		return
	_running = true
	_card.visible = false
	_hud.visible = true
	_bar.value = 0.0
	_light_stars(0)
	_layout()
	game.mouse_filter = Control.MOUSE_FILTER_STOP
	game.begin()


func _on_popped(n: int) -> void:
	_bar.value = float(n) / maxi(game.total, 1)
	_light_stars(mini(TSFireworksShow.stars_for(n, game.total), 4))
	_hop[n % _hop.size()] = 1.0


# -- the end ---------------------------------------------------------------------

func _on_finished(n: int, total: int) -> void:
	if not _running:
		return
	_running = false
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_label.text = "0"
	var stars := TSFireworksShow.stars_for(n, total)
	_coins = TSFireworksShow.pay(stars)
	for k in _hop.size():
		_hop[k] = 1.0
	if stars > 3:
		game.salute()
	await get_tree().create_timer(2.6 if stars > 3 else 1.1).timeout
	if is_inside_tree():
		_show_result(n, total, stars)


func _show_result(n: int, total: int, stars: int) -> void:
	_result = TSUI.dialog(self, 580)
	var v: VBoxContainer = _result["box"]
	v.add_child(TSUI.ribbon("Ace!" if stars > 3 else "What a show!", TSUI.GOLD if stars > 3 else TSUI.PINK, 42, 500))
	var row := TSUI.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var shown: Array[TSIcon] = []
	for k in (3 + TSFireworksShow.ACE_STARS if stars > 3 else 3):
		var s := TSIcon.make("star", 96 if stars > 3 else 124)
		s.modulate = Color.WHITE if k < stars else Color(0.62, 0.58, 0.66, 0.35)
		row.add_child(s)
		shown.append(s)
	v.add_child(row)
	v.add_child(TSUI.label(TSLang.t("%d of %d fireworks") % [n, total], 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var pay := TSUI.hbox(10)
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	pay.add_child(TSIcon.make("coin", 56))
	pay.add_child(TSUI.label("+" + TSProfile.fmt_coins(_coins), 44))
	pay.visible = _coins > 0
	v.add_child(pay)
	if stars < 3:
		v.add_child(TSUI.wrap(TSUI.label(TSLang.t("%d more for the next star") % [TSFireworksShow.needed(stars + 1, total) - n], 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var ok := TSUI.button("Collect" if _coins > 0 else "Done", TSUI.GREEN, 30)
	v.add_child(ok)
	ok.pressed.connect(func() -> void:
		ok.disabled = true
		var from := pay.get_global_rect()
		TSUI.conceal(_result["root"])
		if _coins > 0:
			wallet.receive(from, TSProfile.coin_count - _coins, TSProfile.coin_count)
		_hud.visible = false
		_card.visible = true
		_refresh_card())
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


## Leaving in the middle: what was earned so far is paid.
func _exit_tree() -> void:
	if _running:
		_running = false
		TSFireworksShow.pay(TSFireworksShow.stars_for(game.popped, game.total))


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
		draw_style_box(TSUI.sb(Color(0.24, 0.20, 0.45), 20, 3, 0, 0), Rect2(Vector2.ZERO, size))
		var w := size.x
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
			var c: Color = TSFireworksGame.COLOURS[colours[k]]
			if on:
				draw_circle(spots[k], 32.0, Color(1.0, 1.0, 0.94), true, -1.0, true)
			draw_circle(spots[k], 27.0, TSUI.INK, true, -1.0, true)
			draw_circle(spots[k], 24.0, c, true, -1.0, true)
			_mark(TSFireworksGame.MARKS[colours[k]], spots[k])
		var tip := line[line.size() - 1]
		draw_circle(tip + Vector2(4, 10), 13.0, TSUI.INK, true, -1.0, true)
		draw_circle(tip + Vector2(4, 10), 10.0, Color(1.0, 0.9, 0.8), true, -1.0, true)

	func _mark(mark: String, at: Vector2) -> void:
		var pts := TSFireworksGame.mark_points(mark, at, 13.0)
		draw_colored_polygon(pts, Color(1.0, 1.0, 0.96))
