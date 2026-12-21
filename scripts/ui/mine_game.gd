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
## Each log or rock broken, the next is picked at random, and it gets harder
## one way only: the sweet spot shrinks. The marker always goes at the same
## steady pace (SPEED). One miss ends the round, as does the mine
## running out: each one is taken out of the mine (TSProfile.take_mine_piece),
## not extra. There are three rounds every four hours.

signal started                 # the first tap of a round that was ready
signal broke(total: int)       # one more log or rock: `total` so far
signal finished(total: int)    # a miss: the round is over

const W := 460.0
const H := 356.0
const SCENE := Rect2(0.0, 36.0, 460.0, 254.0)   # the inside of the mine
const GROUND := 242.0
const BAR := Rect2(30.0, 316.0, 400.0, 30.0)
const ITEM_AT := Vector2(226.0, 210.0)     # the log's or rock's middle
const CRITTER_AT := Vector2(92.0, 204.0)  # the critter's middle
const CRITTER_SIZE := 124.0
const PILE_AT := Vector2(366.0, 254.0)     # the middle of the pile's bottom row
const PILE_STEP := Vector2(14.0, 13.0)    # between its pieces, across and up
const PILE_ROWS := 9                      # at its biggest (45 places; more land among them)
const PIECE_SCALE := 1.45
const FLY_SECONDS := 0.45                 # from the log or rock to the pile

const SPEED := 0.8              # bar lengths a second, always
const ZONE := 0.25             # the sweet spot's half width, as a share of the bar
const ZONE_STEP := 0.01        # narrower each one broken
const MIN_ZONE := 0.07
const ONLY_LOGS := 2            # the first ones of a round are logs
const MOSTLY_LOGS := 6          # and up to here, four in five
const BREAK_SECONDS := 0.55    # the pause while it falls apart
const SWING_SECONDS := 0.28

var total := 0
var left := 0                  # how many more the mine has room to give (Home keeps it up to date)
var playing := false
var waiting := false           # ready: the marker moves, but nothing counts before the first tap
var kind := "log"              # "log" or "rock"
var pos := 0.0                 # the marker, 0 to 1 along the bar
var _dir := 1.0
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
var _back: Control             # the mine behind it all
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	_back = Control.new()
	_back.show_behind_parent = true
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_back)
	add_child(_back)
	_critter = TSIcon.make("critter", CRITTER_SIZE, builder())
	_critter.size = Vector2(CRITTER_SIZE, CRITTER_SIZE)
	_critter.pivot_offset = _critter.size * 0.5
	_critter.position = CRITTER_AT - _critter.size * 0.5
	_critter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_critter)
	set_process(false)


## The critter who works the mine: Builder, whether it is in the Collection yet or not.
static func builder() -> int:
	return maxi(TSProfile.CRITTERS.find_custom(func(c: Dictionary) -> bool: return c["name"] == "Builder"), 0)


## A new round from nothing.
func start() -> void:
	waiting = false
	total = 0
	_over = false
	_used_up = false
	playing = true
	_chips.clear()
	_next_item()
	set_process(true)
	queue_redraw()


## A new round, ready to go: it begins (`started`) with the first tap, which counts.
func ready_up() -> void:
	start()
	waiting = true


## Stops the round where it is (the popup closed): what was broken is kept.
func stop() -> void:
	playing = false
	waiting = false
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


func zone() -> float:
	return maxf(ZONE - ZONE_STEP * total, MIN_ZONE)


func in_zone() -> bool:
	return absf(pos - 0.5) <= zone()


## Logs first, to get into the swing of it: none but logs, then the odd rock,
## then as many of each.
func rock_chance() -> float:
	if total < ONLY_LOGS:
		return 0.0
	return 0.2 if total < MOSTLY_LOGS else 0.5


func _next_item() -> void:
	kind = "rock" if _rng.randf() < rock_chance() else "log"
	pos = 0.0
	_dir = 1.0
	_held = false
	_turned = false
	_left_zone = false
	_break_left = 0.0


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
	pos += _dir * SPEED * delta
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
	if waiting:
		waiting = false
		started.emit()
		if not playing:
			return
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
	_spray(ITEM_AT + Vector2(-30.0, -10.0), 5, STONE)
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
		_spray(ITEM_AT, 10, WOOD)
		TSSfx.play("knock")
	else:
		_spray(ITEM_AT, 14, STONE)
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
	_oval(PILE_AT + Vector2(0.0, 10.0), 18.0 + minf(pile.size(), 45.0) * 1.0, 8.0, Color(TSUI.INK, 0.2))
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
		draw_rect(body, BARK)
		draw_rect(body, TSUI.INK, false, 2.0)
		draw_circle(Vector2(10.0, 0.0), 6.5, WOOD, true, -1.0, true)
		draw_arc(Vector2(10.0, 0.0), 6.5, 0.0, TAU, 16, TSUI.INK, 2.0, true)
	else:
		var pts := PackedVector2Array([Vector2(-11, 3), Vector2(-8, -6), Vector2(1, -9), Vector2(10, -4), Vector2(11, 4), Vector2(4, 8), Vector2(-6, 8)])
		draw_colored_polygon(pts, STONE)
		pts.append(pts[0])
		draw_polyline(pts, TSUI.INK, 2.0, true)
		draw_circle(Vector2(-3.0, -3.0), 2.0, Color(1, 1, 1, 0.6), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


# -- drawing ----------------------------------------------------------------------

const BARK := Color(0.66, 0.44, 0.32)
const BARK_DARK := Color(0.54, 0.35, 0.27)
const WOOD := Color(0.97, 0.83, 0.6)
const WOOD_RING := Color(0.83, 0.63, 0.42)
const STONE := Color(0.79, 0.78, 0.87)
const STONE_LIGHT := Color(0.9, 0.9, 0.97)
const STONE_DARK := Color(0.64, 0.62, 0.75)
const WALL := Color(0.53, 0.45, 0.63)
const WALL_LIGHT := Color(0.6, 0.52, 0.7)
const WALL_DARK := Color(0.46, 0.38, 0.56)
const DIRT := Color(0.87, 0.71, 0.54)
const DIRT_DARK := Color(0.75, 0.58, 0.43)
const TIMBER := Color(0.82, 0.6, 0.4)
const TIMBER_DARK := Color(0.68, 0.47, 0.32)
const LAMP_AT := Vector2(234.0, 62.0)      # where the lantern hangs from the beam
const SIGN := Rect2(268.0, 74.0, 158.0, 54.0)


## The inside of the mine, which never changes: drawn once, on a node of its
## own behind the rest.
func _draw_back() -> void:
	var b := _back
	var ink := TSUI.INK
	b.draw_style_box(TSUI.sb(WALL, 24, 0, 0, 0), SCENE)
	# lumps in the wall
	for l: Array in [[90.0, 120.0, 46.0, 26.0], [222.0, 150.0, 58.0, 30.0], [372.0, 176.0, 52.0, 28.0], [300.0, 92.0, 34.0, 16.0]]:
		_oval_on(b, Vector2(l[0], l[1]), l[2], l[3], WALL_LIGHT)
	for l: Array in [[58.0, 196.0, 30.0, 13.0], [160.0, 206.0, 24.0, 10.0], [300.0, 204.0, 34.0, 13.0], [402.0, 136.0, 20.0, 11.0]]:
		_oval_on(b, Vector2(l[0], l[1]), l[2], l[3], WALL_DARK)
	_crystal(b, Vector2(54.0, 112.0), -0.35, TSUI.PINK, 0.9)
	_crystal(b, Vector2(70.0, 116.0), 0.3, TSUI.PINK, 0.65)
	_crystal(b, Vector2(304.0, 190.0), -0.25, TSUI.SKY, 0.8)
	_crystal(b, Vector2(318.0, 194.0), 0.35, TSUI.SKY, 0.6)
	_crystal(b, Vector2(404.0, 168.0), 0.2, TSUI.MINT, 0.75)
	# the floor
	var floor_box := TSUI.sb(DIRT, 0, 0, 0, 0)
	floor_box.corner_radius_bottom_left = 24
	floor_box.corner_radius_bottom_right = 24
	b.draw_style_box(floor_box, Rect2(SCENE.position.x, GROUND, SCENE.size.x, SCENE.end.y - GROUND))
	b.draw_rect(Rect2(0.0, GROUND, W, 9.0), DIRT.lightened(0.25))
	b.draw_line(Vector2(0.0, GROUND), Vector2(W, GROUND), ink, 3.0, true)
	for p: Array in [[44.0, 268.0, 9.0], [128.0, 276.0, 6.0], [176.0, 264.0, 5.0], [292.0, 274.0, 8.0], [438.0, 272.0, 6.0]]:
		_oval_on(b, Vector2(p[0], p[1]), p[2], float(p[2]) * 0.5, DIRT_DARK)
	b.draw_style_box(_frame(), SCENE)
	# the timbers holding it up
	for x: float in [6.0, W - 30.0]:
		_plank(b, Rect2(x, 56.0, 24.0, GROUND - 50.0), false)
	_plank(b, Rect2(-4.0, SCENE.position.y - 2.0, W + 8.0, 30.0), true)
	for x: float in [18.0, W - 18.0]:
		b.draw_circle(Vector2(x, SCENE.position.y + 13.0), 4.0, ink, true, -1.0, true)


## The scene's outline; the timbers go over it.
static func _frame() -> StyleBoxFlat:
	var f := TSUI.sb(Color.WHITE, 24, 4, 0, 0)
	f.draw_center = false
	return f


static func _plank(on: CanvasItem, r: Rect2, flat: bool) -> void:
	on.draw_rect(r, TIMBER)
	if flat:
		on.draw_rect(Rect2(r.position + Vector2(0.0, r.size.y * 0.66), Vector2(r.size.x, r.size.y * 0.34)), TIMBER_DARK)
		for x: float in [70.0, 206.0, 330.0]:
			on.draw_line(Vector2(x, r.position.y + 8.0), Vector2(x + 44.0, r.position.y + 8.0), TIMBER_DARK, 2.5, true)
	else:
		on.draw_rect(Rect2(r.position + Vector2(r.size.x * 0.66, 0.0), Vector2(r.size.x * 0.34, r.size.y)), TIMBER_DARK)
		for y: float in [60.0, 118.0]:
			on.draw_line(r.position + Vector2(8.0, y), r.position + Vector2(8.0, y + 26.0), TIMBER_DARK, 2.5, true)
	on.draw_rect(r, TSUI.INK, false, 3.0)


static func _crystal(on: CanvasItem, at: Vector2, turn: float, color: Color, px: float) -> void:
	var t := Transform2D(turn, Vector2(px, px), 0.0, at)
	var pts: PackedVector2Array = t * PackedVector2Array([Vector2(-9, 8), Vector2(-10, -16), Vector2(0, -32), Vector2(10, -16), Vector2(9, 8)])
	on.draw_colored_polygon(pts, color)
	on.draw_colored_polygon(t * PackedVector2Array([Vector2(-9, 8), Vector2(-10, -16), Vector2(0, -32), Vector2(-2, -12), Vector2(-2, 8)]), color.lightened(0.45))
	_outline(on, pts, 2.5)


static func _outline(on: CanvasItem, pts: PackedVector2Array, width: float) -> void:
	var line := pts.duplicate()
	line.append(pts[0])
	line.append(pts[1])   # past the start, so the corner there closes
	on.draw_polyline(line, TSUI.INK, width, true)


static func _oval_on(on: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * float(k) / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	on.draw_colored_polygon(pts, fill)


func _draw() -> void:
	_draw_lantern()
	_draw_sign()
	_draw_pile()
	# shadows under the log or rock and the critter
	_oval_on(self, Vector2(ITEM_AT.x, GROUND + 9.0), 62.0, 9.0, Color(TSUI.INK, 0.2))
	_oval_on(self, Vector2(CRITTER_AT.x, GROUND + 9.0), 46.0, 8.0, Color(TSUI.INK, 0.2))
	var shake := Vector2(sin(_t * 60.0) * 5.0 * _shake, 0.0)
	_draw_item(ITEM_AT + shake)
	_draw_burst()
	_draw_tool()
	for c: Dictionary in _chips:
		draw_circle(c["p"], float(c["r"]) + 2.0, TSUI.INK, true, -1.0, true)
		draw_circle(c["p"], c["r"], c["color"], true, -1.0, true)
	_draw_bar()
	var missed := _over and not _used_up
	_draw_fitted(TSLang.t(_tip()), Vector2(W * 0.5, 22.0), W - 8.0, 23, TSUI.CORAL.darkened(0.2) if missed else TSUI.INK)


## One line of text centred on `at`, made smaller if it's wider than `room`.
func _draw_fitted(text: String, at: Vector2, room: float, px: int, color: Color) -> void:
	var font := TSToon.hand_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > room and px > 11:
		px -= 1
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, at - Vector2(w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## A lantern swinging gently from the beam, its light on the wall.
func _draw_lantern() -> void:
	var ink := TSUI.INK
	var turn := sin(_t * 1.6) * 0.06
	var at := LAMP_AT + Vector2(0.0, 34.0).rotated(turn)
	var glow := 1.0 + 0.04 * sin(_t * 5.0)
	for r: float in [50.0, 38.0, 26.0]:
		draw_circle(at, r * glow, Color(1.0, 0.86, 0.5, 0.13), true, -1.0, true)
	draw_line(LAMP_AT, at - Vector2(0.0, 14.0).rotated(turn), ink, 3.0, true)
	draw_set_transform(at, turn)
	draw_style_box(TSUI.sb(Color(1.0, 0.9, 0.55), 7, 3, 0, 0), Rect2(-12.0, -11.0, 24.0, 28.0))
	_oval_on(self, Vector2(0.0, 5.0), 4.5, 7.5 * glow, Color(1.0, 0.62, 0.3))
	draw_style_box(TSUI.sb(TSUI.CORAL, 4, 3, 0, 0), Rect2(-15.0, -17.0, 30.0, 10.0))
	draw_style_box(TSUI.sb(TSUI.CORAL, 4, 3, 0, 0), Rect2(-15.0, 13.0, 30.0, 9.0))
	draw_set_transform(Vector2.ZERO)


## The count on a wooden sign hung from the beam, and what the mine has left.
func _draw_sign() -> void:
	for x: float in [SIGN.position.x + 24.0, SIGN.end.x - 24.0]:
		draw_line(Vector2(x, 64.0), Vector2(x, SIGN.position.y + 4.0), TSUI.INK, 3.0, true)
	draw_style_box(TSUI.sb(Color(0.95, 0.78, 0.55), 12, 3, 3, 0), SIGN)
	var font := TSToon.hand_font()
	var count := "+%d" % total
	var px := 30 + int(round(6.0 * sin(_bump * PI)))
	var w := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(SIGN.get_center().x - w * 0.5, SIGN.position.y + 29.0)
	draw_string_outline(font, at, count, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, TSUI.INK)
	draw_string(font, at, count, HORIZONTAL_ALIGNMENT_LEFT, -1, px, TSUI.BUTTER)
	_draw_fitted(TSLang.t("%s left in the mine") % left, Vector2(SIGN.get_center().x, SIGN.end.y - 9.0), SIGN.size.x - 16.0, 16, TSUI.INK)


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
	var apart := 0.0
	if _break_left > 0.0:
		apart = 1.0 - _break_left / BREAK_SECONDS
	if kind == "log":
		if apart > 0.0:
			_draw_half_log(at, -1.0, apart)
			_draw_half_log(at, 1.0, apart)
		else:
			_draw_log(at)
	elif apart > 0.0:
		for i in 4:
			var a := -PI * 0.5 + (float(i) - 1.5) * 0.7
			var p := at + Vector2(cos(a), sin(a) + 0.6) * apart * 70.0 + Vector2(0.0, apart * apart * 30.0)
			_draw_rock(p, 0.36 * (1.0 - apart * 0.3), (float(i) - 1.5) * apart * 1.5)
	else:
		_draw_rock(at, 1.0, 0.0)
		if _held:   # cracked
			for crack: PackedVector2Array in [PackedVector2Array([at + Vector2(-2, -60), at + Vector2(8, -38), at + Vector2(-6, -20), at + Vector2(8, 4), at + Vector2(0, 20)]),
					PackedVector2Array([at + Vector2(-6, -20), at + Vector2(-26, -8)]), PackedVector2Array([at + Vector2(8, 4), at + Vector2(28, 8)])]:
				draw_polyline(crack, TSUI.INK, 3.5, true)


const LOG_HALF := 42.0      # half its width
const LOG_TOP := -56.0      # its cut end, and its foot, from its middle
const LOG_FOOT := 34.0


## The edge of an end of the log, from `from` to `to` round it (0 its right, PI/2 its front).
static func _rim(at: Vector2, y: float, from: float, to: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 17:
		var a := lerpf(from, to, float(k) / 16.0)
		pts.append(at + Vector2(cos(a) * LOG_HALF, y + sin(a) * 13.0))
	return pts


## A log stood on its end, rings on top.
func _draw_log(at: Vector2) -> void:
	var ink := TSUI.INK
	var body := PackedVector2Array([at + Vector2(-LOG_HALF, LOG_TOP), at + Vector2(LOG_HALF, LOG_TOP)])
	body.append_array(_rim(at, LOG_FOOT, 0.0, PI))
	draw_colored_polygon(body, BARK)
	# its shaded side, and the bark's grooves
	var shade := PackedVector2Array([at + Vector2(22.0, LOG_TOP), at + Vector2(LOG_HALF, LOG_TOP)])
	shade.append_array(_rim(at, LOG_FOOT, 0.0, 1.02))
	draw_colored_polygon(shade, BARK_DARK)
	for g: Array in [[-28.0, -30.0, 10.0], [-12.0, -22.0, 30.0], [6.0, -34.0, -8.0], [8.0, 8.0, 34.0], [-27.0, 22.0, 34.0]]:
		draw_line(at + Vector2(g[0], g[1]), at + Vector2(g[0], g[2]), BARK_DARK, 3.5, true)
	_outline(self, body, 3.5)
	var top := _rim(at, LOG_TOP, 0.0, TAU * 16.0 / 17.0)
	draw_colored_polygon(top, WOOD)
	for r: float in [0.66, 0.34]:
		var ring := PackedVector2Array()
		for k in 25:
			var a := TAU * float(k) / 24.0
			ring.append(at + Vector2(cos(a) * LOG_HALF * r, LOG_TOP + sin(a) * 13.0 * r))
		draw_polyline(ring, WOOD_RING, 2.5, true)
	_outline(self, top, 3.5)
	# a sprig on its side
	var twig := at + Vector2(-LOG_HALF, -12.0)
	draw_line(twig, twig + Vector2(-9.0, -8.0), ink, 5.0, true)
	var leaf := PackedVector2Array([twig + Vector2(-8, -7), twig + Vector2(-22, -8), twig + Vector2(-25, -21), twig + Vector2(-12, -20)])
	draw_colored_polygon(leaf, TSUI.MINT)
	_outline(self, leaf, 2.5)


## Half of it, falling away to its side: bark outside, pale wood where it split.
func _draw_half_log(at: Vector2, side: float, apart: float) -> void:
	draw_set_transform(at + Vector2(side * (8.0 + apart * 46.0), apart * apart * 14.0), side * apart * 0.5)
	var body := PackedVector2Array([Vector2(0.0, LOG_TOP), Vector2(side * LOG_HALF, LOG_TOP), Vector2(side * LOG_HALF, LOG_FOOT), Vector2(side * 22.0, LOG_FOOT + 10.0), Vector2(0.0, LOG_FOOT + 12.0)])
	draw_colored_polygon(body, BARK)
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, LOG_TOP), Vector2(side * 15.0, LOG_TOP), Vector2(side * 12.0, LOG_FOOT + 11.0), Vector2(0.0, LOG_FOOT + 12.0)]), WOOD)
	draw_line(Vector2(side * 6.0, LOG_TOP + 18.0), Vector2(side * 6.0, LOG_FOOT - 10.0), WOOD_RING, 2.5, true)
	_outline(self, body, 3.5)
	var top := PackedVector2Array()
	for k in 13:
		var a := -PI * 0.5 + PI * float(k) / 12.0
		top.append(Vector2(side * cos(a) * LOG_HALF, LOG_TOP + sin(a) * 13.0))
	draw_colored_polygon(top, WOOD)
	_outline(self, top, 3.5)
	draw_set_transform(Vector2.ZERO)


const ROCK := [Vector2(-66, 22), Vector2(-60, -14), Vector2(-38, -46), Vector2(-4, -60), Vector2(32, -50), Vector2(58, -20), Vector2(66, 18), Vector2(50, 40), Vector2(-48, 40)]


## A boulder: lit from the lantern's side, in shade at its foot, with two gems in it.
func _draw_rock(at: Vector2, px: float, turn: float) -> void:
	draw_set_transform(at, turn, Vector2(px, px))
	var pts := PackedVector2Array(ROCK)
	draw_colored_polygon(pts, STONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-60, -14), Vector2(-38, -46), Vector2(-4, -60), Vector2(6, -34), Vector2(-26, -14)]), STONE_LIGHT)
	draw_colored_polygon(PackedVector2Array([Vector2(58, -20), Vector2(66, 18), Vector2(50, 40), Vector2(-48, 40), Vector2(-14, 22), Vector2(32, 12)]), STONE_DARK)
	if px >= 0.8:
		_gem(Vector2(-32.0, 10.0), TSUI.PINK)
		_gem(Vector2(30.0, -18.0), TSUI.SKY)
	_outline(self, pts, 3.5 / px if px < 0.8 else 3.5)
	draw_set_transform(Vector2.ZERO)


func _gem(at: Vector2, color: Color) -> void:
	var pts := PackedVector2Array([at + Vector2(-9, 0), at + Vector2(0, -10), at + Vector2(9, 0), at + Vector2(0, 10)])
	draw_colored_polygon(pts, color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(0, -10), at + Vector2(0, 0)]), color.lightened(0.55))
	_outline(self, pts, 2.5)


## A star of light as one breaks.
func _draw_burst() -> void:
	var gone := BREAK_SECONDS - _break_left
	if _break_left <= 0.0 or gone > 0.22:
		return
	var u := gone / 0.22
	var at := ITEM_AT + Vector2(0.0, -14.0)
	for i in 8:
		var d := Vector2.RIGHT.rotated(TAU * (float(i) + 0.5) / 8.0)
		draw_line(at + d * lerpf(40.0, 84.0, u), at + d * lerpf(66.0, 94.0, u), Color(1.0, 0.95, 0.7, 1.0 - u * 0.6), 7.0 * (1.0 - u) + 2.0, true)


func _oval(c: Vector2, rx: float, ry: float, fill: Color) -> void:
	_oval_on(self, c, rx, ry, fill)


## An axe for a log, a pickaxe for a rock, raised high and brought down
## on each swing.
func _draw_tool() -> void:
	var swing := _swing_left / SWING_SECONDS     # 1 as it starts, 0 at rest
	var raised := -1.75 + 0.08 * sin(_t * 2.0)   # held up, ready
	var angle := lerpf(raised, -0.2, sin(swing * PI)) if swing > 0.0 else raised
	var hand := CRITTER_AT + Vector2(34.0, 4.0)
	# drawn along the x axis: the handle out to the head at 98
	draw_set_transform(hand, angle)
	draw_style_box(TSUI.sb(TIMBER, 5, 3, 0, 0), Rect2(-12.0, -6.5, 118.0, 13.0))
	if kind == "log":
		var blade := PackedVector2Array([Vector2(82, 4), Vector2(78, 20), Vector2(68, 36), Vector2(84, 42), Vector2(100, 42), Vector2(116, 36), Vector2(106, 20), Vector2(102, 4)])
		draw_colored_polygon(blade, TSShipScene.CHROME)
		draw_colored_polygon(PackedVector2Array([Vector2(68, 36), Vector2(84, 42), Vector2(100, 42), Vector2(116, 36), Vector2(111, 29), Vector2(98, 33), Vector2(86, 33), Vector2(73, 29)]), Color.WHITE)
		_outline(self, blade, 3.0)
		draw_style_box(TSUI.sb(TSUI.CORAL, 4, 3, 0, 0), Rect2(80.0, -10.0, 24.0, 19.0))
	else:
		var pick := PackedVector2Array([Vector2(70, 46), Vector2(88, 26), Vector2(95, 0), Vector2(88, -26), Vector2(70, -46), Vector2(98, -30), Vector2(109, 0), Vector2(98, 30)])
		draw_colored_polygon(pick, TSShipScene.CHROME)
		_outline(self, pick, 3.0)
		draw_style_box(TSUI.sb(TSUI.CORAL, 4, 3, 0, 0), Rect2(88.0, -10.0, 24.0, 20.0))
	draw_set_transform(Vector2.ZERO)


func _draw_bar() -> void:
	var ink := TSUI.INK
	draw_style_box(TSUI.sb(Color(0.93, 0.87, 0.82), 16, 3, 3, 0), BAR.grow_side(SIDE_BOTTOM, 3.0))
	# the sweet spot, exactly as wide as it counts
	var z := zone()
	var color := TSUI.BUTTER if _held else TSUI.GREEN
	var zr := Rect2(BAR.position.x + BAR.size.x * (0.5 - z), BAR.position.y + 3.0, BAR.size.x * z * 2.0, BAR.size.y - 6.0)
	draw_rect(zr, color)
	draw_rect(Rect2(zr.position, Vector2(zr.size.x, 7.0)), color.lightened(0.45))
	for x: float in [zr.position.x, zr.end.x]:
		draw_line(Vector2(x, zr.position.y), Vector2(x, zr.end.y), ink, 2.5, true)
	var mid := BAR.get_center()
	draw_line(mid - Vector2(0.0, 6.0), mid + Vector2(0.0, 6.0), Color(ink, 0.35), 3.0, true)
	# the marker: a pin whose needle is where it counts
	var x := BAR.position.x + BAR.size.x * pos
	draw_line(Vector2(x, BAR.position.y - 4.0), Vector2(x, BAR.end.y + 5.0), ink, 7.0, true)
	draw_line(Vector2(x, BAR.position.y - 4.0), Vector2(x, BAR.end.y + 3.0), TSUI.PINK, 3.0, true)
	draw_circle(Vector2(x, BAR.position.y - 8.0), 12.0, ink, true, -1.0, true)
	draw_circle(Vector2(x, BAR.position.y - 8.0), 9.0, TSUI.PINK, true, -1.0, true)
	draw_circle(Vector2(x - 3.0, BAR.position.y - 11.0), 2.5, Color(1, 1, 1, 0.85), true, -1.0, true)
