# The expedition trail: a short press hops, a long one jumps higher, and every
# pickup of a run can be collected, start to finish.
#   Godot --headless --path . res://tests/trail_game_test.tscn
extends Node

const TICK := 1.0 / 60.0
const HOLDS := [0.05, 0.12, 0.2, 0.36]   # how long the presses tried last
const EVERY := 3        # a press only every 3rd frame, and a margin on every touch: nobody is frame-perfect
const MARGIN := 6.0
const RUNS := 8

var _failures := 0


func _check(what: String, ok: bool) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


func _ready() -> void:
	TSProfile.use_test_profile(20)
	var heights: Array = []
	var arcs: Array = []
	for hold: float in HOLDS:
		var arc := _arc(hold)
		arcs.append(arc)
		heights.append(-float(arc.min()))
	print("      heights %s" % [heights.map(func(h: float) -> int: return int(h))])
	_check("a short press is a short hop, a long one goes twice as high", heights[0] < 100.0 and heights[3] > 170.0)
	_check("the longer the press, the higher", heights[0] < heights[1] and heights[1] < heights[2] and heights[2] < heights[3])
	_check("a real tap and a real long press do the same", absf(_pressed(0.05) - heights[0]) < 12.0 and absf(_pressed(0.5) - heights[3]) < 12.0)
	_check("a press just before landing jumps on landing", _early())
	var picks := 0
	var got := 0
	var alive := true
	var worst := 1.0
	for i in RUNS:
		var r := _best_run(100 + i, arcs)
		picks += r[0]
		got += r[1]
		alive = alive and r[2]
		worst = minf(worst, float(r[1]) / maxf(r[0], 1.0))
	print("      %d of %d pickups can be had over %d runs, %d%% in the worst" % [got, picks, RUNS, roundi(worst * 100.0)])
	_check("a run can always be finished", alive)
	_check("everything on a run can be collected", got == picks and picks > RUNS * 20)
	print("")
	print("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _game() -> TSTrailGame:
	var g := TSTrailGame.new()
	add_child(g)
	g.set_process(false)
	g.setup("coins", [0, 1, 2])
	g.ready_up()
	return g


## The height of a jump, frame by frame, with the press held this long.
func _arc(hold: float) -> Array:
	var g := _game()
	g._held = true
	g._jump()
	var out: Array = []
	var t := 0.0
	while out.is_empty() or g._y < 0.0:
		g._held = t < hold
		g._fall(TICK)
		out.append(g._y)
		t += TICK
	g.queue_free()
	return out


func _touch(g: TSTrailGame, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	g._gui_input(e)


## The same through the real input, on an empty trail: how high it went.
func _pressed(hold: float) -> float:
	var g := _game()
	g._next_at = 1e9
	_touch(g, true)
	var top := 0.0
	var t := 0.0
	for i in 60:
		if t >= hold and g._held:
			_touch(g, false)
		g._process(TICK)
		top = maxf(top, -g._y)
		t += TICK
	g.queue_free()
	return top


func _early() -> bool:
	var g := _game()
	g._next_at = 1e9
	_touch(g, true)
	_touch(g, false)
	for i in 120:
		g._process(TICK)
		if g._vy > 0.0 and g._y > -45.0:
			break
	_touch(g, true)
	for i in 8:
		g._process(TICK)
		if g._vy < -500.0:
			g.queue_free()
			return true
	g.queue_free()
	return false


## The best a player could do on one run: [pickups, most collected, survived].
## The course doesn't depend on the player, so it is laid out first, then every
## way of running it is followed, keeping the best for each frame on the ground.
func _best_run(run_seed: int, arcs: Array) -> Array:
	var g := _game()
	g._rng.seed = run_seed
	var course: Array = []
	var dists: Array = []
	while g._time < TSTrailGame.RUN_SECONDS:
		g._advance(TICK)
		dists.append(g._dist)
		for th: Dictionary in g._things:
			if not th.has("at"):
				th["at"] = float(th["x"]) + g._dist
				if th["what"] != "finish":
					course.append(th)
	g.queue_free()
	var frames := dists.size()
	var near: Array = []   # per frame: what is close enough to touch
	for f in frames:
		near.append([])
	var picks := 0
	for th: Dictionary in course:
		if th["what"] == "pick":
			th["n"] = picks
			picks += 1
		for f in range(dists.bsearch(float(th["at"]) - 300.0), frames):
			var x := float(th["at"]) - float(dists[f])
			if x < 100.0:
				break
			if x < 270.0:
				near[f].append(th)
	# best[f]: {which of the last pickups are taken (bits, by number % 60): how many so far}
	var best: Array = []
	best.resize(frames + 1)
	best[0] = {0: 0}
	var most := -1
	for f in frames:
		if best[f] == null:
			continue
		for mask: int in best[f]:
			var had: int = best[f][mask]
			most = maxi(most, _follow(best, near, f, [0.0], mask, had, frames))
			if f % EVERY == 0:
				for arc: Array in arcs:
					most = maxi(most, _follow(best, near, f, arc, mask, had, frames))
		best[f] = null
	return [picks, maxi(most, 0), most >= 0]


## Runs on from frame `f` along these heights; what it comes to is put in
## `best`, or returned if the run ended (-1: bumped, or not the end yet).
func _follow(best: Array, near: Array, f: int, heights: Array, mask: int, had: int, frames: int) -> int:
	for y: float in heights:
		if f >= frames:
			return had
		var c := Vector2(TSTrailGame.LEAD_X, TSTrailGame.GROUND - TSTrailGame.LEAD_SIZE * 0.42 + y)
		var live := 0
		for th: Dictionary in near[f]:
			var x := float(th["at"]) - _dist_at(f)
			var r := Rect2(x, float(th["y"]) - float(th["h"]), float(th["w"]), float(th["h"]))
			if th["what"] == "pick":
				var bit := 1 << (int(th["n"]) % 60)
				live |= bit
				if mask & bit == 0 and c.distance_to(r.get_center()) < TSTrailGame.PICK_REACH - MARGIN:
					mask |= bit
					had += 1
			else:
				var at := Vector2(clampf(c.x, r.position.x + 6.0, r.end.x - 6.0), clampf(c.y, r.position.y + 6.0, r.end.y))
				if c.distance_to(at) < TSTrailGame.HIT_R + MARGIN * 0.5:
					return -1
		mask &= live
		f += 1
	if f >= frames:
		return had
	if best[f] == null:
		best[f] = {}
	if int(best[f].get(mask, -1)) < had:
		best[f][mask] = had
	return -1


var _d: Array = []

func _dist_at(f: int) -> float:
	while _d.size() <= f:   # the same for every run: the speed goes by the clock alone
		var t := (_d.size() + 1) * TICK
		var s := lerpf(TSTrailGame.SPEED, TSTrailGame.MAX_SPEED, clampf(t / TSTrailGame.RUN_SECONDS, 0.0, 1.0))
		_d.append((float(_d[-1]) if not _d.is_empty() else 0.0) + s * TICK)
	return _d[f]
