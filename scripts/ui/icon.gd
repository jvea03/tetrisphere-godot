class_name TSIcon
extends Control

## Every picture in the menus, drawn in code in the hand-drawn style: pastel
## fills with a round-capped ink outline. The critters are the one exception:
## each is a sticker from icons/critters/. Also draws little eggs, the ship
## parts (broken or fixed) and the club badges.
##
##   TSIcon.make("coin", 40)
##   TSIcon.make("critter", 120, 5)       # Grad
##   TSIcon.make("chest", 80, 0, "rare")
##   TSIcon.make("part", 90, TSProfile.PART_ENGINE, "broken")

var icon: String = "coin"
var index: int = 0 # critter / shell / badge index
var variant: String = "" # chest rarity, etc.
var silhouette: bool = false # a locked collectible: a soft grey shape with a lock
var lock_scale := 0.62       # that lock's size (the Collection's tiles use a smaller one)
var tint: Color = Color(0, 0, 0, 0) # overrides an icon's main colour when set

const INK := Color(0.27, 0.16, 0.19)
const GOLD := Color(1.00, 0.82, 0.30)
const GOLD_DARK := Color(0.93, 0.62, 0.16)
const PINK := Color(1.00, 0.55, 0.70)
const WHITE := Color(1, 1, 1)

var _s := 1.0
var _o := Vector2.ZERO


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # a sticker shrunk to a 40px builder stays smooth


static func make(name: String, px: float, idx: int = 0, var_name: String = "") -> TSIcon:
	var ic := TSIcon.new()
	ic.icon = name
	ic.index = idx
	ic.variant = var_name
	ic.custom_minimum_size = Vector2(px, px)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func set_icon(name: String, idx: int = 0, var_name: String = "") -> void:
	icon = name
	index = idx
	variant = var_name
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


# -- drawing helpers, in unit coordinates (0..1 across the icon's square) --------

func _u(v: Vector2) -> Vector2:
	return _o + v * _s


func _w() -> float:
	return clampf(_s * 0.05, 1.6, 5.5)


const SILHOUETTE := Color(0.70, 0.64, 0.68) # locked shapes: readable, not a black hole


func _fill(c: Color) -> Color:
	return SILHOUETTE if silhouette else c


func _pts(unit: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in unit:
		out.append(_u(p))
	return out


func _poly(unit: Array, fill: Color, outline := true) -> void:
	var pts := _pts(unit)
	draw_colored_polygon(pts, _fill(fill))
	if outline:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, INK, _w(), true)


func _circle(c: Vector2, r: float, fill: Color, outline := true) -> void:
	draw_circle(_u(c), r * _s, _fill(fill), true, -1.0, true)
	if outline:
		draw_arc(_u(c), r * _s, 0.0, TAU, 40, INK, _w(), true)


func _ellipse_pts(c: Vector2, rx: float, ry: float, n := 28, rot := 0.0) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * float(i) / float(n)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return out


func _ellipse(c: Vector2, rx: float, ry: float, fill: Color, outline := true, rot := 0.0) -> void:
	_poly(_ellipse_pts(c, rx, ry, 28, rot), fill, outline)


func _rrect_pts(r: Rect2, rad: float) -> Array:
	var out: Array = []
	var corners := [
		[r.position + Vector2(r.size.x - rad, rad), -PI * 0.5],
		[r.position + Vector2(r.size.x - rad, r.size.y - rad), 0.0],
		[r.position + Vector2(rad, r.size.y - rad), PI * 0.5],
		[r.position + Vector2(rad, rad), PI],
	]
	for c in corners:
		for k in 6:
			var a: float = c[1] + (PI * 0.5) * float(k) / 5.0
			out.append(c[0] + Vector2(cos(a), sin(a)) * rad)
	return out


func _rrect(r: Rect2, rad: float, fill: Color, outline := true) -> void:
	_poly(_rrect_pts(r, rad), fill, outline)


func _line(unit: Array, color: Color = INK, width_scale := 1.0) -> void:
	draw_polyline(_pts(unit), color, _w() * width_scale, true)


func _star_pts(c: Vector2, r_out: float, r_in: float, n := 5, rot := -PI / 2.0) -> Array:
	var out: Array = []
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		var a := rot + PI * float(i) / float(n)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


func _heart_pts(c: Vector2, s: float) -> Array:
	var out: Array = []
	for i in 32:
		var t := TAU * float(i) / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(c + Vector2(x, -y) * s / 17.0)
	return out


func _text(pos: Vector2, text: String, size_unit: float, color: Color) -> void:
	var font := TSToon.hand_font()
	var fs := int(size_unit * _s)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, _u(pos) - Vector2(w * 0.5, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _col(default: Color) -> Color:
	return tint if tint.a > 0.0 else default


func _draw() -> void:
	_s = minf(size.x, size.y)
	_o = (size - Vector2(_s, _s)) * 0.5
	match icon:
		"coin": _draw_coin()
		"star": _poly(_star_pts(Vector2(0.5, 0.54), 0.44, 0.2), _col(GOLD))
		"heart": _poly(_heart_pts(Vector2(0.5, 0.52), 0.4), _col(PINK))
		"heart_empty": _poly(_heart_pts(Vector2(0.5, 0.52), 0.4), Color(0.88, 0.84, 0.84))
		"bomb": _draw_bomb()
		"swap": _draw_any_piece()   # the Any Piece booster (saved under its old id, "swap")
		"rocks": _draw_rocks()
		"tie": _draw_tie()
		"chest": _draw_chest()
		"gift": _draw_gift()
		"flame": _draw_flame()
		"calendar": _draw_calendar()
		"pass": _draw_pass()
		"hunt": _draw_hunt()
		"snowball": _draw_snowball()
		"confetti_ball": _draw_confetti_ball()
		"fireworks": _draw_rocket()
		"dance": _draw_disco()
		"cupid": _draw_cupid()
		"candy": _draw_candy_basket()
		"hat": _draw_hat()
		"four_leaf": _draw_four_leaf()
		"egg_stack": _draw_egg_stack()
		"egg_sort": _draw_egg_sort()
		"frog_hop": _draw_frog_hop()
		"butterfly": _draw_butterfly()
		"materials": _draw_materials()
		"fuel": _draw_fuel()
		"flag": _draw_flag()
		"coin_pack": _draw_coin_pack(index)
		"material_pack": _draw_material_pack(index)
		"skip": _draw_skip()
		"tag": _draw_tag()
		"mail": _draw_mail()
		"ticket": _draw_ticket()
		"tier_skip": _draw_tier_skip()
		"sticker": _draw_sticker(variant)
		"cog": _draw_cog()
		"home": _draw_home()
		"shop": _draw_shop()
		"collection": _draw_critter(0, Vector2(0.5, 0.56), 0.4)
		"trophy": _draw_trophy()
		"clubs": _draw_clubs()
		"back": _poly([Vector2(0.18, 0.5), Vector2(0.52, 0.18), Vector2(0.52, 0.36), Vector2(0.84, 0.36), Vector2(0.84, 0.64), Vector2(0.52, 0.64), Vector2(0.52, 0.82)], _col(WHITE))
		"info": _draw_info()
		"lock": _draw_lock()
		"check": _draw_check()
		"pencil": _draw_pencil()
		"stamp": _draw_stamp()
		"close": _draw_close()
		"clock": _draw_clock()
		"crown": _draw_crown(Vector2(0.5, 0.56), 0.8)
		"pause": _draw_pause()
		"play": _poly([Vector2(0.3, 0.2), Vector2(0.82, 0.5), Vector2(0.3, 0.8)], _col(WHITE))
		"ad": _draw_ad()
		"noads": _draw_noads()
		"music": _draw_music()
		"sound": _draw_sound()
		"vibrate": _draw_vibrate()
		"help": _draw_help()
		"plus": _draw_plus()
		"egg": _draw_shell(index, Vector2(0.5, 0.52), 0.44)
		"part": _draw_part(index, variant == "broken")
		"critter": _draw_critter(index, Vector2(0.5, 0.56), 0.4)
		"milky": _draw_milky_rescued() if variant == "rescued" else _draw_milky(Vector2(0.5, 0.55), 0.38, variant == "sad")
		"ship": _draw_ship_icon()
		"badge": _draw_badge(index)
		_: _circle(Vector2(0.5, 0.5), 0.4, _col(GOLD))
	if silhouette and icon != "lock":
		_draw_lock_at(Vector2(1.0 - lock_scale * 0.39, 1.0 - lock_scale * 0.32), lock_scale)


# -- icons ----------------------------------------------------------------------

func _draw_coin() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(GOLD))
	draw_arc(_u(Vector2(0.5, 0.5)), 0.3 * _s, 0.0, TAU, 32, GOLD_DARK, _w() * 0.8, true)
	_poly(_star_pts(Vector2(0.5, 0.52), 0.17, 0.08), GOLD_DARK, false)
	draw_arc(_u(Vector2(0.5, 0.5)), 0.35 * _s, PI * 1.1, PI * 1.45, 10, Color(1, 1, 1, 0.8), _w() * 0.9, true)


func _draw_bomb() -> void:
	var c := Vector2(0.46, 0.58)
	_circle(c, 0.32, _col(Color(0.36, 0.33, 0.52)))
	_circle(c + Vector2(-0.12, -0.12), 0.07, Color(1, 1, 1, 0.8), false)
	var cap := c + Vector2(0.2, -0.24)
	_poly([cap + Vector2(-0.1, 0.02), cap + Vector2(0.02, -0.1), cap + Vector2(0.1, -0.02), cap + Vector2(-0.02, 0.1)], Color(0.78, 0.76, 0.86))
	_line([cap + Vector2(0.05, -0.05), cap + Vector2(0.12, -0.14), cap + Vector2(0.2, -0.18)])
	_poly(_star_pts(cap + Vector2(0.22, -0.2), 0.1, 0.045, 8), Color(1.0, 0.62, 0.25))
	if not silhouette:
		for side in [-1.0, 1.0]:
			draw_circle(_u(c + Vector2(side * 0.1, 0.02)), 0.04 * _s, INK, true, -1.0, true)
		draw_arc(_u(c + Vector2(0, 0.08)), 0.05 * _s, 0.2, PI - 0.2, 10, INK, _w() * 0.7, true)


# The Any Piece: a wild block -- a cream tile holding a little square of each
# piece colour, with a gold sparkle on its corner. It becomes whatever it
# matches.
func _draw_any_piece() -> void:
	_rrect(Rect2(0.14, 0.2, 0.66, 0.66), 0.14, _col(Color(1.0, 0.97, 0.88)))
	var colours := [Color(1.0, 0.83, 0.36), Color(0.50, 0.86, 0.56), Color(0.52, 0.80, 0.98), Color(1.0, 0.56, 0.72)]
	for i in 4:
		var cell := Vector2(0.23 + float(i % 2) * 0.25, 0.29 + float(i >> 1) * 0.25)
		_rrect(Rect2(cell, Vector2(0.23, 0.23)), 0.06, colours[i], false)
	_poly(_star_pts(Vector2(0.78, 0.22), 0.17, 0.07, 4), GOLD)


# The tie-down: a stake-brown tile with a row of cream layer dots, as it sits
# on the egg.
func _draw_tie() -> void:
	_rrect(Rect2(0.14, 0.14, 0.72, 0.72), 0.16, _col(Color(0.58, 0.38, 0.26)))
	for k in 3:
		_rrect(Rect2(0.2 + float(k) * 0.21, 0.4, 0.17, 0.2), 0.05, Color(1.0, 0.93, 0.78))


# Rocks: two round pebbles flying in from the top left, speed lines behind,
# the big one smiling.
func _draw_rocks() -> void:
	for streak in [[Vector2(0.06, 0.3), Vector2(0.2, 0.36)], [Vector2(0.1, 0.48), Vector2(0.3, 0.5)], [Vector2(0.3, 0.1), Vector2(0.38, 0.22)]]:
		_line(streak, Color(INK, 0.6), 1.0)
	var grey := _col(Color(0.72, 0.70, 0.76))
	_poly([Vector2(0.3, 0.2), Vector2(0.44, 0.16), Vector2(0.52, 0.26), Vector2(0.48, 0.38), Vector2(0.34, 0.4), Vector2(0.25, 0.3)], grey.lightened(0.08))
	var big := [Vector2(0.44, 0.5), Vector2(0.62, 0.4), Vector2(0.82, 0.46), Vector2(0.9, 0.66), Vector2(0.78, 0.86), Vector2(0.54, 0.88), Vector2(0.4, 0.72)]
	_poly(big, grey)
	_circle(Vector2(0.56, 0.52), 0.035, Color(1, 1, 1, 0.8), false)
	if not silhouette:
		for side in [-1.0, 1.0]:
			draw_circle(_u(Vector2(0.65 + side * 0.07, 0.64)), 0.028 * _s, INK, true, -1.0, true)
		draw_arc(_u(Vector2(0.65, 0.7)), 0.04 * _s, 0.2, PI - 0.2, 10, INK, _w() * 0.7, true)


## A camp spot or ship part (TSProfile.PARTS), in the ship's pink and cream or
## the camp's wood and canvas -- or, broken, dull and damaged: cracks, a bend,
## smoke, a heap of planks.
func _draw_part(i: int, broken: bool) -> void:
	if i == TSProfile.CAMP_FUEL_TANK:
		_draw_tank_part(broken)
		return
	var camp := TSSeasons.sites_set(TSProfile.planet_theme)
	if TSProfile.is_camp(i) and TSSites.has(camp):   # a season's work site
		TSSites.icon(self, camp, i, broken)
		return
	var hull := Color(0.62, 0.6, 0.66) if broken else _col(Color(1.0, 0.74, 0.82))
	var trim := Color(0.8, 0.78, 0.82) if broken else Color(1.0, 0.97, 0.9)
	var glass := Color(0.36, 0.38, 0.5) if broken else Color(0.62, 0.84, 1.0)
	match i:
		TSProfile.PART_ENGINE:
			if broken:
				for k in 3:
					_circle(Vector2(0.3 - k * 0.08, 0.34 - k * 0.1), 0.08 + k * 0.03, Color(0.7, 0.68, 0.74, 0.8), false)
			else:
				_poly([Vector2(0.34, 0.38), Vector2(0.08, 0.5), Vector2(0.34, 0.62)], Color(1.0, 0.62, 0.3))
				_poly([Vector2(0.34, 0.44), Vector2(0.2, 0.5), Vector2(0.34, 0.56)], Color(1.0, 0.9, 0.45), false)
			_poly([Vector2(0.34, 0.3), Vector2(0.62, 0.36), Vector2(0.62, 0.64), Vector2(0.34, 0.7)], trim)
			_rrect(Rect2(0.6, 0.28, 0.3, 0.44), 0.08, hull)
		TSProfile.PART_HULL:
			_rrect(Rect2(0.1, 0.3, 0.8, 0.4), 0.2, hull)
			_rrect(Rect2(0.14, 0.52, 0.72, 0.07), 0.03, trim, false)
			if broken:
				_circle(Vector2(0.34, 0.44), 0.07, Color(INK, 0.3), false)
				for turn in [0.6, -0.6]:
					var pts: Array = []
					for corner in [Vector2(-0.12, -0.04), Vector2(0.12, -0.04), Vector2(0.12, 0.04), Vector2(-0.12, 0.04)]:
						pts.append(Vector2(0.62, 0.42) + (corner as Vector2).rotated(turn))
					_poly(pts, Color(1.0, 0.86, 0.72))
		TSProfile.PART_COCKPIT:
			var dome: Array = []
			for k in 17:
				var a := PI + PI * float(k) / 16.0
				dome.append(Vector2(0.5, 0.62) + Vector2(cos(a), sin(a)) * 0.34)
			_poly(dome, glass)
			_rrect(Rect2(0.1, 0.6, 0.8, 0.1), 0.04, trim)
			if broken:
				_line([Vector2(0.56, 0.3), Vector2(0.5, 0.42), Vector2(0.6, 0.48), Vector2(0.52, 0.58)], WHITE, 0.8)
			else:
				draw_arc(_u(Vector2(0.5, 0.62)), 0.24 * _s, PI * 1.2, PI * 1.45, 8, Color(1, 1, 1, 0.8), _w() * 0.9, true)
		TSProfile.PART_ANTENNA:
			var tip := Vector2(0.72, 0.28) if broken else Vector2(0.5, 0.18)
			_line([Vector2(0.5, 0.78), Vector2(0.5, 0.46), tip], INK, 1.3)
			_circle(tip, 0.08, Color(0.7, 0.66, 0.72) if broken else Color(1.0, 0.45, 0.55))
			_rrect(Rect2(0.34, 0.76, 0.32, 0.1), 0.04, hull)
		TSProfile.PART_FINS:
			if broken:
				_poly([Vector2(0.2, 0.8), Vector2(0.3, 0.3), Vector2(0.52, 0.18), Vector2(0.46, 0.4), Vector2(0.8, 0.8)], hull)
			else:
				_poly([Vector2(0.2, 0.8), Vector2(0.34, 0.16), Vector2(0.52, 0.16), Vector2(0.8, 0.8)], trim)
				_line([Vector2(0.36, 0.5), Vector2(0.62, 0.5)], _col(Color(1.0, 0.74, 0.82)), 1.4)
		TSProfile.PART_PORTHOLES:
			_circle(Vector2(0.5, 0.5), 0.34, trim)
			_circle(Vector2(0.5, 0.5), 0.24, glass)
			if broken:
				_line([Vector2(0.4, 0.34), Vector2(0.5, 0.46), Vector2(0.42, 0.56), Vector2(0.56, 0.66)], WHITE, 0.8)
				_rrect(Rect2(0.18, 0.44, 0.64, 0.1), 0.02, Color(0.64, 0.44, 0.3))
			else:
				draw_arc(_u(Vector2(0.5, 0.5)), 0.16 * _s, PI * 1.15, PI * 1.45, 8, Color(1, 1, 1, 0.8), _w() * 0.9, true)
		TSProfile.PART_NOSE:
			_poly([Vector2(0.2, 0.3), Vector2(0.58, 0.3), Vector2(0.9, 0.5), Vector2(0.58, 0.7), Vector2(0.2, 0.7)], hull)
			_poly([Vector2(0.58, 0.3), Vector2(0.9, 0.5), Vector2(0.58, 0.7)], trim)
			if broken:
				_poly([Vector2(0.1, 0.66), Vector2(0.9, 0.66), Vector2(0.84, 0.86), Vector2(0.16, 0.86)], Color(0.74, 0.58, 0.44))
		TSProfile.PART_LEGS:
			if broken:
				_line([Vector2(0.2, 0.3), Vector2(0.44, 0.56)], INK, 2.2)
				_line([Vector2(0.56, 0.62), Vector2(0.84, 0.82)], INK, 2.2)
				_line([Vector2(0.2, 0.3), Vector2(0.44, 0.56)], trim, 1.2)
				_line([Vector2(0.56, 0.62), Vector2(0.84, 0.82)], trim, 1.2)
			else:
				for x in [0.3, 0.7]:
					_line([Vector2(x, 0.18), Vector2(x + (0.12 if x > 0.5 else -0.12), 0.74)], INK, 2.2)
					_line([Vector2(x, 0.18), Vector2(x + (0.12 if x > 0.5 else -0.12), 0.74)], trim, 1.2)
					_ellipse(Vector2(x + (0.12 if x > 0.5 else -0.12), 0.78), 0.1, 0.05, hull)
		TSProfile.PART_SOLAR:
			var panel := Color(0.4, 0.46, 0.68) if broken else Color(0.36, 0.5, 0.9)
			if broken:
				_poly([Vector2(0.14, 0.52), Vector2(0.44, 0.44), Vector2(0.4, 0.7), Vector2(0.12, 0.72)], panel)
				_poly([Vector2(0.52, 0.5), Vector2(0.86, 0.56), Vector2(0.8, 0.78), Vector2(0.5, 0.72)], panel)
			else:
				_line([Vector2(0.5, 0.86), Vector2(0.5, 0.6)], INK, 1.4)
				_poly([Vector2(0.12, 0.3), Vector2(0.88, 0.3), Vector2(0.8, 0.62), Vector2(0.2, 0.62)], panel)
				for x in [0.37, 0.63]:
					_line([Vector2(x, 0.31), Vector2(x - 0.03, 0.61)], Color(0.7, 0.8, 1.0), 0.7)
				_line([Vector2(0.16, 0.46), Vector2(0.84, 0.46)], Color(0.7, 0.8, 1.0), 0.7)
		TSProfile.CAMP_FIRE:
			for turn in [0.35, -0.35]:
				var a := Vector2(0.24, 0.0).rotated(turn)
				_line([Vector2(0.5, 0.72) - a, Vector2(0.5, 0.72) + a], Color(0.4, 0.3, 0.26) if broken else Color(0.64, 0.44, 0.3), 2.0)
			if broken:
				_ellipse(Vector2(0.5, 0.72), 0.2, 0.06, Color(0.7, 0.68, 0.72), false)
				_circle(Vector2(0.42, 0.52), 0.05, Color(0.7, 0.68, 0.74, 0.7), false)
				_circle(Vector2(0.5, 0.38), 0.07, Color(0.7, 0.68, 0.74, 0.5), false)
			else:
				_poly([Vector2(0.36, 0.7), Vector2(0.5, 0.22), Vector2(0.64, 0.7)], Color(1.0, 0.55, 0.3))
				_poly([Vector2(0.43, 0.7), Vector2(0.5, 0.42), Vector2(0.57, 0.7)], Color(1.0, 0.9, 0.45), false)
		TSProfile.CAMP_TENT:
			if broken:
				_line([Vector2(0.24, 0.8), Vector2(0.3, 0.46)], Color(0.64, 0.44, 0.3), 1.4)
				_poly([Vector2(0.14, 0.8), Vector2(0.3, 0.5), Vector2(0.62, 0.66), Vector2(0.86, 0.8)], Color(0.8, 0.7, 0.72))
			else:
				_poly([Vector2(0.12, 0.8), Vector2(0.5, 0.2), Vector2(0.88, 0.8)], Color(1.0, 0.62, 0.74))
				_poly([Vector2(0.42, 0.8), Vector2(0.5, 0.5), Vector2(0.58, 0.8)], Color(0.5, 0.3, 0.34))
		TSProfile.CAMP_BENCH:
			var wood := Color(0.62, 0.5, 0.44) if broken else Color(0.78, 0.56, 0.38)
			if broken:
				for k in 3:
					_rrect(Rect2(0.12 + k * 0.06, 0.5 + k * 0.1, 0.56, 0.08), 0.02, wood)
			else:
				_rrect(Rect2(0.12, 0.4, 0.76, 0.1), 0.02, wood)
				for x in [0.18, 0.74]:
					_rrect(Rect2(x, 0.5, 0.08, 0.34), 0.02, wood)
				_line([Vector2(0.3, 0.4), Vector2(0.3, 0.26), Vector2(0.4, 0.22)], Color(0.7, 0.7, 0.78), 1.2)
		TSProfile.CAMP_GARDEN:
			_ellipse(Vector2(0.5, 0.66), 0.38, 0.18, Color(0.64, 0.48, 0.36))
			if not broken:
				for x in [0.32, 0.5, 0.68]:
					_line([Vector2(x, 0.66), Vector2(x, 0.44)], Color(0.36, 0.62, 0.44), 1.2)
					_ellipse(Vector2(x - 0.05, 0.44), 0.06, 0.03, Color(0.56, 0.86, 0.5), true, 0.5)
					_ellipse(Vector2(x + 0.05, 0.44), 0.06, 0.03, Color(0.56, 0.86, 0.5), true, -0.5)
		TSProfile.CAMP_WELL:
			var stone := Color(0.72, 0.7, 0.76)
			if broken:
				for p in [Vector2(0.34, 0.72), Vector2(0.52, 0.74), Vector2(0.68, 0.7), Vector2(0.44, 0.6), Vector2(0.6, 0.6)]:
					_ellipse(p, 0.1, 0.07, stone)
			else:
				_rrect(Rect2(0.24, 0.5, 0.52, 0.3), 0.05, stone)
				_ellipse(Vector2(0.5, 0.5), 0.26, 0.07, Color(0.3, 0.34, 0.5))
				for x in [0.28, 0.72]:
					_line([Vector2(x, 0.5), Vector2(x, 0.2)], Color(0.64, 0.44, 0.3), 1.2)
				_poly([Vector2(0.18, 0.24), Vector2(0.5, 0.08), Vector2(0.82, 0.24)], Color(1.0, 0.62, 0.58))
		TSProfile.CAMP_LOOKOUT:
			var logs := Color(0.64, 0.44, 0.3)
			if broken:
				for k in 3:
					_rrect(Rect2(0.16 + k * 0.05, 0.56 + k * 0.1, 0.66, 0.08), 0.04, logs)
			else:
				for x in [0.28, 0.72]:
					_line([Vector2(x, 0.86), Vector2(x, 0.34)], INK, 1.8)
					_line([Vector2(x, 0.86), Vector2(x, 0.34)], logs, 1.0)
				_rrect(Rect2(0.18, 0.28, 0.64, 0.1), 0.02, logs)
				_poly([Vector2(0.16, 0.28), Vector2(0.5, 0.08), Vector2(0.84, 0.28)], Color(0.62, 0.8, 1.0))
		_:
			_draw_camp_spot(i, broken)


## The camp's later waves (TSProfile.CAMP_HAMMOCK on): built, or their makings.
func _draw_camp_spot(i: int, broken: bool) -> void:
	var wood := Color(0.62, 0.5, 0.44) if broken else Color(0.78, 0.56, 0.38)
	var pink := Color(0.8, 0.7, 0.72) if broken else Color(1.0, 0.7, 0.78)
	var leaf := Color(0.6, 0.7, 0.6) if broken else Color(0.48, 0.78, 0.5)
	var stone := Color(0.74, 0.72, 0.78)
	match i:
		TSProfile.CAMP_HAMMOCK:
			for x in [0.16, 0.84]:
				_line([Vector2(x, 0.84), Vector2(x, 0.3)], wood, 1.6)
			if broken:
				_line([Vector2(0.3, 0.8), Vector2(0.42, 0.72), Vector2(0.5, 0.82), Vector2(0.62, 0.74)], Color(0.9, 0.84, 0.7), 1.0)
			else:
				_poly([Vector2(0.16, 0.36), Vector2(0.5, 0.5), Vector2(0.84, 0.36), Vector2(0.5, 0.66)], pink)
		TSProfile.CAMP_PICNIC:
			if broken:
				_rrect(Rect2(0.14, 0.56, 0.72, 0.18), 0.08, wood)
			else:
				_rrect(Rect2(0.12, 0.42, 0.76, 0.1), 0.02, Color(1.0, 0.62, 0.66))
				for x in [0.2, 0.72]:
					_rrect(Rect2(x, 0.52, 0.08, 0.3), 0.02, wood)
				_rrect(Rect2(0.08, 0.66, 0.84, 0.07), 0.02, wood)
		TSProfile.CAMP_CLOTHESLINE:
			for x in [0.14, 0.86]:
				_line([Vector2(x, 0.86), Vector2(x, 0.24)], wood, 1.4)
			if broken:
				_line([Vector2(0.14, 0.26), Vector2(0.4, 0.7), Vector2(0.7, 0.8)], WHITE, 0.8)
			else:
				_line([Vector2(0.14, 0.26), Vector2(0.5, 0.34), Vector2(0.86, 0.26)], INK, 0.7)
				_rrect(Rect2(0.28, 0.3, 0.16, 0.26), 0.03, Color(0.62, 0.8, 1.0))
				_rrect(Rect2(0.54, 0.31, 0.2, 0.34), 0.03, WHITE)
		TSProfile.CAMP_MAILBOX:
			if broken:
				_poly([Vector2(0.24, 0.66), Vector2(0.7, 0.58), Vector2(0.76, 0.76), Vector2(0.28, 0.82)], stone)
			else:
				_line([Vector2(0.5, 0.88), Vector2(0.5, 0.56)], wood, 1.6)
				_rrect(Rect2(0.22, 0.28, 0.56, 0.3), 0.12, pink)
				_poly([Vector2(0.76, 0.3), Vector2(0.76, 0.14), Vector2(0.9, 0.2)], Color(1.0, 0.36, 0.42))
		TSProfile.CAMP_WINDMILL:
			_poly([Vector2(0.32, 0.88), Vector2(0.68, 0.88), Vector2(0.6, 0.4), Vector2(0.4, 0.4)], Color(1.0, 0.95, 0.86))
			if not broken:
				for a in [0.4, 0.4 + PI * 0.5, 0.4 + PI, 0.4 + PI * 1.5]:
					_line([Vector2(0.5, 0.38), Vector2(0.5, 0.38) + Vector2.from_angle(a) * 0.32], pink, 1.6)
				_circle(Vector2(0.5, 0.38), 0.05, INK, false)
		TSProfile.CAMP_DOCK:
			_ellipse(Vector2(0.5, 0.4), 0.42, 0.14, Color(0.6, 0.82, 1.0), false)
			if broken:
				for k in 3:
					_rrect(Rect2(0.2 + k * 0.18, 0.58 + (k % 2) * 0.08, 0.2, 0.06), 0.02, wood)
			else:
				for k in 4:
					_rrect(Rect2(0.36, 0.38 + k * 0.12, 0.28, 0.09), 0.02, wood)
		TSProfile.CAMP_PLAYGROUND:
			if broken:
				_rrect(Rect2(0.3, 0.7, 0.4, 0.08), 0.02, wood)
			else:
				for x in [0.2, 0.8]:
					_line([Vector2(x - 0.08, 0.86), Vector2(x, 0.2), Vector2(x + 0.08, 0.86)], Color(1.0, 0.6, 0.4), 1.4)
				_line([Vector2(0.2, 0.2), Vector2(0.8, 0.2)], INK, 1.4)
				_line([Vector2(0.44, 0.2), Vector2(0.44, 0.62)], INK, 0.6)
				_line([Vector2(0.58, 0.2), Vector2(0.58, 0.62)], INK, 0.6)
				_rrect(Rect2(0.4, 0.62, 0.22, 0.06), 0.02, wood)
		TSProfile.CAMP_TREEHOUSE:
			_rrect(Rect2(0.42, 0.42, 0.16, 0.46), 0.04, wood)
			if broken:
				_line([Vector2(0.5, 0.5), Vector2(0.24, 0.26)], wood, 1.4)
				_line([Vector2(0.5, 0.44), Vector2(0.76, 0.22)], wood, 1.4)
			else:
				_circle(Vector2(0.5, 0.3), 0.26, leaf)
				_rrect(Rect2(0.3, 0.26, 0.4, 0.22), 0.03, Color(1.0, 0.86, 0.66))
				_poly([Vector2(0.26, 0.28), Vector2(0.5, 0.1), Vector2(0.74, 0.28)], Color(1.0, 0.5, 0.56))
		TSProfile.CAMP_STALL:
			if broken:
				_rrect(Rect2(0.18, 0.56, 0.3, 0.28), 0.03, wood)
				_rrect(Rect2(0.5, 0.6, 0.3, 0.24), 0.03, wood)
			else:
				_rrect(Rect2(0.16, 0.54, 0.68, 0.3), 0.03, wood)
				for k in 4:
					_poly([Vector2(0.12 + k * 0.19, 0.2), Vector2(0.31 + k * 0.19, 0.2), Vector2(0.31 + k * 0.19, 0.34), Vector2(0.12 + k * 0.19, 0.34)], pink if k % 2 == 0 else WHITE)
				for x in [0.18, 0.82]:
					_line([Vector2(x, 0.34), Vector2(x, 0.54)], wood, 1.0)
		TSProfile.CAMP_GREENHOUSE:
			if broken:
				for p in [Vector2(0.3, 0.74), Vector2(0.5, 0.7), Vector2(0.7, 0.76)]:
					_poly([p, p + Vector2(0.1, -0.05), p + Vector2(0.05, 0.06)], Color(0.8, 0.92, 1.0))
			else:
				_poly([Vector2(0.14, 0.84), Vector2(0.86, 0.84), Vector2(0.86, 0.44), Vector2(0.5, 0.18), Vector2(0.14, 0.44)], Color(0.78, 0.92, 1.0))
				_circle(Vector2(0.36, 0.68), 0.1, leaf)
				_circle(Vector2(0.64, 0.66), 0.1, leaf)
		TSProfile.CAMP_SPRING:
			_ellipse(Vector2(0.5, 0.64), 0.38 if not broken else 0.2, 0.14 if not broken else 0.07, Color(0.62, 0.88, 0.94))
			if not broken:
				for x in [0.38, 0.52, 0.66]:
					_line([Vector2(x, 0.48), Vector2(x - 0.04, 0.36), Vector2(x + 0.02, 0.24)], WHITE, 0.8)
		TSProfile.CAMP_OBSERVATORY:
			if broken:
				for p in [Vector2(0.32, 0.72), Vector2(0.56, 0.74), Vector2(0.46, 0.6)]:
					_ellipse(p, 0.12, 0.08, stone)
			else:
				_rrect(Rect2(0.2, 0.5, 0.6, 0.36), 0.03, Color(0.96, 0.94, 1.0))
				var dome: Array = []
				for k in 17:
					var a := PI + PI * float(k) / 16.0
					dome.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.3)
				_poly(dome, Color(0.62, 0.66, 0.9))
				_line([Vector2(0.5, 0.36), Vector2(0.8, 0.14)], Color(0.88, 0.9, 0.96), 1.6)
		TSProfile.CAMP_OVEN:
			var clay := Color(0.76, 0.56, 0.48) if broken else Color(0.88, 0.58, 0.44)
			if broken:
				_ellipse(Vector2(0.5, 0.7), 0.3, 0.16, clay)
			else:
				var dome: Array = []
				for k in 17:
					var a := PI + PI * float(k) / 16.0
					dome.append(Vector2(0.5, 0.82) + Vector2(cos(a), sin(a)) * 0.38)
				_poly(dome, clay)
				_rrect(Rect2(0.38, 0.62, 0.24, 0.2), 0.1, Color(0.32, 0.22, 0.24))
				_rrect(Rect2(0.62, 0.22, 0.12, 0.26), 0.02, clay)
		TSProfile.CAMP_STATUE:
			if broken:
				_poly([Vector2(0.2, 0.84), Vector2(0.8, 0.84), Vector2(0.7, 0.4), Vector2(0.5, 0.3), Vector2(0.28, 0.44)], stone)
			else:
				_rrect(Rect2(0.24, 0.7, 0.52, 0.16), 0.02, Color(0.92, 0.9, 0.96))
				_poly([Vector2(0.32, 0.36), Vector2(0.26, 0.14), Vector2(0.42, 0.28)], stone)
				_poly([Vector2(0.68, 0.36), Vector2(0.74, 0.14), Vector2(0.58, 0.28)], stone)
				_circle(Vector2(0.5, 0.46), 0.24, stone)
				_circle(Vector2(0.42, 0.44), 0.025, INK, false)
				_circle(Vector2(0.58, 0.44), 0.025, INK, false)


const CHEST_COLORS := {
	"common": [Color(0.86, 0.64, 0.44), Color(1.0, 0.84, 0.44)],
	"rare": [Color(0.56, 0.74, 1.0), Color(1.0, 0.92, 0.6)],
	"legendary": [Color(0.8, 0.64, 1.0), Color(1.0, 0.82, 0.3)],
	"locked": [Color(0.78, 0.76, 0.8), Color(0.9, 0.88, 0.9)],
}


func _draw_chest() -> void:
	var key := variant if CHEST_COLORS.has(variant) else "common"
	var body: Color = CHEST_COLORS[key][0]
	var trim: Color = CHEST_COLORS[key][1]
	if variant == "open":
		body = CHEST_COLORS["common"][0]
		# light pouring out, then the chest, lid thrown back
		_poly([Vector2(0.28, 0.5), Vector2(0.12, 0.05), Vector2(0.88, 0.05), Vector2(0.72, 0.5)], Color(1.0, 0.95, 0.6, 0.7), false)
		_rrect(Rect2(0.14, 0.18, 0.72, 0.2), 0.08, body)
		_rrect(Rect2(0.14, 0.46, 0.72, 0.36), 0.06, body)
		_circle(Vector2(0.4, 0.46), 0.08, GOLD)
		_circle(Vector2(0.56, 0.44), 0.08, GOLD)
		_rrect(Rect2(0.14, 0.46, 0.72, 0.1), 0.03, trim)
		return
	_rrect(Rect2(0.12, 0.44, 0.76, 0.4), 0.06, body)
	_poly([Vector2(0.12, 0.46), Vector2(0.12, 0.34), Vector2(0.2, 0.22), Vector2(0.8, 0.22), Vector2(0.88, 0.34), Vector2(0.88, 0.46)], body.lightened(0.12))
	_rrect(Rect2(0.12, 0.42, 0.76, 0.08), 0.03, trim)
	_rrect(Rect2(0.44, 0.36, 0.12, 0.22), 0.03, trim)
	if variant == "locked":
		_draw_lock_at(Vector2(0.5, 0.66), 0.5)


func _draw_gift() -> void:
	var box := _col(Color(0.62, 0.84, 1.0))
	_rrect(Rect2(0.16, 0.42, 0.68, 0.44), 0.05, box)
	_rrect(Rect2(0.12, 0.3, 0.76, 0.16), 0.05, box.lightened(0.15))
	_rrect(Rect2(0.44, 0.3, 0.12, 0.56), 0.02, PINK)
	_ellipse(Vector2(0.38, 0.24), 0.12, 0.07, PINK, true, 0.4)
	_ellipse(Vector2(0.62, 0.24), 0.12, 0.07, PINK, true, -0.4)


func _draw_flame() -> void:
	var outer := [
		Vector2(0.55, 0.06), Vector2(0.68, 0.26), Vector2(0.8, 0.46), Vector2(0.83, 0.63),
		Vector2(0.77, 0.8), Vector2(0.63, 0.91), Vector2(0.5, 0.93), Vector2(0.37, 0.91),
		Vector2(0.23, 0.8), Vector2(0.17, 0.63), Vector2(0.21, 0.46), Vector2(0.3, 0.34),
		Vector2(0.36, 0.46), Vector2(0.44, 0.28),
	]
	_poly(outer, _col(Color(1.0, 0.56, 0.3)))
	var inner: Array = []
	for p in outer:
		inner.append(Vector2(0.5, 0.8) + (p - Vector2(0.5, 0.8)) * 0.55)
	_poly(inner, Color(1.0, 0.86, 0.4), false)


func _draw_calendar() -> void:
	_rrect(Rect2(0.14, 0.2, 0.72, 0.66), 0.08, WHITE)
	_rrect(Rect2(0.14, 0.2, 0.72, 0.18), 0.08, _col(Color(1.0, 0.5, 0.56)))
	for x in [0.32, 0.68]:
		_rrect(Rect2(x - 0.03, 0.12, 0.06, 0.16), 0.03, WHITE)
	_draw_shell(0, Vector2(0.5, 0.62), 0.17)


## The Battle Pass: an autumn maple leaf, orange with red-gold veins and a
## curling stem, for the season.
func _draw_pass() -> void:
	var emblem := TSSeasons.icon_for(TSProfile.season_theme())
	if emblem != "":
		_draw_pass_emblem(emblem)
		return
	match TSProfile.season_theme():
		"christmas":
			_draw_pass_tree()
			return
		"newyear":
			_draw_pass_firework()
			return
		"valentine":
			_draw_pass_heart()
			return
	var leaf := [
		Vector2(0.50, 0.04), Vector2(0.57, 0.21), Vector2(0.67, 0.15), Vector2(0.64, 0.32),
		Vector2(0.82, 0.22), Vector2(0.77, 0.38), Vector2(0.94, 0.42), Vector2(0.79, 0.52),
		Vector2(0.84, 0.63), Vector2(0.67, 0.60), Vector2(0.69, 0.74), Vector2(0.55, 0.64),
		Vector2(0.53, 0.70), Vector2(0.47, 0.70), Vector2(0.45, 0.64), Vector2(0.31, 0.74),
		Vector2(0.33, 0.60), Vector2(0.16, 0.63), Vector2(0.21, 0.52), Vector2(0.06, 0.42),
		Vector2(0.23, 0.38), Vector2(0.18, 0.22), Vector2(0.36, 0.32), Vector2(0.33, 0.15),
		Vector2(0.43, 0.21),
	]
	# the stem, behind
	draw_polyline(_pts([Vector2(0.5, 0.62), Vector2(0.49, 0.78), Vector2(0.45, 0.9), Vector2(0.39, 0.95)]), INK, _w() * 2.4, true)
	draw_polyline(_pts([Vector2(0.5, 0.62), Vector2(0.49, 0.78), Vector2(0.45, 0.9), Vector2(0.39, 0.95)]), _fill(Color(0.62, 0.38, 0.24)), _w() * 1.2, true)
	_poly(leaf, _col(Color(1.0, 0.56, 0.22)))
	if silhouette:
		return
	# a warmer heart, then the veins out to each point
	var heart: Array = []
	for p in leaf:
		heart.append(Vector2(0.5, 0.5) + ((p as Vector2) - Vector2(0.5, 0.5)) * 0.55)
	_poly(heart, Color(1.0, 0.72, 0.3), false)
	for tip in [Vector2(0.5, 0.1), Vector2(0.88, 0.42), Vector2(0.12, 0.42), Vector2(0.76, 0.26), Vector2(0.24, 0.26), Vector2(0.66, 0.7), Vector2(0.34, 0.7)]:
		_line([Vector2(0.5, 0.62), tip], Color(0.86, 0.3, 0.2), 0.55)


## A 2027 pass icon, one shape per pack ("icon" in the season file). The four
## 2026 seasons keep the drawings above.
func _draw_pass_emblem(kind: String) -> void:
	match kind:
		"clover":
			for k in 3:
				var a := -PI * 0.5 + TAU * float(k) / 3.0
				_circle(Vector2(0.5, 0.55) + Vector2(cos(a), sin(a)) * 0.16, 0.16, _col(Color(0.2, 0.65, 0.35)))
			_circle(Vector2(0.5, 0.55), 0.07, _col(Color(0.55, 0.85, 0.4)))
		"egg":
			_ellipse(Vector2(0.5, 0.55), 0.22, 0.3, _col(Color(0.98, 0.7, 0.8)))
			_circle(Vector2(0.42, 0.42), 0.05, _col(Color(0.55, 0.8, 0.45)))
		"leaf":
			_poly([Vector2(0.5, 0.12), Vector2(0.82, 0.55), Vector2(0.5, 0.88), Vector2(0.18, 0.55)], _col(Color(0.22, 0.58, 0.3)))
		"shell":
			_ellipse(Vector2(0.5, 0.58), 0.28, 0.2, _col(Color(0.95, 0.8, 0.6)))
			_line([Vector2(0.28, 0.58), Vector2(0.72, 0.58)], INK, 0.6)
		"wheel":
			_circle(Vector2(0.5, 0.52), 0.32, _col(Color(0.86, 0.18, 0.28)))
			_circle(Vector2(0.5, 0.52), 0.08, _col(Color(0.98, 0.82, 0.3)))
		"bone":
			_ellipse(Vector2(0.5, 0.52), 0.28, 0.1, _col(Color(0.95, 0.92, 0.84)))
			_circle(Vector2(0.24, 0.52), 0.1, _col(Color(0.95, 0.92, 0.84)))
			_circle(Vector2(0.76, 0.52), 0.1, _col(Color(0.95, 0.92, 0.84)))
		"pencil":
			_rrect(Rect2(0.42, 0.12, 0.16, 0.62), 0.04, _col(Color(0.95, 0.8, 0.25)))
			_poly([Vector2(0.42, 0.7), Vector2(0.58, 0.7), Vector2(0.5, 0.92)], _col(Color(0.95, 0.85, 0.7)))
		"chest":
			_rrect(Rect2(0.22, 0.38, 0.56, 0.4), 0.06, _col(Color(0.62, 0.38, 0.2)))
			_rrect(Rect2(0.22, 0.38, 0.56, 0.12), 0.04, _col(Color(0.85, 0.68, 0.28)))
		"pumpkin":
			_ellipse(Vector2(0.5, 0.58), 0.28, 0.24, _col(Color(0.95, 0.5, 0.15)))
			_line([Vector2(0.5, 0.32), Vector2(0.56, 0.16)], _col(Color(0.3, 0.5, 0.25)), 1.2)
		"pie":
			_ellipse(Vector2(0.5, 0.58), 0.32, 0.16, _col(Color(0.85, 0.5, 0.25)))
			_ellipse(Vector2(0.5, 0.52), 0.28, 0.1, _col(Color(0.95, 0.82, 0.45)))
		"gift":
			_rrect(Rect2(0.24, 0.4, 0.52, 0.38), 0.04, _col(Color(0.8, 0.2, 0.28)))
			_rrect(Rect2(0.44, 0.4, 0.12, 0.38), 0.0, _col(Color(0.95, 0.85, 0.4)))
		"mask":
			_ellipse(Vector2(0.5, 0.52), 0.3, 0.2, _col(Color(0.95, 0.82, 0.35)))
			_circle(Vector2(0.4, 0.5), 0.05, INK, false)
			_circle(Vector2(0.6, 0.5), 0.05, INK, false)
		_:
			_poly(_star_pts(Vector2(0.5, 0.52), 0.34, 0.15), _col(GOLD))


## A time skip: a sky-blue clock with a fast-forward mark on its face.
func _draw_skip() -> void:
	_circle(Vector2(0.5, 0.52), 0.38, _col(Color(0.62, 0.8, 1.0)))
	_circle(Vector2(0.5, 0.52), 0.29, WHITE, false)
	_rrect(Rect2(0.44, 0.06, 0.12, 0.1), 0.03, _col(Color(0.62, 0.8, 1.0)))
	for x in [0.33, 0.5]:
		_poly([Vector2(x, 0.38), Vector2(x + 0.17, 0.52), Vector2(x, 0.66)], _col(Color(0.36, 0.5, 0.9)), false)


## Building materials: a grey stone block with two wooden planks crossed over
## it, a nail in each.
func _draw_materials() -> void:
	var wood := _col(Color(0.82, 0.6, 0.4))
	_rrect(Rect2(0.2, 0.5, 0.6, 0.32), 0.05, Color(0.76, 0.74, 0.82))
	_line([Vector2(0.24, 0.66), Vector2(0.76, 0.66)], Color(INK, 0.35), 0.6)
	_line([Vector2(0.5, 0.52), Vector2(0.5, 0.64)], Color(INK, 0.35), 0.6)
	for turn in [-0.42, 0.42]:
		var pts: Array = []
		for c in [Vector2(-0.4, -0.08), Vector2(0.4, -0.08), Vector2(0.4, 0.08), Vector2(-0.4, 0.08)]:
			pts.append(Vector2(0.5, 0.42) + (c as Vector2).rotated(turn))
		_poly(pts, wood)
		_circle(Vector2(0.5, 0.42) + Vector2(0.28, 0.0).rotated(turn), 0.025, INK, false)


## The Fuel Tank (a camp spot): unbuilt, an empty concrete pad with a chalk
## outline; built, the white tank with its red band and a gauge part full.
func _draw_tank_part(broken: bool) -> void:
	_ellipse(Vector2(0.5, 0.82), 0.34, 0.1, Color(0.8, 0.8, 0.86))
	if broken:
		_line([Vector2(0.36, 0.8), Vector2(0.36, 0.36), Vector2(0.64, 0.36), Vector2(0.64, 0.8)], Color(1, 1, 1, 0.9), 0.8)
		_poly(_drop_pts(Vector2(0.5, 0.62), 0.07), Color(0.8, 0.78, 0.84))
		return
	_line([Vector2(0.36, 0.8), Vector2(0.33, 0.86)], INK, 1.2)
	_line([Vector2(0.64, 0.8), Vector2(0.67, 0.86)], INK, 1.2)
	_poly([Vector2(0.3, 0.8), Vector2(0.3, 0.34), Vector2(0.36, 0.22), Vector2(0.5, 0.17), Vector2(0.64, 0.22), Vector2(0.7, 0.34), Vector2(0.7, 0.8)], Color(0.94, 0.94, 0.98))
	_rrect(Rect2(0.31, 0.64, 0.38, 0.07), 0.02, Color(1.0, 0.45, 0.5), false)
	_rrect(Rect2(0.45, 0.26, 0.1, 0.34), 0.02, Color(0.36, 0.33, 0.42))
	_rrect(Rect2(0.46, 0.44, 0.08, 0.15), 0.01, Color(1.0, 0.62, 0.25), false)
	_rrect(Rect2(0.45, 0.11, 0.1, 0.06), 0.01, Color(0.78, 0.76, 0.86))


## A fuel can: red, its handle cut through the top, a spout at the shoulder
## and a drop on its side.
func _draw_fuel() -> void:
	var red := _col(Color(1.0, 0.45, 0.42))
	_poly([Vector2(0.66, 0.22), Vector2(0.78, 0.1), Vector2(0.86, 0.18), Vector2(0.74, 0.3)], Color(0.86, 0.84, 0.9))
	_rrect(Rect2(0.2, 0.22, 0.56, 0.66), 0.08, red)
	_rrect(Rect2(0.3, 0.29, 0.22, 0.09), 0.04, Color(1, 1, 1))
	_poly(_drop_pts(Vector2(0.48, 0.6), 0.13), Color(1.0, 0.86, 0.45))
	_line([Vector2(0.26, 0.48), Vector2(0.26, 0.78)], Color(1, 1, 1, 0.6), 0.8)


func _drop_pts(c: Vector2, r: float) -> Array:
	var out: Array = [c + Vector2(0.0, -r * 1.7)]
	for k in 15:
		var a := -PI * 0.15 + PI * 1.3 * float(k) / 14.0
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## The expeditions' flag: a pink pennant on a pole planted in a little mound.
func _draw_flag() -> void:
	_ellipse(Vector2(0.42, 0.86), 0.26, 0.07, Color(0.74, 0.58, 0.44))
	_line([Vector2(0.32, 0.86), Vector2(0.32, 0.1)], INK, 1.6)
	_line([Vector2(0.32, 0.86), Vector2(0.32, 0.1)], Color(0.82, 0.6, 0.4), 0.8)
	_poly([Vector2(0.34, 0.14), Vector2(0.86, 0.26), Vector2(0.34, 0.44)], _col(PINK))
	_poly(_star_pts(Vector2(0.5, 0.29), 0.07, 0.03), Color(1.0, 0.86, 0.45), false)
	_circle(Vector2(0.32, 0.1), 0.05, GOLD)


# -- shop packs: a picture for each size of coin and materials pack -------------

const SACK := Color(0.86, 0.68, 0.46)
const WOOD := Color(0.82, 0.6, 0.4)
const WOOD_DARK := Color(0.64, 0.44, 0.3)
const STONE := Color(0.76, 0.74, 0.82)


## A small coin, face on.
func _mini_coin(c: Vector2, r: float) -> void:
	_circle(c, r, GOLD)
	_poly(_star_pts(c + Vector2(0.0, r * 0.05), r * 0.5, r * 0.22), GOLD_DARK, false)
	draw_arc(_u(c), r * 0.72 * _s, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.85), _w() * 0.6, true)


## A stack of `n` coins seen from the side, standing on `base`.
func _coin_stack(base: Vector2, rx: float, n: int) -> void:
	var step := rx * 0.34
	var ry := rx * 0.36
	var top := base.y - float(n) * step
	# the stack's side, one band, its coins' edges ridged across it
	var side: Array = [Vector2(base.x - rx, top)]
	for k in 13:
		var a := PI * float(k) / 12.0
		side.append(Vector2(base.x - cos(a) * rx, base.y + sin(a) * ry))
	side.append(Vector2(base.x + rx, top))
	_poly(side, Color(1.0, 0.72, 0.24))
	for k in range(1, n):
		var y := base.y - float(k) * step
		draw_arc(_u(Vector2(base.x, y)), rx * _s, 0.15, PI - 0.15, 16, Color(GOLD_DARK.darkened(0.2), 0.8), _w() * 0.5, true)
	_ellipse(Vector2(base.x, top), rx, ry, GOLD)
	_poly(_star_pts(Vector2(base.x, top), rx * 0.32, rx * 0.14), Color(1.0, 0.72, 0.24), false)


## Coins tumbling: face-on coins at these spots, each [x, y, r].
func _coins(spots: Array) -> void:
	for s in spots:
		_mini_coin(Vector2(s[0], s[1]), s[2])


## A four-point sparkle.
func _sparkle(c: Vector2, r: float, colour := Color(1.0, 0.95, 0.6)) -> void:
	_poly(_star_pts(c, r, r * 0.3, 4, 0.0), colour, false)


## A gem: a cut diamond shape.
func _gem(c: Vector2, r: float, colour: Color) -> void:
	_poly([c + Vector2(-r, -r * 0.3), c + Vector2(-r * 0.5, -r * 0.8), c + Vector2(r * 0.5, -r * 0.8), c + Vector2(r, -r * 0.3), c + Vector2(0.0, r)], colour)
	_line([c + Vector2(-r, -r * 0.3), c + Vector2(r, -r * 0.3)], INK, 0.5)


## A sack of coins, tied with a ribbon, its mouth heaped with them.
func _sack(c: Vector2, s: float, heap: int) -> void:
	var body := [Vector2(-0.2, -0.2), Vector2(-0.34, 0.02), Vector2(-0.36, 0.24), Vector2(-0.26, 0.36), Vector2(0.26, 0.36), Vector2(0.36, 0.24), Vector2(0.34, 0.02), Vector2(0.2, -0.2)]
	var pts: Array = []
	for p in body:
		pts.append(c + (p as Vector2) * s)
	_poly(pts, SACK)
	_ellipse(c + Vector2(0.0, -0.22) * s, 0.24 * s, 0.07 * s, SACK.darkened(0.2))
	for k in heap:
		var x := (float(k) - float(heap - 1) * 0.5) * 0.12
		_mini_coin(c + Vector2(x, -0.28 - 0.04 * float(k % 2)) * s, 0.09 * s)
	_rrect(Rect2(c + Vector2(-0.2, -0.17) * s, Vector2(0.4, 0.06) * s), 0.02 * s, Color(0.9, 0.36, 0.42))
	_circle(c + Vector2(0.0, 0.1) * s, 0.12 * s, GOLD)
	_poly(_star_pts(c + Vector2(0.0, 0.105) * s, 0.07 * s, 0.03 * s), GOLD_DARK, false)


## An open chest overflowing with coins (lilac and gem-studded when `grand`).
func _treasure(c: Vector2, s: float, grand: bool) -> void:
	var body := Color(0.86, 0.64, 0.44) if not grand else Color(0.8, 0.64, 1.0)
	var trim := Color(1.0, 0.84, 0.44)
	# the lid thrown back, behind
	_poly([c + Vector2(-0.36, -0.06) * s, c + Vector2(-0.3, -0.36) * s, c + Vector2(0.3, -0.36) * s, c + Vector2(0.36, -0.06) * s], body.lightened(0.12))
	_rrect(Rect2(c + Vector2(-0.3, -0.36) * s, Vector2(0.6, 0.07) * s), 0.02 * s, trim)
	# the heap, then the chest's front over its foot
	_ellipse(c + Vector2(0.0, -0.04) * s, 0.36 * s, 0.14 * s, GOLD)
	_coins([[c.x - 0.18 * s, c.y - 0.1 * s, 0.08 * s], [c.x + 0.02 * s, c.y - 0.14 * s, 0.08 * s], [c.x + 0.2 * s, c.y - 0.08 * s, 0.08 * s], [c.x - 0.06 * s, c.y - 0.04 * s, 0.07 * s]])
	if grand:
		_gem(c + Vector2(0.12, -0.2) * s, 0.06 * s, Color(1.0, 0.5, 0.66))
		_gem(c + Vector2(-0.24, -0.16) * s, 0.05 * s, Color(0.5, 0.82, 1.0))
	_rrect(Rect2(c + Vector2(-0.38, -0.02) * s, Vector2(0.76, 0.36) * s), 0.05 * s, body)
	_rrect(Rect2(c + Vector2(-0.38, -0.02) * s, Vector2(0.76, 0.08) * s), 0.03 * s, trim)
	_rrect(Rect2(c + Vector2(-0.06, 0.02) * s, Vector2(0.12, 0.16) * s), 0.03 * s, trim)


## The coin packs, smallest (0, the free one) to biggest (5): a stack, two
## stacks, a pouch, a sack spilling over, an open chest brimming, and a grand
## chest heaped with coins and gems, sparkling.
func _draw_coin_pack(tier: int) -> void:
	match clampi(tier, 0, 5):
		0:
			_coin_stack(Vector2(0.42, 0.78), 0.2, 3)
			_mini_coin(Vector2(0.68, 0.6), 0.16)
		1:
			_coin_stack(Vector2(0.3, 0.8), 0.17, 4)
			_coin_stack(Vector2(0.62, 0.84), 0.17, 2)
			_mini_coin(Vector2(0.72, 0.42), 0.15)
		2:
			_sack(Vector2(0.48, 0.58), 0.8, 3)
			_coins([[0.8, 0.82, 0.09], [0.2, 0.84, 0.08]])
		3:
			_sack(Vector2(0.44, 0.52), 0.95, 5)
			_coins([[0.74, 0.84, 0.1], [0.86, 0.72, 0.08], [0.6, 0.9, 0.08], [0.16, 0.86, 0.08]])
		4:
			_treasure(Vector2(0.5, 0.52), 1.0, false)
			_coins([[0.2, 0.9, 0.08], [0.78, 0.9, 0.09], [0.9, 0.76, 0.07]])
		5:
			_treasure(Vector2(0.5, 0.5), 1.08, true)
			_coins([[0.14, 0.88, 0.08], [0.3, 0.93, 0.07], [0.72, 0.92, 0.08], [0.88, 0.84, 0.09]])
			_sparkle(Vector2(0.12, 0.2), 0.08)
			_sparkle(Vector2(0.88, 0.18), 0.06)
			_sparkle(Vector2(0.5, 0.04), 0.05)


## A plank from a to b, `w` wide, with a line of grain.
func _plank(a: Vector2, b: Vector2, w: float) -> void:
	var n := (b - a).normalized().orthogonal() * w * 0.5
	_poly([a + n, b + n, b - n, a - n], WOOD)
	_line([a.lerp(b, 0.15), a.lerp(b, 0.75)], Color(WOOD_DARK, 0.6), 0.5)


func _stone(c: Vector2, r: float) -> void:
	_ellipse(c, r, r * 0.72, STONE)
	draw_arc(_u(c + Vector2(-r * 0.25, -r * 0.2)), r * 0.4 * _s, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.7), _w() * 0.6, true)


## A slatted wooden crate.
func _crate_box(r: Rect2) -> void:
	_rrect(r, 0.03, WOOD)
	for k in 2:
		var y := r.position.y + r.size.y * (0.34 + 0.33 * float(k))
		_line([Vector2(r.position.x + 0.02, y), Vector2(r.end.x - 0.02, y)], Color(WOOD_DARK, 0.7), 0.6)
	_line([r.position + Vector2(0.03, 0.03), r.end - Vector2(0.03, 0.03)], WOOD_DARK, 0.9)


## The materials packs, smallest (0, the free one) to biggest (5): a couple of
## planks and a stone, a bundle tied with rope, a crate, a crate overflowing,
## a wheelbarrow heaped up, and a sparkling stack of crates, planks and stone.
func _draw_material_pack(tier: int) -> void:
	match clampi(tier, 0, 5):
		0:
			_stone(Vector2(0.66, 0.74), 0.16)
			_plank(Vector2(0.14, 0.7), Vector2(0.62, 0.42), 0.12)
			_plank(Vector2(0.2, 0.84), Vector2(0.7, 0.6), 0.12)
		1:
			_stone(Vector2(0.78, 0.8), 0.14)
			for k in 3:
				var y := 0.46 + 0.1 * float(k)
				_plank(Vector2(0.12, y + 0.08), Vector2(0.8, y - 0.1), 0.11)
			for x in [0.34, 0.6]:
				_line([Vector2(x, 0.36), Vector2(x, 0.72)], Color(0.9, 0.36, 0.42), 1.4)
		2:
			_plank(Vector2(0.3, 0.44), Vector2(0.62, 0.12), 0.12)
			_crate_box(Rect2(0.18, 0.4, 0.64, 0.48))
		3:
			_plank(Vector2(0.22, 0.4), Vector2(0.4, 0.06), 0.11)
			_plank(Vector2(0.52, 0.4), Vector2(0.78, 0.1), 0.11)
			_stone(Vector2(0.5, 0.36), 0.13)
			_crate_box(Rect2(0.16, 0.38, 0.6, 0.48))
			_stone(Vector2(0.84, 0.82), 0.12)
		4:
			# a wheelbarrow, heaped
			_stone(Vector2(0.36, 0.34), 0.13)
			_stone(Vector2(0.58, 0.32), 0.12)
			_plank(Vector2(0.18, 0.4), Vector2(0.72, 0.2), 0.1)
			_poly([Vector2(0.1, 0.4), Vector2(0.86, 0.4), Vector2(0.74, 0.7), Vector2(0.2, 0.7)], Color(0.56, 0.74, 1.0))
			_line([Vector2(0.74, 0.62), Vector2(0.96, 0.76)], WOOD_DARK, 1.4)
			_line([Vector2(0.3, 0.7), Vector2(0.3, 0.88)], INK, 1.2)
			_circle(Vector2(0.62, 0.8), 0.1, Color(0.4, 0.36, 0.42))
			_circle(Vector2(0.62, 0.8), 0.035, STONE, false)
		5:
			_crate_box(Rect2(0.08, 0.5, 0.42, 0.4))
			_crate_box(Rect2(0.48, 0.5, 0.42, 0.4))
			_crate_box(Rect2(0.28, 0.16, 0.42, 0.36))
			_plank(Vector2(0.04, 0.48), Vector2(0.4, 0.3), 0.09)
			_stone(Vector2(0.84, 0.42), 0.12)
			_sparkle(Vector2(0.12, 0.18), 0.08)
			_sparkle(Vector2(0.88, 0.16), 0.06)


func _draw_hunt() -> void:
	var colors := [Color(1.0, 0.72, 0.84), Color(0.62, 0.84, 1.0), Color(1.0, 0.9, 0.5)]
	for i in 3:
		_ellipse(Vector2(0.32 + i * 0.18, 0.42 - (0.06 if i == 1 else 0.0)), 0.11, 0.14, colors[i])
	_poly([Vector2(0.1, 0.48), Vector2(0.9, 0.48), Vector2(0.78, 0.88), Vector2(0.22, 0.88)], _col(Color(0.86, 0.64, 0.44)))
	_line([Vector2(0.16, 0.62), Vector2(0.84, 0.62)], INK, 0.7)
	_line([Vector2(0.2, 0.75), Vector2(0.8, 0.75)], INK, 0.7)
	draw_arc(_u(Vector2(0.5, 0.48)), 0.34 * _s, PI, TAU, 20, INK, _w(), true)


# The Snowball Fight: a packed snowball, a blue shade on its underside, a
# glint, and a couple of flakes flying off it.
func _draw_snowball() -> void:
	_circle(Vector2(0.48, 0.54), 0.34, _col(Color(0.97, 0.99, 1.0)))
	draw_arc(_u(Vector2(0.48, 0.54)), 0.25 * _s, 0.2, PI - 0.2, 16, Color(0.66, 0.8, 0.98), _w() * 1.4, true)
	_circle(Vector2(0.37, 0.43), 0.06, WHITE, false)
	for p in [Vector2(0.86, 0.22), Vector2(0.78, 0.1), Vector2(0.92, 0.38)]:
		_circle(p, 0.04, Color(0.8, 0.9, 1.0))


# The Confetti Clash: a ball stuck all over with scraps of coloured paper, a few
# of them flying off it.
func _draw_confetti_ball() -> void:
	_circle(Vector2(0.46, 0.56), 0.34, _col(Color(1.0, 0.95, 0.86)))
	var paper := [Color(1.0, 0.78, 0.24), Color(1.0, 0.46, 0.68), Color(0.36, 0.72, 1.0), Color(0.44, 0.82, 0.56), Color(0.68, 0.52, 1.0)]
	for i in 9:
		var a := float(i) * 2.4 + 0.3
		var at := Vector2(0.46, 0.56) + Vector2.from_angle(a) * 0.25 * sqrt(float(i) / 8.0)
		var d := Vector2.from_angle(a * 1.7) * 0.05
		_line([at - d, at + d], paper[i % paper.size()], 1.5)
	for p: Array in [[Vector2(0.86, 0.24), 0.6, 0], [Vector2(0.72, 0.1), 2.0, 2], [Vector2(0.92, 0.44), 1.3, 1]]:
		var d := Vector2.from_angle(p[1]) * 0.05
		_line([p[0] - d, p[0] + d], paper[p[2]], 1.5)

# Cupid's Arrow: a golden bow drawn, a heart for its arrow's tip.
func _draw_cupid() -> void:
	var curve: Array = []
	for k in 13:
		var u := k / 6.0 - 1.0
		curve.append(Vector2(0.60, 0.40) + Vector2(0.7071, 0.7071) * u * 0.44 + Vector2(-0.7071, 0.7071) * u * u * 0.2)
	_line([curve[0], Vector2(0.2, 0.8), curve[12]], INK, 0.7)
	_line(curve, INK, 3.4)
	_line(curve, _col(Color(1.0, 0.78, 0.32)), 1.7)
	_line([Vector2(0.14, 0.86), Vector2(0.74, 0.26)], INK, 2.2)
	_line([Vector2(0.14, 0.86), Vector2(0.74, 0.26)], _col(Color(0.93, 0.7, 0.5)), 0.9)
	_line([Vector2(0.08, 0.76), Vector2(0.18, 0.82), Vector2(0.24, 0.92)], INK, 1.4)
	_poly(_heart_pts(Vector2(0.78, 0.22), 0.34), _col(Color(1.0, 0.45, 0.6)))


# Frog Hop: a frog's face over a lily pad.
func _draw_frog_hop() -> void:
	_ellipse(Vector2(0.5, 0.82), 0.46, 0.15, _col(Color(0.50, 0.82, 0.44)))
	var skin := _col(Color(0.99, 0.55, 0.45))
	_circle(Vector2(0.30, 0.24), 0.14, skin)
	_circle(Vector2(0.70, 0.24), 0.14, skin)
	_ellipse(Vector2(0.5, 0.50), 0.36, 0.28, skin)
	_circle(Vector2(0.30, 0.24), 0.07, INK, false)
	_circle(Vector2(0.70, 0.24), 0.07, INK, false)
	_line([Vector2(0.32, 0.52), Vector2(0.41, 0.60), Vector2(0.5, 0.62), Vector2(0.59, 0.60), Vector2(0.68, 0.52)], INK, 1.1)


# Butterfly Loop: a butterfly, wings open.
func _draw_butterfly() -> void:
	for s: float in [-1.0, 1.0]:
		_ellipse(Vector2(0.5 + 0.20 * s, 0.70), 0.17, 0.19, _col(Color(1.0, 0.78, 0.56)))
		_ellipse(Vector2(0.5 + 0.25 * s, 0.36), 0.23, 0.22, _col(Color(1.0, 0.62, 0.32)), true, 0.35 * s)
		_circle(Vector2(0.5 + 0.29 * s, 0.33), 0.07, WHITE, false)
		_line([Vector2(0.5, 0.26), Vector2(0.5 + 0.11 * s, 0.06)], INK, 0.9)
	_line([Vector2(0.5, 0.26), Vector2(0.5, 0.82)], INK, 2.6)


# Egg Stack: three painted eggs, one on another, leaning a little.
func _draw_egg_stack() -> void:
	for k in 3:
		var c := Vector2([0.46, 0.56, 0.48][k], [0.80, 0.50, 0.20][k])
		_ellipse(c, 0.20, 0.165, _col([Color(0.50, 0.76, 0.98), Color(1.0, 0.84, 0.42), Color(1.0, 0.58, 0.70)][k]))
		_line([c + Vector2(-0.12, 0.0), c + Vector2(-0.04, -0.05), c + Vector2(0.04, 0.05), c + Vector2(0.12, 0.0)], WHITE, 1.0)


# Basket Rush: a pink egg and a blue one, an arrow out to each side.
func _draw_egg_sort() -> void:
	_poly([Vector2(0.02, 0.22), Vector2(0.20, 0.04), Vector2(0.20, 0.15), Vector2(0.40, 0.15), Vector2(0.40, 0.29), Vector2(0.20, 0.29), Vector2(0.20, 0.40)], _col(Color(1.0, 0.84, 0.42)))
	_poly([Vector2(0.98, 0.22), Vector2(0.80, 0.04), Vector2(0.80, 0.15), Vector2(0.60, 0.15), Vector2(0.60, 0.29), Vector2(0.80, 0.29), Vector2(0.80, 0.40)], _col(Color(1.0, 0.84, 0.42)))
	_ellipse(Vector2(0.27, 0.70), 0.19, 0.25, _col(Color(1.0, 0.55, 0.68)))
	_ellipse(Vector2(0.73, 0.70), 0.19, 0.25, _col(Color(0.42, 0.70, 0.98)))
	_line([Vector2(0.14, 0.70), Vector2(0.23, 0.65), Vector2(0.31, 0.75), Vector2(0.40, 0.70)], WHITE, 1.1)
	for p: Vector2 in [Vector2(0.73, 0.58), Vector2(0.66, 0.74), Vector2(0.80, 0.74)]:
		_circle(p, 0.035, WHITE, false)


# Hat Trick: a tall green hat with a gold buckle.
func _draw_hat() -> void:
	var green := _col(Color(0.30, 0.68, 0.40))
	_poly([Vector2(0.18, 0.12), Vector2(0.82, 0.12), Vector2(0.76, 0.78), Vector2(0.24, 0.78)], green)
	_poly([Vector2(0.21, 0.52), Vector2(0.79, 0.52), Vector2(0.76, 0.74), Vector2(0.24, 0.74)], _col(Color(0.24, 0.20, 0.26)), false)
	_poly([Vector2(0.38, 0.49), Vector2(0.62, 0.49), Vector2(0.62, 0.76), Vector2(0.38, 0.76)], _col(Color(1.0, 0.82, 0.32)))
	_poly([Vector2(0.04, 0.76), Vector2(0.96, 0.76), Vector2(0.92, 0.92), Vector2(0.08, 0.92)], green)


# Four-Leaf Frenzy: a four-leaf clover on its stalk.
func _draw_four_leaf() -> void:
	_line([Vector2(0.5, 0.46), Vector2(0.56, 0.78), Vector2(0.68, 0.96)], INK, 2.2)
	_line([Vector2(0.5, 0.46), Vector2(0.56, 0.78), Vector2(0.68, 0.96)], _col(Color(0.24, 0.56, 0.32)), 0.9)
	for k in 4:
		var d := Vector2.from_angle(TAU * (k + 0.5) / 4.0)
		var leaf: Array = []
		for p: Vector2 in _heart_pts(Vector2.ZERO, 0.42):
			leaf.append(Vector2(0.5, 0.44) + d * 0.25 + p.rotated(d.angle() + PI * 0.5))
		_poly(leaf, _col(Color(0.42, 0.78, 0.40)))


# Candy Heart Catch: candy hearts in a basket.
func _draw_candy_basket() -> void:
	_poly(_heart_pts(Vector2(0.32, 0.36), 0.34), _col(Color(0.62, 0.86, 1.0)))
	_poly(_heart_pts(Vector2(0.68, 0.36), 0.34), _col(Color(1.0, 0.86, 0.5)))
	_poly(_heart_pts(Vector2(0.5, 0.26), 0.38), _col(Color(1.0, 0.55, 0.7)))
	_poly([Vector2(0.08, 0.5), Vector2(0.92, 0.5), Vector2(0.8, 0.92), Vector2(0.2, 0.92)], _col(Color(0.93, 0.7, 0.5)))
	_line([Vector2(0.14, 0.7), Vector2(0.86, 0.7)], INK, 0.7)
	_line([Vector2(0.38, 0.54), Vector2(0.41, 0.9)], INK, 0.7)
	_line([Vector2(0.62, 0.54), Vector2(0.59, 0.9)], INK, 0.7)


# The Dance-Off: a disco ball on its cord, a note each side.
func _draw_disco() -> void:
	_line([Vector2(0.5, 0.02), Vector2(0.5, 0.2)])
	_circle(Vector2(0.5, 0.52), 0.34, _col(Color(0.8, 0.82, 0.96)))
	var paint := [Color(1.0, 0.52, 0.66), Color(0.42, 0.74, 1.0), Color(1.0, 0.8, 0.32), Color(0.5, 0.86, 0.6)]
	for row in 3:
		for c in 4 - absi(row - 1):
			var n := 4 - absi(row - 1)
			var at := Vector2(0.5 + (c - (n - 1) * 0.5) * 0.15, 0.36 + row * 0.16)
			_poly([at + Vector2(-0.055, -0.055), at + Vector2(0.055, -0.055), at + Vector2(0.055, 0.055), at + Vector2(-0.055, 0.055)], WHITE if (row + c) % 3 == 0 else paint[(row * 2 + c) % 4], false)
	for side: Array in [[Vector2(0.1, 0.84), 0], [Vector2(0.86, 0.9), 2]]:
		var foot: Vector2 = side[0]
		_line([foot + Vector2(0.06, 0), foot + Vector2(0.06, -0.24), foot + Vector2(0.15, -0.18)], INK, 1.1)
		_circle(foot, 0.07, _col(paint[side[1]]))

# The Fireworks Show: a fat little rocket on its stick, going up in sparks.
func _draw_rocket() -> void:
	_line([Vector2(0.44, 0.56), Vector2(0.26, 0.95)], Color(0.72, 0.5, 0.34), 2.0)
	_poly([Vector2(0.38, 0.22), Vector2(0.68, 0.36), Vector2(0.5, 0.74), Vector2(0.2, 0.6)], _col(Color(1.0, 0.45, 0.62)))
	_poly([Vector2(0.33, 0.33), Vector2(0.63, 0.47), Vector2(0.57, 0.6), Vector2(0.27, 0.46)], _col(Color(1.0, 0.98, 0.92)))
	_poly([Vector2(0.3, 0.18), Vector2(0.66, 0.04), Vector2(0.76, 0.4)], _col(Color(0.42, 0.7, 1.0)))
	for p: Array in [[Vector2(0.84, 0.66), 0.13, Color(1.0, 0.84, 0.3)], [Vector2(0.68, 0.88), 0.08, Color(0.56, 0.9, 0.62)], [Vector2(0.14, 0.2), 0.09, Color(1.0, 0.84, 0.3)]]:
		_poly(_star_pts(p[0], p[1], float(p[1]) * 0.45), _col(p[2]))


func _draw_tag() -> void:
	var pts := [Vector2(0.14, 0.42), Vector2(0.46, 0.1), Vector2(0.9, 0.1), Vector2(0.9, 0.54), Vector2(0.58, 0.86)]
	_poly(pts, _col(Color(1.0, 0.44, 0.5)))
	_circle(Vector2(0.74, 0.26), 0.06, WHITE)
	_text(Vector2(0.54, 0.52), "%", 0.34, WHITE)


func _draw_mail() -> void:
	_rrect(Rect2(0.1, 0.24, 0.8, 0.54), 0.07, WHITE)
	_poly([Vector2(0.12, 0.27), Vector2(0.88, 0.27), Vector2(0.5, 0.58)], _col(Color(1.0, 0.5, 0.56)))


func _draw_cog() -> void:
	var pts: Array = []
	for i in 48:
		var a := TAU * float(i) / 48.0
		var tooth := 1.0 if (i / 3) % 2 == 0 else 0.0
		pts.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.33 + 0.1 * tooth))
	_poly(pts, _col(Color(0.8, 0.78, 0.92)))
	_circle(Vector2(0.5, 0.5), 0.13, WHITE)


func _draw_home() -> void:
	_poly([Vector2(0.1, 0.5), Vector2(0.5, 0.14), Vector2(0.9, 0.5)], _col(Color(1.0, 0.55, 0.62)))
	_rrect(Rect2(0.22, 0.46, 0.56, 0.4), 0.04, Color(1.0, 0.95, 0.84))
	_rrect(Rect2(0.42, 0.6, 0.16, 0.26), 0.05, Color(0.86, 0.64, 0.44))


func _draw_shop() -> void:
	_poly([Vector2(0.18, 0.34), Vector2(0.82, 0.34), Vector2(0.88, 0.88), Vector2(0.12, 0.88)], _col(Color(0.62, 0.84, 1.0)))
	draw_arc(_u(Vector2(0.5, 0.36)), 0.17 * _s, PI, TAU, 16, INK, _w() * 1.2, true)
	_poly(_heart_pts(Vector2(0.5, 0.62), 0.14), PINK)


func _draw_trophy() -> void:
	var g := _col(GOLD)
	draw_arc(_u(Vector2(0.24, 0.36)), 0.12 * _s, PI * 0.5, PI * 1.5, 12, INK, _w() * 1.3, true)
	draw_arc(_u(Vector2(0.76, 0.36)), 0.12 * _s, -PI * 0.5, PI * 0.5, 12, INK, _w() * 1.3, true)
	_poly([Vector2(0.24, 0.16), Vector2(0.76, 0.16), Vector2(0.7, 0.46), Vector2(0.56, 0.6), Vector2(0.44, 0.6), Vector2(0.3, 0.46)], g)
	_rrect(Rect2(0.42, 0.58, 0.16, 0.14), 0.02, g)
	_rrect(Rect2(0.28, 0.72, 0.44, 0.14), 0.04, Color(0.86, 0.64, 0.44))
	_poly(_star_pts(Vector2(0.5, 0.34), 0.1, 0.045), WHITE, false)


func _draw_clubs() -> void:
	_draw_critter(5, Vector2(0.34, 0.6), 0.24)
	_draw_critter(4, Vector2(0.66, 0.6), 0.24)
	_poly(_heart_pts(Vector2(0.5, 0.24), 0.14), PINK)


func _draw_info() -> void:
	_circle(Vector2(0.5, 0.5), 0.4, _col(Color(0.62, 0.84, 1.0)))
	_text(Vector2(0.5, 0.52), "i", 0.52, INK)


func _draw_lock_at(c: Vector2, scale: float) -> void:
	draw_arc(_u(c + Vector2(0, -0.12 * scale)), 0.16 * scale * _s, PI, TAU, 16, INK, _w() * 1.4 * scale, true)
	_rrect(Rect2(c + Vector2(-0.24, -0.12) * scale, Vector2(0.48, 0.38) * scale), 0.06 * scale, GOLD)
	_circle(c + Vector2(0, 0.05) * scale, 0.05 * scale, INK, false)


func _draw_lock() -> void:
	_draw_lock_at(Vector2(0.5, 0.56), 1.3)


## A rubber stamp standing upright: a round wooden knob, its neck, a wide
## block, and the red rubber pad underneath (the bottom edge, y 0.92).
func _draw_stamp() -> void:
	var wood := Color(0.78, 0.55, 0.35)
	_rrect(Rect2(0.42, 0.3, 0.16, 0.24), 0.04, wood.darkened(0.08))   # neck
	_circle(Vector2(0.5, 0.22), 0.15, wood)   # knob
	_circle(Vector2(0.45, 0.17), 0.04, Color(1, 1, 1, 0.45), false)   # its shine
	_rrect(Rect2(0.14, 0.52, 0.72, 0.26), 0.06, wood)   # block
	_rrect(Rect2(0.1, 0.76, 0.8, 0.16), 0.04, _col(Color(0.9, 0.3, 0.32)))   # rubber


## A yellow pencil lying diagonally, its point at the bottom left (0.12, 0.88),
## so a line drawn by it can end exactly at that corner.
func _draw_pencil() -> void:
	var tip := Vector2(0.12, 0.88)
	var axis := Vector2(0.76, -0.76)
	var n := Vector2(0.5, 0.5).normalized()
	var p := func(t: float, s: float) -> Vector2: return tip + axis * t + n * s
	_poly([p.call(0.78, -0.11), p.call(0.97, -0.11), p.call(0.97, 0.11), p.call(0.78, 0.11)], Color(1.0, 0.6, 0.68))   # eraser
	_poly([p.call(0.7, -0.11), p.call(0.8, -0.11), p.call(0.8, 0.11), p.call(0.7, 0.11)], Color(0.78, 0.78, 0.84))   # ferrule
	_poly([p.call(0.22, -0.11), p.call(0.72, -0.11), p.call(0.72, 0.11), p.call(0.22, 0.11)], _col(GOLD))   # body
	_poly([p.call(0.0, 0.0), p.call(0.22, -0.11), p.call(0.22, 0.11)], Color(0.96, 0.82, 0.62))   # wood
	_poly([p.call(0.0, 0.0), p.call(0.08, -0.04), p.call(0.08, 0.04)], INK, false)   # lead


func _draw_check() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(Color(0.55, 0.85, 0.55)))
	_line([Vector2(0.3, 0.52), Vector2(0.44, 0.66), Vector2(0.7, 0.36)], WHITE, 1.8)


func _draw_close() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(Color(1.0, 0.5, 0.56)))
	_line([Vector2(0.34, 0.34), Vector2(0.66, 0.66)], WHITE, 1.8)
	_line([Vector2(0.66, 0.34), Vector2(0.34, 0.66)], WHITE, 1.8)


func _draw_clock() -> void:
	_rrect(Rect2(0.42, 0.06, 0.16, 0.12), 0.03, _col(Color(0.8, 0.78, 0.92)))
	_circle(Vector2(0.5, 0.56), 0.36, WHITE)
	_line([Vector2(0.5, 0.56), Vector2(0.5, 0.34)], INK, 1.2)
	_line([Vector2(0.5, 0.56), Vector2(0.66, 0.62)], INK, 1.2)


func _draw_crown(c: Vector2, s: float) -> void:
	var pts := [
		c + Vector2(-0.34, 0.18) * s, c + Vector2(-0.38, -0.2) * s, c + Vector2(-0.18, 0.0) * s,
		c + Vector2(0, -0.28) * s, c + Vector2(0.18, 0.0) * s, c + Vector2(0.38, -0.2) * s, c + Vector2(0.34, 0.18) * s,
	]
	_poly(pts, _col(GOLD))
	_circle(c + Vector2(0, 0.06) * s, 0.05 * s, PINK)


func _draw_pause() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(WHITE))
	_rrect(Rect2(0.34, 0.3, 0.1, 0.4), 0.03, INK, false)
	_rrect(Rect2(0.56, 0.3, 0.1, 0.4), 0.03, INK, false)


## An ad: a red play button -- a rounded red screen with a white triangle
## pointing right.
func _draw_ad() -> void:
	_rrect(Rect2(0.08, 0.2, 0.84, 0.6), 0.2, _col(Color(0.93, 0.25, 0.27)))
	_rrect(Rect2(0.16, 0.25, 0.68, 0.09), 0.045, Color(1.0, 0.5, 0.5), false)   # a shine along the top
	_poly([Vector2(0.4, 0.34), Vector2(0.64, 0.5), Vector2(0.4, 0.66)], WHITE)


## No Ads: the ad icon's red play button under a "no" sign -- a dark ring
## with a slash across it, edged in white so it stands off the red.
func _draw_noads() -> void:
	_rrect(Rect2(0.16, 0.28, 0.68, 0.46), 0.16, Color(0.93, 0.25, 0.27))
	_poly([Vector2(0.43, 0.39), Vector2(0.61, 0.51), Vector2(0.43, 0.63)], WHITE)
	var c := _u(Vector2(0.5, 0.51))
	var r := 0.42 * _s
	var a := c + Vector2(-1, -1).normalized() * r
	var b := c + Vector2(1, 1).normalized() * r
	for pass_i in 2:   # white edge first, then the dark sign on top
		var col := WHITE if pass_i == 0 else INK
		var wid := _w() * (3.4 if pass_i == 0 else 2.0)
		draw_arc(c, r, 0.0, TAU, 40, col, wid, true)
		draw_line(a, b, col, wid, true)


func _draw_music() -> void:
	_line([Vector2(0.38, 0.7), Vector2(0.38, 0.2), Vector2(0.74, 0.14), Vector2(0.74, 0.62)], INK, 1.2)
	_ellipse(Vector2(0.3, 0.72), 0.11, 0.08, _col(PINK))
	_ellipse(Vector2(0.66, 0.64), 0.11, 0.08, _col(PINK))


func _draw_sound() -> void:
	_poly([Vector2(0.14, 0.4), Vector2(0.3, 0.4), Vector2(0.5, 0.22), Vector2(0.5, 0.78), Vector2(0.3, 0.6), Vector2(0.14, 0.6)], _col(Color(0.62, 0.84, 1.0)))
	draw_arc(_u(Vector2(0.5, 0.5)), 0.16 * _s, -0.8, 0.8, 10, INK, _w(), true)
	draw_arc(_u(Vector2(0.5, 0.5)), 0.3 * _s, -0.8, 0.8, 10, INK, _w(), true)


func _draw_vibrate() -> void:
	_rrect(Rect2(0.34, 0.14, 0.32, 0.72), 0.06, _col(Color(0.8, 0.78, 0.92)))
	for side in [-1.0, 1.0]:
		_line([Vector2(0.5 + side * 0.26, 0.34), Vector2(0.5 + side * 0.34, 0.42), Vector2(0.5 + side * 0.26, 0.5), Vector2(0.5 + side * 0.34, 0.58)])


func _draw_help() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(Color(1.0, 0.86, 0.5)))
	_text(Vector2(0.5, 0.52), "?", 0.5, INK)


func _draw_plus() -> void:
	_circle(Vector2(0.5, 0.5), 0.42, _col(Color(0.55, 0.85, 0.55)))
	_line([Vector2(0.5, 0.3), Vector2(0.5, 0.7)], WHITE, 1.8)
	_line([Vector2(0.3, 0.5), Vector2(0.7, 0.5)], WHITE, 1.8)


# -- collectibles -----------------------------------------------------------------

## A critter: its sticker, filling a little more than the blob it replaced
## (c/r in unit coordinates, r its body's radius). Locked, a faint shadow of
## it; tinted, the sticker multiplied by the tint.
func _draw_critter(i: int, c: Vector2, r: float) -> void:
	var art := TSProfile.critter_art(clampi(i, 0, TSProfile.CRITTER_COUNT - 1))
	var side := 2.4 * r
	var rect := Rect2(_u(c + Vector2(-0.5 * side, -0.5 * side - 0.15 * r)), Vector2(side, side) * _s)
	var shade := Color(0, 0, 0, 0.3) if silhouette else (tint if tint.a > 0.0 else Color.WHITE)
	draw_texture_rect(art, rect, false, shade)


## An egg: a little egg in one of the egg paints, with a band of pastel pieces.
func _draw_shell(i: int, c: Vector2, r: float) -> void:
	var data: Dictionary = TSProfile.EGG_PAINTS[clampi(i, 0, TSProfile.EGG_PAINT_COUNT - 1)]
	var cap: Color = data["cap"]
	var trim: Color = data["trim"]
	var outline: Array = []
	for k in 40:
		var a := TAU * float(k) / 40.0
		var y := sin(a)
		var width := 0.78 * (1.0 + 0.12 * y)
		outline.append(c + Vector2(cos(a) * r * width, y * r))
	_poly(outline, cap)
	if silhouette:
		return
	# the band of pieces across the middle
	var band: Array = []
	for p in outline:
		var q: Vector2 = p
		band.append(Vector2(q.x, clampf(q.y, c.y - 0.2 * r, c.y + 0.26 * r)))
	draw_colored_polygon(_pts(band), trim)
	var pieces := [Color(1.0, 0.83, 0.36), Color(0.5, 0.86, 0.56), Color(1.0, 0.83, 0.36)]
	for k in 3:
		var x := c.x + (-0.42 + k * 0.3) * r
		_rrect(Rect2(x, c.y - 0.12 * r, 0.24 * r, 0.3 * r), 0.06 * r, pieces[k])
	match i:
		8: # speckles
			for k in 7:
				draw_circle(_u(c + Vector2(sin(k * 2.3) * 0.46, -0.6 + (k % 3) * 0.08) * r), 0.03 * r * _s, INK, true, -1.0, true)
		9: # stars
			for k in 4:
				_poly(_star_pts(c + Vector2(-0.3 + k * 0.2, -0.52 - (k % 2) * 0.16) * r, 0.07 * r, 0.03 * r), Color(1.0, 0.9, 0.5), false)
		11: # sprinkles
			var sprinkle := [Color(0.62, 0.84, 1.0), Color(1, 1, 1), Color(0.56, 0.86, 0.5)]
			for k in 6:
				var p0 := c + Vector2(-0.34 + k * 0.13, -0.5 - (k % 2) * 0.14) * r
				_line([p0, p0 + Vector2(0.05, 0.04) * r], sprinkle[k % 3], 0.9)
	var closed := _pts(outline)
	closed.append(closed[0])
	draw_polyline(closed, INK, _w(), true)
	draw_arc(_u(c + Vector2(-0.3, -0.5) * r), 0.14 * r * _s, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.8), _w() * 0.9, true)


const BADGE_COLORS := [
	Color(1.0, 0.62, 0.72), Color(0.62, 0.84, 1.0), Color(0.62, 0.9, 0.66), Color(1.0, 0.86, 0.5),
	Color(0.8, 0.7, 0.98), Color(1.0, 0.72, 0.56), Color(0.66, 0.92, 0.9), Color(1.0, 0.78, 0.9),
	Color(0.86, 0.9, 0.62), Color(0.76, 0.8, 0.98),
]
const BADGE_EMBLEMS := ["star", "heart", "egg", "flower", "moon", "bolt", "clover", "crown", "leaf", "note"]


## A club badge: a round shield in its colour with an emblem.
func _draw_badge(i: int) -> void:
	i = posmod(i, BADGE_COLORS.size())
	var pts: Array = []
	for k in 40:
		var a := TAU * float(k) / 40.0
		var p := Vector2(0.5, 0.48) + Vector2(cos(a) * 0.4, sin(a) * 0.4)
		if sin(a) > 0.3:
			p.y += (sin(a) - 0.3) * 0.12
		pts.append(p)
	_poly(pts, BADGE_COLORS[i])
	var c := Vector2(0.5, 0.5)
	match BADGE_EMBLEMS[i]:
		"star": _poly(_star_pts(c, 0.2, 0.09), WHITE)
		"heart": _poly(_heart_pts(c, 0.18), WHITE)
		"egg": _ellipse(c, 0.14, 0.19, WHITE)
		"flower":
			for k in 5:
				var a2 := TAU * float(k) / 5.0
				_circle(c + Vector2(cos(a2), sin(a2)) * 0.11, 0.08, WHITE)
			_circle(c, 0.06, Color(1.0, 0.86, 0.4))
		"moon":
			_circle(c, 0.18, WHITE)
			_circle(c + Vector2(0.09, -0.06), 0.15, BADGE_COLORS[i], false)
		"bolt": _poly([Vector2(0.54, 0.26), Vector2(0.36, 0.54), Vector2(0.5, 0.54), Vector2(0.44, 0.76), Vector2(0.64, 0.44), Vector2(0.5, 0.44)], WHITE)
		"clover":
			for k in 4:
				var a3 := PI * 0.5 * float(k) + PI * 0.25
				_circle(c + Vector2(cos(a3), sin(a3)) * 0.09, 0.08, WHITE)
		"crown": _draw_crown(c + Vector2(0, 0.02), 0.6)
		"leaf": _ellipse(c, 0.2, 0.11, WHITE, true, -0.6)
		"note":
			_line([Vector2(0.46, 0.64), Vector2(0.46, 0.3), Vector2(0.62, 0.34)], WHITE, 1.4)
			_ellipse(Vector2(0.4, 0.64), 0.08, 0.06, WHITE)


## Milky: the little creature sealed in every egg -- a soft, milky-white,
## slightly bottom-heavy blob with big shiny eyes, pink cheeks and a smile,
## drawn as it was before the sticker critters came. c/r in unit coordinates.
const MILKY := Color(1.0, 0.97, 0.93)

## Which egg critter a "milky" icon is: its index 1-3 is TSCreature.KINDS 0-2
## (small, middle, big: their colour, face patch and sprout, ears or horns);
## 0 is the classic white Milky.
func _milky_kind() -> int:
	return index - 1 if index >= 1 and index <= TSCreature.KINDS.size() else -1


## A kind's ears or horns, drawn before the body so it overlaps their roots.
func _milky_back(c: Vector2, r: float, kind: int) -> void:
	var body: Color = TSCreature.KINDS[kind]["body"]
	match str(TSCreature.KINDS[kind]["extra"]):
		"ears":
			for side in [-1.0, 1.0]:
				var at := c + Vector2(side * 0.5, -0.88) * r
				_ellipse(at, 0.2 * r, 0.44 * r, _col(body), true, side * 0.28)
				if not silhouette:
					_ellipse(at + Vector2(0, 0.06) * r, 0.1 * r, 0.28 * r, TSCreature.INNER_EAR, false, side * 0.28)
		"horns":
			for side in [-1.0, 1.0]:
				# Plump, rounded horns, tipped outward.
				var at := c + Vector2(side * 0.52, -0.92) * r
				_ellipse(at, 0.17 * r, 0.32 * r, _col(TSCreature.HORN), true, side * 0.45)
				if not silhouette:
					_ellipse(at + Vector2(-side * 0.04, -0.1) * r, 0.05 * r, 0.1 * r, Color(1, 1, 1, 0.7), false, side * 0.45)


## A kind's sprout, over the top of the head.
func _milky_front(c: Vector2, r: float, kind: int) -> void:
	if str(TSCreature.KINDS[kind]["extra"]) != "sprout":
		return
	var root := c + Vector2(0, -0.9) * r
	var top := c + Vector2(0, -1.2) * r
	_line([root, top], TSCreature.LEAF.darkened(0.2), 1.2)
	for side in [-1.0, 1.0]:
		_ellipse(top + Vector2(side * 0.2, -0.04) * r, 0.22 * r, 0.1 * r, _col(TSCreature.LEAF), true, -side * 0.5)


func _draw_milky(c: Vector2, r: float, sad := false) -> void:
	var kind := _milky_kind()
	var body: Color = TSCreature.KINDS[kind]["body"] if kind >= 0 else (tint if tint.a > 0.0 else MILKY)
	if kind >= 0:
		_milky_back(c, r, kind)
	var pts: Array = []
	for k in 40:
		var a := TAU * float(k) / 40.0
		var rr := r * (1.0 + 0.06 * sin(a))
		pts.append(c + Vector2(cos(a) * rr * 1.06, sin(a) * rr * 0.94))
	_poly(pts, body)
	if silhouette:
		return
	if kind >= 0:
		# The lighter face patch, as on the critter in the egg.
		_ellipse(c + Vector2(0, 0.1) * r, 0.66 * r, 0.5 * r, body.lightened(0.5), false)
	# A soft shine on the upper left.
	_ellipse(c + Vector2(-0.42, -0.5) * r, 0.2 * r, 0.11 * r, Color(1, 1, 1, 0.75), false, -0.6)
	var eye_y := -0.06 * r
	if sad:
		_milky_sad_face(c, r)
		if kind >= 0:
			_milky_front(c, r, kind)
		return
	for side in [-1.0, 1.0]:
		var e := c + Vector2(side * 0.34 * r, eye_y)
		_ellipse(e, 0.15 * r, 0.19 * r, INK, false)
		draw_circle(_u(e + Vector2(-0.05, -0.07) * r), 0.06 * r * _s, WHITE, true, -1.0, true)
		draw_circle(_u(e + Vector2(0.05, 0.06) * r), 0.028 * r * _s, WHITE, true, -1.0, true)
		_ellipse(c + Vector2(side * 0.6 * r, 0.22 * r), 0.13 * r, 0.07 * r, Color(1.0, 0.58, 0.68, 0.8), false)
	draw_arc(_u(c + Vector2(0, 0.14) * r), 0.1 * r * _s, 0.25, PI - 0.25, 12, INK, _w() * 0.8, true)
	if kind >= 0:
		_milky_front(c, r, kind)


## A sad face: eyes looking down under worried brows, a tear, a wobbly frown.
func _milky_sad_face(c: Vector2, r: float) -> void:
	for side in [-1.0, 1.0]:
		var e := c + Vector2(side * 0.34 * r, 0.0)
		_ellipse(e, 0.14 * r, 0.16 * r, INK, false)
		draw_circle(_u(e + Vector2(-0.04, -0.05) * r), 0.05 * r * _s, WHITE, true, -1.0, true)
		_line([e + Vector2(-side * 0.18, -0.34) * r, e + Vector2(side * 0.14, -0.22) * r], INK, 0.7)
		_ellipse(c + Vector2(side * 0.6 * r, 0.24 * r), 0.12 * r, 0.06 * r, Color(1.0, 0.58, 0.68, 0.6), false)
	draw_arc(_u(c + Vector2(0, 0.34) * r), 0.12 * r * _s, PI + 0.4, TAU - 0.4, 12, INK, _w() * 0.8, true)
	# A tear rolling down one cheek.
	_poly([c + Vector2(0.4, 0.12) * r, c + Vector2(0.48, 0.3) * r, c + Vector2(0.4, 0.36) * r, c + Vector2(0.32, 0.3) * r], Color(0.56, 0.8, 1.0), false)


## The win card's Milky: free at last -- standing on its own two feet, arms
## flung up, on a soft shadow, with sparkles all round.
func _draw_milky_rescued() -> void:
	var c := Vector2(0.5, 0.5)
	var r := 0.31
	var kind := _milky_kind()
	var body: Color = TSCreature.KINDS[kind]["body"] if kind >= 0 else MILKY
	_ellipse(Vector2(0.5, 0.86), 0.24, 0.045, Color(INK, 0.14), false)   # its shadow
	# Feet, then arms flung up and out, behind the body.
	for side in [-1.0, 1.0]:
		_ellipse(c + Vector2(side * 0.15, 0.31), 0.08, 0.05, body.darkened(0.08), true)
		_ellipse(c + Vector2(side * 0.37, -0.06), 0.06, 0.13, body, true, side * 1.0)
	_draw_milky(c, r)
	# Sparkles.
	_sparkle(Vector2(0.1, 0.42), 0.09, Color(1.0, 0.82, 0.3))
	_sparkle(Vector2(0.9, 0.5), 0.08, Color(1.0, 0.82, 0.3))
	_sparkle(Vector2(0.84, 0.12), 0.06, Color(1.0, 0.6, 0.76))
	_sparkle(Vector2(0.15, 0.14), 0.055, Color(0.56, 0.8, 1.0))


## The Battle Pass in the Christmas season: a little Christmas tree -- three
## tiers of pine with bright baubles and a gold star on top.
func _draw_pass_tree() -> void:
	var pine := _col(Color(0.3, 0.68, 0.42))
	_poly([Vector2(0.44, 0.82), Vector2(0.56, 0.82), Vector2(0.56, 0.94), Vector2(0.44, 0.94)], Color(0.6, 0.4, 0.27))
	for k in 3:
		var top := 0.16 + 0.2 * k
		var bottom := 0.44 + 0.2 * k
		var wide := 0.2 + 0.08 * k
		_poly([Vector2(0.5, top), Vector2(0.5 + wide, bottom), Vector2(0.5 - wide, bottom)], pine if k != 1 else pine.darkened(0.12))
	if silhouette:
		return
	var baubles := [[Vector2(0.42, 0.42), Color(1.0, 0.36, 0.42)], [Vector2(0.6, 0.6), Color(1.0, 0.84, 0.36)],
		[Vector2(0.38, 0.72), Color(0.56, 0.78, 1.0)], [Vector2(0.64, 0.8), Color(1.0, 0.36, 0.42)], [Vector2(0.52, 0.66), Color(0.96, 0.96, 1.0)]]
	for b in baubles:
		_circle(b[0], 0.045, b[1])
	_poly(_star_pts(Vector2(0.5, 0.13), 0.12, 0.055), Color(1.0, 0.84, 0.3))


## The Battle Pass at New Year's: a firework bursting -- rays of colour flying
## out from a gold star, each ending in a spark.
func _draw_pass_firework() -> void:
	var c := Vector2(0.5, 0.5)
	var colours := [Color(1.0, 0.5, 0.66), Color(1.0, 0.84, 0.36), Color(0.56, 0.8, 1.0), Color(0.62, 0.92, 0.66)]
	for k in 8:
		var a := TAU * float(k) / 8.0 - PI / 8.0
		var dir := Vector2(cos(a), sin(a))
		var col: Color = colours[k % colours.size()]
		_line([c + dir * 0.17, c + dir * 0.34], _col(col) if not silhouette else _col(GOLD), 1.6)
		_circle(c + dir * 0.4, 0.05, col)
	_poly(_star_pts(c, 0.16, 0.07), _col(Color(1.0, 0.84, 0.3)))


## The Battle Pass on Valentine's: a heart with a shine, Cupid's gold arrow
## through it.
func _draw_pass_heart() -> void:
	if not silhouette:
		_line([Vector2(0.12, 0.8), Vector2(0.88, 0.22)], Color(0.86, 0.62, 0.2), 1.4)
	var pts: Array = []
	for k in 32:
		var t := TAU * float(k) / 32.0
		pts.append(Vector2(0.5, 0.52) + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * 0.022)
	_poly(pts, _col(Color(1.0, 0.4, 0.54)))
	if silhouette:
		return
	_ellipse(Vector2(0.37, 0.38), 0.07, 0.045, Color(1, 1, 1, 0.65), false, -0.6)
	_poly([Vector2(0.88, 0.22), Vector2(0.8, 0.22), Vector2(0.86, 0.3)], Color(1.0, 0.84, 0.36))


## The critters' ship, nose up: the pink hull with its blue stripe, a porthole,
## cream fins and a little flame.
func _draw_ship_icon() -> void:
	_poly([Vector2(0.42, 0.78), Vector2(0.5, 0.96), Vector2(0.58, 0.78)], Color(1.0, 0.6, 0.3))
	_poly([Vector2(0.34, 0.56), Vector2(0.2, 0.8), Vector2(0.36, 0.76)], Color(1.0, 0.97, 0.9))
	_poly([Vector2(0.66, 0.56), Vector2(0.8, 0.8), Vector2(0.64, 0.76)], Color(1.0, 0.97, 0.9))
	var hull: Array = []
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		hull.append(Vector2(0.5 + cos(a) * 0.17, 0.36 + sin(a) * 0.3))
	hull.append(Vector2(0.67, 0.78))
	hull.append(Vector2(0.33, 0.78))
	_poly(hull, _col(Color(1.0, 0.74, 0.82)))
	if silhouette:
		return
	_line([Vector2(0.6, 0.2), Vector2(0.6, 0.76)], Color(0.62, 0.8, 1.0), 1.4)
	_circle(Vector2(0.48, 0.42), 0.08, Color(0.62, 0.84, 1.0))


# -- stickers (TSStickers) -------------------------------------------------------
# Round die-cut stickers: a white rim, a face or a thing in the middle.

func _sticker_face(c: Vector2, r: float, skin: Color) -> void:
	_circle(c, r, _col(skin))


func _draw_sticker(id: String) -> void:
	_circle(Vector2(0.5, 0.5), 0.47, WHITE)
	var c := Vector2(0.5, 0.52)
	match id:
		"angry":
			_sticker_face(c, 0.36, Color(1.0, 0.45, 0.4))
			_line([Vector2(0.3, 0.38), Vector2(0.44, 0.46)], INK, 1.4)
			_line([Vector2(0.7, 0.38), Vector2(0.56, 0.46)], INK, 1.4)
			_circle(Vector2(0.39, 0.52), 0.035, INK, false)
			_circle(Vector2(0.61, 0.52), 0.035, INK, false)
			_line([Vector2(0.38, 0.7), Vector2(0.5, 0.64), Vector2(0.62, 0.7)], INK, 1.3)
			_line([Vector2(0.74, 0.14), Vector2(0.8, 0.2), Vector2(0.74, 0.24), Vector2(0.82, 0.3)], INK, 1.0)
		"sad":
			_sticker_face(c, 0.36, Color(0.6, 0.78, 1.0))
			_line([Vector2(0.3, 0.44), Vector2(0.43, 0.39)], INK, 1.2)
			_line([Vector2(0.7, 0.44), Vector2(0.57, 0.39)], INK, 1.2)
			_circle(Vector2(0.39, 0.52), 0.035, INK, false)
			_circle(Vector2(0.61, 0.52), 0.035, INK, false)
			_line([Vector2(0.4, 0.71), Vector2(0.5, 0.66), Vector2(0.6, 0.71)], INK, 1.3)
			_poly([Vector2(0.33, 0.55), Vector2(0.36, 0.61), Vector2(0.33, 0.64), Vector2(0.3, 0.61)], _col(Color(0.82, 0.94, 1.0)))
		"congrats":
			_sticker_face(c + Vector2(0, 0.04), 0.33, GOLD)
			_poly([Vector2(0.38, 0.3), Vector2(0.5, 0.04), Vector2(0.62, 0.3)], _col(PINK))
			_circle(Vector2(0.5, 0.05), 0.04, _col(Color(0.62, 0.84, 1.0)))
			_line([Vector2(0.36, 0.52), Vector2(0.41, 0.48), Vector2(0.46, 0.52)], INK, 1.2)
			_line([Vector2(0.54, 0.52), Vector2(0.59, 0.48), Vector2(0.64, 0.52)], INK, 1.2)
			_poly([Vector2(0.36, 0.6), Vector2(0.64, 0.6), Vector2(0.5, 0.76)], _col(Color(0.96, 0.42, 0.48)))
			for p in [[Vector2(0.16, 0.3), PINK], [Vector2(0.84, 0.32), Color(0.62, 0.84, 1.0)], [Vector2(0.14, 0.66), Color(0.58, 0.87, 0.64)], [Vector2(0.86, 0.7), PINK]]:
				_circle(p[0], 0.035, _col(p[1]), false)
		"jolly":
			_sticker_face(c + Vector2(0, 0.06), 0.31, Color(1.0, 0.86, 0.76))
			_poly([Vector2(0.22, 0.38), Vector2(0.5, 0.06), Vector2(0.82, 0.3), Vector2(0.78, 0.38)], _col(Color(0.92, 0.3, 0.32)))
			_rrect(Rect2(0.2, 0.34, 0.62, 0.1), 0.05, _col(WHITE))
			_circle(Vector2(0.84, 0.3), 0.06, _col(WHITE))
			_circle(Vector2(0.41, 0.54), 0.03, INK, false)
			_circle(Vector2(0.59, 0.54), 0.03, INK, false)
			_ellipse(Vector2(0.5, 0.76), 0.2, 0.1, _col(WHITE))
			_line([Vector2(0.42, 0.66), Vector2(0.5, 0.7), Vector2(0.58, 0.66)], INK, 1.2)
		"snowman":
			_sticker_face(c, 0.34, Color(0.97, 0.98, 1.0))
			_circle(Vector2(0.4, 0.46), 0.035, INK, false)
			_circle(Vector2(0.6, 0.46), 0.035, INK, false)
			_poly([Vector2(0.5, 0.54), Vector2(0.72, 0.58), Vector2(0.5, 0.6)], _col(Color(1.0, 0.6, 0.25)))
			for x in [0.4, 0.47, 0.54, 0.61]:
				_circle(Vector2(x, 0.7 - absf(x - 0.5) * 0.3), 0.018, INK, false)
			_rrect(Rect2(0.3, 0.14, 0.4, 0.08), 0.02, _col(INK.lightened(0.2)))
			_rrect(Rect2(0.37, 0.0, 0.26, 0.16), 0.03, _col(INK.lightened(0.2)))
		"gift":
			_rrect(Rect2(0.22, 0.4, 0.56, 0.4), 0.05, _col(Color(0.58, 0.87, 0.64)))
			_rrect(Rect2(0.18, 0.3, 0.64, 0.14), 0.04, _col(Color(0.58, 0.87, 0.64)))
			_rrect(Rect2(0.45, 0.3, 0.1, 0.5), 0.0, _col(Color(0.92, 0.3, 0.32)))
			_ellipse(Vector2(0.4, 0.24), 0.1, 0.07, _col(Color(0.92, 0.3, 0.32)), true, -0.4)
			_ellipse(Vector2(0.6, 0.24), 0.1, 0.07, _col(Color(0.92, 0.3, 0.32)), true, 0.4)
		"cocoa":
			_rrect(Rect2(0.24, 0.38, 0.4, 0.42), 0.08, _col(PINK))
			draw_arc(_u(Vector2(0.66, 0.56)), 0.1 * _s, -PI * 0.5, PI * 0.5, 16, INK, _w() * 1.3, true)
			_ellipse(Vector2(0.44, 0.4), 0.2, 0.05, _col(Color(0.55, 0.36, 0.28)))
			for x in [0.36, 0.48]:
				_line([Vector2(x, 0.32), Vector2(x + 0.03, 0.24), Vector2(x, 0.16)], INK.lightened(0.4), 1.0)
			_circle(Vector2(0.44, 0.6), 0.05, _col(WHITE), false)
		"party":
			# A grinning face in a striped party hat, a blower out the side.
			_sticker_face(c + Vector2(0, 0.08), 0.3, Color(0.86, 0.74, 1.0))
			_poly([Vector2(0.34, 0.34), Vector2(0.5, 0.02), Vector2(0.66, 0.34)], _col(Color(1.0, 0.84, 0.36)))
			_line([Vector2(0.4, 0.22), Vector2(0.6, 0.26)], _col(Color(1.0, 0.5, 0.66)), 1.2)
			_circle(Vector2(0.5, 0.04), 0.045, _col(Color(1.0, 0.5, 0.66)), false)
			_line([Vector2(0.38, 0.54), Vector2(0.42, 0.5), Vector2(0.46, 0.54)], INK, 1.2)
			_line([Vector2(0.54, 0.54), Vector2(0.58, 0.5), Vector2(0.62, 0.54)], INK, 1.2)
			_line([Vector2(0.56, 0.68), Vector2(0.84, 0.62)], _col(Color(0.56, 0.8, 1.0)), 2.0)
			_circle(Vector2(0.86, 0.62), 0.035, _col(Color(1.0, 0.84, 0.36)), false)
			for p in [[Vector2(0.18, 0.3), PINK], [Vector2(0.84, 0.28), Color(0.58, 0.87, 0.64)], [Vector2(0.2, 0.78), Color(1.0, 0.84, 0.36)]]:
				_circle(p[0], 0.03, _col(p[1]), false)
		"midnight":
			# A clock at twelve, both hands straight up, a sparkle on each side.
			_sticker_face(c, 0.33, Color(0.98, 0.95, 0.86))
			for k in 12:
				var a := TAU * float(k) / 12.0
				_circle(c + Vector2(sin(a), -cos(a)) * 0.26, 0.016 if k % 3 != 0 else 0.026, INK, false)
			_line([c, c + Vector2(0, -0.2)], INK, 1.6)
			_line([c + Vector2(0.02, 0), c + Vector2(0.02, -0.13)], _col(Color(1.0, 0.5, 0.66)), 1.6)
			_circle(c, 0.035, _col(GOLD), false)
			_poly(_star_pts(Vector2(0.13, 0.2), 0.11, 0.05), _col(GOLD))
			_poly(_star_pts(Vector2(0.87, 0.8), 0.1, 0.045), _col(Color(0.56, 0.8, 1.0)))
		"cheers":
			# Two glasses of fizz clinking, a spark where they touch.
			for side: float in [-1.0, 1.0]:
				var base := Vector2(0.5 + side * 0.17, 0.5)
				var tilt := side * 0.25
				var bowl := [Vector2(-0.12, -0.18), Vector2(0.12, -0.18), Vector2(0.06, 0.1), Vector2(-0.06, 0.1)]
				var pts: Array = []
				for q in bowl:
					pts.append(base + (q as Vector2).rotated(tilt))
				_poly(pts, _col(Color(1.0, 0.86, 0.42)))
				_line([base + Vector2(0, 0.1).rotated(tilt), base + Vector2(0, 0.3).rotated(tilt)], INK, 1.2)
				_line([base + Vector2(-0.08, 0.3).rotated(tilt), base + Vector2(0.08, 0.3).rotated(tilt)], INK, 1.2)
				_circle(base + Vector2(-0.03, -0.06).rotated(tilt), 0.02, _col(WHITE), false)
				_circle(base + Vector2(0.03, 0.02).rotated(tilt), 0.016, _col(WHITE), false)
			_poly(_star_pts(Vector2(0.5, 0.17), 0.14, 0.065), _col(Color(1.0, 0.5, 0.66)))
		"boom":
			# A firework bursting: coloured rays from a gold star, a spark on each.
			var colours := [Color(1.0, 0.5, 0.66), Color(1.0, 0.84, 0.36), Color(0.56, 0.8, 1.0), Color(0.62, 0.92, 0.66)]
			for k in 10:
				var a := TAU * float(k) / 10.0
				var dir := Vector2(cos(a), sin(a))
				var col: Color = colours[k % colours.size()]
				_line([c + dir * 0.14, c + dir * 0.3], _col(col), 1.5)
				_circle(c + dir * 0.36, 0.045, _col(col), false)
			_poly(_star_pts(c, 0.17, 0.08), _col(GOLD))
		"love":
			_sticker_face(c, 0.32, Color(1.0, 0.62, 0.72))
			_poly([Vector2(0.38, 0.42), Vector2(0.5, 0.28), Vector2(0.62, 0.42), Vector2(0.5, 0.7)], _col(Color(0.95, 0.3, 0.42)))
			_circle(Vector2(0.4, 0.55), 0.03, INK, false)
			_circle(Vector2(0.6, 0.55), 0.03, INK, false)
		"rose":
			for k in 5:
				_circle(c + Vector2(cos(TAU * k / 5.0), sin(TAU * k / 5.0)) * 0.12, 0.1, _col(Color(0.9, 0.28, 0.4)))
			_circle(c, 0.06, _col(Color(0.98, 0.8, 0.35)))
			_line([Vector2(0.5, 0.62), Vector2(0.5, 0.9)], _col(Color(0.3, 0.6, 0.35)), 1.4)
		"lucky":
			for k in 3:
				var a := -PI * 0.5 + TAU * float(k) / 3.0
				_circle(c + Vector2(cos(a), sin(a)) * 0.12, 0.1, _col(Color(0.2, 0.65, 0.35)))
			_circle(c, 0.05, _col(Color(0.55, 0.85, 0.4)))
		"rainbow":
			for i in 4:
				draw_arc(_u(Vector2(0.5, 0.72)), (0.28 - i * 0.05) * _s, PI, TAU, 16, [Color(0.9, 0.3, 0.35), Color(0.95, 0.75, 0.3), Color(0.3, 0.7, 0.4), Color(0.35, 0.55, 0.9)][i], _w() * 1.2, true)
		"hop":
			_sticker_face(c + Vector2(0, 0.06), 0.28, Color(0.98, 0.86, 0.75))
			_ellipse(Vector2(0.32, 0.28), 0.08, 0.14, _col(Color(0.98, 0.7, 0.75)))
			_ellipse(Vector2(0.68, 0.28), 0.08, 0.14, _col(Color(0.98, 0.7, 0.75)))
			_circle(Vector2(0.42, 0.55), 0.03, INK, false)
			_circle(Vector2(0.58, 0.55), 0.03, INK, false)
		"basket":
			_poly([Vector2(0.28, 0.4), Vector2(0.72, 0.4), Vector2(0.64, 0.82), Vector2(0.36, 0.82)], _col(Color(0.72, 0.48, 0.28)))
			_circle(Vector2(0.42, 0.36), 0.07, _col(Color(0.95, 0.55, 0.7)))
			_circle(Vector2(0.58, 0.34), 0.07, _col(Color(0.55, 0.8, 0.95)))
			draw_arc(_u(Vector2(0.5, 0.4)), 0.16 * _s, PI, TAU, 12, INK, _w(), true)
		"leafy":
			_poly([Vector2(0.5, 0.12), Vector2(0.82, 0.55), Vector2(0.5, 0.88), Vector2(0.18, 0.55)], _col(Color(0.25, 0.62, 0.32)))
			_line([Vector2(0.5, 0.2), Vector2(0.5, 0.82)], _col(Color(0.15, 0.4, 0.2)), 1.0)
		"mama":
			_sticker_face(c + Vector2(0, 0.04), 0.3, Color(0.55, 0.38, 0.28))
			_circle(Vector2(0.32, 0.32), 0.1, _col(Color(0.55, 0.38, 0.28)))
			_circle(Vector2(0.68, 0.32), 0.1, _col(Color(0.55, 0.38, 0.28)))
			_ellipse(Vector2(0.5, 0.62), 0.1, 0.06, _col(Color(0.95, 0.8, 0.7)))
		_:
			_sticker_face(c, 0.36, GOLD)


## A Pass Ticket: a golden ticket, notched at the ends, a star in the middle.
func _draw_ticket() -> void:
	var pts: Array = []
	for k in 7:   # the left end, bitten in
		var a := -PI * 0.5 + PI * float(k) / 6.0
		pts.append(Vector2(0.1, 0.5) + Vector2(cos(a), sin(a)) * 0.08)
	pts.reverse()
	pts = [Vector2(0.1, 0.24)] + pts + [Vector2(0.1, 0.76), Vector2(0.9, 0.76)]
	for k in 7:   # and the right
		var a := PI * 0.5 + PI * float(k) / 6.0
		pts.append(Vector2(0.9, 0.5) + Vector2(cos(a), sin(a)) * 0.08)
	pts.append(Vector2(0.9, 0.24))
	_poly(pts, _col(GOLD))
	if silhouette:
		return
	_line([Vector2(0.3, 0.3), Vector2(0.3, 0.7)], Color(INK, 0.35), 0.7)
	_line([Vector2(0.7, 0.3), Vector2(0.7, 0.7)], Color(INK, 0.35), 0.7)
	_poly(_star_pts(Vector2(0.5, 0.51), 0.15, 0.07), Color(1.0, 0.55, 0.7))


## A Tier Skip: a lilac badge with two chevrons pointing up.
func _draw_tier_skip() -> void:
	_rrect(Rect2(0.16, 0.12, 0.68, 0.76), 0.16, _col(Color(0.78, 0.64, 1.0)))
	if silhouette:
		return
	for y in [0.36, 0.56]:
		_line([Vector2(0.32, y + 0.12), Vector2(0.5, y), Vector2(0.68, y + 0.12)], WHITE, 1.8)
