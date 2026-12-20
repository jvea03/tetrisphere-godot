class_name TSTrailGame
extends Control

## The expedition trail: an endless runner in the Expeditions card, played
## while a team is out. The team runs along the trail, the lead critter in
## front and the others behind; a tap makes them jump. Rocks, logs and stumps
## come at them -- one bump ends the run -- and what the expedition is out
## for (coins, materials or fuel) floats along the way, low and high, to be
## run through. A run lasts RUN_SECONDS, getting harder all the way (difficulty()):
## faster, things closer together, more of them in the way, bigger, and two
## at once to clear in one jump -- then a finish line, and the team cheers.
##
## Each pickup is `picked` for the card to pay (TSExpeditions.trail_pay);
## there are TSExpeditions.TRAIL_ROUNDS runs every six hours, as the mine's
## bonus rounds go.

signal started                 # the first tap of a run that was ready
signal picked(total: int)      # one more pickup: `total` so far
signal finished(total: int)    # a bump: the run is over

const W := 560.0
const H := 300.0
const GROUND := 238.0
const LEAD_X := 205.0
const LEAD_SIZE := 92.0
const FOLLOW_SIZE := 64.0
const FOLLOW_GAP := 66.0          # between the runners
const HIT_R := 30.0               # the lead's bump circle
const PICK_R := 18.0
const GRAVITY := 2700.0
const JUMP := 1000.0              # up-speed of a jump: about 185 high, 0.74 s
const SPEED := 300.0              # px a second at the start
const RUN_SECONDS := 30.0         # a run made it to the finish
const MAX_SPEED := 640.0

const SKY := Color(0.78, 0.9, 1.0)
const SKY_LOW := Color(0.96, 0.95, 0.86)
const HILL := Color(0.66, 0.86, 0.66)
const HILL_FAR := Color(0.78, 0.9, 0.78)
const DIRT := Color(0.84, 0.68, 0.5)
const DIRT_DARK := Color(0.72, 0.55, 0.4)
const GRASS := Color(0.5, 0.78, 0.46)
const STONE := Color(0.79, 0.78, 0.87)
const BARK := Color(0.66, 0.44, 0.32)
const WOOD := Color(0.97, 0.83, 0.6)
const GOLD := Color(1.0, 0.8, 0.3)
const FUEL := Color(1.0, 0.62, 0.25)

var kind := "coins"            # "coins", "materials" or "fuel": what floats along
var total := 0
var playing := false
var waiting := false           # ready: nothing moves till the first tap
var speed := SPEED
var _y := 0.0                  # the lead's height off the ground (up is negative)
var _vy := 0.0
var _trail: Array = []         # [run distance, _y] lately, for the followers to copy
var _dist := 0.0               # how far the run has gone
var _next_at := 0.0            # the run distance of the next thing to come
var _things: Array = []        # {x, y, w, h, what: rock/log/stump/pick, alt}
var _sparks: Array = []        # {p, v, life, color, r}
var _over := false
var _done := false             # made it to the finish
var _time := 0.0               # seconds into the run
var _finish_put := false
var _tumble := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _lead: TSIcon
var _followers: Array = []     # TSIcons


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	set_process(true)


## The team out: the first one leads.
func setup(what: String, team: Array) -> void:
	kind = what
	for f in _followers:
		(f as Node).queue_free()
	_followers.clear()
	if is_instance_valid(_lead):
		_lead.queue_free()
	for i in range(team.size() - 1, 0, -1):   # the back ones first, under the lead
		var f := TSIcon.make("critter", FOLLOW_SIZE, int(team[i]))
		f.size = Vector2(FOLLOW_SIZE, FOLLOW_SIZE)
		f.pivot_offset = f.size * 0.5
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.set_meta("slot", i)
		add_child(f)
		_followers.append(f)
	_lead = TSIcon.make("critter", LEAD_SIZE, int(team[0]) if not team.is_empty() else 0)
	_lead.size = Vector2(LEAD_SIZE, LEAD_SIZE)
	_lead.pivot_offset = _lead.size * 0.5
	_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lead)
	_place_runners()


## A new run, ready and waiting for the first tap (which jumps, and counts).
func ready_up() -> void:
	total = 0
	_over = false
	_done = false
	_time = 0.0
	_finish_put = false
	_tumble = 0.0
	playing = false
	waiting = true
	speed = SPEED
	_y = 0.0
	_vy = 0.0
	_dist = 0.0
	_trail.clear()
	_things.clear()
	_sparks.clear()
	_next_at = 420.0
	_place_runners()
	queue_redraw()


## Stops where it is (the card closed or changed): what was picked up is kept.
func stop() -> void:
	playing = false
	waiting = false


## Nothing to play: the team just jogs on the spot.
func idle() -> void:
	stop()
	_over = false
	_done = false
	_time = 0.0
	_tumble = 0.0
	_things.clear()
	_y = 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var tap := (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if not tap:
		return
	accept_event()
	if waiting:
		waiting = false
		playing = true
		started.emit()
	if playing and _y >= -0.5:
		_vy = -JUMP
		TSSfx.play("whoosh", 1.3)


func _process(delta: float) -> void:
	_t += delta
	if playing:
		_time += delta
		speed = lerpf(SPEED, MAX_SPEED, difficulty())
		var step := speed * delta
		_dist += step
		for th: Dictionary in _things:
			th["x"] = float(th["x"]) - step
		_things = _things.filter(func(th: Dictionary) -> bool: return float(th["x"]) + float(th["w"]) > -40.0 and not th.get("got", false))
		var left := RUN_SECONDS - _time
		if left > 2.2:
			while _dist + W + 60.0 >= _next_at:
				_spawn()
		elif not _finish_put:   # the finish line, coming in to meet the lead at the end
			_finish_put = true
			_things.append({"x": LEAD_X + speed * left, "y": GROUND, "w": 24.0, "h": 150.0, "what": "finish", "alt": 0.0})
		if left <= 0.0:
			_finish()
		_vy += GRAVITY * delta
		_y = minf(_y + _vy * delta, 0.0)
		if _y >= 0.0:
			_vy = 0.0
		_trail.append([_dist, _y])
		while _trail.size() > 2 and float(_trail[0][0]) < _dist - FOLLOW_GAP * 3.0 - 40.0:
			_trail.pop_front()
		_collide()
	elif _over:
		_tumble = minf(_tumble + delta * 2.5, 1.0)
	for s: Dictionary in _sparks:
		s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
		s["v"] = (s["v"] as Vector2) + Vector2(0.0, 600.0) * delta
		s["life"] = float(s["life"]) - delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["life"]) > 0.0)
	_place_runners()
	queue_redraw()


## What comes next: a rock, a log or a stump, often with pickups over it, or
## a line of pickups along the ground or up high.
func _spawn() -> void:
	var x := _next_at - _dist + LEAD_X
	var hard := difficulty()
	if _rng.randf() < 0.5 + 0.35 * hard:
		var what: String = ["rock", "log", "stump"][_rng.randi() % 3]
		var size: Vector2 = {"rock": Vector2(52, 40), "log": Vector2(64, 34), "stump": Vector2(40, 54)}[what]
		size *= _rng.randf_range(0.9 + 0.15 * hard, 1.05 + 0.25 * hard)
		_things.append({"x": x, "y": GROUND, "w": size.x, "h": size.y, "what": what, "alt": _rng.randf()})
		if _rng.randf() < 0.6:   # pickups in an arc over it, for a jump at the right time
			for i in 3:
				var u := float(i - 1)
				_things.append({"x": x + size.x * 0.5 + u * 46.0 - PICK_R, "y": GROUND - 150.0 + absf(u) * 34.0, "w": PICK_R * 2.0, "h": PICK_R * 2.0, "what": "pick", "alt": _rng.randf()})
		if hard > 0.45 and _rng.randf() < hard * 0.55:   # a second right behind: one long jump clears both
			var w2 := size.x * 0.8
			_things.append({"x": x + size.x + 34.0, "y": GROUND, "w": w2, "h": size.y * 0.8, "what": "rock", "alt": _rng.randf()})
			size.x += 34.0 + w2
		# the next, closer (in time) the harder it gets, never closer than a jump and a landing
		_next_at += size.x + speed * _rng.randf_range(0.85, 1.6 - 0.55 * hard) + 60.0
	else:
		var high := _rng.randf() < 0.35
		var n := _rng.randi_range(3, 5)
		for i in n:
			_things.append({"x": x + i * 44.0, "y": GROUND - (150.0 if high else 34.0), "w": PICK_R * 2.0, "h": PICK_R * 2.0, "what": "pick", "alt": _rng.randf()})
		_next_at += n * 44.0 + speed * _rng.randf_range(0.45, 0.8 - 0.3 * hard)


## 0 at the start of a run, 1 at its end: how hard it is now.
func difficulty() -> float:
	return clampf(_time / RUN_SECONDS, 0.0, 1.0)


## Made it to the end: the team cheers.
func _finish() -> void:
	playing = false
	_done = true
	_vy = 0.0
	_y = 0.0
	_spray(Vector2(LEAD_X, GROUND - 120.0), 16, GOLD)
	_spray(Vector2(LEAD_X - 60.0, GROUND - 100.0), 12, Color(1.0, 0.62, 0.74))
	TSSfx.play("win")
	TSHaptics.light()
	finished.emit(total)


func _lead_centre() -> Vector2:
	return Vector2(LEAD_X, GROUND - LEAD_SIZE * 0.42 + _y)


func _collide() -> void:
	var c := _lead_centre()
	for th: Dictionary in _things:
		var r := Rect2(float(th["x"]), float(th["y"]) - float(th["h"]), float(th["w"]), float(th["h"]))
		if th["what"] == "finish":
			continue
		if th["what"] == "pick":
			if c.distance_to(r.get_center()) < HIT_R + PICK_R:
				th["got"] = true
				total += 1
				_spray(r.get_center(), 6, _pick_colour())
				TSSfx.play("tink" if total % 2 == 0 else "coin", 1.0 + minf(total, 40) * 0.008)
				picked.emit(total)
		else:
			var near := Vector2(clampf(c.x, r.position.x + 6.0, r.end.x - 6.0), clampf(c.y, r.position.y + 6.0, r.end.y))
			if c.distance_to(near) < HIT_R:
				_bump(r)
				return


func _bump(at: Rect2) -> void:
	playing = false
	_over = true
	_spray(Vector2(at.position.x, at.position.y + 6.0), 10, STONE if at.size.x < 60.0 else BARK)
	TSSfx.play("miss")
	TSHaptics.light()
	finished.emit(total)


func _spray(at: Vector2, n: int, color: Color) -> void:
	for i in n:
		var a := _rng.randf_range(-PI * 0.95, -PI * 0.05)
		_sparks.append({"p": at, "v": Vector2(cos(a), sin(a)) * _rng.randf_range(140.0, 320.0),
			"life": _rng.randf_range(0.3, 0.6), "color": color, "r": _rng.randf_range(3.0, 6.0)})


## The lead where it jumps (and, bumped, tumbling back); the others copy its
## jumps from a little way behind, as they come to the same spot.
func _place_runners() -> void:
	if not is_instance_valid(_lead):
		return
	var bob := absf(sin(_t * (12.0 if playing else 5.0))) * (5.0 if playing else 3.0)
	if _done:   # made it: hopping for joy
		bob = absf(sin(_t * 7.0)) * 26.0
	var lc := _lead_centre() + Vector2(-_tumble * 30.0, -bob * float(_y >= 0.0))
	_lead.position = lc - _lead.size * 0.5
	_lead.rotation = -_tumble * 1.2 if _over else (clampf(_vy / JUMP, -1.0, 1.0) * 0.18 if playing else sin(_t * 5.0) * 0.05)
	for f: TSIcon in _followers:
		var slot := int(f.get_meta("slot"))
		var back := FOLLOW_GAP * float(slot) + 6.0
		var fy := _trail_y(_dist - back)
		var fb := absf(sin(_t * (12.0 if playing else 5.0) + slot * 1.3)) * (4.0 if playing else 2.0)
		if _done:
			fb = absf(sin(_t * 7.0 + slot * 1.1)) * 22.0
		var fc := Vector2(LEAD_X - back - 10.0, GROUND - FOLLOW_SIZE * 0.42 + fy - fb * float(fy >= 0.0))
		f.position = fc - f.size * 0.5
		f.rotation = sin(_t * 5.0 + slot) * 0.05 if not playing else 0.0


func _trail_y(d: float) -> float:
	for i in range(_trail.size() - 1, -1, -1):
		if float(_trail[i][0]) <= d:
			return float(_trail[i][1])
	return 0.0


func _pick_colour() -> Color:
	return {"coins": GOLD, "materials": BARK, "fuel": FUEL}.get(kind, GOLD)


# -- drawing ---------------------------------------------------------------------

func _draw() -> void:
	var ink := TSUI.INK
	var box := Rect2(Vector2.ZERO, Vector2(W, H))
	draw_style_box(TSUI.sb(SKY, 24, 0, 0, 0), box)
	draw_rect(Rect2(0.0, GROUND - 90.0, W, 90.0), Color(SKY_LOW, 0.6))
	# far hills and near ones, sliding by at their own pace
	_hills(_dist * 0.15, 120.0, 46.0, HILL_FAR, 260.0)
	_hills(_dist * 0.35, 70.0, 34.0, HILL, 190.0)
	# clouds
	for i in 3:
		var cx := fposmod(90.0 + i * 210.0 - _dist * 0.08, W + 160.0) - 80.0
		var cy := 46.0 + i * 22.0
		for b: Array in [[-24.0, 4.0, 18.0], [0.0, -6.0, 24.0], [26.0, 4.0, 17.0]]:
			draw_circle(Vector2(cx + b[0], cy + b[1]), b[2], Color(1, 1, 1, 0.92), true, -1.0, true)
	# the trail
	draw_rect(Rect2(0.0, GROUND, W, H - GROUND), DIRT)
	draw_rect(Rect2(0.0, GROUND - 6.0, W, 10.0), GRASS)
	draw_line(Vector2(0.0, GROUND - 6.0), Vector2(W, GROUND - 6.0), ink, 3.0, true)
	for i in 9:
		var px := fposmod(i * 73.0 - _dist, W + 40.0) - 20.0
		_oval(Vector2(px, GROUND + 18.0 + (i % 3) * 12.0), 7.0 + (i % 2) * 3.0, 3.5, DIRT_DARK)
	# shadows under the runners
	_oval(Vector2(LEAD_X, GROUND + 4.0), 34.0 * (1.0 + _y / 400.0), 7.0, Color(ink, 0.18))
	for th: Dictionary in _things:
		_draw_thing(th)
	for s: Dictionary in _sparks:
		draw_circle(s["p"], float(s["r"]) * clampf(float(s["life"]) * 2.5, 0.0, 1.0), s["color"], true, -1.0, true)
	# how much of the run is left: a bar along the top, from green to coral
	if playing or _done:
		var left := 1.0 - difficulty()
		var bar := Rect2(18.0, 14.0, W - 36.0, 14.0)
		draw_style_box(TSUI.sb(Color(1, 1, 1, 0.75), 99, 2, 0, 0), bar)
		if left > 0.0:
			draw_style_box(TSUI.sb(TSUI.MINT.lerp(TSUI.CORAL, 1.0 - left), 99, 0, 0, 0), Rect2(bar.position + Vector2(2, 2), Vector2((bar.size.x - 4.0) * left, bar.size.y - 4.0)))
	draw_style_box(_frame(), box)


func _hills(shift: float, base: float, tall: float, col: Color, every: float) -> void:
	var pts := PackedVector2Array([Vector2(0.0, GROUND)])
	for i in 41:
		var x := W * float(i) / 40.0
		var u := (x + shift) / every * TAU
		pts.append(Vector2(x, GROUND - base + sin(u) * tall * 0.5 - absf(sin(u * 0.5)) * tall * 0.5))
	pts.append(Vector2(W, GROUND))
	draw_colored_polygon(pts, col)


func _draw_thing(th: Dictionary) -> void:
	var ink := TSUI.INK
	var r := Rect2(float(th["x"]), float(th["y"]) - float(th["h"]), float(th["w"]), float(th["h"]))
	var c := r.get_center()
	match str(th["what"]):
		"rock":
			_oval(Vector2(c.x, r.end.y + 2.0), r.size.x * 0.55, 6.0, Color(ink, 0.18))
			var pts := PackedVector2Array()
			for i in 12:
				var a := PI + PI * float(i) / 11.0
				pts.append(Vector2(c.x + cos(a) * r.size.x * 0.5, r.end.y + sin(a) * r.size.y * (0.9 + 0.1 * sin(a * 3.0 + float(th["alt"]) * 6.0))))
			draw_colored_polygon(pts, STONE)
			pts.append(pts[0])
			draw_polyline(pts, ink, 3.0, true)
			draw_line(c + Vector2(-8, -4), c + Vector2(4, 2), Color(1, 1, 1, 0.6), 4.0, true)
		"log":
			_oval(Vector2(c.x, r.end.y + 2.0), r.size.x * 0.55, 6.0, Color(ink, 0.18))
			var body := Rect2(r.position + Vector2(r.size.y * 0.5, 0.0), Vector2(r.size.x - r.size.y, r.size.y))
			draw_rect(body, BARK)
			draw_circle(Vector2(body.position.x, c.y), r.size.y * 0.5, BARK, true, -1.0, true)
			draw_line(body.position, Vector2(body.end.x, body.position.y), ink, 3.0, true)
			draw_line(Vector2(body.position.x, body.end.y), body.end, ink, 3.0, true)
			draw_arc(Vector2(body.position.x, c.y), r.size.y * 0.5, PI * 0.5, PI * 1.5, 12, ink, 3.0, true)
			var end := Vector2(body.end.x, c.y)
			draw_circle(end, r.size.y * 0.5, WOOD, true, -1.0, true)
			draw_arc(end, r.size.y * 0.5, 0.0, TAU, 20, ink, 3.0, true)
			draw_arc(end, r.size.y * 0.25, 0.0, TAU, 14, BARK, 2.0, true)
		"stump":
			_oval(Vector2(c.x, r.end.y + 2.0), r.size.x * 0.7, 6.0, Color(ink, 0.18))
			var body := Rect2(r.position + Vector2(0.0, 8.0), r.size - Vector2(0.0, 8.0))
			draw_rect(body, BARK)
			draw_line(body.position, Vector2(body.position.x, body.end.y), ink, 3.0, true)
			draw_line(Vector2(body.end.x, body.position.y), body.end, ink, 3.0, true)
			_oval(Vector2(c.x, r.position.y + 8.0), r.size.x * 0.5, 8.0, WOOD)
			draw_arc(Vector2(c.x, r.position.y + 8.0), r.size.x * 0.5, 0.0, TAU, 20, ink, 3.0, true)
			draw_line(Vector2(c.x - 6.0, body.position.y + 14.0), Vector2(c.x - 6.0, body.end.y - 8.0), Color(ink, 0.35), 2.0, true)
		"finish":
			_draw_finish(r)
		_:
			_draw_pick(c + Vector2(0.0, sin(_t * 4.0 + float(th["alt"]) * TAU) * 4.0))


## A coin, a piece of wood or stone, or a drop of fuel.
func _draw_pick(c: Vector2) -> void:
	var ink := TSUI.INK
	match kind:
		"materials":
			if fmod(c.x * 0.37, 2.0) < 1.0:
				var body := Rect2(c + Vector2(-14, -9), Vector2(24, 18))
				draw_rect(body, BARK)
				draw_rect(body, ink, false, 2.5)
				draw_circle(c + Vector2(10, 0), 9.0, WOOD, true, -1.0, true)
				draw_arc(c + Vector2(10, 0), 9.0, 0.0, TAU, 16, ink, 2.5, true)
			else:
				var pts := PackedVector2Array([c + Vector2(-15, 6), c + Vector2(-9, -10), c + Vector2(6, -13), c + Vector2(15, 0), c + Vector2(8, 11), c + Vector2(-10, 12)])
				draw_colored_polygon(pts, STONE)
				pts.append(pts[0])
				draw_polyline(pts, ink, 2.5, true)
		"fuel":
			var pts := PackedVector2Array([c + Vector2(0, -19)])
			for i in 13:
				var a := -PI * 0.15 + PI * 1.3 * float(i) / 12.0
				pts.append(c + Vector2(0, 3) + Vector2(cos(a), sin(a)) * 13.0)
			draw_colored_polygon(pts, FUEL)
			pts.append(pts[0])
			draw_polyline(pts, ink, 2.5, true)
			draw_circle(c + Vector2(-4, 1), 3.5, Color(1, 1, 1, 0.75), true, -1.0, true)
		_:
			var squash := absf(cos(_t * 3.0 + c.x * 0.02))
			var w := 15.0 * maxf(squash, 0.25)
			_oval(c, w, 15.0, GOLD)
			_oval_line(c, w, 15.0)
			_oval(c, w * 0.55, 8.5, GOLD.lightened(0.35))


func _oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _oval_line(c: Vector2, rx: float, ry: float) -> void:
	var pts := PackedVector2Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, TSUI.INK, 2.5, true)


func _frame() -> StyleBoxFlat:
	var f := TSUI.sb(Color(0, 0, 0, 0), 24, 4, 0, 0)
	f.draw_center = false
	f.border_color = TSUI.INK
	return f


## The finish line: two posts, a chequered banner between them, and a stripe
## across the trail.
func _draw_finish(r: Rect2) -> void:
	var ink := TSUI.INK
	var x := r.position.x
	for i in 6:   # the chequered stripe on the ground
		for j in 2:
			var cell := Rect2(x - 12.0 + j * 12.0, GROUND - 4.0 + i * 10.0, 12.0, 10.0)
			draw_rect(cell, Color.WHITE if (i + j) % 2 == 0 else ink)
	var top := GROUND - 150.0
	for px: float in [x - 40.0, x + 40.0]:
		draw_line(Vector2(px, GROUND + 6.0), Vector2(px, top), ink, 8.0, true)
		draw_line(Vector2(px, GROUND + 6.0), Vector2(px, top), Color(0.97, 0.83, 0.6), 4.0, true)
	var banner := Rect2(x - 46.0, top, 92.0, 30.0)
	for i in 8:
		for j in 3:
			draw_rect(Rect2(banner.position + Vector2(i * 11.5, j * 10.0), Vector2(11.5, 10.0)), Color.WHITE if (i + j) % 2 == 0 else ink)
	draw_rect(banner, ink, false, 3.0)
