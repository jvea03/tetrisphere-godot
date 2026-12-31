class_name TSCandyCatchGame
extends Control

## Candy Heart Catch (TSBonusGame at Valentine's): half a minute of candy
## hearts falling from the sky, and a basket that follows the finger to catch
## them. A cracked heart in the basket makes it wobble, and it catches nothing
## for a moment. The falls are laid out before it starts so that every sweet one
## can be reached (REACH), whatever the seed.

signal popped_one(popped: int)     # one more caught
signal finished(popped: int, total: int)

const SECONDS := 30.0
const FIRST := 2.3                 # when the first lands
const LAST := 29.0
const REACH := 520.0               # how fast the basket ever has to go, of the 2,200 it can
const BASKET := 74.0               # half its width
const R := 27.0
const WOBBLE := 0.8
const INK := TSUI.INK
const COLOURS := [Color(1.0, 0.62, 0.74), Color(1.0, 0.86, 0.5), Color(0.62, 0.86, 1.0), Color(0.8, 0.68, 1.0), Color(0.66, 0.92, 0.7)]

var sky := Rect2(40.0, 60.0, 640.0, 700.0)   # where they fall
var ground := 1000.0
var sound := true
var candies: Array = []            # {x, land, fall, c, bad, state: "wait" "fall" "caught" "missed", turn}
var total := 0
var popped := 0
var time := 0.0
var playing := false
var last_colour := 0
var basket := 360.0
var _want := 360.0
var _down := false
var _wobble := 0.0
var _bits: Array = []              # {p, v, life, c}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Lays the whole fall out, then starts it.
func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	candies.clear()
	popped = 0
	time = 0.0
	_wobble = 0.0
	var left := sky.position.x + BASKET
	var right := sky.end.x - BASKET
	basket = sky.get_center().x
	_want = basket
	var x := basket
	var land := FIRST
	var next_bad := 7.0
	while land <= LAST:
		var hard := clampf(land / SECONDS, 0.0, 1.0)
		_add(x, land, false)
		var gap := lerpf(0.86, 0.5, hard) * _rng.randf_range(0.85, 1.15)
		var way := 1.0 if _rng.randf() < 0.5 else -1.0
		var to := x + way * _rng.randf_range(0.35, 1.0) * REACH * gap
		if to < left or to > right:
			to = clampf(x - (to - x), left, right)
		if land > next_bad:   # a cracked one, landing well clear of the way between the two
			var clear := BASKET + R + 60.0
			var spots: Array = [minf(x, to) - clear, maxf(x, to) + clear].filter(func(s: float) -> bool: return s > sky.position.x + R and s < sky.end.x - R)
			if not spots.is_empty():
				_add(spots[_rng.randi() % spots.size()], land + gap * 0.5, true)
				next_bad = land + lerpf(3.0, 1.5, hard)
		x = to
		land += gap
	total = candies.filter(func(c: Dictionary) -> bool: return not c["bad"]).size()
	playing = true


func _add(x: float, land: float, bad: bool) -> void:
	candies.append({"x": x, "land": land, "fall": lerpf(2.1, 1.5, clampf(land / SECONDS, 0.0, 1.0)), "c": _rng.randi() % COLOURS.size(), "bad": bad, "state": "wait", "turn": _rng.randf_range(-0.4, 0.4)})


## The basket's rim, where a candy is caught or goes by.
func line() -> float:
	return ground - 96.0


func at_of(c: Dictionary) -> Vector2:
	var u := 1.0 - (float(c["land"]) - time) / float(c["fall"])
	return Vector2(c["x"], lerpf(sky.position.y - 60.0, line(), u))


func _process(delta: float) -> void:
	_t += delta
	if playing:
		step(delta)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.4) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	time += delta
	_wobble = maxf(_wobble - delta, 0.0)
	basket = move_toward(basket, clampf(_want, sky.position.x + BASKET * 0.6, sky.end.x - BASKET * 0.6), 2200.0 * delta)
	for c: Dictionary in candies:
		if str(c["state"]) == "wait" and time >= float(c["land"]) - float(c["fall"]):
			c["state"] = "fall"
		if str(c["state"]) != "fall" or time < float(c["land"]):
			continue
		var over := absf(float(c["x"]) - basket) < BASKET + R * 0.5
		if c["bad"]:
			c["state"] = "caught" if over else "missed"
			if over:
				_wobble = WOBBLE
				spray(Vector2(c["x"], line()), Color(0.55, 0.45, 0.55), 10)
				_sfx("miss")
				TSHaptics.medium()
		elif over and _wobble <= 0.0:
			c["state"] = "caught"
			popped += 1
			last_colour = c["c"]
			spray(Vector2(c["x"], line()), COLOURS[c["c"]], 7)
			_sfx("tink", 0.8 + 0.12 * (popped % 6))
			popped_one.emit(popped)
		else:
			c["state"] = "missed"
			spray(Vector2(c["x"], ground - 40.0), COLOURS[c["c"]].darkened(0.1), 5)
			_sfx("puff")
	if time >= SECONDS:
		playing = false
		finished.emit(popped, total)


func seconds_left() -> float:
	return maxf(SECONDS - time, 0.0)


func _sfx(name_: String, pitch := 1.0) -> void:
	if sound:
		TSSfx.play(name_, pitch)


## Little hearts flying out from a spot.
func spray(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-190, 190), _rng.randf_range(-340, -90)), "life": _rng.randf_range(0.5, 1.1), "c": c.lerp(Color.WHITE, _rng.randf() * 0.4)})


## The basket follows the finger from wherever it goes down.
func move_to(x: float) -> void:
	_want = x


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_down = (event as InputEventMouseButton).pressed
		if _down:
			move_to((event as InputEventMouseButton).position.x)
		accept_event()
	elif event is InputEventMouseMotion and _down:
		move_to((event as InputEventMouseMotion).position.x)
		accept_event()


# -- drawing --------------------------------------------------------------------------

static func draw_candy(ci: CanvasItem, at: Vector2, r: float, c: Color, turn: float, bad := false) -> void:
	if bad:
		TSCupidsArrowGame.draw_heart(ci, at, r, Color(0.5, 0.42, 0.52), turn)
		var crack := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -0.45), Vector2(-0.2, -0.1), Vector2(0.18, 0.12), Vector2(-0.08, 0.42), Vector2(0.06, 0.8)]:
			crack.append(at + (p * r).rotated(turn))
		ci.draw_polyline(crack, INK, 4.5, true)
		return
	TSCupidsArrowGame.draw_heart(ci, at, r, c, turn)
	var inner := TSCupidsArrowGame.heart_points(at + Vector2(0, -r * 0.02), r * 0.68, turn)
	inner.append(inner[0])
	ci.draw_polyline(inner, c.lerp(Color.WHITE, 0.6), 3.0, true)


## The basket, `full` (0 to 1) of candy hearts.
static func draw_basket(ci: CanvasItem, c: Vector2, half: float, full: float, tilt := 0.0) -> void:
	ci.draw_set_transform(c, tilt, Vector2.ONE * half / BASKET)
	ci.draw_arc(Vector2(0, 2), 62.0, PI, TAU, 24, INK, 14.0, true)
	ci.draw_arc(Vector2(0, 2), 62.0, PI, TAU, 24, Color(0.86, 0.6, 0.42), 7.0, true)
	for k in ceili(full * 9.0):
		draw_candy(ci, Vector2(-48.0 + 24.0 * (k % 5) + (12.0 if k > 4 else 0.0), -8.0 - (16.0 if k > 4 else 0.0)), 17.0, COLOURS[k % 5], (k % 3 - 1) * 0.3)
	var body := PackedVector2Array([Vector2(-74, 0), Vector2(74, 0), Vector2(58, 62), Vector2(-58, 62)])
	ci.draw_colored_polygon(body, Color(0.93, 0.7, 0.5))
	for k in 5:
		ci.draw_line(Vector2(-58 + 29 * k, 4), Vector2(-46 + 23 * k, 60), Color(0.8, 0.54, 0.38), 5.0, true)
	ci.draw_line(Vector2(-66, 32), Vector2(66, 32), Color(0.8, 0.54, 0.38), 5.0, true)
	body.append(body[0])
	ci.draw_polyline(body, INK, 5.0, true)
	ci.draw_line(Vector2(-78, 0), Vector2(78, 0), INK, 20.0, true)
	ci.draw_line(Vector2(-76, 0), Vector2(76, 0), Color(1.0, 0.62, 0.74), 12.0, true)
	TSCupidsArrowGame.draw_heart(ci, Vector2(0, 28), 17.0, Color(1.0, 0.42, 0.58))
	ci.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if playing:
		for c: Dictionary in candies:
			if str(c["state"]) == "fall":
				var p := at_of(c)
				draw_candy(self, p, R, COLOURS[c["c"]], float(c["turn"]) + sin(_t * 3.0 + float(c["x"])) * 0.2, c["bad"])
		draw_basket(self, Vector2(basket, line() + 10.0), BASKET, clampf(float(popped) / maxi(total, 1), 0.0, 1.0), sin(_wobble * 40.0) * 0.16 * minf(_wobble * 3.0, 1.0))
	for b: Dictionary in _bits:
		draw_colored_polygon(TSCupidsArrowGame.heart_points(b["p"], 9.0 * minf(float(b["life"]) * 2.0, 1.0) + 2.0), b["c"])
