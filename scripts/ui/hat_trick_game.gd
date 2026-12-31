class_name TSHatTrickGame
extends Control

## Hat Trick (TSDailyGame in Lucky Clover): the clover critter hides under one
## of the Gold Keeper's green hats, the hats change places, and the player taps
## the one it is under. Ten rounds: three hats, then four, then five, with more
## swaps and quicker hands each time. A wrong pick only costs that round. The
## hats really do carry it: watching closely always finds it.

signal shot(n: int, hit: bool)     # round n (from 1) has been picked
signal your_turn
signal finished(rounds: int)       # how many found

const INK := TSUI.INK
const GREEN := Color(0.30, 0.68, 0.40)
const GOLD := Color(1.0, 0.82, 0.32)
const PEEK := 1.0                  # how long the critter shows before the hats come down
const SETTLE := 0.35               # from the hat coming down to the first swap
const REVEAL := 1.25

enum { IDLE, SHOW, SETTLING, SWAP, PICK, LIFT }

var state := IDLE
var playing := false
var rounds := 0                    # found
var spent := 0                     # rounds picked
var hats := 3
var spot: Array[int] = [0, 1, 2]   # hat -> the place it stands in
var under := 0                    # the hat the critter is under
var swaps_left := 0
var picked := -1
var _a := 0                        # the two hats changing places
var _b := 1
var _clock := 0.0                  # how far into the state
var _t := 0.0
var _bits: Array = []              # {p, v, life, c}
var _rng := RandomNumberGenerator.new()
var _guest := 0
var _host := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_rng.randomize()


func setup(guest: int, host: int) -> void:
	_guest = guest
	_host = host


func begin(seed_value := -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	rounds = 0
	spent = 0
	playing = true
	_next_round()


static func hats_in(round_n: int) -> int:
	return 3 if round_n < 4 else (4 if round_n < 8 else 5)


static func swaps_in(round_n: int) -> int:
	return 3 + round_n * 2 / 3


## Seconds a swap takes: quicker every round.
static func swap_time(round_n: int) -> float:
	return lerpf(0.52, 0.27, round_n / 9.0)


func _next_round() -> void:
	hats = hats_in(spent)
	spot.clear()
	for i in hats:
		spot.append(i)
	under = _rng.randi() % hats
	swaps_left = swaps_in(spent)
	picked = -1
	_enter(SHOW)


func _enter(s: int) -> void:
	state = s
	_clock = 0.0


func _process(delta: float) -> void:
	_t += delta
	step(delta)
	for b: Dictionary in _bits:
		b["v"] = (b["v"] as Vector2) * (1.0 - delta * 1.5) + Vector2(0, 420.0) * delta
		b["p"] = (b["p"] as Vector2) + (b["v"] as Vector2) * delta
		b["life"] = float(b["life"]) - delta
	_bits = _bits.filter(func(b: Dictionary) -> bool: return float(b["life"]) > 0.0)
	queue_redraw()


func step(delta: float) -> void:
	if not playing:
		return
	_clock += delta
	match state:
		SHOW:
			if _clock >= PEEK:
				TSSfx.play("drop")
				_enter(SETTLING)
		SETTLING:
			if _clock >= SETTLE:
				_swap()
		SWAP:
			if _clock >= _swap_takes():
				var place := spot[_a]
				spot[_a] = spot[_b]
				spot[_b] = place
				swaps_left -= 1
				if swaps_left > 0:
					_swap()
				else:
					_enter(PICK)
					your_turn.emit()
		LIFT:
			if _clock >= REVEAL:
				if spent >= TSDailyGame.TRIES:
					playing = false
					state = IDLE
					finished.emit(rounds)
				else:
					_next_round()


## How long the swap going on takes: longer the further apart the two stand,
## so a hat crossing the whole table can still be followed.
func _swap_takes() -> float:
	return swap_time(spent) * (1.0 + 0.3 * (absi(spot[_a] - spot[_b]) - 1))


## Two hats start to change places: half the time, the critter's is one of them.
func _swap() -> void:
	_a = under if _rng.randf() < 0.5 else _rng.randi() % hats
	_b = (_a + 1 + _rng.randi() % (hats - 1)) % hats
	TSSfx.play("whoosh", 1.2 + 0.06 * spent)
	_enter(SWAP)


## The player's pick: the hat at place `p`.
func pick(p: int) -> void:
	if state != PICK or p < 0 or p >= hats:
		return
	picked = spot.find(p)
	spent += 1
	var hit := picked == under
	TSHaptics.light()
	if hit:
		rounds += 1
		_spray(place_at(p) + Vector2(0, -60), 22)
		TSSfx.play("ding", 1.0 + 0.05 * rounds)
		TSSfx.play("coin")
	else:
		TSSfx.play("miss")
	_enter(LIFT)
	shot.emit(spent, hit)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			pick(_place_near((event as InputEventMouseButton).position))
		accept_event()


# -- where things are ---------------------------------------------------------------

func _gap() -> float:
	return minf(size.x / (hats + 0.35), 200.0)


func hat_width() -> float:
	return minf(_gap() * 0.86, 150.0)


## Where place `p` is: the foot of a hat on the table.
func place_at(p: int) -> Vector2:
	return Vector2(size.x * 0.5 + (p - (hats - 1) * 0.5) * _gap(), size.y * 0.72)


func _place_near(at: Vector2) -> int:
	if absf(at.y - size.y * 0.66) > 190.0:
		return -1
	for p in hats:
		if absf(at.x - place_at(p).x) < _gap() * 0.5:
			return p
	return -1


func hat_at(h: int) -> Vector2:
	var at := place_at(spot[h])
	if state != SWAP or (h != _a and h != _b):
		return at
	var u := smoothstep(0.0, 1.0, clampf(_clock / _swap_takes(), 0.0, 1.0))
	var to := place_at(spot[_b if h == _a else _a])
	# One goes round the front, the other round the back.
	return at.lerp(to, u) + Vector2(0, sin(u * PI) * (46.0 if h == _a else -40.0))


## How far hat `h` is lifted, 0 to 1.
func _lift(h: int) -> float:
	match state:
		SHOW:
			return smoothstep(0.0, 0.18, _clock) if h == under else 0.0
		SETTLING:
			return 1.0 - smoothstep(0.0, 0.2, _clock) if h == under else 0.0
		LIFT:
			if h == picked:
				return smoothstep(0.0, 0.18, _clock)
			return smoothstep(0.35, 0.55, _clock) if h == under else 0.0
	return 0.0


func _spray(at: Vector2, n: int) -> void:
	for k in n:
		_bits.append({"p": at, "v": Vector2(_rng.randf_range(-240, 240), _rng.randf_range(-440, -140)), "life": _rng.randf_range(0.6, 1.2), "c": [GOLD, GREEN, Color(0.62, 0.88, 0.5)][k % 3]})


# -- drawing --------------------------------------------------------------------------

## A tall green hat with a gold buckle, standing on `foot`.
static func draw_hat(ci: CanvasItem, foot: Vector2, w: float, turn := 0.0) -> void:
	var k := w / 150.0
	ci.draw_set_transform(foot, turn, Vector2(k, k))
	var crown := PackedVector2Array([Vector2(-46, -12), Vector2(-54, -128), Vector2(54, -128), Vector2(46, -12)])
	ci.draw_colored_polygon(crown, GREEN)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-46, -12), Vector2(-54, -128), Vector2(-30, -128), Vector2(-26, -12)]), GREEN.lightened(0.18))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-46, -14), Vector2(-49, -46), Vector2(49, -46), Vector2(46, -14)]), Color(0.24, 0.20, 0.26))
	crown.append(crown[0])
	ci.draw_polyline(crown, INK, 5.0, true)
	ci.draw_rect(Rect2(-19, -52, 38, 42), INK)
	ci.draw_rect(Rect2(-15, -48, 30, 34), GOLD)
	ci.draw_rect(Rect2(-7, -40, 14, 18), Color(0.24, 0.20, 0.26))
	ci.draw_line(Vector2(-66, -8), Vector2(66, -8), INK, 24.0, true)
	ci.draw_circle(Vector2(-66, -8), 12.0, INK, true, -1.0, true)
	ci.draw_circle(Vector2(66, -8), 12.0, INK, true, -1.0, true)
	ci.draw_line(Vector2(-66, -8), Vector2(66, -8), GREEN, 15.0, true)
	ci.draw_circle(Vector2(-66, -8), 7.5, GREEN, true, -1.0, true)
	ci.draw_circle(Vector2(66, -8), 7.5, GREEN, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)


## A rainbow's arch.
static func draw_rainbow(ci: CanvasItem, c: Vector2, r: float, wide: float, alpha: float) -> void:
	var bands := [Color(1.0, 0.52, 0.52), Color(1.0, 0.74, 0.42), Color(1.0, 0.92, 0.52), Color(0.56, 0.86, 0.56), Color(0.52, 0.74, 1.0), Color(0.78, 0.62, 1.0)]
	for k in bands.size():
		ci.draw_arc(c, r - k * wide, PI, TAU, 48, Color(bands[k], alpha), wide + 1.0, true)


func _critter(c: int, mid: Vector2, px: float, turn := 0.0) -> void:
	draw_set_transform(mid, turn)
	draw_texture_rect(TSProfile.critter_art(c), Rect2(Vector2(-px, -px) * 0.5, Vector2(px, px)), false)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color(0.55, 0.80, 0.95)
	var low := Color(0.93, 0.98, 0.84)
	var table := h * 0.62
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, table), Vector2(0, table)]), PackedColorArray([top, top, low, low]))
	draw_rainbow(self, Vector2(w * 0.5, h * 0.52), minf(w * 0.52, h * 0.44), 17.0, 0.75)
	for k in 4:
		TSCupidsArrowGame.draw_cloud(self, Vector2(fposmod(k * 233.0 + _t * (5.0 + k), w + 240.0) - 120.0, h * (0.08 + 0.09 * (k % 3))), 46.0 + 8.0 * (k % 2), Color(1, 1, 1, 0.7), false)
	for band: Array in [[0.44, 24.0, 1.1, 0.4, Color(0.60, 0.84, 0.52)], [0.52, 16.0, 1.7, 2.0, Color(0.46, 0.74, 0.44)]]:
		var pts := PackedVector2Array()
		for k in 33:
			var x := w * k / 32.0
			pts.append(Vector2(x, h * float(band[0]) + sin(x / w * TAU * float(band[2]) + float(band[3])) * float(band[1])))
		draw_polyline(pts, INK, 7.0, true)
		pts.append(Vector2(w, table + 4.0))
		pts.append(Vector2(0, table + 4.0))
		draw_colored_polygon(pts, band[4])
	# The host behind the table, leaning along with the swap.
	var lean := 0.0
	if state == SWAP:
		lean = ((hat_at(_a).x + hat_at(_b).x) * 0.5 - w * 0.5) / w
	var glad := absf(sin(_t * 9.0)) * 14.0 if state == LIFT and picked != under else 0.0
	_critter(_host, Vector2(w * 0.5 + lean * 90.0, table - 74.0 - glad + sin(_t * 2.0) * 3.0), 190.0, lean * 0.4)
	# The table: a green cloth with a gold edge.
	draw_rect(Rect2(0, table, w, h - table), Color(0.27, 0.56, 0.38))
	draw_line(Vector2(0, table), Vector2(w, table), INK, 5.0, true)
	draw_rect(Rect2(0, h * 0.84, w, h * 0.16), Color(0.60, 0.40, 0.28))
	draw_line(Vector2(0, h * 0.84), Vector2(w, h * 0.84), INK, 22.0, true)
	draw_line(Vector2(0, h * 0.84), Vector2(w, h * 0.84), GOLD, 12.0, true)
	for k in 7:
		TSFourLeafGame.draw_clover(self, Vector2(w * (0.07 + 0.143 * k), h * 0.92), 20.0, 4 if k == 3 else 3, Color(0.75, 0.54, 0.36), 0.2 * (k % 3 - 1))
	# The hats, the ones behind first.
	var order := range(hats)
	order.sort_custom(func(a: int, b: int) -> bool: return hat_at(a).y < hat_at(b).y)
	var px := hat_width()
	for i: int in order:
		var foot := hat_at(i)
		var up := _lift(i)
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, px * 0.5, Color(0.1, 0.16, 0.12, 0.35), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		if i == under and up > 0.02:
			var hop := absf(sin(_clock * 9.0)) * 12.0 if state == LIFT and picked == under else 0.0
			_critter(_guest, foot + Vector2(0, -px * 0.36 - hop), px * 0.8)
		var nudge := 0.0
		if state == PICK:   # waiting to be picked: a little bob, one after another
			nudge = maxf(sin(_t * 4.0 - i * 0.7), 0.0) * 5.0
		draw_hat(self, foot + Vector2(0, -up * px * 0.95 - nudge), px, up * (0.14 if i % 2 == 0 else -0.14))
	for b: Dictionary in _bits:
		TSFourLeafGame.draw_clover(self, b["p"], 10.0 * minf(float(b["life"]) * 2.0, 1.0) + 1.0, 4, b["c"], float(b["life"]) * 4.0, false)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = INK
	frame.set_border_width_all(4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
