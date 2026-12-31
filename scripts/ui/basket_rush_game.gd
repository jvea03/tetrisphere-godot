class_name TSBasketRushGame
extends Control

## Basket Rush (TSBonusGame in Egg Hunt Meadow): half a minute of painted eggs
## rolling down a path, banded pink or spotted blue. A tap on the left or right
## of the screen sends the front one into the basket on that side. Now and then
## the baskets shake, then change sides (SWAPS), with no egg due while they do.
## An egg in the wrong basket, or one that rolls by, is lost.

signal popped_one(popped: int)     # one more in its own basket
signal finished(popped: int, total: int)

const SECONDS := 30.0
const FIRST := 2.4                 # when the first reaches the end of the path
const LAST := 29.3
const SWAPS := [9.0, 16.0, 22.5]
const WARN := 0.9                  # the baskets shake this long first
const SLIDE := 0.4                 # and take this long to change over; taps wait
const HUSH := 0.75                 # after a swap starts, before the next egg is due
const R := 25.0
const INK := TSUI.INK
const COLOURS := [Color(1.0, 0.55, 0.68), Color(0.42, 0.70, 0.98)]

var sky := Rect2(40.0, 60.0, 640.0, 700.0)   # the slope the path comes down
var ground := 1000.0
var sound := true
var eggs: Array = []               # {land, roll, c, state: "wait" "roll" "sent" "in" "lost", from, to, at, good}: `to` is the basket (its colour)
var total := 0
var popped := 0
var time := 0.0
var playing := false
var last_colour := 0
var swapped := false               # pink on the right
var _swaps := 0
var _slide := 0.0                  # seconds of the change-over left
var _shake := [0.0, 0.0]           # each colour's basket, after an egg
var _bits: Array = []              # {p, v, life, c}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Lays the whole roll out, then starts it.
func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	eggs.clear()
	popped = 0
	time = 0.0
	swapped = false
	_swaps = 0
	_slide = 0.0
	var land := FIRST
	var same := 0
	var c := _rng.randi() % 2
	while land <= LAST:
		for s: float in SWAPS:
			if land > s - 0.15 and land < s + HUSH:
				land = s + HUSH
		eggs.append({"land": land, "roll": lerpf(2.2, 1.7, land / SECONDS), "c": c, "state": "wait", "from": Vector2.ZERO, "to": 0, "at": 0.0, "good": false})
		var turn := _rng.randf() < 0.55 or same >= 2   # never more than three of one colour in a row
		same = 0 if turn else same + 1
		c = 1 - c if turn else c
		land += lerpf(0.86, 0.54, land / SECONDS) * _rng.randf_range(0.92, 1.08)
	total = eggs.size()
	playing = true


## The path's end, where an egg must have been sent by.
func line() -> float:
	return ground - 150.0


## The path, `u` from its top (0) to its end (1).
func path(u: float) -> Vector2:
	return Vector2(sky.get_center().x + sin(u * TAU) * minf(sky.size.x * 0.12, 70.0) * (1.0 - u * 0.4), lerpf(sky.position.y - 8.0, line(), u))


func _along(e: Dictionary) -> float:
	return 1.0 - (float(e["land"]) - time) / float(e["roll"])


## The side (0 left, 1 right) colour `c`'s basket is on.
func side_of(c: int) -> int:
	return 1 - c if swapped else c


func basket_at(c: int) -> Vector2:
	var u := float(side_of(c))
	if _slide > 0.0:
		u = lerpf(u, 1.0 - u, smoothstep(0.0, 1.0, _slide / SLIDE))
	var far := minf(sky.size.x * 0.5 - 60.0, 230.0)
	var hop := sin(clampf(_slide / SLIDE, 0.0, 1.0) * PI) * (46.0 if c == 0 else -30.0)
	return Vector2(sky.get_center().x + lerpf(-far, far, u), line() + 16.0 + hop)


## Whether the baskets are about to change sides.
func warning() -> bool:
	return _swaps < SWAPS.size() and time >= float(SWAPS[_swaps]) - WARN


func _process(delta: float) -> void:
	_t += delta
	if playing:
		step(delta)
	for k in 2:
		_shake[k] = maxf(float(_shake[k]) - delta * 3.0, 0.0)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.4) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	time += delta
	_slide = maxf(_slide - delta, 0.0)
	if _swaps < SWAPS.size() and time >= float(SWAPS[_swaps]):
		_swaps += 1
		swapped = not swapped
		_slide = SLIDE
		_sfx("whoosh")
	for e: Dictionary in eggs:
		match str(e["state"]):
			"wait":
				if time >= float(e["land"]) - float(e["roll"]):
					e["state"] = "roll"
			"roll":
				if time >= float(e["land"]) + 0.12:   # a breath of grace at the end
					e["state"] = "lost"
					spray(path(1.0), COLOURS[e["c"]], 5)
					_sfx("puff")
			"sent":
				if time >= float(e["at"]) + 0.22:
					e["state"] = "in" if e["good"] else "lost"
					var c: int = e["to"]
					_shake[c] = 1.0
					if not e["good"]:
						spray(basket_at(c), Color(0.62, 0.56, 0.60), 8)
	if time >= SECONDS:
		playing = false
		finished.emit(popped, total)


func seconds_left() -> float:
	return maxf(SECONDS - time, 0.0)


func _sfx(name_: String, pitch := 1.0) -> void:
	if sound:
		TSSfx.play(name_, pitch)


## Little eggs flying up from a spot.
func spray(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-200, 200), _rng.randf_range(-360, -100)), "life": _rng.randf_range(0.5, 1.1), "c": c.lerp(Color.WHITE, _rng.randf() * 0.4)})


## The front egg still on the path, or {}.
func front() -> Dictionary:
	for e: Dictionary in eggs:
		if str(e["state"]) == "roll":
			return e
	return {}


## Sends the front egg to `side` (0 left, 1 right).
func send(side: int) -> void:
	if not playing or _slide > 0.0:
		return
	var e := front()
	if e.is_empty() or _along(e) < 0.12:
		return
	e["from"] = path(clampf(_along(e), 0.0, 1.05))
	e["to"] = 0 if side_of(0) == side else 1   # the basket, wherever it goes from here
	e["at"] = time
	e["good"] = side_of(e["c"]) == side
	e["state"] = "sent"
	if e["good"]:
		popped += 1
		last_colour = e["c"]
		_sfx("tink", 0.8 + 0.12 * (popped % 6))
		TSHaptics.light()
		popped_one.emit(popped)
	else:
		_sfx("miss")
		TSHaptics.medium()


## Every finger counts, so two thumbs can overlap (see TSDanceGame).
func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		send(0 if (event as InputEventScreenTouch).position.x < sky.get_center().x else 1)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		send(0 if (event as InputEventMouseButton).position.x < sky.get_center().x else 1)
	else:
		return
	accept_event()


# -- drawing --------------------------------------------------------------------------

## A basket for eggs of colour `c`, its rim at `at`, a painted egg on its front.
static func draw_basket(ci: CanvasItem, at: Vector2, half: float, c: int, tilt := 0.0) -> void:
	ci.draw_set_transform(at, tilt, Vector2.ONE * half / 70.0)
	ci.draw_arc(Vector2(0, 2), 58.0, PI, TAU, 24, INK, 14.0, true)
	ci.draw_arc(Vector2(0, 2), 58.0, PI, TAU, 24, Color(0.86, 0.62, 0.42), 7.0, true)
	var body := PackedVector2Array([Vector2(-68, 0), Vector2(68, 0), Vector2(54, 76), Vector2(-54, 76)])
	ci.draw_colored_polygon(body, Color(0.95, 0.76, 0.54))
	for k in 5:
		ci.draw_line(Vector2(-54 + 27 * k, 4), Vector2(-42 + 21 * k, 74), Color(0.82, 0.58, 0.40), 5.0, true)
	ci.draw_line(Vector2(-60, 38), Vector2(60, 38), Color(0.82, 0.58, 0.40), 5.0, true)
	body.append(body[0])
	ci.draw_polyline(body, INK, 5.0, true)
	ci.draw_line(Vector2(-72, 0), Vector2(72, 0), INK, 24.0, true)
	ci.draw_line(Vector2(-70, 0), Vector2(70, 0), COLOURS[c], 15.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	var up := Vector2(0, 42).rotated(tilt) * half / 70.0
	TSEggStackGame.draw_egg(ci, at + up, 23.0 * half / 70.0, COLOURS[c], c, tilt)


func _draw() -> void:
	if playing:
		var warn := warning() and _slide <= 0.0
		# Baskets behind the path's front eggs; the one going round the back first.
		for c: int in [1, 0]:
			var tilt := sin(_t * 34.0 + c * 2.0) * 0.12 if warn else sin(float(_shake[c]) * 16.0) * 0.1 * float(_shake[c])
			var at := basket_at(c)
			draw_set_transform(at + Vector2(0, 78), 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, 74.0, Color(0.12, 0.28, 0.14, 0.25), true, -1.0, true)
			draw_set_transform(Vector2.ZERO)
			draw_basket(self, at, 70.0, c, tilt)
		var lead := front()
		for i in range(eggs.size() - 1, -1, -1):   # the front one on top
			var e: Dictionary = eggs[i]
			if str(e["state"]) == "roll":
				var u := _along(e)
				var p := path(u)
				var r := lerpf(R * 0.7, R * 1.15, clampf(u, 0.0, 1.0))
				if is_same(e, lead):
					draw_circle(p, r * 1.75, Color(1, 1, 1, 0.5), true, -1.0, true)
				TSEggStackGame.draw_egg(self, p, r, COLOURS[e["c"]], e["c"], sin(u * 9.0 + i) * 0.5)
			elif str(e["state"]) == "sent":
				var u := clampf((time - float(e["at"])) / 0.22, 0.0, 1.0)
				var p := (e["from"] as Vector2).lerp(basket_at(e["to"]), u) + Vector2(0, -sin(u * PI) * 70.0)
				TSEggStackGame.draw_egg(self, p, R * lerpf(1.1, 0.8, u), COLOURS[e["c"]], e["c"], u * 6.0)
	for b: Dictionary in _bits:
		draw_colored_polygon(TSEggStackGame.egg_points(b["p"], 7.0 * minf(float(b["life"]) * 2.0, 1.0) + 2.0), b["c"])
