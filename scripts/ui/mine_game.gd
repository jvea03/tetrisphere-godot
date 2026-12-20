class_name TSMineGame
extends Control

## The mine's bonus round, in its popup (Home): a critter chops logs and
## mines rocks for +1 material each. A marker sweeps along a bar under the
## log or rock, and the middle of the bar is the sweet spot.
##
## - A log: tap while the marker is in the middle, and the axe splits it.
## - A rock: press while the marker is in the middle (the pick cracks it),
##   hold as the marker runs on to the end and turns back, then let go in
##   the middle again to break it.
##
## What each one gives flies onto a pile beside it, which grows over all the
## haul's rounds.
##
## Each log or rock broken, the next is picked at random, and it gets harder:
## faster every one and with a smaller sweet spot, then (TIMING_AT) the marker stops keeping a steady pace,
## racing through the middle and dawdling at the ends, then (RANDOM_AT) each
## sweep goes at its own speed. One miss ends the round, as does the mine
## running out: each one is taken out of the mine (TSProfile.take_mine_piece),
## not extra. There are three rounds every six hours.

signal broke(total: int)       # one more log or rock: `total` so far
signal finished(total: int)    # a miss: the round is over

const W := 460.0
const H := 330.0
const BAR := Rect2(40.0, 268.0, 380.0, 30.0)
const ITEM_AT := Vector2(235.0, 190.0)     # the log's or rock's middle
const CRITTER_AT := Vector2(80.0, 168.0)  # the critter's middle
const CRITTER_SIZE := 110.0
const PILE_AT := Vector2(380.0, 232.0)     # the middle of the pile's bottom row
const PILE_STEP := Vector2(14.0, 13.0)    # between its pieces, across and up
const PILE_ROWS := 9                      # at its biggest (45 places; more land among them)
const PIECE_SCALE := 1.45
const FLY_SECONDS := 0.45                 # from the log or rock to the pile

const BASE_SPEED := 0.8        # bar lengths a second, at the start
const SPEED_STEP := 0.06       # more each one broken
const MAX_SPEED := 1.9
const ROCK_SPEED := 1.2         # a rock's marker runs this much faster than a log's
const ZONE := 0.2              # the sweet spot's half width, as a share of the bar
const ZONE_STEP := 0.01        # narrower each one broken
const MIN_ZONE := 0.07
const TIMING_AT := 5           # from here the marker races through the middle
const RANDOM_AT := 10          # from here each sweep has its own speed
const BREAK_SECONDS := 0.55    # the pause while it falls apart
const SWING_SECONDS := 0.28

var total := 0
var left := 0                  # how many more the mine has room to give (Home keeps it up to date)
var playing := false
var kind := "log"              # "log" or "rock"
var pos := 0.0                 # the marker, 0 to 1 along the bar
var _dir := 1.0
var _phase := 0.0              # eased sweeps: where in the sweep (0 to PI)
var _sweep_speed := 1.0        # this sweep's own speed (RANDOM_AT on)
var _held := false             # a rock: pressed in the middle, not yet let go
var _turned := false           # and the marker has turned back since
var _left_zone := false        # and has gone out of the middle since the press
var _break_left := 0.0         # > 0: falling apart
var _swing_left := 0.0
var _shake := 0.0
var _chips: Array = []         # {p, v, life, color, r}
var pile: Array = []           # every piece since the haul, over all its rounds: {kind, left (to land), turn}
var _slots: Array = _make_slots()
var _bump := 0.0               # the last one just landed
var _over := false
var _used_up := false
var _rng := RandomNumberGenerator.new()
var _critter: TSIcon
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	_critter = TSIcon.make("critter", CRITTER_SIZE, TSProfile.avatar())
	_critter.size = Vector2(CRITTER_SIZE, CRITTER_SIZE)
	_critter.pivot_offset = _critter.size * 0.5
	_critter.position = CRITTER_AT - _critter.size * 0.5
	_critter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_critter)
	set_process(false)


## A new round from nothing.
func start() -> void:
	total = 0
	_over = false
	_used_up = false
	playing = true
	_chips.clear()
	_next_item()
	set_process(true)
	queue_redraw()


## Stops the round where it is (the popup closed): what was broken is kept.
func stop() -> void:
	playing = false
	for p: Dictionary in pile:
		p["left"] = 0.0
	_bump = 0.0
	set_process(false)


## The mine has nothing more to give: the round ends on a high note.
func end_used_up() -> void:
	if _over:
		return
	playing = false
	_over = true
	_used_up = true
	finished.emit(total)


func speed() -> float:
	return minf(BASE_SPEED + SPEED_STEP * total, MAX_SPEED) * (ROCK_SPEED if kind == "rock" else 1.0)


func zone() -> float:
	return maxf(ZONE - ZONE_STEP * total, MIN_ZONE)


func in_zone() -> bool:
	return absf(pos - 0.5) <= zone()


func _next_item() -> void:
	kind = "log" if _rng.randf() < 0.5 else "rock"
	pos = 0.0
	_dir = 1.0
	_phase = 0.0
	_sweep_speed = _new_sweep_speed()
	_held = false
	_turned = false
	_left_zone = false
	_break_left = 0.0


func _new_sweep_speed() -> float:
	return _rng.randf_range(0.7, 1.4) if total >= RANDOM_AT else 1.0


func _process(delta: float) -> void:
	_t += delta
	_swing_left = maxf(_swing_left - delta, 0.0)
	_shake = maxf(_shake - delta * 3.0, 0.0)
	_bump = maxf(_bump - delta * 5.0, 0.0)
	_move_pile(delta)
	for c: Dictionary in _chips:
		c["v"] = (c["v"] as Vector2) + Vector2(0.0, 900.0) * delta
		c["p"] = (c["p"] as Vector2) + (c["v"] as Vector2) * delta
		c["life"] = float(c["life"]) - delta
	_chips = _chips.filter(func(c: Dictionary) -> bool: return float(c["life"]) > 0.0)
	if _break_left > 0.0:
		_break_left -= delta
		if _break_left <= 0.0 and playing:
			_next_item()
	elif playing:
		_move(delta)
	_pose_critter()
	queue_redraw()
	if not playing and _chips.is_empty() and _swing_left <= 0.0 and _break_left <= 0.0 and _bump <= 0.0 and not _pile_flying():
		set_process(false)


func _move(delta: float) -> void:
	var was_in := in_zone()
	var step := speed() * _sweep_speed
	if total >= TIMING_AT:
		# Eased: slow at the ends, fast through the middle.
		_phase += step * PI * delta
		if _phase >= PI:
			_phase -= PI
			_turn()
		var u := 0.5 - 0.5 * cos(_phase)
		pos = u if _dir > 0.0 else 1.0 - u
	else:
		pos += _dir * step * delta
		if pos >= 1.0 or pos <= 0.0:
			pos = clampf(pos, 0.0, 1.0)
			_turn()
	# A rock held: the marker has to come back to the middle. Gone through
	# it and out the other side after turning, the rock is missed.
	if _held:
		if was_in and not in_zone():
			if _turned:
				_miss()
			else:
				_left_zone = true


func _turn() -> void:
	_dir = -_dir
	_sweep_speed = _new_sweep_speed()
	if _held:
		_turned = true


func _gui_input(event: InputEvent) -> void:
	if not playing or _break_left > 0.0:
		return
	var b := event as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if b.pressed:
		_press()
	else:
		_release()


func _press() -> void:
	_swing_left = SWING_SECONDS
	if not in_zone():
		_miss()
		return
	if kind == "log":
		_break()
		return
	# A rock: cracked, now hold.
	_held = true
	_turned = false
	_left_zone = false
	_shake = 1.0
	_spray(ITEM_AT + Vector2(-30.0, -10.0), 5, Color(0.62, 0.6, 0.68))
	TSSfx.play("rock_hit")
	TSHaptics.light()


func _release() -> void:
	if kind != "rock" or not _held:
		return
	_swing_left = SWING_SECONDS
	if _turned and in_zone():
		_break()
	else:
		_miss()


func _break() -> void:
	_held = false
	total += 1
	_break_left = BREAK_SECONDS
	_shake = 1.0
	if kind == "log":
		_spray(ITEM_AT, 10, Color(0.86, 0.66, 0.42))
		TSSfx.play("knock")
	else:
		_spray(ITEM_AT, 14, Color(0.62, 0.6, 0.68))
		TSSfx.play("crack")
	_throw_piece()
	TSHaptics.medium()
	broke.emit(total)


func _miss() -> void:
	_held = false
	playing = false
	_over = true
	TSSfx.play("miss")
	TSHaptics.light()
	finished.emit(total)


func _spray(at: Vector2, n: int, color: Color) -> void:
	for i in n:
		var a := _rng.randf_range(-PI * 0.95, -PI * 0.05)
		_chips.append({"p": at, "v": Vector2(cos(a), sin(a)) * _rng.randf_range(160.0, 360.0),
			"life": _rng.randf_range(0.35, 0.7), "color": color, "r": _rng.randf_range(4.0, 8.0)})


## The critter leans into each swing.
func _pose_critter() -> void:
	var swing := _swing_left / SWING_SECONDS
	_critter.rotation = sin(swing * PI) * 0.25
	_critter.position = CRITTER_AT - _critter.size * 0.5 + Vector2(sin(swing * PI) * 12.0, -absf(sin(_t * 3.0)) * 3.0 * float(playing))


# -- the pile ---------------------------------------------------------------------

## The heap's places, in the order they fill: a small mound first, which then
## grows up and out at once. Row 0 is on the ground, each row half a step in.
static func _make_slots() -> Array:
	var slots: Array = []
	for row in PILE_ROWS:
		var across := PILE_ROWS - row
		for i in across:
			slots.append(Vector2(float(i) - float(across - 1) * 0.5, float(row)))
	slots.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var ra := absf(a.x) * 2.0 + a.y
		var rb := absf(b.x) * 2.0 + b.y
		if not is_equal_approx(ra, rb):
			return ra < rb
		return a.y < b.y if a.y != b.y else a.x < b.x)
	return slots


## Where the pile's piece `i` lies. Once every
## place is taken, more land among them.
func _pile_at(i: int) -> Vector2:
	var s: Vector2 = _slots[i % _slots.size()]
	var jog := Vector2(sin(float(i) * 12.9) * 1.5, sin(float(i) * 7.3) * 1.5)
	return PILE_AT + Vector2(s.x * PILE_STEP.x, -s.y * PILE_STEP.y) + jog


## What was just broken flies over to the pile.
func _throw_piece() -> void:
	pile.append({"kind": kind, "left": FLY_SECONDS, "turn": _rng.randf_range(-0.35, 0.35)})


## Nothing on the pile: a new haul.
func clear_pile() -> void:
	pile.clear()
	queue_redraw()


## The mine had nothing for the last one after all: it doesn't count.
func take_back() -> void:
	total = maxi(total - 1, 0)
	pile.pop_back()


func _pile_flying() -> bool:
	for p: Dictionary in pile:
		if float(p["left"]) > 0.0:
			return true
	return false


func _move_pile(delta: float) -> void:
	for p: Dictionary in pile:
		var was := float(p["left"])
		if was <= 0.0:
			continue
		p["left"] = maxf(was - delta, 0.0)
		if float(p["left"]) <= 0.0:
			_bump = 1.0
			TSSfx.play("knock")


func _draw_pile() -> void:
	_oval(PILE_AT + Vector2(0.0, 10.0), 18.0 + minf(pile.size(), 45.0) * 1.0, 7.0, Color(0.78, 0.67, 0.52))
	# the ones lying there, the top of the heap first so lower ones sit in front
	var lying: Array = []
	for i in pile.size():
		if float(pile[i]["left"]) <= 0.0:
			lying.append(i)
	lying.sort_custom(func(a: int, b: int) -> bool: return _pile_at(a).y < _pile_at(b).y)
	var newest := -1 if lying.is_empty() else int(lying.max())
	for i: int in lying:
		var hop := sin(_bump * PI) * 5.0 if i == newest else 0.0
		_draw_piece(_pile_at(i) - Vector2(0.0, hop), str(pile[i]["kind"]), float(pile[i]["turn"]))
	for i in pile.size():
		var left_s := float(pile[i]["left"])
		if left_s > 0.0:
			var u := 1.0 - left_s / FLY_SECONDS
			var p := ITEM_AT.lerp(_pile_at(i), u) - Vector2(0.0, sin(u * PI) * 70.0)
			_draw_piece(p, str(pile[i]["kind"]), float(pile[i]["turn"]) + (1.0 - u) * TAU)


## One material: a short log, its cut end showing, or a lump of stone.
func _draw_piece(at: Vector2, of: String, turn: float) -> void:
	draw_set_transform(at, turn, Vector2.ONE * PIECE_SCALE)
	if of == "log":
		var body := Rect2(-11.0, -6.0, 22.0, 12.0)
		draw_rect(body, Color(0.62, 0.42, 0.28))
		draw_rect(body, TSUI.INK, false, 2.0)
		draw_circle(Vector2(10.0, 0.0), 6.5, Color(0.93, 0.78, 0.55), true, -1.0, true)
		draw_arc(Vector2(10.0, 0.0), 6.5, 0.0, TAU, 16, TSUI.INK, 2.0, true)
	else:
		var pts := PackedVector2Array([Vector2(-11, 3), Vector2(-8, -6), Vector2(1, -9), Vector2(10, -4), Vector2(11, 4), Vector2(4, 8), Vector2(-6, 8)])
		draw_colored_polygon(pts, Color(0.72, 0.7, 0.78))
		pts.append(pts[0])
		draw_polyline(pts, TSUI.INK, 2.0, true)
		draw_circle(Vector2(-3.0, -3.0), 2.0, Color(1, 1, 1, 0.6), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


# -- drawing ----------------------------------------------------------------------

func _draw() -> void:
	var ink := TSUI.INK
	# the ground
	draw_rect(Rect2(0.0, 222.0, W, 26.0), Color(0.86, 0.76, 0.6))
	draw_line(Vector2(0.0, 222.0), Vector2(W, 222.0), ink, 3.0, true)
	_draw_pile()
	var shake := Vector2(sin(_t * 60.0) * 5.0 * _shake, 0.0)
	_draw_item(ITEM_AT + shake)
	_draw_tool()
	for c: Dictionary in _chips:
		draw_circle(c["p"], c["r"], c["color"], true, -1.0, true)
	_draw_bar()
	# the count, top right
	var font := TSToon.hand_font()
	var count := "+%d" % total
	_draw_right(font, count, 40.0, 36, TSUI.GOLD_DARK)
	_draw_right(font, TSLang.t("%s left in the mine") % left, 64.0, 18, TSUI.MUTED)
	var tip := _tip()
	draw_multiline_string(font, Vector2(0.0, 26.0), TSLang.t(tip), HORIZONTAL_ALIGNMENT_LEFT, W - 150.0, 21, 3, TSUI.MUTED)


## Text ending at the right edge.
func _draw_right(font: Font, text: String, y: float, px: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(W - 6.0 - w, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _tip() -> String:
	if _used_up:
		return "The mine is used up for now!"
	if _over:
		return "Missed! Round over."
	if kind == "log":
		return "Tap in the middle to chop!"
	if _held:
		return "Hold... let go in the middle!"
	return "Press in the middle, hold, let go in the middle!"


func _draw_item(at: Vector2) -> void:
	var ink := TSUI.INK
	var apart := 0.0
	if _break_left > 0.0:
		apart = 1.0 - _break_left / BREAK_SECONDS
	if kind == "log":
		# a log on its end, split in two halves as it breaks
		var bark := Color(0.62, 0.42, 0.28)
		var wood := Color(0.93, 0.78, 0.55)
		for side in ([-1.0, 1.0] if apart > 0.0 else [0.0]):
			var off := Vector2(side * apart * 50.0, apart * apart * 20.0)
			var half := 0.5 if side != 0.0 else 1.0
			var x0 := at.x - 42.0 + (42.0 if side > 0.0 else 0.0)
			var body := Rect2(Vector2(x0, at.y - 60.0) + off, Vector2(84.0 * half, 92.0))
			draw_rect(body, bark)
			draw_rect(body, ink, false, 3.0)
			var top := Rect2(body.position + Vector2(0.0, -12.0), Vector2(body.size.x, 24.0))
			_oval(top.get_center(), top.size.x * 0.5, 12.0, wood)
			draw_arc(top.get_center() + Vector2(0.0, 0.0), 6.0, 0.0, TAU, 12, Color(0.76, 0.56, 0.36), 2.0, true)
		if apart == 0.0:
			# a mark where the axe should land
			draw_line(at + Vector2(0.0, -70.0), at + Vector2(0.0, -56.0), Color(ink, 0.4), 3.0, true)
	else:
		var stone := Color(0.72, 0.7, 0.78)
		if apart > 0.0:
			for i in 4:
				var a := -PI * 0.5 + (float(i) - 1.5) * 0.7
				var p := at + Vector2(cos(a), sin(a) + 0.6) * apart * 70.0 + Vector2(0.0, apart * apart * 30.0)
				_blob_at(p, 22.0 * (1.0 - apart * 0.3), stone)
			return
		_blob_at(at + Vector2(0.0, -10.0), 58.0, stone)
		draw_circle(at + Vector2(-18.0, -36.0), 8.0, Color(1, 1, 1, 0.5), true, -1.0, true)
		if _held:   # cracked
			draw_polyline(PackedVector2Array([at + Vector2(-4, -66), at + Vector2(6, -40), at + Vector2(-6, -20), at + Vector2(8, 4)]), ink, 3.0, true)


func _blob_at(c: Vector2, r: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		pts.append(c + Vector2(cos(a) * r * 1.15, sin(a) * r * (0.85 + 0.08 * float(k % 2))))
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, TSUI.INK, 3.0, true)


func _oval(c: Vector2, rx: float, ry: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for k in 20:
		var a := TAU * float(k) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, TSUI.INK, 2.5, true)


## An axe for a log, a pickaxe for a rock, raised high and brought down
## on each swing.
func _draw_tool() -> void:
	var ink := TSUI.INK
	var swing := _swing_left / SWING_SECONDS     # 1 as it starts, 0 at rest
	var raised := -1.9 + 0.2 * sin(_t * 2.0)     # held up, ready
	var angle := lerpf(raised, -0.2, sin(swing * PI)) if swing > 0.0 else raised
	var hand := CRITTER_AT + Vector2(38.0, 6.0)
	var head := hand + Vector2(110.0, 0.0).rotated(angle)
	draw_line(hand, head, ink, 10.0, true)
	draw_line(hand, head, Color(0.74, 0.54, 0.34), 6.0, true)
	var across := Vector2(0.0, 1.0).rotated(angle)
	if kind == "log":
		var blade := PackedVector2Array([head - across * 4.0, head + across * 30.0 + Vector2(8.0, 0.0).rotated(angle), head + across * 30.0 - Vector2(18.0, 0.0).rotated(angle), head - Vector2(14.0, 0.0).rotated(angle)])
		draw_colored_polygon(blade, TSShipScene.CHROME)
		blade.append(blade[0])
		draw_polyline(blade, ink, 3.0, true)
	else:
		var pick := PackedVector2Array()
		for k in 9:
			var u := float(k) / 8.0 - 0.5
			pick.append(head + across * (u * 70.0) + Vector2(-absf(u) * 26.0, 0.0).rotated(angle))
		draw_polyline(pick, ink, 9.0, true)
		draw_polyline(pick, TSShipScene.CHROME, 5.0, true)


func _draw_bar() -> void:
	var ink := TSUI.INK
	draw_rect(BAR, Color(1.0, 0.96, 0.88))
	var z := zone()
	var zr := Rect2(BAR.position.x + BAR.size.x * (0.5 - z), BAR.position.y, BAR.size.x * z * 2.0, BAR.size.y)
	draw_rect(zr, TSUI.BUTTER if _held else TSUI.MINT)
	draw_line(Vector2(BAR.get_center().x, BAR.position.y), Vector2(BAR.get_center().x, BAR.end.y), Color(ink, 0.35), 2.0, true)
	draw_rect(BAR, ink, false, 3.0)
	var x := BAR.position.x + BAR.size.x * pos
	var tri := PackedVector2Array([Vector2(x, BAR.position.y + 4.0), Vector2(x - 11.0, BAR.position.y - 14.0), Vector2(x + 11.0, BAR.position.y - 14.0)])
	draw_colored_polygon(tri, TSUI.CORAL)
	tri.append(tri[0])
	draw_polyline(tri, ink, 2.5, true)
	draw_line(Vector2(x, BAR.position.y), Vector2(x, BAR.end.y), ink, 4.0, true)
