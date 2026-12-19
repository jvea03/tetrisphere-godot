class_name TSSeasonFx
extends RefCounted

## Falling bits that are not the original leaf, snow or star. Home and the
## voyage both call this so a pack's "fall" draws the same shape in both places.
## `rot` is radians. `col` is one of the crown colours.


static func draw_fall(ci: CanvasItem, at: Vector2, size: float, rot: float, col: Color, kind: String) -> void:
	match kind:
		"snow":
			ci.draw_circle(at, size * 0.45, Color(1, 1, 1, 0.92), true, -1.0, true)
		"clover":
			_clover(ci, at, size, rot, col)
		"petal":
			_poly(ci, at, rot, [Vector2(0, -size), Vector2(size * 0.45, 0), Vector2(0, size * 0.7), Vector2(-size * 0.45, 0)], col)
		"bubble":
			ci.draw_circle(at, size * 0.55, Color(col, 0.35), true, -1.0, true)
			ci.draw_arc(at, size * 0.55, 0.0, TAU, 12, Color(1, 1, 1, 0.8), 1.5, true)
		"ash":
			ci.draw_circle(at, size * 0.28, Color(0.35, 0.32, 0.3, 0.75), true, -1.0, true)
		"plane":
			_poly(ci, at, rot, [Vector2(-size, 0), Vector2(size, 0), Vector2(0, -size * 0.35)], col)
			ci.draw_line(at, at + Vector2(0, size * 0.45).rotated(rot), Color(TSSites.INK, 0.6), 1.5, true)
		"bat":
			_poly(ci, at, rot, [Vector2(0, 0), Vector2(-size, -size * 0.35), Vector2(-size * 0.2, 0), Vector2(0, size * 0.15)], Color(0.12, 0.08, 0.16))
			_poly(ci, at, rot, [Vector2(0, 0), Vector2(size, -size * 0.35), Vector2(size * 0.2, 0), Vector2(0, size * 0.15)], Color(0.12, 0.08, 0.16))
		"confetti":
			_poly(ci, at, rot, [Vector2(-size * 0.45, -size * 0.2), Vector2(size * 0.45, -size * 0.2), Vector2(size * 0.45, size * 0.2), Vector2(-size * 0.45, size * 0.2)], col)
		"spray":
			ci.draw_circle(at, size * 0.22, Color(0.85, 0.93, 1.0, 0.75), true, -1.0, true)
		_:
			_poly(ci, at, rot, [Vector2(0, -size), Vector2(size * 0.45, -size * 0.15), Vector2(size * 0.2, size * 0.55), Vector2(-size * 0.35, size * 0.35), Vector2(-size * 0.4, -size * 0.1)], col)


static func _clover(ci: CanvasItem, at: Vector2, size: float, rot: float, col: Color) -> void:
	for k in 3:
		var a := rot + TAU * float(k) / 3.0
		ci.draw_circle(at + Vector2(cos(a), sin(a)) * size * 0.38, size * 0.32, col, true, -1.0, true)
	ci.draw_circle(at, size * 0.16, col.lightened(0.25), true, -1.0, true)


static func _poly(ci: CanvasItem, at: Vector2, rot: float, pts: Array, col: Color) -> void:
	var packed := PackedVector2Array()
	for p in pts:
		packed.append(at + (p as Vector2).rotated(rot))
	if packed.size() < 3:
		return
	ci.draw_colored_polygon(packed, col)
