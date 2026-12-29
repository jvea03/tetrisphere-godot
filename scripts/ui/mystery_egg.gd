class_name TSMysteryEgg
extends RefCounted

## Pastel-and-ink art and cards for Tomorrow's Mystery Egg, the day-2 hook.
## Reward chips always read TSInbox.welcome_back_gifts() / WELCOME_BACK so the
## pictures match the gift the Inbox actually pays.


static func gift_rewards() -> Dictionary:
	for m: Dictionary in TSInbox.welcome_back_gifts():
		var rewards: Dictionary = m.get("rewards", {})
		if not rewards.is_empty():
			return rewards
	return TSInbox.WELCOME_BACK.duplicate()


static func egg_art(size: float, cracked := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		_draw_mystery_egg(c, size, cracked))
	return c


static func _draw_mystery_egg(ci: CanvasItem, s: float, cracked: bool) -> void:
	var ink := TSUI.INK
	var lw := maxf(2.4, s * 0.042)
	var cx := s * 0.5
	var cy := s * 0.56
	var rx := s * 0.30
	var ry := s * 0.36

	if cracked:
		var glow_c := Vector2(cx, cy - ry * 0.08)
		ci.draw_circle(glow_c, s * 0.44, Color(1.0, 0.90, 0.45, 0.34), true, -1.0, true)
		for k in 8:
			var ang := -PI * 0.92 + float(k) * (PI * 0.84 / 7.0)
			var p0 := glow_c + Vector2.from_angle(ang) * (s * 0.14)
			var p1 := glow_c + Vector2.from_angle(ang) * (s * 0.46)
			ci.draw_line(p0, p1, Color(1.0, 0.84, 0.28, 0.72), maxf(2.5, s * 0.036), true)

	var sh := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		sh.append(Vector2(cx + cos(a) * rx * 0.92, s * 0.91 + sin(a) * s * 0.055))
	ci.draw_colored_polygon(sh, Color(ink, 0.14))

	if not cracked:
		var pts := _egg_poly(Vector2(cx, cy), rx, ry, 36)
		ci.draw_colored_polygon(pts, Color(1.0, 0.95, 0.82))

		var shade := PackedVector2Array()
		for i in range(0, 19):
			var a := -0.15 + PI * 1.15 * float(i) / 18.0
			var w := rx * (0.94 if sin(a) > 0.0 else 0.84)
			shade.append(Vector2(cx + cos(a) * w, cy + sin(a) * ry * 0.95))
		shade.append(Vector2(cx + rx * 0.15, cy + ry * 0.25))
		ci.draw_colored_polygon(shade, Color(1.0, 0.86, 0.52, 0.36))

		var rw := rx * 0.28
		var vrib := PackedVector2Array([
			Vector2(cx - rw, cy - ry * 0.96),
			Vector2(cx + rw, cy - ry * 0.96),
			Vector2(cx + rw, cy + ry * 0.96),
			Vector2(cx - rw, cy + ry * 0.96),
		])
		ci.draw_colored_polygon(vrib, TSUI.PINK)
		ci.draw_line(vrib[0], vrib[3], ink, lw * 0.72, true)
		ci.draw_line(vrib[1], vrib[2], ink, lw * 0.72, true)

		var rh := ry * 0.21
		var hrib := PackedVector2Array([
			Vector2(cx - rx * 0.98, cy - rh + ry * 0.04),
			Vector2(cx + rx * 0.98, cy - rh + ry * 0.04),
			Vector2(cx + rx * 0.98, cy + rh + ry * 0.04),
			Vector2(cx - rx * 0.98, cy + rh + ry * 0.04),
		])
		ci.draw_colored_polygon(hrib, TSUI.PINK)
		ci.draw_line(hrib[0], hrib[1], ink, lw * 0.72, true)
		ci.draw_line(hrib[3], hrib[2], ink, lw * 0.72, true)

		var hl := PackedVector2Array()
		for i in 12:
			var a := TAU * float(i) / 12.0
			hl.append(Vector2(cx - rx * 0.44 + cos(a) * rx * 0.14, cy - ry * 0.42 + sin(a) * ry * 0.20))
		ci.draw_colored_polygon(hl, Color(1.0, 1.0, 1.0, 0.72))

		var outline := pts.duplicate()
		outline.append(pts[0])
		ci.draw_polyline(outline, ink, lw, true)

		var br := s * 0.125
		var bc := Vector2(cx, cy + ry * 0.04)
		ci.draw_circle(bc, br + lw * 0.55, ink, true, -1.0, true)
		ci.draw_circle(bc, br, TSUI.GOLD, true, -1.0, true)
		var font := TSToon.hand_font()
		var fsz := maxi(14, int(round(s * 0.18)))
		var qsz := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		ci.draw_string(font, bc + Vector2(-qsz.x * 0.5, qsz.y * 0.30), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, ink)
		_draw_bow(ci, Vector2(cx, cy - ry * 0.92), s * 0.22, lw)
	else:
		var zig_y := cy + ry * 0.02
		var zig := PackedVector2Array([
			Vector2(cx - rx * 0.96, zig_y),
			Vector2(cx - rx * 0.48, zig_y + ry * 0.20),
			Vector2(cx, zig_y - ry * 0.12),
			Vector2(cx + rx * 0.46, zig_y + ry * 0.18),
			Vector2(cx + rx * 0.96, zig_y - ry * 0.04),
		])
		var bot := PackedVector2Array()
		for p in zig:
			bot.append(p)
		for i in range(1, 18):
			var a := PI * float(i) / 18.0
			bot.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
		ci.draw_colored_polygon(bot, Color(1.0, 0.95, 0.82))
		var brw := rx * 0.26
		var brib := PackedVector2Array([
			Vector2(cx - brw, zig_y + ry * 0.06),
			Vector2(cx + brw, zig_y + ry * 0.06),
			Vector2(cx + brw, cy + ry * 0.94),
			Vector2(cx - brw, cy + ry * 0.94),
		])
		ci.draw_colored_polygon(brib, TSUI.PINK)
		var bot_out := bot.duplicate()
		bot_out.append(bot[0])
		ci.draw_polyline(bot_out, ink, lw, true)

		var lift := Vector2(-s * 0.05, -s * 0.16)
		var tilt := -0.28
		var top_pts := PackedVector2Array()
		for i in range(18, 37):
			var a := TAU * float(i) / 36.0
			var w := rx * (0.86 if sin(a) < -0.35 else 0.98)
			var local := Vector2(cos(a) * w, sin(a) * ry)
			top_pts.append(Vector2(cx, cy) + lift + local.rotated(tilt))
		for k in range(zig.size() - 1, -1, -1):
			var local := zig[k] - Vector2(cx, cy)
			top_pts.append(Vector2(cx, cy) + lift + local.rotated(tilt))
		ci.draw_colored_polygon(top_pts, Color(1.0, 0.95, 0.82))
		var top_out := top_pts.duplicate()
		top_out.append(top_pts[0])
		ci.draw_polyline(top_out, ink, lw, true)
		var bow_at := Vector2(cx, cy) + lift + Vector2(0.0, -ry * 0.92).rotated(tilt)
		_draw_bow(ci, bow_at, s * 0.20, lw)

	_draw_sparkle(ci, Vector2(cx + rx * 1.12, cy - ry * 0.72), s * 0.085, TSUI.GOLD, ink, lw * 0.5)
	_draw_sparkle(ci, Vector2(cx - rx * 1.15, cy - ry * 0.35), s * 0.065, TSUI.SKY, ink, lw * 0.45)
	if cracked:
		_draw_sparkle(ci, Vector2(cx + rx * 0.95, cy - ry * 1.15), s * 0.095, TSUI.PINK, ink, lw * 0.5)


static func _egg_poly(c: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var taper := 1.0 - 0.14 * maxf(0.0, -sin(a))
		pts.append(Vector2(c.x + cos(a) * rx * taper, c.y + sin(a) * ry))
	return pts


static func _draw_bow(ci: CanvasItem, at: Vector2, r: float, lw: float) -> void:
	var ink := TSUI.INK
	for side in [-1.0, 1.0]:
		var loop := PackedVector2Array([
			at,
			at + Vector2(side * r * 1.1, -r * 0.65),
			at + Vector2(side * r * 1.25, r * 0.15),
			at + Vector2(side * r * 0.35, r * 0.32),
		])
		ci.draw_colored_polygon(loop, TSUI.PINK)
		var lo := loop.duplicate()
		lo.append(loop[0])
		ci.draw_polyline(lo, ink, lw * 0.8, true)
	ci.draw_circle(at, r * 0.34 + lw * 0.45, ink, true, -1.0, true)
	ci.draw_circle(at, r * 0.34, TSUI.GOLD, true, -1.0, true)


static func _draw_sparkle(ci: CanvasItem, c: Vector2, r: float, col: Color, ink: Color, lw: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		var rad := r if i % 2 == 0 else r * 0.32
		pts.append(c + Vector2.from_angle(a) * rad)
	ci.draw_colored_polygon(pts, col)
	var out := pts.duplicate()
	out.append(pts[0])
	ci.draw_polyline(out, ink, lw, true)


static func _reward_chip(icon_kind: String, text: String, icon_px := 28, font_px := 18) -> HBoxContainer:
	var h := TSUI.hbox(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := TSIcon.make(icon_kind, icon_px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var lbl := TSUI.label(text, font_px, TSUI.INK)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(lbl)
	return h


static func _gift_chips(icon_px: int, font_px: int, signed := false, named := false) -> HBoxContainer:
	var rewards := gift_rewards()
	var row := TSUI.hbox(14 if icon_px < 32 else 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var coins := int(rewards.get("coins", 0))
	var bombs := int(rewards.get("bomb", 0))
	var swaps := int(rewards.get("swap", 0))
	var coin_text := ("+" if signed else "") + TSProfile.fmt_coins(coins)
	var bomb_text := ("+%d" % bombs) if signed else (("x%d Bombs" % bombs) if named else ("x%d" % bombs))
	var swap_text := ("+%d" % swaps) if signed else (("x%d Any" % swaps) if named else ("x%d" % swaps))
	row.add_child(_reward_chip("coin", coin_text, icon_px, font_px))
	row.add_child(_reward_chip("bomb", bomb_text, icon_px, font_px))
	row.add_child(_reward_chip("swap", swap_text, icon_px, font_px))
	return row


## Compact horizontal card on the Level 5 win card.
static func win_card_tease() -> Control:
	var card := TSUI.card(Color(1.0, 0.96, 0.86), 20, 12, 2)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)

	var egg := egg_art(84.0, false)
	egg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(egg)

	var col := TSUI.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)

	col.add_child(TSUI.label("Tomorrow's Mystery Egg", 22, TSUI.INK))
	var sub := TSUI.hbox(8)
	sub.add_child(TSUI.pill("Opens tomorrow", TSUI.BUTTER, 15))
	col.add_child(sub)
	col.add_child(_gift_chips(26, 18))
	return card


## Inbox card for the day-1 "A gift tomorrow!" note.
static func inbox_card(on_ok: Callable) -> Control:
	var card := TSUI.card(TSUI.PAPER, 22, 16, 2)
	var v := TSUI.vbox(10)
	card.add_child(v)

	var top := TSUI.hbox(14)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var egg := egg_art(104.0, false)
	egg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(egg)

	var info := TSUI.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(TSUI.label("Tomorrow's Mystery Egg", 26, TSUI.INK))
	var pill_row := TSUI.hbox(6)
	pill_row.add_child(TSUI.pill("Opens tomorrow", TSUI.BUTTER, 16))
	info.add_child(pill_row)
	info.add_child(TSUI.wrap(TSUI.label("Come back tomorrow to crack it open!", 20, TSUI.MUTED), 330))
	top.add_child(info)
	v.add_child(top)

	var strip := TSUI.card(Color(1.0, 0.96, 0.85), 16, 10, 0)
	strip.add_child(_gift_chips(32, 22, false, true))
	v.add_child(strip)

	var b := TSUI.button("See You Tomorrow!", TSUI.SKY, 26)
	b.pressed.connect(on_ok)
	v.add_child(b)
	return card


## Tappable Mystery Egg badge for Home's left rail.
static func home_badge(cracked := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 118)
	b.flat = true
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())

	var wrap := TSUI.vbox(-8)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(wrap)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(96, 96)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := TSUI.sb(Color(1.0, 0.97, 0.88), 24, TSUI.BORDER, 6, 4)
	if cracked:
		face.shadow_color = Color(TSUI.GOLD, 0.9)
		face.shadow_size = 10
	box.add_theme_stylebox_override("panel", face)
	var egg := egg_art(84.0, cracked)
	egg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	egg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(egg)
	wrap.add_child(box)

	var tag := TSUI.pill("OPEN!" if cracked else "Tomorrow", TSUI.PINK if cracked else TSUI.BUTTER, 15)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wrap.add_child(tag)
	return b


## Day-2 crack-open reveal on Home.
static func day2_reveal_card(on_open: Callable) -> Control:
	var root := ColorRect.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.color = Color(TSUI.INK, 0.55)
	root.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := TSUI.card(TSUI.PAPER, 30, 22, 6)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var v := TSUI.vbox(14)
	panel.add_child(v)

	var banner := TSUI.pill("DAY 2 WELCOME BACK!", TSUI.GOLD, 22)
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(banner)

	var egg := egg_art(170.0, true)
	egg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(egg)

	v.add_child(TSUI.label("Your Mystery Egg Cracked Open!", 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))

	var strip := TSUI.card(Color(1.0, 0.95, 0.84), 20, 14, 2)
	strip.add_child(_gift_chips(38, 24, true, false))
	v.add_child(strip)

	var btn := TSUI.button("Collect Gift!", TSUI.GREEN, 32, Vector2(0, 82))
	btn.pressed.connect(func():
		root.queue_free()
		on_open.call())
	v.add_child(btn)
	return root
