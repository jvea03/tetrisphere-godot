class_name TSFourLeafGame
extends Control

## Four-Leaf Frenzy (TSBonusGame in Lucky Clover): half a minute of clovers
## springing up in a meadow and folding away again. The player taps the
## four-leaf ones; a three-leaf one only shakes its head, and nothing can be
## picked for a moment. All of it is laid out before it starts, each four-leaf
## clover with its own time (STAY) in full before the end.

signal popped_one(popped: int)     # one more four-leaf picked
signal finished(popped: int, total: int)

const SECONDS := 30.0
const COLS := 4
const ROWS := 5
const GROW := 0.22
const OOPS := 0.6                  # nothing can be picked this long after a three-leaf
const COLOURS := [Color(0.42, 0.78, 0.40), Color(0.30, 0.68, 0.40), Color(0.58, 0.84, 0.42), Color(0.36, 0.74, 0.52)]
const INK := TSUI.INK

var sky := Rect2(40.0, 60.0, 640.0, 700.0)   # the meadow they grow in
var ground := 1000.0
var sound := true
var clovers: Array = []            # {cell, at, go, end, four, c, turn, state: "wait" "up" "picked" "gone", shake}
var total := 0
var popped := 0
var time := 0.0
var playing := false
var last_colour := 0
var _oops := 0.0
var _bits: Array = []              # {p, v, life, c}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Seconds a four-leaf clover stays up.
static func stay(at: float) -> float:
	return lerpf(3.2, 2.1, clampf(at / SECONDS, 0.0, 1.0))


## Plants the whole half minute, then starts it.
func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	clovers.clear()
	popped = 0
	time = 0.0
	_oops = 0.0
	var free: Array = []           # cell -> when it is empty again
	free.resize(COLS * ROWS)
	free.fill(0.0)
	var go := 0.4
	while go + stay(go) + GROW <= SECONDS - 0.2:
		var hard := go / SECONDS
		_plant(free, go, true)
		for k in (1 if go < 3.0 else (2 if hard < 0.55 else 3)):
			_plant(free, go + _rng.randf_range(0.0, 0.5), false)
		go += lerpf(1.05, 0.68, hard) * _rng.randf_range(0.9, 1.1)
	total = clovers.filter(func(c: Dictionary) -> bool: return c["four"]).size()
	playing = true


func _plant(free: Array, go: float, four: bool) -> void:
	var open: Array = range(COLS * ROWS).filter(func(i: int) -> bool: return float(free[i]) <= go)
	if open.is_empty():
		return
	var cell: int = open[_rng.randi() % open.size()]
	var end := go + GROW + (stay(go) if four else stay(go) * _rng.randf_range(0.8, 1.1))
	free[cell] = end + 0.35
	var step_by := Vector2(sky.size.x / COLS, sky.size.y / ROWS)
	@warning_ignore("integer_division")
	var at := sky.position + step_by * Vector2(cell % COLS + 0.5, cell / COLS + 0.5) + Vector2(_rng.randf_range(-0.14, 0.14), _rng.randf_range(-0.12, 0.12)) * step_by
	clovers.append({"cell": cell, "at": at, "go": go, "end": end, "four": four, "c": _rng.randi() % COLOURS.size(), "turn": _rng.randf() * TAU, "state": "wait", "shake": 0.0})


func radius() -> float:
	return clampf(minf(sky.size.x / COLS, sky.size.y / ROWS) * 0.34, 30.0, 54.0)


func _process(delta: float) -> void:
	_t += delta
	if playing:
		step(delta)
	for c: Dictionary in clovers:
		c["shake"] = maxf(float(c["shake"]) - delta * 2.0, 0.0)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.4) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	time += delta
	_oops = maxf(_oops - delta, 0.0)
	for c: Dictionary in clovers:
		if str(c["state"]) == "wait" and time >= float(c["go"]):
			c["state"] = "up"
		elif str(c["state"]) == "up" and time >= float(c["end"]):
			c["state"] = "gone"
	if time >= SECONDS:
		playing = false
		finished.emit(popped, total)


func seconds_left() -> float:
	return maxf(SECONDS - time, 0.0)


func _sfx(name_: String, pitch := 1.0) -> void:
	if sound:
		TSSfx.play(name_, pitch)


## Little clovers flying up from a spot.
func spray(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-210, 210), _rng.randf_range(-380, -100)), "life": _rng.randf_range(0.5, 1.1), "c": c.lerp(Color(1.0, 0.88, 0.4), _rng.randf() * 0.6)})


## A tap: the nearest clover up, if the finger is on one.
func press(p: Vector2) -> void:
	if not playing or _oops > 0.0:
		return
	var near := {}
	for c: Dictionary in clovers:
		if str(c["state"]) == "up" and p.distance_to(c["at"]) < radius() * 1.35 and (near.is_empty() or p.distance_to(c["at"]) < p.distance_to(near["at"])):
			near = c
	if near.is_empty():
		return
	if not near["four"]:
		near["shake"] = 1.0
		_oops = OOPS
		_sfx("miss")
		TSHaptics.medium()
		return
	near["state"] = "picked"
	popped += 1
	last_colour = near["c"]
	spray(near["at"], COLOURS[near["c"]], 10)
	_sfx("tink", 0.8 + 0.12 * (popped % 6))
	TSHaptics.light()
	popped_one.emit(popped)


## Every finger counts, so two thumbs can overlap (see TSDanceGame).
func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		press((event as InputEventScreenTouch).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press((event as InputEventMouseButton).position)
	else:
		return
	accept_event()


# -- drawing --------------------------------------------------------------------------

## A clover of `leaves` heart-shaped leaves on a stalk.
static func draw_clover(ci: CanvasItem, c: Vector2, r: float, leaves: int, col: Color, turn := 0.0, ink := true) -> void:
	if r < 3.0:   # too small to see, or to draw
		return
	var edge := minf(7.0, r * 0.28)   # a thinner outline while it is tiny
	var stalk := Vector2.from_angle(turn + PI * 0.5 + PI / leaves)
	var foot := c + stalk * r * 1.25 + stalk.orthogonal() * r * 0.2
	if ink:
		ci.draw_line(c, foot, INK, r * 0.12 + edge * 0.7, true)
	ci.draw_line(c, foot, col.darkened(0.2), r * 0.12 + 1.0, true)
	for pass_ in (2 if ink else 1):
		for k in leaves:
			var d := Vector2.from_angle(turn - PI * 0.5 + TAU * (k + (0.5 if leaves == 4 else 0.0)) / leaves)
			var leaf := TSCupidsArrowGame.heart_points(c + d * r * 0.56, r * (0.5 if leaves == 4 else 0.56), d.angle() + PI * 0.5)
			if ink and pass_ == 0:
				leaf.append(leaf[0])
				ci.draw_polyline(leaf, INK, edge, true)
			else:
				ci.draw_colored_polygon(leaf, col)
				ci.draw_line(c + d * r * 0.16, c + d * r * 0.72, col.lightened(0.35), maxf(r * 0.06, 1.0), true)


func _draw() -> void:
	if playing:
		var r := radius()
		for c: Dictionary in clovers:
			if str(c["state"]) != "up":
				continue
			var up := minf((time - float(c["go"])) / GROW, 1.0)
			var fold := clampf((float(c["end"]) - time) / 0.25, 0.0, 1.0)
			var s := r * (1.0 + 0.18 * sin(up * PI)) * up * fold
			var at: Vector2 = c["at"]
			var shake := float(c["shake"])
			at.x += sin(shake * 40.0) * 9.0 * shake
			draw_set_transform(at + Vector2(0, r * 0.9), 0.0, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, s * 0.8, Color(0.10, 0.30, 0.16, 0.25), true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			var last := float(c["end"]) - time < 0.8   # about to fold: trembling
			var col: Color = COLOURS[c["c"]]
			if shake > 0.0:
				col = col.lerp(Color(0.62, 0.62, 0.56), minf(shake * 1.5, 1.0))
			draw_clover(self, at, s, 4 if c["four"] else 3, col, float(c["turn"]) + sin(_t * (16.0 if last else 1.8) + float(c["turn"])) * 0.07)
	for b: Dictionary in _bits:
		draw_clover(self, b["p"], 11.0 * minf(float(b["life"]) * 2.0, 1.0), 4, b["c"], float(b["life"]) * 4.0, false)
