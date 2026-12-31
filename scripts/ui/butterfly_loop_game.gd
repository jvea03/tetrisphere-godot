class_name TSButterflyLoopGame
extends Control

## Butterfly Loop (TSBonusGame in Rainforest Retreat): half a minute of
## butterflies in a clearing. The player draws a ring round them with a finger
## and every one inside is caught, as many as it holds. A ring with a bee in it
## comes undone and catches none. Butterflies come in twos and threes, each
## bunch and each bee keeping to its own part of the clearing (cells), so there
## is always a clean way round.

signal popped_one(popped: int)     # one more caught
signal finished(popped: int, total: int)

const SECONDS := 30.0
const COLS := 2
const ROWS := 3
const FLY_IN := 0.5
const TRAIL := 1500.0              # the longest line that still counts
const CLOSE := 80.0                # let go this near the start and the ring closes itself
const SMALL := 1600.0              # a scribble's area, too small to be a ring
const INK := TSUI.INK
const COLOURS := [Color(0.36, 0.62, 1.0), Color(1.0, 0.62, 0.32), Color(1.0, 0.52, 0.74), Color(0.70, 0.52, 0.96), Color(1.0, 0.86, 0.36)]

var sky := Rect2(40.0, 60.0, 640.0, 700.0)   # the clearing
var ground := 1000.0
var sound := true
var flies: Array = []              # {mid, orbit, spin, phase, go, end, c, bee, state: "wait" "up" "caught" "gone"}
var total := 0
var popped := 0
var time := 0.0
var playing := false
var last_colour := 0
var trail := PackedVector2Array()
var _down := false
var _ring := PackedVector2Array()  # the last ring closed, fading
var _ring_age := 9.0
var _ring_good := false
var _bits: Array = []              # {p, v, life, c}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Seconds a bunch stays.
static func stay(at: float) -> float:
	return lerpf(5.0, 3.6, clampf(at / SECONDS, 0.0, 1.0))


## Plans the whole half minute, then starts it.
func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	flies.clear()
	trail.clear()
	_down = false
	popped = 0
	time = 0.0
	var free: Array = []
	free.resize(COLS * ROWS)
	free.fill(0.0)
	var go := 0.3
	var n := 0
	while go + FLY_IN + stay(go) <= SECONDS - 0.2:
		_bunch(free, go, 2 + (_rng.randi() % 2), false)
		if n % 3 == 2:
			_bunch(free, go + 0.4, 1, true)
		n += 1
		go += lerpf(1.95, 1.45, go / SECONDS) * _rng.randf_range(0.92, 1.08)
	total = flies.filter(func(f: Dictionary) -> bool: return not f["bee"]).size()
	playing = true


## Half a cell, less a margin: what a bunch keeps inside.
func room() -> Vector2:
	return Vector2(sky.size.x / COLS, sky.size.y / ROWS) * 0.5 - Vector2(44.0, 40.0)


func _bunch(free: Array, go: float, n: int, bee: bool) -> void:
	var open: Array = range(COLS * ROWS).filter(func(i: int) -> bool: return float(free[i]) <= go)
	if open.is_empty():
		return
	var cell: int = open[_rng.randi() % open.size()]
	var end := go + FLY_IN + stay(go)
	free[cell] = end + 0.5
	@warning_ignore("integer_division")
	var mid := sky.position + Vector2(sky.size.x / COLS * (cell % COLS + 0.5), sky.size.y / ROWS * (cell / COLS + 0.5))
	var spin := (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.8, 1.2)
	var phase := _rng.randf() * TAU
	for k in n:   # round their middle, evenly apart, so none hides another
		flies.append({"mid": mid, "orbit": minf(room().x, room().y) * (0.3 if bee else 0.62), "spin": spin * (1.6 if bee else 1.0), "phase": phase + TAU * k / n, "go": go, "end": end, "c": _rng.randi() % COLOURS.size(), "bee": bee, "state": "wait"})


func at_of(f: Dictionary) -> Vector2:
	var a := float(f["phase"]) + float(f["spin"]) * time
	var p := (f["mid"] as Vector2) + Vector2(cos(a), sin(a) * 0.8) * float(f["orbit"]) + Vector2(0, sin(time * 5.0 + float(f["phase"])) * 6.0)
	var off := maxf(1.0 - (time - float(f["go"])) / FLY_IN, clampf(1.0 - (float(f["end"]) - time) / 0.3, 0.0, 1.0))
	return p + Vector2(0, -160.0) * off * off


func _process(delta: float) -> void:
	_t += delta
	_ring_age += delta
	if playing:
		step(delta)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.4) + Vector2(0, 260.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	time += delta
	for f: Dictionary in flies:
		if str(f["state"]) == "wait" and time >= float(f["go"]):
			f["state"] = "up"
		elif str(f["state"]) == "up" and time >= float(f["end"]):
			f["state"] = "gone"
	if time >= SECONDS:
		playing = false
		trail.clear()
		_down = false
		finished.emit(popped, total)


func seconds_left() -> float:
	return maxf(SECONDS - time, 0.0)


func _sfx(name_: String, pitch := 1.0) -> void:
	if sound:
		TSSfx.play(name_, pitch)


## Little butterflies flying up from a spot.
func spray(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-190, 190), _rng.randf_range(-330, -80)), "life": _rng.randf_range(0.6, 1.2), "c": c.lerp(Color.WHITE, _rng.randf() * 0.35)})


# -- the ring -------------------------------------------------------------------------

func start_line(p: Vector2) -> void:
	if not playing:
		return
	_down = true
	trail = PackedVector2Array([p])


## The finger moves on. Where the line crosses itself, that is a ring.
func draw_on(p: Vector2) -> void:
	if not _down or trail[-1].distance_to(p) < 6.0:
		return
	var last := trail[-1]
	for i in trail.size() - 2:
		var cross: Variant = Geometry2D.segment_intersects_segment(trail[i], trail[i + 1], last, p)
		if cross != null:
			var loop := PackedVector2Array([cross])
			loop.append_array(trail.slice(i + 1))
			if _close(loop):
				trail = PackedVector2Array([p])
				return
			break
	trail.append(p)
	var long := 0.0
	for i in range(trail.size() - 1, 0, -1):   # only the newest TRAIL of it
		long += trail[i].distance_to(trail[i - 1])
		if long > TRAIL:
			trail = trail.slice(i)
			break


## Let go: a line that has nearly come round closes itself.
func end_line() -> void:
	if _down and trail.size() > 6 and trail[0].distance_to(trail[-1]) < CLOSE:
		_close(trail.duplicate())
	_down = false
	trail.clear()


## A ring is closed. False if it is too small to be one.
func _close(loop: PackedVector2Array) -> bool:
	var area := 0.0
	for i in loop.size():
		area += loop[i].cross(loop[(i + 1) % loop.size()])
	if absf(area) * 0.5 < SMALL:
		return false
	var inside: Array = flies.filter(func(f: Dictionary) -> bool: return str(f["state"]) == "up" and Geometry2D.is_point_in_polygon(at_of(f), loop))
	if inside.is_empty():
		return true
	var stung := inside.any(func(f: Dictionary) -> bool: return f["bee"])
	_ring = loop
	_ring_age = 0.0
	_ring_good = not stung
	if stung:
		_sfx("miss")
		TSHaptics.medium()
		return true
	TSHaptics.light()
	for f: Dictionary in inside:
		f["state"] = "caught"
		popped += 1
		last_colour = f["c"]
		spray(at_of(f), COLOURS[f["c"]], 7)
		_sfx("tink", 0.8 + 0.12 * (popped % 6))
		popped_one.emit(popped)
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			start_line((event as InputEventMouseButton).position)
		else:
			end_line()
		accept_event()
	elif event is InputEventMouseMotion and _down:
		draw_on((event as InputEventMouseMotion).position)
		accept_event()


# -- drawing --------------------------------------------------------------------------

## A butterfly `r` from its middle to a wing's tip; `flap` 0 (shut) to 1 (open).
static func draw_butterfly(ci: CanvasItem, c: Vector2, r: float, col: Color, flap: float, turn := 0.0, ink := true) -> void:
	if r < 3.0:   # too small to see, or to draw
		return
	var open := lerpf(0.35, 1.0, flap)
	for s: float in [-1.0, 1.0]:
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		for k in 14:
			var a := TAU * k / 14.0
			upper.append(c + (Vector2((0.52 + cos(a) * 0.46) * open * s, -0.34 + sin(a) * 0.42 - cos(a) * 0.16) * r).rotated(turn))
			lower.append(c + (Vector2((0.38 + cos(a) * 0.32) * open * s, 0.38 + sin(a) * 0.32 + cos(a) * 0.08) * r).rotated(turn))
		for wing: PackedVector2Array in [lower, upper]:
			var fill := col if wing == upper else col.lerp(Color.WHITE, 0.35)
			ci.draw_colored_polygon(wing, fill)
			if ink:
				wing.append(wing[0])
				ci.draw_polyline(wing, INK, 4.0, true)
		if ink:
			ci.draw_circle(c + (Vector2(0.60 * open * s, -0.40) * r).rotated(turn), r * 0.13, Color(1, 1, 1, 0.8), true, -1.0, true)
	if ink:
		ci.draw_line(c + (Vector2(0, -0.38) * r).rotated(turn), c + (Vector2(0, 0.5) * r).rotated(turn), INK, r * 0.2, true)
		for s: float in [-1.0, 1.0]:
			ci.draw_line(c + (Vector2(0, -0.4) * r).rotated(turn), c + (Vector2(0.2 * s, -0.86) * r).rotated(turn), INK, 3.0, true)


static func draw_bee(ci: CanvasItem, c: Vector2, r: float, flap: float) -> void:
	for s: float in [-1.0, 1.0]:
		ci.draw_set_transform(c + Vector2(s * r * 0.34, -r * 0.62), s * lerpf(0.3, 0.8, flap), Vector2(0.55, 1.0))
		ci.draw_circle(Vector2.ZERO, r * 0.5 + 3.5, INK, true, -1.0, true)
		ci.draw_circle(Vector2.ZERO, r * 0.5, Color(0.88, 0.96, 1.0), true, -1.0, true)
	ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.76))
	ci.draw_circle(Vector2.ZERO, r * 0.86 + 4.5, INK, true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, r * 0.86, Color(1.0, 0.80, 0.26), true, -1.0, true)
	for x: float in [0.12, 0.5]:
		var tall := sqrt(0.74 - x * x) * r * 0.92
		ci.draw_line(Vector2(x * r, -tall), Vector2(x * r, tall), INK, r * 0.2, true)
	ci.draw_circle(Vector2(-r * 0.44, -r * 0.1), r * 0.11, INK, true, -1.0, true)
	ci.draw_line(Vector2(-r * 0.66, -r * 0.46), Vector2(-r * 0.28, -r * 0.30), INK, 4.0, true)   # cross
	ci.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if playing:
		for f: Dictionary in flies:
			if str(f["state"]) != "up":
				continue
			var p := at_of(f)
			var flap := absf(sin(_t * 9.0 + float(f["phase"]) * 3.0))
			if f["bee"]:
				draw_bee(self, p, 30.0, absf(sin(_t * 40.0)))
			else:
				draw_butterfly(self, p, 40.0, COLOURS[f["c"]], flap, sin(_t * 2.0 + float(f["phase"])) * 0.2)
	if trail.size() > 1:
		draw_polyline(trail, INK, 15.0, true)
		draw_polyline(trail, Color(0.62, 0.92, 0.46), 8.0, true)
	if _ring_age < 0.45 and _ring.size() > 2:
		var u := _ring_age / 0.45
		var c := Color(0.80, 1.0, 0.56) if _ring_good else Color(1.0, 0.45, 0.40)
		var line := _ring.duplicate()
		line.append(line[0])
		draw_polyline(line, Color(c, 1.0 - u), 10.0 + 14.0 * u, true)
	for b: Dictionary in _bits:
		draw_butterfly(self, b["p"], 17.0 * minf(float(b["life"]) * 2.0, 1.0) + 0.5, b["c"], absf(sin(_t * 14.0 + float(b["life"]) * 9.0)), 0.0, false)
