class_name TSFireworksGame
extends Control

## The Fireworks Show's game (TSFireworksShow): rockets climb into the night
## and hang there glowing, five colours, each with its own mark. Swipe from
## one to the next of the same colour to link them; let go with MIN_LINK or
## more linked and they go off one after another. Fewer just slip off the
## line. Passing over another colour does nothing. One that hangs too long
## fizzles out. The show runs SECONDS, and there is no losing it.
##
## Rockets go up in waves (WAVES): each group is one colour, three or more,
## up together, so every one can be set off: the Ace is always possible.

signal popped_one(popped: int)     # one more went off
signal finished(popped: int, total: int)

const SECONDS := 30.0
const MIN_LINK := 3
## {time, the size of each colour's group}. One colour at a time, then two
## together, and a finale of three.
const WAVES := [[0.5, [3]], [2.6, [3]], [4.6, [4]], [6.8, [3, 3]], [9.8, [4, 3]], [12.8, [3, 3]], [15.6, [5]], [17.6, [3, 3]], [20.4, [4, 3]], [23.2, [3, 3, 3]]]
const RISE := 0.9                  # seconds from the ground to its place
const HANG := 4.4                  # and then glowing there
const WARN := 1.2                  # the last of them flickering
const STAGGER := 0.12              # between the rockets of a wave
const POP_GAP := 0.09              # between the pops of a line
const TOUCH := 62.0                # how near a finger has to pass
const R := 31.0
const SPREAD := 128.0              # the room each one likes to have

const INK := Color(0.27, 0.16, 0.19)
const COLOURS := [Color(1.0, 0.80, 0.25), Color(1.0, 0.42, 0.62), Color(0.36, 0.70, 1.0), Color(0.72, 0.50, 1.0), Color(0.36, 0.88, 0.58)]
const MARKS := ["star", "heart", "drop", "moon", "clover"]
const BURSTS := ["willow", "heart", "ring", "palm", "ring"]

var sky := Rect2(40.0, 60.0, 640.0, 700.0)   # where they hang
var ground := 1000.0               # where they climb from
var sound := true
var shells: Array = []             # {colour, at, from, go, pos, state, left, sway, pop_at}
var total := 0
var popped := 0
var time := 0.0
var playing := false
var linked: Array = []             # the line so far, in order
var _finger := Vector2.ZERO
var _down := false
var _show: TSFireworks
var _puffs: Array = []             # {pos, age}: where one fizzled
var _chain := 0                    # pops in the line going off, for the rising notes
var _seed := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_show = TSFireworks.new()
	_show.night = true
	_show.gap = Vector2(1.0e6, 1.0e6)     # only what is set off here
	_show._next_firework = 1.0e6
	_show.area = func() -> Rect2: return sky
	_show.ground = func(_x: float) -> float: return ground
	_show.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_show)


## Lays out a new show and starts it. A `seed_value` gives the same one each time.
func begin(seed_value := -1) -> void:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	shells.clear()
	linked.clear()
	_puffs.clear()
	popped = 0
	_chain = 0
	time = 0.0
	_down = false
	var last: Array = []
	for wave: Array in WAVES:
		# Not the last wave's colours again, or its leftovers would mix in.
		var colours := range(COLOURS.size()).filter(func(c: int) -> bool: return not last.has(c))
		if colours.size() < (wave[1] as Array).size():
			colours = range(COLOURS.size())
		for i in range(colours.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var c: int = colours[i]
			colours[i] = colours[j]
			colours[j] = c
		last = colours.slice(0, (wave[1] as Array).size())
		var go: float = wave[0]
		for g in last.size():
			for k in int(wave[1][g]):
				var at := _place(rng, go)
				shells.append({"colour": last[g], "at": at, "from": Vector2(lerpf(at.x, sky.get_center().x, 0.25), ground), "go": go,
					"pos": Vector2(at.x, ground), "state": "wait", "left": HANG, "sway": rng.randf() * TAU, "pop_at": 0.0})
				go += STAGGER
	total = shells.size()
	playing = true
	queue_redraw()


## A clear place in the sky for one going up at `go`: the roomiest of a few.
func _place(rng: RandomNumberGenerator, go: float) -> Vector2:
	var best := Vector2.ZERO
	var best_room := -1.0
	for attempt in 40:
		var p := Vector2(rng.randf_range(sky.position.x, sky.end.x), rng.randf_range(sky.position.y, sky.end.y))
		var room := 1.0e6
		for s in shells:
			if go - float(s["go"]) < RISE + HANG:
				room = minf(room, p.distance_to(s["at"]))
		if room > best_room:
			best_room = room
			best = p
		if room >= SPREAD * 1.3:
			break
	return best


func _process(delta: float) -> void:
	step(minf(delta, 0.1))
	if _show != null and _show.busy():
		_show.step(delta)
		_show.queue_redraw()
	if playing or not _puffs.is_empty() or (_show != null and _show.busy()):
		queue_redraw()


func step(delta: float) -> void:
	for p in _puffs.duplicate():
		p["age"] += delta
		if float(p["age"]) > 0.7:
			_puffs.erase(p)
	if not playing:
		return
	time += delta
	var any := false
	for s in shells:
		match str(s["state"]):
			"wait":
				any = true
				if time >= float(s["go"]):
					s["state"] = "rise"
					_sfx("whoosh", randf_range(1.2, 1.5))
			"rise":
				any = true
				var t := (time - float(s["go"])) / RISE
				if t >= 1.0:
					s["state"] = "hang"
					s["pos"] = s["at"]
				else:
					s["pos"] = (s["from"] as Vector2).lerp(s["at"], 1.0 - pow(1.0 - t, 2.2))
			"hang":
				any = true
				_float(s)
				s["left"] = float(s["left"]) - delta
				if float(s["left"]) <= 0.0:
					s["state"] = "gone"
					_puffs.append({"pos": s["pos"], "age": 0.0})
			"linked":   # one on the line waits for the finger
				any = true
				_float(s)
			"lit":
				any = true
				if time >= float(s["pop_at"]):
					_pop(s)
	if time >= SECONDS and _down:
		release()   # what is linked when the time is up goes off too
	var going := shells.any(func(s: Dictionary) -> bool: return str(s["state"]) == "lit")
	if (time >= SECONDS or not any) and not going:
		playing = false
		_down = false
		finished.emit(popped, total)


func _float(s: Dictionary) -> void:
	var sway := time * 1.3 + float(s["sway"])
	s["pos"] = (s["at"] as Vector2) + Vector2(sin(sway) * 7.0, cos(sway * 0.8) * 5.0)


func seconds_left() -> float:
	return maxf(SECONDS - time, 0.0)


# -- the swipe ------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(event.position)
		else:
			release()
	elif event is InputEventMouseMotion and _down:
		drag(event.position)


func press(p: Vector2) -> void:
	if not playing:
		return
	_down = true
	_finger = p
	_touch(p, p)


func drag(p: Vector2) -> void:
	if not _down:
		return
	_touch(_finger, p)
	_finger = p


## Links every one of the line's colour the finger passed, in the order it
## passed them (a fast swipe covers a lot of sky between two frames).
func _touch(a: Vector2, b: Vector2) -> void:
	var near: Array = []
	for s in shells:
		if not str(s["state"]) in ["rise", "hang"]:
			continue
		var on := Geometry2D.get_closest_point_to_segment(s["pos"], a, b)
		if on.distance_to(s["pos"]) <= TOUCH:
			near.append([a.distance_to(on), (s["pos"] as Vector2).distance_to(on), s])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] if not is_equal_approx(x[0], y[0]) else x[1] < y[1])
	for n: Array in near:
		var s: Dictionary = n[2]
		if not linked.is_empty() and int(linked[0]["colour"]) != int(s["colour"]):
			continue
		if str(s["state"]) == "rise":
			s["at"] = s["pos"]   # caught on the way up: it stays there
		s["state"] = "linked"
		linked.append(s)
		_sfx("tick", pow(2.0, mini(linked.size() - 1, 9) / 12.0 * 2.0))
		TSHaptics.light()


## Lets go: three or more go off, one after another down the line.
func release() -> void:
	_down = false
	var line := linked
	linked = []
	if line.size() < MIN_LINK:
		for s in line:
			s["state"] = "hang"
			s["left"] = maxf(float(s["left"]), WARN)
		return
	_chain = 0
	for k in line.size():
		line[k]["state"] = "lit"
		line[k]["pop_at"] = time + POP_GAP * k
	TSHaptics.medium()


func _pop(s: Dictionary) -> void:
	s["state"] = "popped"
	popped += 1
	if _show != null:
		_show._burst_firework(s["pos"], COLOURS[int(s["colour"])], BURSTS[int(s["colour"])])
	_sfx("popper" if _chain == 0 else "pop%d" % (_chain % 3), 1.0 + 0.08 * mini(_chain, 10))
	_chain += 1
	popped_one.emit(popped)


## The Ace: the year written in the sky.
func salute() -> void:
	if _show != null:
		_show._launch_year()


func _sfx(name_: String, pitch := 1.0) -> void:
	if sound:
		TSSfx.play(name_, pitch)


# -- drawing ------------------------------------------------------------------

func _draw() -> void:
	for p in _puffs:
		var t := float(p["age"]) / 0.7
		for k in 4:
			var a := TAU * k / 4.0 + 0.6
			draw_circle((p["pos"] as Vector2) + Vector2.from_angle(a) * (8.0 + 16.0 * t) + Vector2(0.0, 14.0 * t), 9.0 * (1.0 - t * 0.5), Color(0.62, 0.60, 0.74, 0.5 * (1.0 - t)), true, -1.0, true)
	var line := linked if not linked.is_empty() else shells.filter(func(s: Dictionary) -> bool: return str(s["state"]) == "lit")
	if not line.is_empty():
		var pts := PackedVector2Array()
		for s in line:
			pts.append(s["pos"])
		if _down:
			pts.append(_finger)
		if pts.size() > 1:
			var c: Color = COLOURS[int(line[0]["colour"])]
			draw_polyline(pts, Color(INK, 0.9), 15.0, true)
			draw_polyline(pts, c, 9.0, true)
			draw_polyline(pts, Color(1.0, 1.0, 0.94, 0.85), 3.0, true)
	for s in shells:
		match str(s["state"]):
			"rise": _draw_rocket(s)
			"hang", "linked", "lit": _draw_shell(s)


func _draw_rocket(s: Dictionary) -> void:
	var t := clampf((time - float(s["go"])) / RISE, 0.0, 1.0)
	var c: Color = COLOURS[int(s["colour"])]
	var head: Vector2 = s["pos"]
	var tail := (s["from"] as Vector2).lerp(s["at"], 1.0 - pow(1.0 - maxf(t - 0.22, 0.0), 2.2))
	for k in 7:
		var f := k / 7.0
		draw_circle(head.lerp(tail, f), 7.0 * (1.0 - f) + 1.5, Color(1.0, 0.92, 0.7, 0.7 * (1.0 - f)), true, -1.0, true)
	draw_circle(head, 15.0, INK, true, -1.0, true)
	draw_circle(head, 12.0, c, true, -1.0, true)
	draw_circle(head + Vector2(-3.5, -3.5), 3.5, Color(1, 1, 1, 0.7), true, -1.0, true)


func _draw_shell(s: Dictionary) -> void:
	var c: Color = COLOURS[int(s["colour"])]
	var at: Vector2 = s["pos"]
	var on := str(s["state"]) != "hang"
	var left := float(s["left"])
	var age := HANG - left
	var r := R * (1.0 + 0.22 * maxf(1.0 - age / 0.25, 0.0)) * (1.16 if on else 1.0)
	var dim := 0.0
	if not on and left < WARN:   # flickering out, and shrinking with it
		r *= lerpf(0.72, 1.0, left / WARN)
		dim = 0.45 if sin(left * 24.0) > 0.0 else 0.15
	var body := c.lerp(Color(0.45, 0.42, 0.58), dim)
	TSShipScene.glow(self, at, r * 2.3, c, (0.75 if on else 0.5) * (1.0 - dim))
	if on:
		draw_circle(at, r + 7.0, Color(1.0, 1.0, 0.94), true, -1.0, true)
	draw_circle(at, r + 3.5, INK, true, -1.0, true)
	draw_circle(at, r, body.darkened(0.16), true, -1.0, true)
	draw_circle(at + Vector2(-1.5, -2.5), r * 0.9, body, true, -1.0, true)
	_draw_mark(str(MARKS[int(s["colour"])]), at, r * 0.56)
	draw_circle(at + Vector2(-r * 0.48, -r * 0.54), r * 0.15, Color(1, 1, 1, 0.85), true, -1.0, true)


## Each colour's own mark, so they tell apart without the colour.
func _draw_mark(mark: String, at: Vector2, r: float) -> void:
	draw_colored_polygon(mark_points(mark, at, r), Color(1.0, 1.0, 0.96))


static func mark_points(mark: String, at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match mark:
		"star":
			for k in 10:
				pts.append(at + Vector2.from_angle(-PI * 0.5 + PI * k / 5.0) * (r * 1.1 if k % 2 == 0 else r * 0.5))
		"heart":
			for k in 24:
				var a := TAU * k / 24.0
				pts.append(at + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) / 17.0 * r)
		"drop":
			pts = PackedVector2Array([at + Vector2(0, -r * 1.1), at + Vector2(r * 0.8, 0), at + Vector2(0, r * 1.1), at + Vector2(-r * 0.8, 0)])
		"moon":
			for k in 13:
				pts.append(at + Vector2(r * 0.15, 0) + Vector2.from_angle(PI * 0.35 + TAU * 0.65 * k / 12.0) * r)
			for k in range(1, 12):
				var a := lerpf(-PI * 0.42, -PI * 1.58, k / 12.0)
				pts.append(at + Vector2(r * 0.55, 0) + Vector2.from_angle(a) * r * 0.78)
		"clover":
			for k in 36:
				var a := TAU * k / 36.0
				pts.append(at + Vector2.from_angle(a - PI * 0.5) * r * (0.78 + 0.34 * cos(a * 3.0)))
	return pts
