class_name TSTutorial
extends Control

## The blackout-spotlight walkthrough (Duckdoku's TutorialOverlay): everything
## but a hole around the current step's target goes dark, with a caption
## card beside it. start(steps) with [{"rect", "text"}, ...]; a tap anywhere,
## or Next, advances; Skip ends it. A step with "gate": true has no buttons
## and lets taps through only inside the hole -- the screen calls
## gate_passed() once the player has done the thing (a step's optional "id"
## lets it check which, with on_step). "rect" may be a Callable, re-read when
## its step shows. A step's own "next" names its button, and its "action" runs
## when that button is pressed (with no Skip beside it). A gated step offers
## Skip after GATE_SKIP_SECONDS, so a lesson the player cannot complete never
## traps them behind the dark panels.
##
## "text" is the English sentence TSLang translates. A step may also pass
## "key" (TUT_AIM and the rest in locale/first_session.txt): that wins for a
## device language the table covers, and the English sentence is what shows
## when it does not, so Spanish and French from lang/ still apply.

signal finished
signal step_shown(index: int, id: String)

## Set by _finish: true when Skip ended the walkthrough, false when the last
## step was done. Read from the finished handler.
var ended_by_skip := false

const PAD := 12.0
const GAP := 18.0
const CAPTION_WIDTH := 460.0
const GATE_SKIP_SECONDS := 8.0    # a gated step with no buttons offers Skip after this long
const TAP_AFTER_MS := 500        # a tap on the dark counts only once a card has been up this long: the player may still be tapping the egg
const FOLLOW_MS := 1000         # this long after a card shows, its spotlight follows its target: after Next Level the HUD is still springing back into place

var steps: Array = []
var step_index := 0
var _shown_ms := 0
var _masks: Array[ColorRect] = []
var _caption: PanelContainer
var _text: Label
var _next: Button
var _skip: Button
var _buttons: HBoxContainer
var _glyph_row: Control
var _glyph: FingerGlyph


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 80
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 4:
		var m := ColorRect.new()
		m.color = Color(TSUI.INK, 0.72)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(m)
		_masks.append(m)
	_caption = TSUI.card(TSUI.CARD, 26, 20, 5)
	_caption.custom_minimum_size = Vector2(CAPTION_WIDTH, 0)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	var v := TSUI.vbox(12)
	_caption.add_child(v)
	_glyph_row = CenterContainer.new()
	_glyph_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_glyph_row)
	_glyph = FingerGlyph.new()
	_glyph.custom_minimum_size = Vector2(130, 118)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_row.add_child(_glyph)
	_glyph_row.visible = false
	_text = TSUI.wrap(TSUI.label("", 26), CAPTION_WIDTH - 40.0)   # the card less its padding: the height is worked out for this width
	v.add_child(_text)
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	_buttons = row
	# Wide enough for the translated Skip / Next / Got it (the English words are shorter).
	_skip = TSUI.button("Skip", TSUI.GREY, 22, Vector2(200, 56), 4)
	_next = TSUI.button("Next", TSUI.PINK, 22, Vector2(200, 56), 4)
	row.add_child(_skip)
	row.add_child(_next)
	_skip.pressed.connect(func() -> void: _finish(true))
	_next.pressed.connect(_on_next)
	resized.connect(_on_resized)
	gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			if Time.get_ticks_msec() - _shown_ms >= TAP_AFTER_MS:
				_advance())


func _process(_delta: float) -> void:
	if not visible or step_index >= steps.size() or Time.get_ticks_msec() - _shown_ms > FOLLOW_MS:
		return
	if steps[step_index]["rect"] is Callable and _hole_for(steps[step_index]) != _hole:
		_place()


func start(p_steps: Array) -> void:
	if p_steps.is_empty():
		return
	steps = p_steps
	step_index = 0
	ended_by_skip = false
	visible = true
	_show_step()


func gate_passed() -> void:
	if visible and step_index < steps.size() and steps[step_index].get("gate", false):
		_advance()


## Whether the walkthrough is showing the step with this "id" -- so the screen
## can tell which action a gated step is waiting for.
func on_step(id: String) -> bool:
	return visible and step_index < steps.size() and steps[step_index].get("id", "") == id


## The button, not just a tap on the dark: the step's "action" goes with it.
func _on_next() -> void:
	var action: Variant = steps[step_index].get("action") if step_index < steps.size() else null
	_advance()
	if action is Callable:
		(action as Callable).call()


func _advance() -> void:
	step_index += 1
	if step_index >= steps.size():
		_finish()
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if visible:
		_show_step()


func _finish(by_skip := false) -> void:
	ended_by_skip = by_skip
	visible = false
	finished.emit()


## The hole's corners are rounded off (a round button reads as round, not
## cut out by a square), with a butter ring round it to draw the eye.
var _hole := Rect2()
func _draw() -> void:
	if _hole.size == Vector2.ZERO:
		return
	var short := minf(_hole.size.x, _hole.size.y)
	var r := short * 0.5 if short < 220.0 else 36.0
	var dark := Color(TSUI.INK, 0.72)
	for k in 4:
		var corner := [_hole.position, Vector2(_hole.end.x, _hole.position.y), _hole.end, Vector2(_hole.position.x, _hole.end.y)][k] as Vector2
		var centre := corner + Vector2(r if k == 0 or k == 3 else -r, r if k < 2 else -r)
		var start := PI + PI * 0.5 * k   # the arc's quarter facing this corner
		var pts := PackedVector2Array([corner])
		for s in 13:
			pts.append(centre + Vector2.from_angle(start + PI * 0.5 * float(s) / 12.0) * r)
		draw_colored_polygon(pts, dark)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = TSUI.BUTTER
	ring.set_border_width_all(5)
	ring.set_corner_radius_all(int(r))
	ring.anti_aliasing = true
	draw_style_box(ring, _hole.grow(2.0))


func _show_step() -> void:
	var step: Dictionary = steps[step_index]
	var key := str(step.get("key", ""))
	var english := str(step["text"])
	_text.text = _spoken(key if key != "" else english, english)
	_glyph.kind = str(step.get("icon", ""))
	var hands_on := _glyph.kind != ""   # a hand over one short line, big and centred
	_glyph_row.visible = hands_on
	_glyph.restart()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if hands_on else HORIZONTAL_ALIGNMENT_LEFT
	_text.add_theme_font_size_override("font_size", 34 if hands_on else 26)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER if hands_on else BoxContainer.ALIGNMENT_END
	var next_raw := str(step.get("next", ""))
	var next_key := next_raw
	var next_en := next_raw
	if next_raw == "":
		if step_index == steps.size() - 1:
			next_key = "TUT_GOT_IT"
			next_en = "Got it!"
		else:
			next_key = "TUT_NEXT"
			next_en = "Next"
	_next.text = _spoken(next_key, next_en)
	_skip.text = _spoken("TUT_SKIP", "Skip")
	var gated: bool = step.get("gate", false)
	_next.visible = not gated
	_skip.visible = not gated and not step.has("action") and step_index < steps.size() - 1   # on the last card "Got it!" is all there is
	_buttons.visible = _next.visible or _skip.visible   # none yet: no empty space for them
	if gated:
		var shown := step_index
		get_tree().create_timer(GATE_SKIP_SECONDS).timeout.connect(func():
			if visible and step_index == shown and steps[step_index].get("gate", false):
				_skip.visible = true
				_buttons.visible = true
				_place())
	mouse_filter = Control.MOUSE_FILTER_IGNORE if gated else Control.MOUSE_FILTER_STOP
	for m in _masks:
		m.mouse_filter = Control.MOUSE_FILTER_STOP if gated else Control.MOUSE_FILTER_IGNORE
	_caption.mouse_filter = Control.MOUSE_FILTER_STOP if gated else Control.MOUSE_FILTER_PASS
	_place()
	_shown_ms = Time.get_ticks_msec()
	step_shown.emit(step_index, str(step.get("id", "")))


## A first-session key when that table has this locale, otherwise the English
## sentence (tr returns the key itself when nothing has that line).
func _spoken(key: String, english: String) -> String:
	if key == "":
		return english
	var shown := tr(key)
	if shown == "" or shown == key:
		return english
	return shown


## The spotlight for a step: its target with room round it, in whole pixels, so
## the four dark panels meet without a hairline gap.
func _hole_for(step: Dictionary) -> Rect2:
	var target: Rect2 = step["rect"].call() if step["rect"] is Callable else step["rect"]
	var hole := target.grow(PAD)
	return Rect2(hole.position.floor(), (hole.end.ceil() - hole.position.floor()))


## The dark, the spotlight and the card, laid out for the screen as it is now.
func _place() -> void:
	var hole := _hole_for(steps[step_index])
	var vp := size
	_masks[0].position = Vector2.ZERO
	_masks[0].size = Vector2(vp.x, maxf(hole.position.y, 0.0))
	_masks[1].position = Vector2(0.0, hole.end.y)
	_masks[1].size = Vector2(vp.x, maxf(vp.y - hole.end.y, 0.0))
	_masks[2].position = Vector2(0.0, hole.position.y)
	_masks[2].size = Vector2(maxf(hole.position.x, 0.0), hole.size.y)
	_masks[3].position = Vector2(hole.end.x, hole.position.y)
	_masks[3].size = Vector2(maxf(vp.x - hole.end.x, 0.0), hole.size.y)
	_caption.reset_size()
	var x := clampf(hole.get_center().x - _caption.size.x * 0.5, 16.0 + TSUI.safe_left(), vp.x - _caption.size.x - 16.0 - TSUI.safe_right())
	var below := hole.end.y + GAP
	var above := hole.position.y - GAP - _caption.size.y
	_caption.position = Vector2(x, below if below + _caption.size.y <= vp.y - 16.0 else maxf(above, 16.0))
	_hole = hole
	queue_redraw()


## The phone folded, opened or turned mid-lesson: the spotlight follows its
## target (a "rect" that is a Callable is read again), once the screen has
## settled into its new shape.
func _on_resized() -> void:
	for wait: float in [0.05, 0.5]:
		if not is_inside_tree():
			return
		await get_tree().create_timer(wait).timeout
		if visible and step_index < steps.size():
			_place()


## A cartoon hand tapping once ("tap") or twice ("double"), over and over: it
## dips, and a ring spreads from the fingertip at each tap. Or swiping
## ("swipe"): pressed down, it sweeps left, a trail behind it.
class FingerGlyph extends Control:
	const LOOP := 1.7
	const DIP := 0.24         # one tap, down and up
	const RING := 0.55        # how long its ring spreads
	const SECOND := 0.32      # the second tap of a double, this long after the first
	const GLOVE := Color(1.0, 0.97, 0.9)
	var kind := ""
	var _t := 0.0

	func restart() -> void:
		_t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if kind != "" and is_visible_in_tree():
			_t = fmod(_t + delta, LOOP)
			queue_redraw()

	func _draw() -> void:
		if kind == "":
			return
		var tip := Vector2(size.x * 0.42, 34.0)
		var up := 1.0   # 1 lifted, 0 touching
		var slide := 0.0
		if kind == "swipe":
			var u := smoothstep(0.3, 1.1, _t)
			slide = lerpf(38.0, -38.0, u if _t < 1.35 else 1.0 - smoothstep(1.35, 1.65, _t))
			up = 1.0 - smoothstep(0.1, 0.3, _t) + smoothstep(1.1, 1.3, _t)
			tip.x += slide
			if _t > 0.3 and _t < 1.3:
				var from := Vector2(size.x * 0.42 + 38.0, tip.y)
				draw_line(from, tip, Color(TSUI.SKY.darkened(0.1), 0.75 * (1.0 - smoothstep(1.05, 1.3, _t))), 12.0, true)
		var taps: Array = [] if kind == "swipe" else [0.35, 0.35 + SECOND] if kind == "double" else [0.35]
		for at: float in taps:
			var since := _t - at
			if absf(since) < DIP * 0.5:
				up = minf(up, absf(since) / (DIP * 0.5))
			if since >= 0.0 and since < RING:
				var k := since / RING
				draw_arc(tip, 12.0 + 20.0 * k, 0.0, TAU, 32, Color(TSUI.SKY.darkened(0.2), 1.0 - k), 5.0, true)
		draw_set_transform(tip + Vector2(3.0, 12.0) * up, -0.22)
		for ink: bool in [true, false]:   # the outline first, then the glove inside it
			var w := 4.0 if ink else 0.0
			var c := TSUI.INK if ink else GLOVE
			_bar(Vector2(0, 8), Vector2(0, 46), 9.0 + w, c)       # the pointing finger
			_bar(Vector2(-14, 44), Vector2(-4, 58), 7.5 + w, c)   # the thumb
			_bar(Vector2(4, 50), Vector2(29, 50), 13.0 + w, c)    # the palm
			_bar(Vector2(8, 58), Vector2(26, 58), 13.0 + w, c)
		for x: float in [12.0, 24.0]:   # the folded fingers
			draw_line(Vector2(x, 40), Vector2(x, 51), TSUI.INK, 3.0, true)
		_bar(Vector2(4, 74), Vector2(30, 74), 10.0, TSUI.INK)     # the cuff
		_bar(Vector2(4, 74), Vector2(30, 74), 6.0, TSUI.PINK)

	## A thick line with round ends.
	func _bar(a: Vector2, b: Vector2, r: float, c: Color) -> void:
		draw_line(a, b, c, r * 2.0, true)
		draw_circle(a, r, c, true, -1.0, true)
		draw_circle(b, r, c, true, -1.0, true)
