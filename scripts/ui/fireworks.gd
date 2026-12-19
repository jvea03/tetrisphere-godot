class_name TSFireworks
extends Control

## New Year's fireworks: now and then a rocket (or a volley of two or three)
## climbs from behind the horizon on a tapering trail and bursts in clear sky: a
## double ring, a gold willow that hangs and droops, a palm of a few thick
## plumes, or a heart. The first of them, and one in five after, writes the new
## year in the sky. Each star is a tapering streak from the middle of its burst; the last of it twinkles out. By day they
## have ink rims, like the rest of the toon camp, over a dusky halo that lifts
## the colours off the pale sky; at night they glow (added to the dark).
##
## Shared by Home (TSShipScene) and the sky behind the egg (game.gd). The host
## gives it `area` and `ground`, calls step() and redraws it.

const INK := Color(0.27, 0.16, 0.19)
const FIREWORK_COLOURS := [Color(1.0, 0.76, 0.12), Color(1.0, 0.32, 0.56), Color(0.22, 0.6, 1.0), Color(0.62, 0.36, 1.0), Color(0.16, 0.8, 0.5)]
const FIREWORK_GOLD := Color(1.0, 0.72, 0.16)
const FIREWORK_SHAPES := ["ring", "ring", "willow", "palm", "heart"]
const FIREWORK_DRAG := 3.0       # a star slows this fast: it goes out speed / drag
const FIREWORK_HALO := Color(0.46, 0.3, 0.86)
## The year's digits as strokes, in a box one wide and one tall, y down.
const FIREWORK_DIGITS := {
	"0": [Vector2(0.5, 0), Vector2(0.88, 0.14), Vector2(1, 0.5), Vector2(0.88, 0.86), Vector2(0.5, 1), Vector2(0.12, 0.86), Vector2(0, 0.5), Vector2(0.12, 0.14), Vector2(0.5, 0)],
	"1": [Vector2(0.2, 0.2), Vector2(0.55, 0), Vector2(0.55, 1)],
	"2": [Vector2(0, 0.24), Vector2(0.16, 0.05), Vector2(0.5, 0), Vector2(0.86, 0.06), Vector2(1, 0.28), Vector2(0.84, 0.5), Vector2(0, 1), Vector2(1, 1)],
	"3": [Vector2(0.05, 0.05), Vector2(0.6, 0), Vector2(0.95, 0.22), Vector2(0.45, 0.47), Vector2(1, 0.72), Vector2(0.6, 1), Vector2(0, 0.92)],
	"4": [Vector2(0.78, 1), Vector2(0.78, 0), Vector2(0, 0.68), Vector2(1, 0.68)],
	"5": [Vector2(0.95, 0), Vector2(0.1, 0), Vector2(0.05, 0.44), Vector2(0.6, 0.4), Vector2(1, 0.68), Vector2(0.65, 1), Vector2(0, 0.94)],
	"6": [Vector2(0.85, 0), Vector2(0.2, 0.36), Vector2(0, 0.72), Vector2(0.4, 1), Vector2(0.95, 0.8), Vector2(0.7, 0.5), Vector2(0.1, 0.6)],
	"7": [Vector2(0, 0), Vector2(1, 0), Vector2(0.36, 1)],
	"8": [Vector2(0.5, 0.47), Vector2(0.08, 0.24), Vector2(0.5, 0), Vector2(0.92, 0.24), Vector2(0.5, 0.47), Vector2(0, 0.74), Vector2(0.5, 1), Vector2(1, 0.74), Vector2(0.5, 0.47)],
	"9": [Vector2(0.9, 0.4), Vector2(0.3, 0.5), Vector2(0.05, 0.2), Vector2(0.6, 0), Vector2(1, 0.28), Vector2(0.8, 0.64), Vector2(0.15, 1)],
}
const FIREWORK_DIGIT := Vector2(50.0, 74.0)
const FIREWORK_DIGIT_GAP := 22.0

var area: Callable               # -> Rect2: the clear sky to burst in, in these coordinates (no size: none in view)
var ground: Callable             # (x) -> float: where the horizon is, for the rockets to climb from
var night := false               # a dark sky: no ink rims, and the halos take the burst's colour
var gap := Vector2(3.0, 5.5)     # seconds between one launch and the next
var _rockets: Array = []         # each {from, to, age, fuse, colour, shape}: climbing, then bursting
var _sparks: Array = []          # each {pos, vel, age, life, colour, size, fall}; a size under 0 is a burst's halo
var _next_firework := 1.5        # seconds till the next rocket goes up
var _year_shown := false         # the year has been up since this opened: it goes first


## Whether they fly now: on a New Year planet (Home and the levels dress by it).
static func in_season() -> bool:
	return TSSeasons.wants_fireworks(TSShipScene.theme_name())


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Anything in the air: nothing to draw otherwise.
func busy() -> bool:
	return not _rockets.is_empty() or not _sparks.is_empty()


## Moves everything on; the host says when (and redraws this, as often as it likes).
func step(delta: float) -> void:
	_next_firework -= delta
	if _next_firework <= 0.0:
		_next_firework = randf_range(gap.x, gap.y)
		if _year_shown and randf() > 0.2 or not _launch_year():
			_launch_fireworks(1 if randf() < 0.5 else randi_range(2, 3))
		else:
			_next_firework += 1.5   # the sky to itself while it is read
	for r in _rockets.duplicate():
		r["age"] = float(r["age"]) + delta
		if float(r["age"]) >= float(r["fuse"]):
			_rockets.erase(r)
			_burst_firework(r["to"], r["colour"], str(r["shape"]))
	for s in _sparks.duplicate():
		s["age"] += delta
		if s["age"] >= s["life"]:
			_sparks.erase(s)
			continue
		var v: Vector2 = s["vel"] * exp(-FIREWORK_DRAG * delta)
		v.y += float(s["fall"]) * delta
		s["vel"] = v
		s["pos"] = (s["pos"] as Vector2) + v * delta


## Sends up `count` rockets, one just after another, spread over the sky in
## view. None when there is no sky to see.
func _launch_fireworks(count: int) -> void:
	var sky: Rect2 = area.call()
	if sky.size.x <= 0.0:
		return
	var at := randf()
	for k in count:
		var x := lerpf(sky.position.x + 40.0, sky.end.x - 60.0, fposmod(at + float(k) / count + randf_range(-0.06, 0.06), 1.0))
		var foot: float = ground.call(x)
		var low := minf(foot, sky.end.y) - 85.0
		_rockets.append({"from": Vector2(x + randf_range(-50.0, 50.0), foot), "to": Vector2(x, randf_range(minf(sky.position.y, low), low)),
			"age": -0.35 * k, "fuse": randf_range(0.8, 1.0), "colour": FIREWORK_COLOURS[randi() % FIREWORK_COLOURS.size()],
			"shape": FIREWORK_SHAPES[randi() % FIREWORK_SHAPES.size()]})


## Sends up the rocket that bursts into the year, where the whole of it fits
## in the clear sky. False when there is no room in view.
func _launch_year() -> bool:
	var sky: Rect2 = area.call()
	var half := FIREWORK_DIGIT.x * 2.0 + FIREWORK_DIGIT_GAP * 1.5
	if sky.size.x < half * 2.0:
		return false
	var x := randf_range(sky.position.x + half, sky.end.x - half)
	var foot: float = ground.call(x)
	var floor_y := minf(foot, sky.end.y)
	if floor_y - sky.position.y < FIREWORK_DIGIT.y:
		return false
	_year_shown = true
	var y := minf(maxf(sky.position.y + FIREWORK_DIGIT.y * 0.5 + 12.0, floor_y - 160.0), floor_y - FIREWORK_DIGIT.y * 0.5 - 8.0)
	_rockets.append({"from": Vector2(x, foot), "to": Vector2(x, y), "age": 0.0, "fuse": 0.95, "colour": FIREWORK_GOLD, "shape": "year"})
	return true


## The year being rung in: this one, or next year's in its last days.
static func firework_year() -> String:
	return str(Time.get_datetime_dict_from_unix_time(int(TSClock.now()) + 7 * 86400)["year"])


func _burst_firework(at: Vector2, colour: Color, shape: String) -> void:
	var second: Color = FIREWORK_COLOURS[(FIREWORK_COLOURS.find(colour) + randi_range(1, FIREWORK_COLOURS.size() - 1)) % FIREWORK_COLOURS.size()]
	var reach := randf_range(115.0, 145.0)
	var turn := randf() * TAU
	_sparks.append({"pos": at, "vel": Vector2.ZERO, "age": 0.0, "life": 1.5, "colour": colour, "size": -reach * 1.5, "fall": 0.0})   # the halo and flash
	match shape:
		"year":
			var text := firework_year()
			var pitch := FIREWORK_DIGIT.x + FIREWORK_DIGIT_GAP
			for d in text.length():
				var corner := Vector2((d - text.length() * 0.5) * pitch + FIREWORK_DIGIT_GAP * 0.5, -FIREWORK_DIGIT.y * 0.5)
				var stroke := PackedVector2Array(FIREWORK_DIGITS[text[d]].map(func(p: Vector2) -> Vector2: return corner + p * FIREWORK_DIGIT))
				for p in _along_stroke(stroke, 12.0):
					_firework_star(at, p, FIREWORK_COLOURS[d % FIREWORK_COLOURS.size()], 6.5, randf_range(2.9, 3.3), 3.0)
					_sparks[-1]["streak"] = 0.0   # no streaks across the other digits once it has opened
		"willow":
			for k in 22:
				_firework_star(at, Vector2.from_angle(turn + TAU * k / 22.0) * reach * randf_range(0.6, 1.0), FIREWORK_GOLD, 5.5, randf_range(1.7, 2.2), 130.0)
		"palm":
			for k in 9:
				_firework_star(at, Vector2.from_angle(turn + TAU * k / 9.0) * reach * 1.05, colour, 10.0, randf_range(1.3, 1.5), 100.0)
			for k in 9:
				_firework_star(at, Vector2.from_angle(turn + TAU * (k + 0.5) / 9.0) * reach * 0.5, second, 5.5, 1.1, 70.0)
		"heart":
			for k in 26:
				var a := TAU * k / 26.0
				var p := Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)))
				_firework_star(at, p / 17.0 * reach * 0.9, FIREWORK_COLOURS[1], 6.5, 1.5, 25.0)
		_:
			for k in 20:
				_firework_star(at, Vector2.from_angle(turn + TAU * k / 20.0) * reach * randf_range(0.96, 1.04), colour, 7.0, randf_range(1.3, 1.6), 55.0)
			for k in 12:
				_firework_star(at, Vector2.from_angle(turn + TAU * (k + 0.5) / 12.0) * reach * 0.56, second, 6.0, randf_range(1.1, 1.4), 55.0)


## Points evenly along a stroke, about `gap` apart, both ends included.
func _along_stroke(stroke: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array([stroke[0]])
	for i in stroke.size() - 1:
		var n := maxi(1, roundi(stroke[i].distance_to(stroke[i + 1]) / gap))
		for k in range(1, n + 1):
			out.append(stroke[i].lerp(stroke[i + 1], float(k) / n))
	return out


## One star of a burst, thrown `out` from its middle before it slows and falls.
func _firework_star(at: Vector2, out: Vector2, colour: Color, size: float, life: float, fall: float) -> void:
	_sparks.append({"from": at, "pos": at, "vel": out * FIREWORK_DRAG, "age": 0.0, "life": life, "colour": colour, "size": size, "fall": fall})


func _draw() -> void:
	var ci := self
	for s in _sparks:   # the halos first, under every star
		if float(s["size"]) < 0.0:
			var gone := float(s["age"]) / float(s["life"])
			var reach := -float(s["size"])
			TSShipScene.glow(ci, s["pos"], reach * (0.7 + 0.3 * minf(gone * 4.0, 1.0)), s["colour"] if night else FIREWORK_HALO, (0.4 if night else 0.42) * (1.0 - gone))
			var flash := 1.0 - minf(float(s["age"]) / 0.22, 1.0)
			if flash > 0.0:
				TSShipScene.glow(ci, s["pos"], reach * 0.7, Color(1.0, 0.98, 0.86), flash)
	for r in _rockets:
		var t := float(r["age"]) / float(r["fuse"])
		if t <= 0.0:
			continue
		var from: Vector2 = r["from"]
		var to: Vector2 = r["to"]
		var head := from.lerp(to, 1.0 - pow(1.0 - t, 2.0))   # slowing as it tops out
		var tail := from.lerp(to, 1.0 - pow(1.0 - maxf(t - 0.28, 0.0), 2.0))
		if not night:
			_firework_streak(ci, tail, head, 8.0, INK, 0.85)
		_firework_streak(ci, tail, head, 5.0, r["colour"], 1.0)
		ci.draw_circle(head, 2.6, Color(1.0, 1.0, 0.9), true, -1.0, true)
	# Every ink rim before any colour, so no star's rim cuts across another.
	for pass_ink in ([false] if night else [true, false]):
		for s in _sparks:
			var size := float(s["size"])
			if size < 0.0:
				continue
			var gone := float(s["age"]) / float(s["life"])
			var fade := 1.0 - smoothstep(0.6, 1.0, gone)
			var r := size * (0.85 - 0.4 * gone)
			var head: Vector2 = s["pos"]
			# The streak runs back toward the middle of the burst, burning up from there.
			var tail := head.lerp(s["from"], lerpf(0.92, 0.12, smoothstep(0.12, 0.95, gone))) if not s.has("streak") else head - (s["vel"] as Vector2) * 0.1
			if pass_ink:
				_firework_streak(ci, tail, head, r + 2.2, INK, 0.8 * fade)
				continue
			_firework_streak(ci, tail, head, r, s["colour"], fade)
			ci.draw_circle(head, r * 0.45, Color(1.0, 1.0, 0.92, fade), true, -1.0, true)
			if gone > 0.5 and sin(float(s["age"]) * 26.0 + float(s["life"]) * 40.0) > 0.2:   # twinkling out
				var arm := r * 2.0
				for d: Vector2 in [Vector2(arm, 0.0), Vector2(0.0, arm)]:
					ci.draw_line(head - d, head + d, Color(1.0, 1.0, 0.9, fade), 2.2, true)


## A star and its trail: round at `head`, tapering away to nothing at `tail`.
func _firework_streak(ci: CanvasItem, tail: Vector2, head: Vector2, r: float, colour: Color, alpha: float) -> void:
	var along := head - tail
	if along.length() > r:
		var side := along.orthogonal().normalized() * r
		ci.draw_primitive(PackedVector2Array([head + side, head - side, tail]),
			PackedColorArray([Color(colour, alpha), Color(colour, alpha), Color(colour, alpha * 0.15)]), PackedVector2Array())
	ci.draw_circle(head, r, Color(colour, alpha), true, -1.0, true)
