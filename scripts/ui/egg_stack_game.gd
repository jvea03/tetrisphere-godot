class_name TSEggStackGame
extends Control

## Egg Stack (TSDailyGame in Egg Hunt Meadow): Lambkin swings by on a cloud with
## a painted egg in its cup; a tap lets it go. It stays if it comes down on the
## one below, and rolls away if it doesn't, which costs only that egg. Ten eggs,
## each swung a little faster over a slightly smaller mark. Nothing hurries the
## player.

signal shot(n: int, hit: bool)     # egg n (from 1) has settled or rolled away
signal finished(rounds: int)       # how many stand

const INK := TSUI.INK
const COLOURS := [Color(1.0, 0.58, 0.70), Color(0.50, 0.76, 0.98), Color(1.0, 0.84, 0.42), Color(0.72, 0.60, 0.96), Color(0.58, 0.84, 0.52)]
const STEP := 78.0                 # how much taller the tower gets with an egg
const EGG := 33.0                  # half an egg's width
const FALL := 0.34
const PAUSE := 0.65                # between an egg settling and the next swinging in
const LEAN := 110.0                # as far from the middle as the tower goes

enum { IDLE, SWING, FALLING, PAUSED }

var state := IDLE
var playing := false
var rounds := 0
var spent := 0
var tower: Array[float] = []       # each standing egg's x, from the middle
var paints: Array[int] = []        # and its colour
var drop_x := 0.0                  # where the egg in hand is (or was let go), from the middle
var _phase := 0.0
var _clock := 0.0
var _view := 0.0                   # how far the view has climbed
var _lost := {}                    # {p, v, turn, c}: an egg rolling away
var _bump := 0.0
var _t := 0.0
var _bits: Array = []              # {p, v, life, c}
var _rng := RandomNumberGenerator.new()
var _carrier := 0
var _fan := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_rng.randomize()


func setup(carrier: int, fan: int) -> void:
	_carrier = carrier
	_fan = fan


func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	rounds = 0
	spent = 0
	tower.clear()
	paints.clear()
	_lost = {}
	playing = true
	_next()


func _next() -> void:
	state = SWING
	_clock = 0.0
	_phase = -PI * 0.5 if _rng.randf() < 0.5 else PI * 0.5   # from one side or the other
	drop_x = sin(_phase) * reach()


## How far off the one below an egg can come down and stay.
static func mark(egg: int) -> float:
	return lerpf(48.0, 38.0, egg / 9.0)


## The fastest the egg swings (at the middle), pixels a second.
static func pace(egg: int) -> float:
	return lerpf(270.0, 520.0, egg / 9.0)


func reach() -> float:
	return minf(size.x * 0.5 - 70.0, 270.0)


func top_x() -> float:
	return tower.back() if not tower.is_empty() else 0.0


func _process(delta: float) -> void:
	_t += delta
	step(delta)
	_view = lerpf(_view, maxf(tower.size() * STEP - size.y * 0.24, 0.0), 1.0 - exp(-delta * 5.0))
	_bump = maxf(_bump - delta * 3.0, 0.0)
	if not _lost.is_empty():
		_lost["v"] = (_lost["v"] as Vector2) + Vector2(0, 1500.0) * delta
		_lost["p"] = (_lost["p"] as Vector2) + (_lost["v"] as Vector2) * delta
		_lost["turn"] = float(_lost["turn"]) + signf((_lost["v"] as Vector2).x) * delta * 7.0
		if (_lost["p"] as Vector2).y > size.y + 80.0:   # right out of the picture
			_lost = {}
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.5) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	if not playing:
		return
	_clock += delta
	match state:
		SWING:
			_phase += pace(spent) / reach() * delta
			drop_x = sin(_phase) * reach()
		FALLING:
			if _clock >= FALL:
				_settle()
		PAUSED:
			if _clock >= PAUSE:
				if spent >= TSDailyGame.TRIES:
					playing = false
					state = IDLE
					finished.emit(rounds)
				else:
					_next()


## Lets the egg go.
func let_go() -> void:
	if state != SWING:
		return
	state = FALLING
	_clock = 0.0
	TSSfx.play("whoosh", 1.4)


func _settle() -> void:
	var off := drop_x - top_x()
	var hit := absf(off) <= mark(spent)
	var at := egg_at(tower.size(), drop_x)
	var c := spent % COLOURS.size()
	spent += 1
	if hit:
		rounds += 1
		# It settles most of the way onto the one below, so the tower only leans.
		tower.append(clampf(top_x() + off * 0.5, -LEAN, LEAN))
		paints.append(c)
		_bump = 1.0
		_spray(at + Vector2(0, 34), 12)
		TSSfx.play("knock")
		TSSfx.play("ding", 1.0 + 0.05 * rounds)
		TSHaptics.light()
	else:
		_lost = {"p": at, "v": Vector2(signf(off) * 230.0, -260.0), "turn": 0.0, "c": c}
		TSSfx.play("miss")
	state = PAUSED
	_clock = 0.0
	shot.emit(spent, hit)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			let_go()
		accept_event()


# -- drawing --------------------------------------------------------------------------

## Where egg `i` of the tower is, `x` from the middle.
func egg_at(i: int, x: float) -> Vector2:
	return Vector2(size.x * 0.5 + x, size.y * 0.80 - 62.0 - i * STEP + _view)


func _hand() -> Vector2:
	return Vector2(size.x * 0.5 + drop_x, size.y * 0.27)


static func egg_points(c: Vector2, r: float, turn := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		var y := -cos(a)
		pts.append(c + Vector2(sin(a) * (1.0 + 0.12 * y), y * (1.36 if y < 0.0 else 1.12)).rotated(turn) * r)
	return pts


## A painted egg, `r` half its width: `kind` 0 has bands, 1 has spots.
static func draw_egg(ci: CanvasItem, c: Vector2, r: float, col: Color, kind: int, turn := 0.0) -> void:
	var pts := egg_points(c, r, turn)
	ci.draw_colored_polygon(pts, col)
	var pale := col.lerp(Color.WHITE, 0.72)
	if kind == 0:
		for y: float in [-0.42, 0.42]:
			var band := PackedVector2Array()
			for k in 9:
				var u := k / 4.0 - 1.0
				band.append(c + (Vector2(u * (0.80 if y < 0.0 else 0.93), y + (0.09 if k % 2 == 0 else -0.09)) * r).rotated(turn))
			ci.draw_polyline(band, pale, r * 0.17, true)
	else:
		for p: Vector2 in [Vector2(0, -0.78), Vector2(-0.44, -0.22), Vector2(0.44, -0.22), Vector2(0, 0.26), Vector2(-0.52, 0.52), Vector2(0.52, 0.52)]:
			ci.draw_circle(c + (p * r).rotated(turn), r * 0.16, pale, true, -1.0, true)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, maxf(r * 0.12, 2.5), true)


## An egg in its little cup, which stands on the egg below.
func _cupped(c: Vector2, col: int, squash := 0.0, turn := 0.0) -> void:
	draw_set_transform(c, turn, Vector2(1.0 + squash * 0.12, 1.0 - squash * 0.12))
	draw_egg(self, Vector2(0, -4), EGG, COLOURS[col], col % 2)
	var cup := PackedVector2Array([Vector2(-31, 10), Vector2(31, 10), Vector2(22, 33), Vector2(29, 41), Vector2(-29, 41), Vector2(-22, 33)])
	draw_colored_polygon(cup, Color(1.0, 0.97, 0.90))
	draw_line(Vector2(-26, 19), Vector2(26, 19), COLOURS[(col + 2) % COLOURS.size()], 5.0, true)
	cup.append(cup[0])
	draw_polyline(cup, INK, 4.0, true)
	draw_set_transform(Vector2.ZERO)


func _spray(at: Vector2, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-230, 230), _rng.randf_range(-260, -40)), "life": _rng.randf_range(0.4, 0.9), "c": COLOURS[_rng.randi() % COLOURS.size()]})


func _critter(c: int, mid: Vector2, px: float, turn := 0.0) -> void:
	draw_set_transform(mid, turn)
	draw_texture_rect(TSProfile.critter_art(c), Rect2(Vector2(-px, -px) * 0.5, Vector2(px, px)), false)
	draw_set_transform(Vector2.ZERO)


## A tulip `h` tall, its foot at `at`.
static func draw_tulip(ci: CanvasItem, at: Vector2, h: float, col: Color, sway := 0.0) -> void:
	var head := at + Vector2(sway, -h)
	ci.draw_line(at, head, INK, h * 0.09 + 4.0, true)
	ci.draw_line(at, head, Color(0.42, 0.72, 0.42), h * 0.09 + 1.0, true)
	var r := h * 0.27
	var cup := PackedVector2Array([head + Vector2(-r, -r * 1.3), head + Vector2(-r * 0.45, -r * 0.7), head + Vector2(0, -r * 1.6), head + Vector2(r * 0.45, -r * 0.7), head + Vector2(r, -r * 1.3), head + Vector2(r * 0.8, 0), head + Vector2(0, r * 0.45), head + Vector2(-r * 0.8, 0)])
	ci.draw_colored_polygon(cup, col)
	cup.append(cup[0])
	ci.draw_polyline(cup, INK, 3.0, true)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color(0.56, 0.76, 0.96)
	var low := Color(1.0, 0.92, 0.94)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, low, low]))
	for k in 6:   # clouds, more of them coming down as the view climbs
		var y := fposmod(h * (0.1 + 0.19 * k) + _view * 0.35, h * 1.1) - 40.0
		TSCupidsArrowGame.draw_cloud(self, Vector2(fposmod(k * 263.0 + _t * (5.0 + k % 3), w + 240.0) - 120.0, y), 44.0 + 9.0 * (k % 3), Color(1, 1, 1, 0.6), false)
	for band: Array in [[0.66, 26.0, 1.1, 0.5, 0.5, Color(0.72, 0.88, 0.58)], [0.75, 18.0, 1.6, 2.3, 0.75, Color(0.60, 0.82, 0.50)]]:
		var pts := PackedVector2Array()
		var drop := _view * float(band[4])
		for k in 33:
			var x := w * k / 32.0
			pts.append(Vector2(x, h * float(band[0]) + drop + sin(x / w * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		if pts[0].y > h + 60.0:
			continue
		draw_polyline(pts, INK, 7.0, true)
		pts.append(Vector2(w, h * 2.0 + drop))
		pts.append(Vector2(0, h * 2.0 + drop))
		draw_colored_polygon(pts, band[5])
	var foot := h * 0.80 + _view
	for k in 6:
		var x := w * (0.07 + 0.172 * k)
		if absf(x - w * 0.5) > 110.0 and absf(x - (w * 0.5 - 176.0)) > 60.0:   # clear of the stump and Eggbert
			draw_tulip(self, Vector2(x, foot + 74.0 + 22.0 * (k % 2)), 62.0, COLOURS[k % 5], sin(_t * 1.5 + k) * 4.0)
	# The stump it all stands on, Eggbert beside it.
	_critter(_fan, Vector2(w * 0.5 - 176.0, foot + 16.0 - absf(sin(_t * 8.0)) * 20.0 * _bump), 128.0, sin(_t * 1.8) * 0.05)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 80, foot), Vector2(w * 0.5 + 80, foot), Vector2(w * 0.5 + 94, foot + 70), Vector2(w * 0.5 - 94, foot + 70)]), Color(0.72, 0.50, 0.36))
	draw_polyline(PackedVector2Array([Vector2(w * 0.5 - 80, foot), Vector2(w * 0.5 - 94, foot + 70), Vector2(w * 0.5 + 94, foot + 70), Vector2(w * 0.5 + 80, foot)]), INK, 5.0, true)
	draw_set_transform(Vector2(w * 0.5, foot), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 86.0, INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, 80.0, Color(0.95, 0.80, 0.60), true, -1.0, true)
	draw_arc(Vector2.ZERO, 48.0, 0, TAU, 32, Color(0.82, 0.62, 0.44), 5.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in tower.size():
		var last := i == tower.size() - 1
		_cupped(egg_at(i, tower[i] + sin(_t * 1.6) * i * 0.5), paints[i], sin(_bump * PI) if last else 0.0)
	if not _lost.is_empty():
		_cupped(_lost["p"], _lost["c"], 0.0, _lost["turn"])
	# Lambkin on the cloud, and the egg under it.
	var hand := _hand()
	var c := mini(spent, TSDailyGame.TRIES - 1) % COLOURS.size()
	if state == SWING:
		_cupped(hand + Vector2(0, 8), c, 0.0, -cos(_phase) * 0.14)
	elif state == FALLING:
		var u := clampf(_clock / FALL, 0.0, 1.0)
		_cupped((hand + Vector2(0, 8)).lerp(egg_at(tower.size(), drop_x), u * u), c)
	var ride := hand + Vector2(0, -72)
	_critter(_carrier, ride + Vector2(0, -52 + sin(_t * 3.0) * 3.0), 112.0, cos(_phase) * 0.08 if state == SWING else 0.0)
	TSCupidsArrowGame.draw_cloud(self, ride + Vector2(0, 10), 66.0, Color(1.0, 0.98, 1.0))
	for b: Dictionary in _bits:
		draw_circle(b["p"], 7.0 * minf(float(b["life"]) * 2.0, 1.0), b["c"], true, -1.0, true)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = INK
	frame.set_border_width_all(4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
