class_name TSSitesKit
extends RefCounted

## Shared drawings for the 2027 camps (sites_lucky_clover.gd and the rest).
## Each camp passes a SPEC of colours and a style name. The style picks the
## silhouette (mushroom, burrow, stilts, cabana, big top, stone, schoolhouse,
## crooked timber, haunted lean). A later art pass restyles a camp by editing
## that file's SPEC, not these shapes.


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int, spec: Dictionary) -> void:
	var style := str(spec["style"])
	TSSites.shadow(s, ci, 88.0)
	if lv <= 0:
		_ruin(s, ci, spec)
		return
	_feet(s, ci, spec, part)
	match part:
		TSProfile.CAMP_FIRE:
			_hearth(s, ci, lv, spec, style)
		TSProfile.CAMP_TENT:
			_cottage(s, ci, lv, spec, style)
		TSProfile.CAMP_BENCH:
			_bench(s, ci, lv, spec, style)
		TSProfile.CAMP_GARDEN:
			_garden(s, ci, lv, spec, style)
		TSProfile.CAMP_WELL:
			_well(s, ci, lv, spec, style)
		TSProfile.CAMP_LOOKOUT:
			_tower(s, ci, lv, spec, style)
		TSProfile.CAMP_HAMMOCK:
			_hammock(s, ci, lv, spec, style)
		TSProfile.CAMP_PICNIC:
			_table(s, ci, lv, spec, style)
		TSProfile.CAMP_CLOTHESLINE:
			_line(s, ci, lv, spec, style)
		TSProfile.CAMP_MAILBOX:
			_mailbox(s, ci, lv, spec, style)
		TSProfile.CAMP_WINDMILL:
			_mill(s, ci, lv, spec, style)
		TSProfile.CAMP_DOCK:
			_dock(s, ci, lv, spec, style)
		TSProfile.CAMP_PLAYGROUND:
			_play(s, ci, lv, spec, style)
		TSProfile.CAMP_TREEHOUSE:
			_tree(s, ci, lv, spec, style)
		TSProfile.CAMP_STALL:
			_stall(s, ci, lv, spec, style)
		TSProfile.CAMP_GREENHOUSE:
			_glass(s, ci, lv, spec, style)
		TSProfile.CAMP_SPRING:
			_pool(s, ci, lv, spec, style)
		TSProfile.CAMP_OBSERVATORY:
			_dome(s, ci, lv, spec, style)
		TSProfile.CAMP_OVEN:
			_oven(s, ci, lv, spec, style)
		TSProfile.CAMP_STATUE:
			_statue(s, ci, lv, spec, style)


static func icon(ic: TSIcon, part: int, broken: bool, spec: Dictionary) -> void:
	var wall: Color = spec["wall"]
	var roof: Color = spec["roof"]
	var accent: Color = spec["accent"]
	if broken:
		wall = wall.darkened(0.35)
		roof = roof.darkened(0.35)
		accent = accent.darkened(0.35)
	ic._ellipse(Vector2(0.5, 0.78), 0.32, 0.08, Color(TSSites.SHADOW, 0.8))
	match part:
		TSProfile.CAMP_FIRE:
			ic._ellipse(Vector2(0.5, 0.7), 0.28, 0.1, wall)
			if not broken:
				ic._poly([Vector2(0.38, 0.66), Vector2(0.5, 0.28), Vector2(0.62, 0.66)], accent)
		TSProfile.CAMP_TENT, TSProfile.CAMP_TREEHOUSE:
			ic._poly([Vector2(0.18, 0.74), Vector2(0.82, 0.74), Vector2(0.5, 0.22)], roof)
			ic._rrect(Rect2(0.42, 0.52, 0.16, 0.22), 0.04, wall)
		TSProfile.CAMP_WELL, TSProfile.CAMP_SPRING:
			ic._ellipse(Vector2(0.5, 0.58), 0.28, 0.16, accent)
			ic._ellipse(Vector2(0.5, 0.58), 0.16, 0.08, wall)
		TSProfile.CAMP_LOOKOUT, TSProfile.CAMP_WINDMILL, TSProfile.CAMP_OBSERVATORY:
			ic._rrect(Rect2(0.38, 0.28, 0.24, 0.48), 0.04, wall)
			ic._poly([Vector2(0.32, 0.32), Vector2(0.68, 0.32), Vector2(0.5, 0.12)], roof)
		TSProfile.CAMP_STATUE:
			ic._ellipse(Vector2(0.5, 0.42), 0.18, 0.18, accent)
			ic._rrect(Rect2(0.32, 0.62, 0.36, 0.1), 0.02, wall)
		_:
			ic._rrect(Rect2(0.22, 0.4, 0.56, 0.32), 0.06, wall)
			ic._poly([Vector2(0.18, 0.44), Vector2(0.82, 0.44), Vector2(0.5, 0.18)], roof)
	if not broken:
		ic._circle(Vector2(0.72, 0.3), 0.05, accent)


# -- shared bits ----------------------------------------------------------------

static func _col(spec: Dictionary, key: String) -> Color:
	return spec[key]


static func _ruin(s: TSShipScene, ci: CanvasItem, spec: Dictionary) -> void:
	TSSites.heap(s, ci, [Vector2(-36, -8), Vector2(18, -18), Vector2(-4, -30), Vector2(42, -6)], _col(spec, "dark"), 30.0, 16.0)


static func _feet(s: TSShipScene, ci: CanvasItem, spec: Dictionary, part: int) -> void:
	var accent := _col(spec, "accent")
	var rng := RandomNumberGenerator.new()
	rng.seed = part * 7919 + 3
	for j in 4:
		var at := Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-2.0, 10.0))
		_motif(s, ci, at, 10.0, accent, str(spec["style"]), false)


static func _motif(s: TSShipScene, ci: CanvasItem, at: Vector2, r: float, col: Color, style: String, ink: bool) -> void:
	match style:
		"clover":
			for k in 3:
				ci.draw_circle(at + Vector2(cos(TAU * k / 3.0), sin(TAU * k / 3.0)) * r * 0.45, r * 0.38, col, true, -1.0, true)
			ci.draw_circle(at, r * 0.22, col.lightened(0.2), true, -1.0, true)
		"meadow":
			s._ellipse(ci, at, r * 0.7, r, col)
			ci.draw_circle(at + Vector2(0, -r * 0.15), r * 0.25, Color(1, 1, 1), true, -1.0, true)
		"canopy":
			s._blob(ci, [at + Vector2(0, -r), at + Vector2(r * 0.7, r * 0.4), at + Vector2(-r * 0.7, r * 0.4)], col, ink)
		"beach":
			s._blob(ci, [at + Vector2(-r, 0), at + Vector2(r, 0), at + Vector2(0, -r * 0.8)], col, ink)
		"fair":
			ci.draw_circle(at, r * 0.7, col, true, -1.0, true)
			ci.draw_line(at + Vector2(-r, 0), at + Vector2(r, 0), Color(1, 1, 1), 2.0, true)
		"dino":
			s._ellipse(ci, at, r, r * 0.35, col)
		"school":
			s._box(ci, Rect2(at + Vector2(-r * 0.3, -r), Vector2(r * 0.6, r * 1.4)), col)
		"pirate":
			s._blob(ci, [at + Vector2(-r, r * 0.2), at + Vector2(r, r * 0.2), at + Vector2(r * 0.6, -r * 0.6), at + Vector2(-r * 0.6, -r * 0.6)], col, ink)
		"spooky":
			s._ellipse(ci, at, r * 0.8, r * 0.55, col)
			ci.draw_line(at + Vector2(0, -r * 0.2), at + Vector2(0, -r), _col_ink(), 2.0, true)
		_:
			ci.draw_circle(at, r * 0.5, col, true, -1.0, true)


static func _col_ink() -> Color:
	return TSSites.INK


static func _lean(style: String) -> float:
	if style == "pirate" or style == "spooky":
		return 10.0
	return 0.0


static func _roof_of(s: TSShipScene, ci: CanvasItem, left: float, right: float, y: float, h: float, col: Color, style: String) -> void:
	var mid := (left + right) * 0.5
	if style == "clover" or style == "meadow":
		TSSites.dome(s, ci, Vector2(mid, y), (right - left) * 0.55, col)
	elif style == "fair":
		for j in 5:
			var x0 := left + (right - left) * float(j) / 5.0
			var x1 := left + (right - left) * float(j + 1) / 5.0
			s._blob(ci, [Vector2(x0, y), Vector2(x1, y), Vector2((x0 + x1) * 0.5, y - h)], Color(1, 1, 1) if j % 2 == 0 else col)
	elif style == "canopy":
		s._blob(ci, [Vector2(left - 16, y), Vector2(right + 16, y), Vector2(mid, y - h * 0.45)], col)
	else:
		var lean := _lean(style)
		s._blob(ci, [Vector2(left, y), Vector2(right, y), Vector2(mid + lean, y - h)], col)


static func _walls(s: TSShipScene, ci: CanvasItem, w: float, h: float, col: Color, style: String) -> void:
	var lean := _lean(style)
	if style == "canopy":
		for x in [-w * 0.7, w * 0.7]:
			s._post(ci, Vector2(x, 0), Vector2(x, -h), 7.0, TSSites.WOOD)
		s._box(ci, Rect2(Vector2(-w, -h - 36), Vector2(w * 2, 40)), col)
	elif style == "school":
		s._box(ci, Rect2(Vector2(-w, -h), Vector2(w * 2, h)), col)
		ci.draw_line(Vector2(-w, -h * 0.45), Vector2(w, -h * 0.45), Color(TSSites.INK, 0.35), 2.0, true)
	elif style == "dino":
		for j in 4:
			s._box(ci, Rect2(Vector2(-w + j * (w * 0.5), -h + (j % 2) * 6.0), Vector2(w * 0.55, h * 0.4)), col.darkened(0.05 * j))
	else:
		s._blob(ci, [Vector2(-w, 0), Vector2(w, 0), Vector2(w + lean * 0.2, -h), Vector2(-w + lean, -h)], col)


static func _flag(s: TSShipScene, ci: CanvasItem, top: Vector2, col: Color) -> void:
	if col.a > 0.0:
		TSSites.flag(s, ci, top, col, 36.0)


# -- the twenty spots ------------------------------------------------------------

static func _hearth(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	var wall := _col(spec, "wall")
	var accent := _col(spec, "accent")
	if lv >= 2:
		for j in 8:
			var a := TAU * float(j) / 8.0
			s._ellipse(ci, Vector2(cos(a) * 46.0, sin(a) * 12.0 + 4.0), 12.0, 7.0, TSSites.STONE)
	s._blob(ci, [Vector2(-34, -6), Vector2(30, -6), Vector2(30, -22), Vector2(-34, -22)], TSSites.WOOD.darkened(0.1))
	var flick := 1.0 + 0.1 * sin(s._t * 10.0)
	var big := 1.35 if lv >= 4 else 1.0
	s._blob(ci, [Vector2(-16 * big, -22), Vector2(0, -22 - 48.0 * big * flick), Vector2(16 * big, -22)], accent)
	s._blob(ci, [Vector2(-8 * big, -22), Vector2(0, -22 - 26.0 * big * flick), Vector2(8 * big, -22)], _col(spec, "trim"), false)
	if lv >= 3:
		_motif(s, ci, Vector2(0, -78), 14.0, _col(spec, "trim"), style, true)
	if lv >= 4:
		TSSites.puffs(s, ci, Vector2(0, -70), wall, 70.0, 3)


static func _cottage(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	var w := 70.0 + float(lv) * 6.0
	var h := 70.0 + float(lv) * 8.0
	_walls(s, ci, w * 0.7, h * 0.55, _col(spec, "wall"), style)
	if lv >= 2:
		_roof_of(s, ci, -w, w, -h * 0.45, h * 0.55, _col(spec, "roof"), style)
	if lv >= 3:
		s._box(ci, Rect2(Vector2(-14, -h * 0.4), Vector2(28, h * 0.4)), _col(spec, "dark"))
		_motif(s, ci, Vector2(36, -h * 0.25), 12.0, _col(spec, "accent"), style, false)
	if lv >= 4:
		_flag(s, ci, Vector2(0, -h), _col(spec, "accent"))
		TSSites.twinkle(s, ci, Vector2(0, -h * 0.2), 40.0, _col(spec, "trim"), 3)


static func _bench(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-50.0, 50.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -48), 7.0, TSSites.WOOD)
	s._box(ci, Rect2(Vector2(-70, -58), Vector2(140, 14)), _col(spec, "wall"))
	if lv >= 2:
		s._box(ci, Rect2(Vector2(-60, -110), Vector2(120, 40)), _col(spec, "dark").lightened(0.15))
		_motif(s, ci, Vector2(-24, -90), 12.0, _col(spec, "accent"), style, false)
		_motif(s, ci, Vector2(22, -88), 10.0, _col(spec, "trim"), style, false)
	if lv >= 3:
		s._box(ci, Rect2(Vector2(28, -58), Vector2(36, 16)), _col(spec, "accent"))
	if lv >= 4:
		_roof_of(s, ci, -80, 80, -112, 28.0, _col(spec, "roof"), style)


static func _garden(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._ellipse(ci, Vector2(0, -4), 110.0, 26.0, _col(spec, "dark").lightened(0.25))
	var n := 2 + lv
	for j in n:
		var at := Vector2(-70.0 + float(j) * (140.0 / float(maxi(n - 1, 1))), -8.0)
		ci.draw_line(at, at + Vector2(0, -18.0 - float(lv) * 8.0), _col(spec, "accent"), 3.0, true)
		_motif(s, ci, at + Vector2(0, -28.0 - float(lv) * 8.0), 12.0 + float(lv) * 2.0, _col(spec, "accent") if j % 2 == 0 else _col(spec, "trim"), style, false)
	if lv >= 4:
		TSSites.twinkle(s, ci, Vector2(0, -70), 50.0, _col(spec, "trim"), 3)


static func _well(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._ellipse(ci, Vector2(0, -6), 70.0, 22.0, TSSites.STONE)
	s._ellipse(ci, Vector2(0, -10), 46.0, 14.0, _col(spec, "accent").darkened(0.25))
	if lv >= 2:
		for x in [-36.0, 36.0]:
			s._post(ci, Vector2(x, -8), Vector2(x, -78), 6.0, TSSites.WOOD)
		_roof_of(s, ci, -48, 48, -78, 28.0, _col(spec, "roof"), style)
	if lv >= 3:
		ci.draw_line(Vector2(0, -40), Vector2(0, -8), TSSites.INK, 2.0, true)
		_motif(s, ci, Vector2(0, -16), 8.0, _col(spec, "trim"), style, false)
	if lv >= 4:
		for side in [-1.0, 1.0]:
			_motif(s, ci, Vector2(side * 58.0, -6), 10.0, _col(spec, "accent"), style, false)


static func _tower(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	var h := 50.0 + float(lv) * 28.0
	s._box(ci, Rect2(Vector2(-28, -h), Vector2(56, h)), _col(spec, "wall"))
	if lv >= 2:
		s._box(ci, Rect2(Vector2(-40, -h - 8), Vector2(80, 14)), _col(spec, "dark"))
	if lv >= 3:
		_roof_of(s, ci, -36, 36, -h - 8, 36.0, _col(spec, "roof"), style)
	if lv >= 4:
		_flag(s, ci, Vector2(_lean(style), -h - 48), _col(spec, "accent"))
		TSSites.lantern(s, ci, Vector2(0, -h * 0.45), _col(spec, "trim"))


static func _hammock(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-70.0, 70.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -90), 7.0, TSSites.WOOD)
	var sag := 18.0 + sin(s._t * 1.6) * 4.0
	s._blob(ci, [Vector2(-62, -70), Vector2(62, -70), Vector2(40, -70 + sag), Vector2(-40, -70 + sag)], _col(spec, "accent"))
	if lv >= 2:
		s._ellipse(ci, Vector2(0, -78), 22.0, 12.0, _col(spec, "wall"))
	if lv >= 3:
		_roof_of(s, ci, -40, 40, -70, 22.0, _col(spec, "roof"), style)
	if lv >= 4:
		TSSites.bulbs(s, ci, Vector2(-70, -88), Vector2(70, -88), 8.0, 5)


static func _table(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-48.0, 48.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -36), 7.0, TSSites.WOOD)
	s._box(ci, Rect2(Vector2(-70, -48), Vector2(140, 12)), _col(spec, "wall"))
	if lv >= 2:
		s._ellipse(ci, Vector2(-20, -36), 36.0, 10.0, TSSites.WOOD.lightened(0.1))
	if lv >= 3:
		s._box(ci, Rect2(Vector2(-66, -50), Vector2(132, 8)), _col(spec, "roof"))
	if lv >= 4:
		for j in 3:
			_motif(s, ci, Vector2(-30.0 + j * 30.0, -62), 10.0, _col(spec, "accent"), style, false)


static func _line(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-80.0, 80.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -100), 6.0, TSSites.WOOD)
	ci.draw_line(Vector2(-80, -78), Vector2(80, -70), TSSites.INK, 2.5, true)
	var n := mini(lv + 1, 4)
	for j in n:
		var x := -50.0 + j * 34.0
		var col: Color = _col(spec, "accent") if j % 2 == 0 else _col(spec, "trim")
		if lv >= 4 and style == "fair":
			s._blob(ci, [Vector2(x, -78), Vector2(x + 22, -78), Vector2(x + 11, -58)], col)
		else:
			s._box(ci, Rect2(Vector2(x, -76), Vector2(18, 26)), col)
	if lv >= 4:
		_motif(s, ci, Vector2(0, -96), 10.0, _col(spec, "trim"), style, false)


static func _mailbox(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._post(ci, Vector2(0, 0), Vector2(0, -70), 7.0, TSSites.WOOD)
	s._box(ci, Rect2(Vector2(-22, -96), Vector2(44, 30)), _col(spec, "wall"))
	if lv >= 2:
		s._box(ci, Rect2(Vector2(-26, -100), Vector2(52, 8)), _col(spec, "roof"))
	if lv >= 3:
		s._post(ci, Vector2(18, -96), Vector2(18, -112), 3.0, TSSites.INK)
		_flag(s, ci, Vector2(18, -112), _col(spec, "accent"))
	if lv >= 4:
		for j in 2:
			s._box(ci, Rect2(Vector2(-16 + j * 14, -70), Vector2(12, 10)), _col(spec, "trim"))


static func _mill(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._box(ci, Rect2(Vector2(-28, -80), Vector2(56, 80)), _col(spec, "wall"))
	if lv >= 2:
		var spin := s._t * (1.2 if lv >= 2 else 0.0)
		for k in 4:
			var a := spin + TAU * float(k) / 4.0
			var tip := Vector2(cos(a), sin(a)) * 70.0 + Vector2(0, -90)
			s._blob(ci, [Vector2(0, -90), tip, tip + Vector2(-sin(a), cos(a)) * 16.0], _col(spec, "roof"))
	if lv >= 3:
		s._box(ci, Rect2(Vector2(-12, -36), Vector2(24, 36)), _col(spec, "dark"))
	if lv >= 4:
		_motif(s, ci, Vector2(0, -130), 12.0, _col(spec, "trim"), style, true)


static func _dock(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._ellipse(ci, Vector2(20, 6), 90.0, 18.0, Color(0.45, 0.7, 0.85, 0.85))
	for x in [-40.0, 0.0, 40.0]:
		s._post(ci, Vector2(x, 8), Vector2(x, -8), 6.0, TSSites.WOOD)
	s._box(ci, Rect2(Vector2(-70, -16), Vector2(120, 12)), TSSites.WOOD)
	if lv >= 2:
		s._blob(ci, [Vector2(30, -16), Vector2(78, -10), Vector2(70, -28), Vector2(24, -30)], _col(spec, "wall"))
	if lv >= 3:
		s._post(ci, Vector2(-50, -16), Vector2(-50, -70), 5.0, TSSites.WOOD)
		TSSites.lantern(s, ci, Vector2(-50, -78), _col(spec, "trim"))
	if lv >= 4:
		_motif(s, ci, Vector2(60, -4), 12.0, _col(spec, "accent"), style, false)


static func _play(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-60.0, 60.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -80), 6.0, TSSites.WOOD)
	ci.draw_line(Vector2(-60, -70), Vector2(60, -70), TSSites.INK, 3.0, true)
	var swing := sin(s._t * 2.2) * 18.0
	if lv >= 1:
		ci.draw_line(Vector2(-20, -70), Vector2(-20 + swing * 0.2, -30), TSSites.INK, 2.0, true)
		s._box(ci, Rect2(Vector2(-32 + swing * 0.2, -30), Vector2(24, 8)), _col(spec, "wall"))
	if lv >= 2:
		ci.draw_line(Vector2(24, -70), Vector2(24 - swing * 0.2, -30), TSSites.INK, 2.0, true)
		s._box(ci, Rect2(Vector2(12 - swing * 0.2, -30), Vector2(24, 8)), _col(spec, "accent"))
	if lv >= 3:
		s._blob(ci, [Vector2(-70, -8), Vector2(-20, -8), Vector2(-24, -50)], _col(spec, "roof"))
	if lv >= 4:
		s._box(ci, Rect2(Vector2(36, -16), Vector2(40, 8)), _col(spec, "trim"))


static func _tree(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._post(ci, Vector2(0, 0), Vector2(0, -40), 12.0, TSSites.WOOD)
	var h := 70.0 + float(lv) * 16.0
	if style == "canopy":
		s._blob(ci, [Vector2(-70, -40), Vector2(70, -40), Vector2(50, -h), Vector2(-50, -h)], _col(spec, "accent"))
	else:
		for tier in mini(lv + 1, 3):
			var y := -40.0 - float(tier) * 28.0
			var w := 60.0 - float(tier) * 12.0
			s._blob(ci, [Vector2(-w, y), Vector2(w, y), Vector2(0, y - 36)], _col(spec, "accent").darkened(0.06 * tier))
	if lv >= 3:
		_walls(s, ci, 28.0, 36.0, _col(spec, "wall"), "school")
		s._box(ci, Rect2(Vector2(-28, -70), Vector2(56, 30)), _col(spec, "wall"))
	if lv >= 4:
		ci.draw_line(Vector2(-40, -20), Vector2(-70, 0), TSSites.INK, 3.0, true)
		s._ellipse(ci, Vector2(-78, 4), 16.0, 16.0, _col(spec, "dark"))


static func _stall(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	for x in [-50.0, 50.0]:
		s._post(ci, Vector2(x, 0), Vector2(x, -80), 7.0, TSSites.WOOD)
	s._box(ci, Rect2(Vector2(-60, -40), Vector2(120, 16)), _col(spec, "wall"))
	if lv >= 2:
		_roof_of(s, ci, -70, 70, -80, 36.0, _col(spec, "roof"), style)
	if lv >= 3:
		for j in 3:
			_motif(s, ci, Vector2(-28.0 + j * 28.0, -52), 10.0, _col(spec, "accent"), style, false)
	if lv >= 4:
		TSSites.sign(s, ci, Vector2(0, -130), _sign(style), 92.0, _col(spec, "trim"), TSSites.INK)


static func _sign(style: String) -> String:
	match style:
		"clover":
			return "GOLD"
		"meadow":
			return "EGGS"
		"canopy":
			return "FRUIT"
		"beach":
			return "SMOOTH"
		"fair":
			return "PRIZES"
		"dino":
			return "DIG"
		"school":
			return "LUNCH"
		"pirate":
			return "BOOTY"
		"spooky":
			return "CANDY"
	return "OPEN"


static func _glass(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	var house := [Vector2(-80, 0), Vector2(80, 0), Vector2(80, -70), Vector2(0, -120), Vector2(-80, -70)]
	if lv >= 2:
		ci.draw_colored_polygon(PackedVector2Array(house), Color(_col(spec, "accent"), 0.45))
	var frame := PackedVector2Array(house)
	frame.append(house[0])
	ci.draw_polyline(frame, TSSites.INK, 4.0, true)
	if lv >= 3:
		for j in 3:
			_motif(s, ci, Vector2(-36.0 + j * 36.0, -28), 12.0, _col(spec, "trim"), style, false)
	if lv >= 4:
		TSSites.twinkle(s, ci, Vector2(40, -90), 16.0, Color.WHITE, 2)


static func _pool(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._ellipse(ci, Vector2.ZERO, 90.0, 28.0, _col(spec, "accent").lightened(0.15))
	if lv >= 2:
		TSSites.puffs(s, ci, Vector2(-10, -10), Color(1, 1, 1, 0.7), 50.0, 3)
	if lv >= 3:
		s._ellipse(ci, Vector2(24, -4), 16.0, 10.0, _col(spec, "trim"))
	if lv >= 4:
		for j in 7:
			var x := -80.0 + j * 26.0
			s._post(ci, Vector2(x, 8), Vector2(x, -30 - (j % 2) * 10.0), 4.0, _col(spec, "dark"))


static func _dome(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	s._box(ci, Rect2(Vector2(-50, -40), Vector2(100, 40)), _col(spec, "wall"))
	if lv >= 2:
		if style == "fair":
			ci.draw_arc(Vector2(0, -40), 54.0, PI, TAU, 16, _col(spec, "roof"), 8.0, true)
			for k in 6:
				var a := PI + PI * float(k) / 5.0 + s._t * 0.4
				ci.draw_circle(Vector2(cos(a), sin(a)) * 54.0 + Vector2(0, -40), 8.0, _col(spec, "trim"), true, -1.0, true)
		else:
			TSSites.dome(s, ci, Vector2(0, -40), 48.0, _col(spec, "roof"))
	if lv >= 3:
		s._post(ci, Vector2(20, -40), Vector2(46, -78), 4.0, TSSites.INK)
	if lv >= 4:
		_flag(s, ci, Vector2(0, -100), _col(spec, "accent"))


static func _oven(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	TSSites.dome(s, ci, Vector2(0, -8), 48.0, _col(spec, "dark"))
	s._ellipse(ci, Vector2(0, -8), 28.0, 16.0, Color(0.15, 0.1, 0.08))
	if lv >= 2:
		s._box(ci, Rect2(Vector2(-10, -90), Vector2(20, 40)), _col(spec, "wall"))
		TSSites.puffs(s, ci, Vector2(0, -96), Color(0.9, 0.9, 0.92), 40.0, 2)
	if lv >= 3:
		for j in 2:
			s._ellipse(ci, Vector2(-30.0 + j * 22.0, -20), 12.0, 8.0, _col(spec, "trim"))
	if lv >= 4:
		_motif(s, ci, Vector2(36, -16), 12.0, _col(spec, "accent"), style, false)


static func _statue(s: TSShipScene, ci: CanvasItem, lv: int, spec: Dictionary, style: String) -> void:
	var h := 30.0 + float(lv) * 22.0
	s._box(ci, Rect2(Vector2(-36, -16), Vector2(72, 16)), TSSites.STONE)
	if style == "dino" and lv >= 1:
		# Bones stack up: a rib, then a skull, then it stands.
		s._ellipse(ci, Vector2(0, -20), 40.0, 14.0, Color(0.92, 0.9, 0.82))
		if lv >= 2:
			for j in 4:
				ci.draw_arc(Vector2(0, -36 - j * 10.0), 22.0 - j * 2.0, PI, TAU, 8, Color(0.92, 0.9, 0.82), 4.0, true)
		if lv >= 3:
			s._ellipse(ci, Vector2(0, -80), 18.0, 14.0, Color(0.92, 0.9, 0.82))
		if lv >= 4:
			s._post(ci, Vector2(0, -20), Vector2(0, -120), 6.0, Color(0.92, 0.9, 0.82))
			_flag(s, ci, Vector2(0, -120), _col(spec, "accent"))
		return
	s._ellipse(ci, Vector2(0, -h * 0.45), 22.0 + float(lv) * 4.0, 28.0 + float(lv) * 6.0, _col(spec, "accent"))
	if lv >= 2:
		_motif(s, ci, Vector2(0, -h * 0.85), 16.0, _col(spec, "trim"), style, true)
	if lv >= 3:
		s._box(ci, Rect2(Vector2(-28, -22), Vector2(56, 10)), _col(spec, "trim"))
	if lv >= 4:
		TSSites.twinkle(s, ci, Vector2(0, -h), 24.0, _col(spec, "trim"), 3)
		_flag(s, ci, Vector2(0, -h - 10), _col(spec, "roof"))
