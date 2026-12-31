class_name TSDanceGame
extends Control

## The Dance-Off's game (TSDailyGame): a party stage with a DJ, a disco ball and
## the player's critter between two dancers, over four big dance tiles, each
## with its own colour, mark and note. The tiles light up in a row, and the
## player taps them back in the same order; each round adds a move to the end
## and every other one the song goes up a key and a little faster. The moves land
## on the song's beats (TSSfx "dance"). One wrong tap is forgiven (the row plays again);
## the next ends the dance.

signal round_started(n: int)     # round n (from 1) is about to be shown
signal your_turn
signal round_danced(n: int)      # n rounds danced so far
signal stumbled                  # a wrong tap that is forgiven
signal finished(rounds: int)

const COLOURS := [Color(1.0, 0.52, 0.66), Color(0.42, 0.74, 1.0), Color(1.0, 0.8, 0.32), Color(0.5, 0.86, 0.6)]
const MARKS := ["heart", "moon", "star", "note"]
const PITCH := [1.0, 1.26, 1.5, 2.0]     # a chord, so any row of them sounds right
const BEAT_SECONDS := 25442.0 / 44100.0   # the song's beat (tools/make_dance_song.gd)
const FIRST_MOVES := 2          # moves in round 1; one more every round
const STUMBLES := 1             # wrong taps forgiven in a dance
const GAP := 14.0
const INK := TSUI.INK

enum { IDLE, WAIT, SHOW, TURN, OVER }

var state := IDLE
var pattern: Array[int] = []
var rounds := 0                  # danced so far
var stumbles := 0
var at := 0                      # the next move to tap back, or to show
var clock := 0.0                 # beats danced to: the song's when it plays, its own if not
var _due := 0.0                  # the beat the next thing happens on (WAIT, SHOW)
var _lit := [0.0, 0.0, 0.0, 0.0]
var _wrong := -1                 # the tile just tapped by mistake
var _wrong_t := 0.0
var _down := -1
var _t := 0.0
var _move := -1                  # the move the dancers are doing, and how far in (1 to 0)
var _move_t := 0.0
var _cheer := 0.0
var _bits: Array = []            # confetti: {p, v, life, c, turn}
var _rng := RandomNumberGenerator.new()
var _stage: Control
var _me := 0
var _crew: Array = []            # the two dancers beside the player's
var _dj := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()


func _ready() -> void:
	_stage = Control.new()
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	resized.connect(_layout)
	_layout()


func setup(me: int, crew: Array, dj: int) -> void:
	_me = me
	_crew = crew
	_dj = dj


# -- the dance --------------------------------------------------------------------

func begin() -> void:
	pattern.clear()
	rounds = 0
	stumbles = 0
	for i in FIRST_MOVES - 1:
		_add_move()
	_next_round()


## One more move: any tile, but never the same one three times running.
func _add_move() -> void:
	var n := pattern.size()
	var pick := _rng.randi() % 4
	while n >= 2 and pattern[n - 1] == pick and pattern[n - 2] == pick:
		pick = _rng.randi() % 4
	pattern.append(pick)


func _next_round() -> void:
	_add_move()
	round_started.emit(rounds + 1)
	_play_row(1.5)


## The row, from the top, on the first beat after `wait` more.
func _play_row(wait: float) -> void:
	state = WAIT
	at = 0
	_due = ceilf(clock + wait)
	TSSfx.music_speed("dance", speed())


## How fast the song goes: up a key (a semitone) every other round.
func speed() -> float:
	@warning_ignore("integer_division")
	return pow(2.0, (mini(rounds, TSDailyGame.TRIES - 1) / 2) / 12.0)


## Keeps the clock on the song's beat, wherever in the song it is.
func _follow_song(delta: float) -> void:
	var place := TSSfx.music_place("dance")
	if place >= 0.0:
		var off := fposmod(place / BEAT_SECONDS - clock + 0.5, 1.0) - 0.5
		clock += off * minf(delta * 8.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_follow_song(delta)
	step(delta)
	for i in 4:
		_lit[i] = maxf(float(_lit[i]) - delta / 0.3, 0.0)
	_wrong_t = maxf(_wrong_t - delta * 1.6, 0.0)
	_move_t = maxf(_move_t - delta * 2.6, 0.0)
	_cheer = maxf(_cheer - delta, 0.0)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.5) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()
	_stage.queue_redraw()


## The game's own clock (tests turn it by hand).
func step(delta: float) -> void:
	clock += delta * speed() / BEAT_SECONDS
	if (state != WAIT and state != SHOW) or clock < _due:
		return
	if state == WAIT:
		state = SHOW
	if at < pattern.size():
		_light(pattern[at])
		at += 1
		_due += 1.0
	else:
		state = TURN
		at = 0
		your_turn.emit()


func _light(i: int) -> void:
	_lit[i] = 1.0
	_move = i
	_move_t = 1.0
	TSSfx.play("dance", PITCH[i] * speed())   # in the song's key


## A tap on tile i.
func press(i: int) -> void:
	if state != TURN or i < 0:
		return
	_light(i)
	TSHaptics.light()
	if i != pattern[at]:
		_miss(i)
		return
	at += 1
	if at < pattern.size():
		return
	rounds += 1
	_cheer = 1.2
	_spray(18 if rounds < TSDailyGame.TRIES else 60)
	TSSfx.play("ding", 1.0 + 0.04 * rounds)
	round_danced.emit(rounds)
	if rounds >= TSDailyGame.TRIES:
		_end()
	else:
		_next_round()


func _miss(i: int) -> void:
	_wrong = i
	_wrong_t = 1.0
	stumbles += 1
	TSSfx.play("miss")
	if stumbles > STUMBLES:
		_end()
		return
	stumbled.emit()
	_play_row(2.5)


func _end() -> void:
	state = OVER
	TSSfx.music_speed("dance", 1.0)
	finished.emit(rounds)


## Every finger counts, so two thumbs can overlap: touches are read as touches
## and a mouse as a mouse, never the one the engine makes up from the other (a
## phone's made-up mouse follows only the first finger).
func _gui_input(event: InputEvent) -> void:
	var pressed := false
	var where := Vector2.ZERO
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
		where = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = (event as InputEventMouseButton).pressed
		where = (event as InputEventMouseButton).position
	else:
		return
	_down = _tile_at(where) if pressed else -1
	if pressed:
		press(_down)
	accept_event()


# -- where things are ---------------------------------------------------------------

func _wide() -> float:
	return minf(size.x, 760.0)


func _tile_h() -> float:
	return clampf(size.y * 0.23, 110.0, 230.0)


func tile_rect(i: int) -> Rect2:
	var w := (_wide() - GAP) * 0.5
	var h := _tile_h()
	var left := (size.x - _wide()) * 0.5
	@warning_ignore("integer_division")
	return Rect2(left + (w + GAP) * (i % 2), size.y - (h + GAP) * (2 - i / 2) + GAP - 8.0, w, h)


func _tile_at(p: Vector2) -> int:
	for i in 4:
		if tile_rect(i).grow(GAP * 0.5).has_point(p):
			return i
	return -1


func _layout() -> void:
	if _stage == null:
		return
	_stage.position = Vector2((size.x - _wide()) * 0.5, 0.0)
	_stage.size = Vector2(_wide(), maxf(size.y - (_tile_h() + GAP) * 2.0 - 12.0, 120.0))


func _spray(n: int) -> void:
	for k in n:
		_bits.append({"p": Vector2(_stage.size.x * 0.5 + _rng.randf_range(-60, 60), _stage.size.y * 0.55),
			"v": Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-460, -180)), "life": _rng.randf_range(0.7, 1.4),
			"c": COLOURS[k % 4], "turn": _rng.randf() * TAU})


# -- drawing ------------------------------------------------------------------------

func _draw() -> void:
	for i in 4:
		var r := tile_rect(i)
		var on: float = _lit[i]
		var c: Color = COLOURS[i]
		var press_in := 6.0 if _down == i and state == TURN else 0.0
		var face := c.lerp(Color.WHITE, 0.55 * on) if on > 0.0 else (c if state == TURN else c.darkened(0.28))
		if _wrong == i and _wrong_t > 0.0:
			face = face.lerp(Color(0.86, 0.28, 0.34), _wrong_t)
			r.position.x += sin(_wrong_t * 34.0) * 6.0 * _wrong_t
		if on > 0.0:   # its light spilling round it
			for k in 3:
				draw_style_box(_box(Color(c, 0.2 * on), 34, 0), r.grow(5.0 + 6.0 * k))
		draw_style_box(_box(c.darkened(0.45), 28, 4), Rect2(r.position + Vector2(0, 10), r.size - Vector2(0, 2)))
		var top := Rect2(r.position + Vector2(0, press_in), r.size - Vector2(0, 6))
		draw_style_box(_box(face, 28, 4), top)
		draw_line(top.position + Vector2(26, 13), Vector2(top.end.x - 26, top.position.y + 13), Color(1, 1, 1, 0.35 + 0.4 * on), 5.0, true)
		_mark(self, i, top.get_center() + Vector2(0, 2), minf(top.size.x, top.size.y) * (0.27 + 0.05 * on), Color(1, 1, 1, 0.95))


func _box(c: Color, radius: int, border: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	sb.border_color = INK
	sb.set_border_width_all(border)
	return sb


## A tile's mark: a heart, a moon, a star or a note, outlined.
static func _mark(ci: CanvasItem, i: int, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	match MARKS[i]:
		"heart":
			for k in 32:
				var a := TAU * k / 32.0
				pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * r / 16.0)
		"moon":
			for k in 17:
				pts.append(c + Vector2.from_angle(lerpf(-PI * 0.62, PI * 0.62, k / 16.0) + PI) * r + Vector2(r * 0.25, 0))
			for k in range(1, 16):
				var a := lerpf(PI * 0.5, -PI * 0.5, k / 16.0) + PI
				pts.append(c + Vector2(r * 0.56 + cos(a) * r * 0.62, -sin(a) * -r * 0.93))
		"star":
			for k in 10:
				pts.append(c + Vector2.from_angle(-PI * 0.5 + TAU * k / 10.0) * r * (1.05 if k % 2 == 0 else 0.5))
		_:
			for x in [-0.45, 0.5]:
				ci.draw_circle(c + Vector2(x * r, r * 0.6), r * 0.3 + 3.0, INK, true, -1.0, true)
				ci.draw_line(c + Vector2((x + 0.22) * r, r * 0.6), c + Vector2((x + 0.22) * r, -r * 0.75), INK, r * 0.16 + 6.0, true)
			ci.draw_line(c + Vector2(-0.23 * r, -r * 0.7), c + Vector2(0.72 * r, -r * 0.7), INK, r * 0.32 + 6.0, true)
			ci.draw_line(c + Vector2(-0.23 * r, -r * 0.7), c + Vector2(0.72 * r, -r * 0.7), col, r * 0.32, true)
			for x in [-0.45, 0.5]:
				ci.draw_line(c + Vector2((x + 0.22) * r, r * 0.6), c + Vector2((x + 0.22) * r, -r * 0.7), col, r * 0.16, true)
				ci.draw_circle(c + Vector2(x * r, r * 0.6), r * 0.3, col, true, -1.0, true)
			return
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 4.0, true)


## The stage: the party behind, lit by the last move; the DJ at the booth under
## the disco ball; the floor's little tiles; and the three dancing.
func _draw_stage() -> void:
	var w := _stage.size.x
	var h := _stage.size.y
	var floor_y := h * 0.66
	var glow: Color = COLOURS[_move] if _move >= 0 else COLOURS[0]
	var high := Color(0.17, 0.13, 0.38).lerp(glow, 0.14 * _move_t)
	var low := Color(0.47, 0.32, 0.68).lerp(glow, 0.22 * _move_t)
	_stage.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, floor_y), Vector2(0, floor_y)]), PackedColorArray([high, high, low, low]))
	var ball := Vector2(w * 0.5, 54.0)
	for k in 6:   # beams off the disco ball
		var a := PI * 0.5 + sin(_t * 0.5 + k * 1.1) * 0.95
		var d := Vector2.from_angle(a) * h
		var side := Vector2.from_angle(a + PI * 0.5) * 34.0
		_stage.draw_colored_polygon(PackedVector2Array([ball, ball + d + side, ball + d - side]), Color(COLOURS[k % 4], 0.1 + 0.07 * _move_t))
	for k in 24:   # its spots of light, drifting over the wall
		var p := Vector2(fposmod(k * 131.0 + _t * 26.0, w), 14.0 + fmod(k * 57.0, floor_y - 26.0))
		_stage.draw_circle(p, 3.0 + k % 3, Color(1, 1, 1, 0.12 + 0.12 * sin(_t * 2.0 + k)), true, -1.0, true)
	_bunting(w)
	# The floor, tiles in perspective, a few lit.
	_stage.draw_rect(Rect2(0, floor_y, w, h - floor_y), Color(0.27, 0.22, 0.45))
	var cols := 8
	for row in 3:
		var y0 := lerpf(floor_y, h, pow(row / 3.0, 0.8))
		var y1 := lerpf(floor_y, h, pow((row + 1) / 3.0, 0.8))
		var s0 := 1.0 + 0.55 * (y0 - floor_y) / (h - floor_y)
		var s1 := 1.0 + 0.55 * (y1 - floor_y) / (h - floor_y)
		for c in cols:
			var u0 := (c / float(cols) - 0.5) * w * 1.05
			var u1 := ((c + 1) / float(cols) - 0.5) * w * 1.05
			var lit := (c + row * 3 + int(_t * 2.0)) % 5 == 0
			var col: Color = Color(COLOURS[(c + row) % 4], 0.6) if lit else Color(0.4, 0.34, 0.6, 0.55 if (c + row) % 2 == 0 else 0.25)
			_stage.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 + u0 * s0, y0), Vector2(w * 0.5 + u1 * s0, y0), Vector2(w * 0.5 + u1 * s1, y1), Vector2(w * 0.5 + u0 * s1, y1)]), col)
	_stage.draw_line(Vector2(0, floor_y), Vector2(w, floor_y), INK, 4.0, true)
	_draw_ball(ball)
	_draw_booth(Vector2(w * 0.5, floor_y + 4.0), clampf(h / 420.0, 0.6, 1.15))
	var big := clampf(h * 0.36, 70.0, 158.0)
	var foot := lerpf(floor_y, h, 0.72)
	for k in _crew.size():
		_dancer(int(_crew[k]), Vector2(w * (0.17 if k == 0 else 0.83), foot - 16.0), big * 0.78, k + 1)
	_dancer(_me, Vector2(w * 0.5, foot + 8.0), big, 0)
	for b: Dictionary in _bits:
		var d := Vector2.from_angle(float(b["turn"]) + _t * 7.0) * 6.0
		var p: Vector2 = b["p"]
		_stage.draw_line(p - d, p + d, Color(b["c"], minf(float(b["life"]) * 2.0, 1.0)), 6.0, true)
	_stage.draw_style_box(_frame(), Rect2(Vector2.ZERO, _stage.size))


func _frame() -> StyleBoxFlat:
	var sb := _box(Color.WHITE, 0, 4)
	sb.draw_center = false
	return sb


func _bunting(w: float) -> void:
	var prev := Vector2(0, 12)
	for k in range(1, 25):
		var u := k / 24.0
		var p := Vector2(w * u, 12.0 + 22.0 * absf(sin(u * PI * 3.0)))
		_stage.draw_line(prev, p, INK, 2.5, true)
		if k % 2 == 0:
			var c: Color = COLOURS[(k / 2) % 4]
			var flag := PackedVector2Array([p + Vector2(-9, 1), p + Vector2(9, 1), p + Vector2(0, 21)])
			_stage.draw_colored_polygon(flag, c)
			flag.append(flag[0])
			_stage.draw_polyline(flag, INK, 2.0, true)
		prev = p


func _draw_ball(c: Vector2) -> void:
	_stage.draw_line(Vector2(c.x, 0), c, INK, 4.0, true)
	_stage.draw_circle(c, 33.0, INK, true, -1.0, true)
	_stage.draw_circle(c, 29.5, Color(0.8, 0.82, 0.95), true, -1.0, true)
	for row in 5:
		var y := -22.0 + 11.0 * row
		var half := sqrt(maxf(29.0 * 29.0 - y * y, 0.0))
		for k in 7:
			var u := fposmod(k / 7.0 + _t * 0.08, 1.0) * 2.0 - 1.0
			var x := sin(u * PI * 0.5) * half
			var bright := (k + row + int(_t * 5.0)) % 4 == 0
			_stage.draw_rect(Rect2(c + Vector2(x - 3.0 * sqrt(maxf(1.0 - u * u, 0.05)), y - 4.0), Vector2(6.5 * sqrt(maxf(1.0 - u * u, 0.05)), 8.0)), Color.WHITE if bright else Color(COLOURS[(k + row) % 4].lerp(Color(0.62, 0.64, 0.84), 0.6)))
	_stage.draw_circle(c + Vector2(-11, -12), 5.0, Color(1, 1, 1, 0.9), true, -1.0, true)


## The DJ, headphones on, nodding behind two turntables.
func _draw_booth(foot: Vector2, s: float) -> void:
	var nod := absf(sin(clock * PI)) * 6.0 * s
	var top := foot + Vector2(0, -78.0 * s)
	_sticker(_dj, top + Vector2(0, -26.0 * s + nod), 118.0 * s, sin(_t * 2.5) * 0.06, 1.0)
	var head := top + Vector2(0, -34.0 * s + nod)
	_stage.draw_arc(head, 47.0 * s, PI * 1.12, PI * 1.88, 20, INK, 11.0 * s, true)
	_stage.draw_arc(head, 47.0 * s, PI * 1.12, PI * 1.88, 20, COLOURS[1], 5.0 * s, true)
	for side in [-1.0, 1.0]:
		var ear := head + Vector2(side * 47.0 * s, 2.0 * s)
		_stage.draw_style_box(_box(COLOURS[1], int(8 * s), 3), Rect2(ear - Vector2(9, 15) * s, Vector2(18, 30) * s))
		var sp := foot + Vector2(side * 158.0 * s, 0)   # a speaker each side, thumping
		_stage.draw_style_box(_box(Color(0.3, 0.25, 0.45), int(10 * s), 4), Rect2(sp + Vector2(-34, -124) * s, Vector2(68, 124) * s))
		for k in 2:
			var c := sp + Vector2(0, -92.0 + 50.0 * k) * s
			var r := (17.0 + 6.0 * k + 3.5 * (1.0 - fposmod(clock, 1.0))) * s
			_stage.draw_circle(c, r + 3.0, INK, true, -1.0, true)
			_stage.draw_circle(c, r, Color(0.56, 0.5, 0.74), true, -1.0, true)
			_stage.draw_circle(c, r * 0.45, COLOURS[(k * 2 + 1) % 4] if _move_t > 0.3 else Color(0.36, 0.3, 0.5), true, -1.0, true)
	var desk := Rect2(top + Vector2(-104, 0) * s, Vector2(208, 78) * s)
	_stage.draw_style_box(_box(Color(0.62, 0.48, 0.92), int(14 * s), 4), desk)
	for side in [-1.0, 1.0]:
		var c := top + Vector2(side * 62.0 * s, 0)
		_stage.draw_set_transform(c, 0.0, Vector2(1.0, 0.34))
		_stage.draw_circle(Vector2.ZERO, 34.0 * s, INK, true, -1.0, true)
		_stage.draw_circle(Vector2.ZERO, 11.0 * s, COLOURS[0 if side < 0.0 else 2], true, -1.0, true)
		_stage.draw_line(Vector2.from_angle(_t * 4.0) * 14.0 * s, Vector2.from_angle(_t * 4.0) * 30.0 * s, Color(1, 1, 1, 0.5), 3.0, true)
		_stage.draw_set_transform(Vector2.ZERO)
	for k in 9:   # the meters on its front, jumping
		var up := (12.0 + 26.0 * absf(sin(_t * (3.0 + k % 4) + k * 1.7))) * s
		_stage.draw_rect(Rect2(desk.position + Vector2(22.0 * s + k * 19.0 * s, 64.0 * s - up), Vector2(11.0 * s, up)), COLOURS[k % 4])


## A critter dancing: a bounce to the beat, and on each move its own step --
## a hop, a lean one way or the other, a spin (a stumble tips the player's over).
func _dancer(c: int, foot: Vector2, px: float, slot: int) -> void:
	var beat_y := absf(sin(clock * PI + slot * 0.25))   # down on each beat
	var off := Vector2(0, -beat_y * 7.0)
	var turn := sin(clock * PI + slot) * 0.05
	var flip := 1.0
	var k := sin(_move_t * PI)
	match _move:
		0: off.y -= 44.0 * k
		1:
			off.x -= 34.0 * k
			turn -= 0.32 * k
		2:
			off.x += 34.0 * k
			turn += 0.32 * k
		3: flip = cos((1.0 - _move_t) * TAU) if _move_t > 0.0 else 1.0
	if _cheer > 0.0:
		off.y -= absf(sin(_cheer * 9.0 + slot)) * 38.0
	if slot == 0 and _wrong_t > 0.0:
		turn = sin(_wrong_t * PI) * 1.1
		off = Vector2(0, -6)
	_stage.draw_set_transform(foot + Vector2(off.x, 0), 0.0, Vector2(1.0, 0.26))
	_stage.draw_circle(Vector2.ZERO, px * 0.4, Color(0.08, 0.04, 0.2, 0.38), true, -1.0, true)
	_stage.draw_set_transform(Vector2.ZERO)
	_sticker(c, foot + off + Vector2(0, -px * 0.44), px, turn, flip)


func _sticker(c: int, mid: Vector2, px: float, turn: float, flip: float) -> void:
	if absf(flip) < 0.08:
		flip = 0.08
	_stage.draw_set_transform(mid, turn, Vector2(flip, 1.0))
	_stage.draw_texture_rect(TSProfile.critter_art(c), Rect2(Vector2(-px, -px) * 0.5, Vector2(px, px)), false)
	_stage.draw_set_transform(Vector2.ZERO)
