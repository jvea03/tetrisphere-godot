class_name TSFrogHopGame
extends Control

## Frog Hop (TSDailyGame in Rainforest Retreat): Ribbit crosses a river on ten
## lily pads. Hold to wind the leap up, let go to jump; held too long, it winds
## down again and back up. A dotted line shows where it would come down -- less
## of it from the fourth leap on. Falling short or long is a splash, and costs
## only that leap: Ribbit climbs out on the pad and goes on. Nothing hurries the
## player.

signal shot(n: int, hit: bool)     # leap n (from 1) has landed or splashed
signal finished(rounds: int)       # how many landed

const INK := TSUI.INK
const LEAP := 0.5                  # seconds in the air
const REST := 0.45                 # on a pad before the next can start
const SOAK := 1.0                  # in the water, and climbing out
const LEAST := 50.0                # the shortest leap
const OVER := 90.0                 # how far past the pad the longest one goes

enum { IDLE, READY, WINDING, LEAPING, RESTING, SOAKED }

var state := IDLE
var playing := false
var rounds := 0
var spent := 0
var pads: Array[float] = []        # each pad's x along the river; Ribbit starts on the first
var here := 0
var leap := 0.0                    # how far this one goes
var _way := 1.0                    # winding up (1) or down (-1)
var _clock := 0.0
var _view := 0.0
var _t := 0.0
var _rings: Array = []             # {x, age}: ripples, by river x
var _bits: Array = []              # {p, v, life, c}
var _rng := RandomNumberGenerator.new()
var _frog := 0
var _fans: Array[int] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_rng.randomize()


func setup(frog: int, fans: Array[int]) -> void:
	_frog = frog
	_fans = fans


func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	rounds = 0
	spent = 0
	here = 0
	_view = 0.0
	pads.clear()
	pads.append(0.0)
	var last := 0.5
	for i in TSDailyGame.TRIES:
		var u := _rng.randf()          # near and far by turns, never the same twice running
		if absf(u - last) < 0.25:
			u = fposmod(u + 0.5, 1.0)
		last = u
		pads.append(pads[i] + lerpf(150.0, farthest(), u))
	playing = true
	state = READY


## The longest gap that leaves the next pad on the screen.
func farthest() -> float:
	return clampf(size.x * 0.8 - 90.0, 240.0, 420.0)


## Half a pad, for leap `n` (from 0): Ribbit's middle has to come down on it.
static func pad_half(n: int) -> float:
	return lerpf(62.0, 46.0, n / 9.0)


## How fast a leap winds up, pixels a second.
static func wind(n: int) -> float:
	return lerpf(300.0, 470.0, n / 9.0)


func gap() -> float:
	return pads[here + 1] - pads[here]


func _process(delta: float) -> void:
	_t += delta
	step(delta)
	if not pads.is_empty() and not (state == SOAKED and _clock < SOAK * 0.5):   # stays to see the splash
		_view = lerpf(_view, pads[here], 1.0 - exp(-delta * 6.0))
	for r: Dictionary in _rings:
		r["age"] = float(r["age"]) + delta
	_rings = _rings.filter(func(r: Dictionary) -> bool: return float(r["age"]) < 1.2)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) + Vector2(0, 700.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	if not playing:
		return
	_clock += delta
	match state:
		WINDING:
			leap += _way * wind(spent) * delta
			var most := farthest() + OVER
			if leap >= most:
				leap = most
				_way = -1.0
			elif leap <= LEAST:
				leap = LEAST
				_way = 1.0
		LEAPING:
			if _clock >= LEAP:
				_land()
		RESTING, SOAKED:
			if _clock >= (REST if state == RESTING else SOAK):
				if spent >= TSDailyGame.TRIES:
					playing = false
					state = IDLE
					finished.emit(rounds)
				else:
					_enter(READY)


func _enter(s: int) -> void:
	state = s
	_clock = 0.0


## The finger goes down: the leap starts to wind up.
func hold() -> void:
	if state != READY:
		return
	leap = LEAST
	_way = 1.0
	_enter(WINDING)
	TSSfx.play("windup")


## And lets go.
func let_go() -> void:
	if state != WINDING:
		return
	_enter(LEAPING)
	TSSfx.play("whoosh", 1.3)


func _land() -> void:
	var off := leap - gap()
	var hit := absf(off) <= pad_half(spent)
	var at := pads[here] + leap
	_rings.append({"x": at, "age": 0.0})
	spent += 1
	here += 1
	if hit:
		rounds += 1
		TSSfx.play("knock", 1.2)
		TSSfx.play("ding", 1.0 + 0.05 * rounds)
		TSHaptics.light()
		_spray(at, Color(1.0, 0.70, 0.84), 10, 1.0)
		_enter(RESTING)
	else:
		TSSfx.play("puff")
		TSSfx.play("miss")
		_spray(at, Color(0.80, 0.95, 1.0), 18, 1.5)
		_enter(SOAKED)
	shot.emit(spent, hit)


func _spray(x: float, c: Color, n: int, push: float) -> void:
	for k in n:
		_bits.append({"p": Vector2(x, 0.0), "v": Vector2(_rng.randf_range(-150, 150), _rng.randf_range(-330, -130)) * push, "life": _rng.randf_range(0.4, 0.8), "c": c.lerp(Color.WHITE, _rng.randf() * 0.4)})


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			hold()
		else:
			let_go()
		accept_event()


# -- drawing --------------------------------------------------------------------------

## A place along the river, on the screen.
func at_x(x: float) -> Vector2:
	return Vector2(size.x * 0.2 + x - _view, size.y * 0.68)


static func height_of(far: float) -> float:
	return 90.0 + far * 0.28


## A lily pad `half` wide each side, with a flower if `bloom`.
static func draw_pad(ci: CanvasItem, c: Vector2, half: float, bloom: bool, target := false) -> void:
	for coat: Array in [[half + 5.0, INK, 8.0], [half, Color(0.24, 0.56, 0.34), 7.0], [half, Color(0.50, 0.82, 0.44) if not target else Color(0.60, 0.90, 0.48), 0.0]]:
		var pts := PackedVector2Array([c + Vector2(half * 0.18, float(coat[2]))])
		for k in 29:   # a round leaf with a slice out of its right
			var a := lerpf(0.28, TAU - 0.28, k / 28.0)
			pts.append(c + Vector2(cos(a), sin(a) * 0.34) * float(coat[0]) + Vector2(0, float(coat[2])))
		ci.draw_colored_polygon(pts, coat[1])
	for a: float in [1.2, 2.2, PI, 4.1, 5.1]:
		ci.draw_line(c + Vector2(half * 0.18, 0), c + Vector2(cos(a), sin(a) * 0.34) * half * 0.8, Color(0.38, 0.70, 0.38), 3.0, true)
	if bloom:
		var f := c + Vector2(-half * 0.62, -half * 0.16)
		for k in 5:
			var d := Vector2.from_angle(PI + PI * k / 4.0)
			var petal := PackedVector2Array([f, f + d.rotated(-0.35) * 13.0, f + d * 22.0, f + d.rotated(0.35) * 13.0])
			ci.draw_colored_polygon(petal, Color(1.0, 0.72, 0.86))
			petal.append(petal[0])
			ci.draw_polyline(petal, INK, 2.5, true)


func _critter(c: int, mid: Vector2, px: float, turn := 0.0, squash := 0.0) -> void:
	draw_set_transform(mid, turn, Vector2(1.0 + squash * 0.2, 1.0 - squash * 0.25))
	draw_texture_rect(TSProfile.critter_art(c), Rect2(Vector2(-px * 0.5, -px), Vector2(px, px)), false)
	draw_set_transform(Vector2.ZERO)


## A big leaf from `foot`, pointing along `d`.
static func draw_leaf(ci: CanvasItem, foot: Vector2, d: Vector2, long: float, c: Color) -> void:
	var side := d.orthogonal() * long * 0.24
	var pts := PackedVector2Array([foot])
	for k in 9:
		var u := (k + 1) / 10.0
		pts.append(foot + d * long * u + side * sin(u * PI))
	pts.append(foot + d * long)
	for k in 9:
		var u := 1.0 - (k + 1) / 10.0
		pts.append(foot + d * long * u - side * sin(u * PI))
	ci.draw_colored_polygon(pts, c)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 4.0, true)
	ci.draw_line(foot, foot + d * long * 0.86, c.lightened(0.25), 4.0, true)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var water := h * 0.52
	var top := Color(0.36, 0.66, 0.56)
	var low := Color(0.86, 0.95, 0.70)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, water), Vector2(0, water)]), PackedColorArray([top, top, low, low]))
	for k in 3:   # sunbeams through the canopy
		var x := w * (0.2 + 0.32 * k) + sin(_t * 0.3 + k) * 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 60, 0), Vector2(x - 40, water), Vector2(x - 150, water)]), Color(1.0, 1.0, 0.8, 0.16))
	for layer: Array in [[0.25, 190.0, 30.0, Color(0.50, 0.74, 0.54)], [0.5, 260.0, 44.0, Color(0.34, 0.58, 0.42)]]:   # trunks far and near
		var every: float = layer[1]
		var move := _view * float(layer[0])
		var from := floori((move - 80.0) / every)
		for k in range(from, from + ceili(w / every) + 2):
			var x := k * every - move + 40.0 * sin(k * 2.7)
			var thick: float = layer[2]
			draw_colored_polygon(PackedVector2Array([Vector2(x - thick * 0.5, -10), Vector2(x + thick * 0.5, -10), Vector2(x + thick * 0.8, water), Vector2(x - thick * 0.8, water)]), layer[3])
			for s: float in [-1.0, 1.0]:
				draw_circle(Vector2(x + s * thick * 1.6, water + 4.0), thick * 1.3, layer[3], true, -1.0, true)
	draw_rect(Rect2(0, water, w, h - water), Color(0.36, 0.72, 0.78))
	draw_rect(Rect2(0, water, w, 26), Color(0.56, 0.84, 0.84))
	draw_line(Vector2(0, water), Vector2(w, water), INK, 5.0, true)
	for k in 16:   # glints on the water, going by with it
		var y := water + 44.0 + (k * 67) % int(h - water - 60.0)
		var x := fposmod(k * 137.0 - _view * (0.7 + 0.5 * (y - water) / (h - water)) + sin(_t + k) * 8.0, w + 120.0) - 60.0
		draw_line(Vector2(x, y), Vector2(x + 34, y), Color(0.76, 0.95, 0.94, 0.55), 4.0, true)
	for r: Dictionary in _rings:
		var age: float = r["age"]
		draw_set_transform(at_x(r["x"]) + Vector2(0, 8), 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, 40.0 + age * 90.0, 0, TAU, 40, Color(1, 1, 1, 0.7 * (1.0 - age / 1.2)), 6.0, true)
		draw_set_transform(Vector2.ZERO)
	for i in pads.size():
		var p := at_x(pads[i])
		if p.x > -140.0 and p.x < w + 140.0:
			var dip := 5.0 if i == here and state != LEAPING else 0.0
			draw_pad(self, p + Vector2(0, dip + sin(_t * 1.6 + i) * 2.0), pad_half(maxi(i - 1, 0)) + 8.0, i % 3 != 1, i == here + 1)
	_draw_frog()
	for b: Dictionary in _bits:
		var p := at_x((b["p"] as Vector2).x) + Vector2(0, (b["p"] as Vector2).y)
		draw_circle(p, 7.0 * minf(float(b["life"]) * 2.0, 1.0), b["c"], true, -1.0, true)
	# The near bank: big leaves, and two of the season's critters among them.
	for k in 5:
		var foot := Vector2(w * (0.04 + 0.23 * k), h + 14.0)
		for a: float in [-2.1, -1.57, -1.0]:
			draw_leaf(self, foot, Vector2.from_angle(a + sin(_t * 0.9 + k) * 0.04), 104.0 + 12.0 * (k % 2), Color(0.26, 0.60, 0.34) if k % 2 == 0 else Color(0.38, 0.70, 0.36))
	for k in _fans.size():
		var glad := absf(sin(_t * 9.0)) * 20.0 if state == RESTING else 0.0
		_critter(_fans[k], Vector2(w * (0.16 + 0.68 * k), h - 34.0 - glad), 112.0, sin(_t * 1.7 + k) * 0.05)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = INK
	frame.set_border_width_all(4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))


func _draw_frog() -> void:
	if pads.is_empty():
		_critter(_frog, at_x(0.0) + Vector2(0, 8), 112.0)
		return
	var home := at_x(pads[here]) + Vector2(0, 10)
	match state:
		WINDING:
			var arc := 1.0 if spent < 3 else 0.5   # how much of the way the dots show
			var n := maxi(int(leap / 26.0), 4)
			for k in range(1, n + 1):
				var u := float(k) / n
				if u > arc:
					break
				draw_circle(home + Vector2(leap * u, -sin(u * PI) * height_of(leap) - 20.0 * (1.0 - u)), 6.0, INK, true, -1.0, true)
				draw_circle(home + Vector2(leap * u, -sin(u * PI) * height_of(leap) - 20.0 * (1.0 - u)), 4.0, Color.WHITE, true, -1.0, true)
			var full := inverse_lerp(LEAST, farthest() + OVER, leap)
			_critter(_frog, home + Vector2(sin(_t * 50.0) * 2.0 * full, 0), 112.0, 0.0, 0.3 + full)
		LEAPING:
			var u := clampf(_clock / LEAP, 0.0, 1.0)
			_critter(_frog, home + Vector2(leap * u, -sin(u * PI) * height_of(leap)), 112.0, lerpf(-0.35, 0.35, u), -0.5 * sin(u * PI))
		SOAKED:   # out of sight, then up onto the pad
			if _clock > SOAK * 0.5:
				var u := (_clock - SOAK * 0.5) / (SOAK * 0.5)
				_critter(_frog, home + Vector2(0, -sin(u * PI) * 60.0), 112.0 * minf(u * 2.0, 1.0), sin(_t * 40.0) * 0.1 * (1.0 - u))
		RESTING:
			_critter(_frog, home, 112.0, 0.0, maxf(0.8 - _clock * 3.0, 0.0))
		_:
			_critter(_frog, home, 112.0, 0.0, sin(_t * 3.0) * 0.12)
