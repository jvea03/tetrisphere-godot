class_name TSCupidsArrowGame
extends Control

## Cupid's Arrow (TSDailyGame at Valentine's): ten arrows to loose at heart
## balloons drifting across a rosy sky. Press and drag to aim -- a dotted line
## shows the way -- and let go to shoot; the hearts keep moving, so aim ahead of
## them. They get quicker and smaller, and from the fifth arrow a rain cloud
## drifts about that swallows arrows. Nothing hurries the player.

signal shot(n: int, hit: bool)     # arrow n (from 1) has hit or gone by
signal finished(rounds: int)       # how many hit

const INK := TSUI.INK
const COLOURS := [Color(1.0, 0.45, 0.6), Color(1.0, 0.66, 0.78), Color(0.8, 0.6, 1.0), Color(1.0, 0.74, 0.42)]
const HEARTS := 3
const SPEED := 1500.0              # an arrow's, pixels a second
const CLOUD_FROM := 4              # arrows spent before the first cloud, and the second
const CLOUDS_FROM := 7
const LOWEST := 0.25               # how near level an arrow can go (radians)

var playing := false
var rounds := 0                    # hearts hit
var spent := 0
var hearts: Array = []             # {p, v, r, c, wob, born}
var clouds: Array = []             # {p, v, r}
var arrow := {}                    # {p, v} in flight
var aiming := false
var aim := Vector2.UP
var _finger := Vector2.ZERO
var _t := 0.0
var _bits: Array = []              # {p, v, life, c}
var _twang := 0.0
var _cheer := 0.0
var _over := 0.0                   # the moment between the last arrow and the end
var _rng := RandomNumberGenerator.new()
var _archer := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_rng.randomize()


func setup(archer: int) -> void:
	_archer = archer


func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	rounds = 0
	spent = 0
	arrow = {}
	aiming = false
	clouds.clear()
	hearts.clear()
	for i in HEARTS:
		_new_heart(i, true)
	playing = true


# -- the sky ------------------------------------------------------------------------

func bow() -> Vector2:
	return Vector2(size.x * 0.5, size.y - 118.0)


## Hearts keep to their own height: three lanes in the upper sky.
func _lane(i: int) -> float:
	return size.y * (0.14 + 0.17 * i) + 20.0


func heart_radius() -> float:
	return lerpf(56.0, 38.0, clampf(spent / 9.0, 0.0, 1.0))


func _new_heart(lane: int, anywhere := false) -> void:
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	var r := heart_radius()
	var x := _rng.randf_range(r, size.x - r) if anywhere else (-r if way > 0.0 else size.x + r)
	var pace := lerpf(80.0, 210.0, clampf(spent / 9.0, 0.0, 1.0)) * _rng.randf_range(0.8, 1.2)
	var h := {"p": Vector2(x, _lane(lane)), "v": way * pace, "r": r, "c": _rng.randi() % COLOURS.size(), "wob": _rng.randf() * TAU, "lane": lane}
	for i in hearts.size():
		if int(hearts[i]["lane"]) == lane:
			hearts[i] = h
			return
	hearts.append(h)


func _process(delta: float) -> void:
	_t += delta
	step(delta)
	_twang = maxf(_twang - delta * 3.0, 0.0)
	_cheer = maxf(_cheer - delta, 0.0)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.6) + Vector2(0, 300.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	for h: Dictionary in hearts:
		h["wob"] = float(h["wob"]) + delta * 1.7
		h["p"] = Vector2((h["p"] as Vector2).x + float(h["v"]) * delta, _lane(int(h["lane"])) + sin(float(h["wob"])) * 10.0)
		var x: float = (h["p"] as Vector2).x
		if (float(h["v"]) > 0.0 and x > size.x + float(h["r"])) or (float(h["v"]) < 0.0 and x < -float(h["r"])):
			_new_heart(int(h["lane"]))
	for c: Dictionary in clouds:
		var p: Vector2 = c["p"]
		p.x += float(c["v"]) * delta
		if p.x < float(c["r"]) or p.x > size.x - float(c["r"]):
			c["v"] = absf(float(c["v"])) if p.x < float(c["r"]) else -absf(float(c["v"]))
		c["p"] = p
	if not playing:
		return
	if not arrow.is_empty():
		_fly(delta)
	elif spent >= TSDailyGame.TRIES:
		_over -= delta
		if _over <= 0.0:
			playing = false
			finished.emit(rounds)


## In small steps, so a fast arrow can't pass through a heart between frames.
func _fly(delta: float) -> void:
	var steps := maxi(ceili(SPEED * delta / 10.0), 1)
	for i in steps:
		arrow["p"] = (arrow["p"] as Vector2) + (arrow["v"] as Vector2) * delta / steps
		var p: Vector2 = arrow["p"]
		for c: Dictionary in clouds:
			if p.distance_to(c["p"]) < float(c["r"]) * 0.8:
				_puff(p, Color(0.72, 0.7, 0.82), 10)
				TSSfx.play("puff")
				_land(false)
				return
		for h: Dictionary in hearts:
			if p.distance_to(h["p"]) < float(h["r"]) + 6.0:
				_puff(h["p"], COLOURS[h["c"]], 18)
				rounds += 1
				TSSfx.play("pop%d" % (rounds % 3))
				TSSfx.play("ding", 1.0 + 0.05 * rounds)
				TSHaptics.light()
				_cheer = 0.9
				_land(true)
				_new_heart(int(h["lane"]))
				return
		if p.y < -40.0 or p.x < -40.0 or p.x > size.x + 40.0:
			TSSfx.play("miss")
			_land(false)
			return


func _land(hit: bool) -> void:
	arrow = {}
	_over = 0.8
	if clouds.size() < (0 if spent < CLOUD_FROM else (1 if spent < CLOUDS_FROM else 2)):
		clouds.append({"p": Vector2(size.x * (0.3 if clouds.is_empty() else 0.7), size.y * (0.6 if clouds.is_empty() else 0.52)), "v": 70.0 if clouds.is_empty() else -95.0, "r": 52.0})
	shot.emit(spent, hit)


func _puff(at: Vector2, c: Color, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(90, 320), "life": _rng.randf_range(0.5, 1.0), "c": c.lerp(Color.WHITE, _rng.randf() * 0.5)})


# -- the bow --------------------------------------------------------------------------

func can_shoot() -> bool:
	return playing and arrow.is_empty() and spent < TSDailyGame.TRIES


## Points the bow at `at`; never at the ground.
func aim_at(at: Vector2) -> void:
	_finger = at
	var a := clampf((at - bow()).angle(), -PI + LOWEST, -LOWEST) if at.y < bow().y else (-LOWEST if at.x > bow().x else -PI + LOWEST)
	aim = Vector2.from_angle(a)


func loose() -> void:
	if not can_shoot():
		return
	spent += 1
	arrow = {"p": bow() + aim * 30.0, "v": aim * SPEED}
	_twang = 1.0
	TSSfx.play("whoosh", 1.3)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var e := event as InputEventMouseButton
		if e.pressed and can_shoot():
			aiming = true
			aim_at(e.position)
		elif not e.pressed and aiming:
			aiming = false
			if e.position.y < bow().y + 40.0:   # let go below the bow: not after all
				aim_at(e.position)
				loose()
		accept_event()
	elif event is InputEventMouseMotion and aiming:
		aim_at((event as InputEventMouseMotion).position)
		accept_event()


# -- drawing --------------------------------------------------------------------------

static func heart_points(c: Vector2, r: float, turn := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 32:
		var a := TAU * k / 32.0
		pts.append(c + (Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * r / 16.0).rotated(turn))
	return pts


static func draw_heart(ci: CanvasItem, c: Vector2, r: float, col: Color, turn := 0.0) -> void:
	var pts := heart_points(c, r, turn)
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 4.0, true)
	ci.draw_circle(c + Vector2(-r * 0.42, -r * 0.36).rotated(turn), r * 0.15, Color(1, 1, 1, 0.75), true, -1.0, true)


static func draw_arrow(ci: CanvasItem, tip: Vector2, dir: Vector2, length: float) -> void:
	var tail := tip - dir * length
	var side := dir.orthogonal()
	ci.draw_line(tail, tip - dir * 8.0, INK, 9.0, true)
	ci.draw_line(tail, tip - dir * 8.0, Color(0.86, 0.62, 0.4), 4.0, true)
	for k in 2:
		var at := tail + dir * (4.0 + 10.0 * k)
		for s in [-1.0, 1.0]:
			ci.draw_line(at, at - dir * 9.0 + side * 10.0 * s, INK, 7.0, true)
			ci.draw_line(at, at - dir * 9.0 + side * 10.0 * s, Color(1.0, 0.66, 0.78), 3.5, true)
	draw_heart(ci, tip - dir * 6.0, 13.0, COLOURS[0], dir.angle() - PI * 0.5)


static func draw_cloud(ci: CanvasItem, c: Vector2, r: float, col: Color, ink := true) -> void:
	var lumps := [[Vector2(-0.62, 0.12), 0.46], [Vector2(-0.16, -0.22), 0.58], [Vector2(0.42, -0.06), 0.5], [Vector2(0.72, 0.2), 0.34]]
	if ink:
		for l: Array in lumps:
			ci.draw_circle(c + (l[0] as Vector2) * r, float(l[1]) * r + 4.0, INK, true, -1.0, true)
	for l: Array in lumps:
		ci.draw_circle(c + (l[0] as Vector2) * r, float(l[1]) * r, col, true, -1.0, true)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color(0.62, 0.48, 0.86)
	var mid := Color(1.0, 0.66, 0.76)
	var low := Color(1.0, 0.88, 0.78)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h * 0.55), Vector2(0, h * 0.55)]), PackedColorArray([top, top, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]), PackedColorArray([mid, mid, low, low]))
	draw_circle(Vector2(w * 0.78, h * 0.62), 74.0, Color(1.0, 0.95, 0.8, 0.5), true, -1.0, true)
	draw_circle(Vector2(w * 0.78, h * 0.62), 54.0, Color(1.0, 0.96, 0.84, 0.9), true, -1.0, true)
	for k in 5:   # soft clouds far off
		var x := fposmod(k * 211.0 + _t * (5.0 + k), w + 240.0) - 120.0
		draw_cloud(self, Vector2(x, h * (0.08 + 0.13 * k)), 44.0 + 9.0 * (k % 3), Color(1, 1, 1, 0.22), false)
	for band: Array in [[0.80, 26.0, 1.2, 0.5, Color(0.93, 0.6, 0.74)], [0.88, 20.0, 1.6, 2.2, Color(0.8, 0.5, 0.7)]]:
		var pts := PackedVector2Array()
		for k in 33:
			var x := w * k / 32.0
			pts.append(Vector2(x, h * float(band[0]) + sin(x / w * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		draw_polyline(pts, INK, 7.0, true)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, band[4])
	for k in 7:   # tulips along the near hill
		var x := w * (0.06 + 0.147 * k)
		var y := h * 0.88 + sin(x / w * TAU * 1.6 + 2.2) * 20.0 + 16.0
		if absf(x - bow().x) < 110.0:
			continue
		draw_line(Vector2(x, y + 20), Vector2(x, y), INK, 6.0, true)
		draw_line(Vector2(x, y + 20), Vector2(x, y), Color(0.46, 0.74, 0.46), 3.0, true)
		draw_heart(self, Vector2(x, y - 6 + sin(_t * 1.6 + k) * 1.5), 12.0, COLOURS[k % 4])
	for q: Dictionary in hearts:
		_balloon(q)
	for c: Dictionary in clouds:
		var p: Vector2 = c["p"]
		for k in 3:   # its rain
			var d := fposmod(_t * 90.0 + k * 17.0, 46.0)
			draw_line(p + Vector2(-24 + 24 * k, 30 + d), p + Vector2(-27 + 24 * k, 40 + d), Color(0.5, 0.62, 0.95, 1.0 - d / 46.0), 4.0, true)
		draw_cloud(self, p, float(c["r"]), Color(0.7, 0.68, 0.82))
		for s in [-1.0, 1.0]:
			draw_circle(p + Vector2(s * 13.0, 4.0), 4.0, INK, true, -1.0, true)
		draw_arc(p + Vector2(0, 19), 7.0, PI * 1.15, PI * 1.85, 8, INK, 3.0, true)
	if aiming:
		for k in 16:
			var p := bow() + aim * (74.0 + 40.0 * k + fposmod(_t * 60.0, 40.0))
			draw_circle(p, 5.5 - 0.24 * k, Color(1, 1, 1, 0.95 - 0.055 * k), true, -1.0, true)
	if not arrow.is_empty():
		var d: Vector2 = (arrow["v"] as Vector2).normalized()
		draw_arrow(self, arrow["p"], d, 62.0)
	_draw_archer()
	for b: Dictionary in _bits:
		draw_colored_polygon(heart_points(b["p"], 9.0 * minf(float(b["life"]) * 2.0, 1.0) + 0.5), b["c"])
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = INK
	frame.set_border_width_all(4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))


func _balloon(q: Dictionary) -> void:
	var p: Vector2 = q["p"]
	var r: float = q["r"]
	var tail := PackedVector2Array()
	for k in 9:
		tail.append(p + Vector2(sin(_t * 3.0 + k * 0.7 + float(q["wob"])) * 5.0, r * 1.0 + k * 6.0))
	draw_polyline(tail, INK, 3.0, true)
	draw_heart(self, p, r, COLOURS[q["c"]], sin(float(q["wob"])) * 0.1)


## Cupid on a cloud of their own, the bow turning with the aim.
func _draw_archer() -> void:
	var b := bow()
	var hop := absf(sin(_cheer * 10.0)) * 22.0 * minf(_cheer * 2.0, 1.0)
	draw_cloud(self, b + Vector2(0, 84), 92.0, Color(1.0, 0.97, 0.98))
	draw_set_transform(b + Vector2(0, 28 - hop), sin(_t * 1.8) * 0.04)
	draw_texture_rect(TSProfile.critter_art(_archer), Rect2(-66, -66, 132, 132), false)
	draw_set_transform(Vector2.ZERO)
	var side := aim.orthogonal()
	var grip := b + aim * 34.0
	var pull := 24.0 if aiming else 4.0 + sin(_twang * 26.0) * 7.0 * _twang
	var ends := [grip - aim * 22.0 + side * 56.0, grip - aim * 22.0 - side * 56.0]
	var curve := PackedVector2Array()
	for k in 17:
		var u := k / 8.0 - 1.0
		curve.append(grip + side * 56.0 * u - aim * 22.0 * u * u)
	draw_polyline(curve, INK, 13.0, true)
	draw_polyline(curve, Color(1.0, 0.8, 0.36), 7.0, true)
	var nock := grip - aim * (22.0 + pull)
	draw_polyline(PackedVector2Array([ends[0], nock, ends[1]]), INK, 3.0, true)
	if can_shoot():
		draw_arrow(self, nock + aim * 72.0, aim, 66.0)
