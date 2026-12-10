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

signal finished
signal step_shown(index: int, id: String)

## Set by _finish: true when Skip ended the walkthrough, false when the last
## step was done. Read from the finished handler.
var ended_by_skip := false

const PAD := 12.0
const GAP := 18.0
const CAPTION_WIDTH := 460.0
const GATE_SKIP_SECONDS := 8.0    # a gated step with no buttons offers Skip after this long

var steps: Array = []
var step_index := 0
var _masks: Array[ColorRect] = []
var _caption: PanelContainer
var _text: Label
var _next: Button
var _skip: Button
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
	_glyph.custom_minimum_size = Vector2(88, 88)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_row.add_child(_glyph)
	_glyph_row.visible = false
	_text = TSUI.wrap(TSUI.label("", 26), CAPTION_WIDTH - 48.0)
	v.add_child(_text)
	var row := TSUI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	_skip = TSUI.button("", TSUI.GREY, 22, Vector2(200, 56), 4)
	_next = TSUI.button("", TSUI.PINK, 22, Vector2(200, 56), 4)
	row.add_child(_skip)
	row.add_child(_next)
	_skip.pressed.connect(func() -> void: _finish(true))
	_next.pressed.connect(_on_next)
	gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			_advance())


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


func _show_step() -> void:
	var step: Dictionary = steps[step_index]
	var target: Rect2 = step["rect"].call() if step["rect"] is Callable else step["rect"]
	var hole := target.grow(PAD)
	# Whole pixels, so the four dark panels meet without a hairline gap.
	hole = Rect2(hole.position.floor(), (hole.end.ceil() - hole.position.floor()))
	var vp := size
	_masks[0].position = Vector2.ZERO
	_masks[0].size = Vector2(vp.x, maxf(hole.position.y, 0.0))
	_masks[1].position = Vector2(0.0, hole.end.y)
	_masks[1].size = Vector2(vp.x, maxf(vp.y - hole.end.y, 0.0))
	_masks[2].position = Vector2(0.0, hole.position.y)
	_masks[2].size = Vector2(maxf(hole.position.x, 0.0), hole.size.y)
	_masks[3].position = Vector2(hole.end.x, hole.position.y)
	_masks[3].size = Vector2(maxf(vp.x - hole.end.x, 0.0), hole.size.y)
	# "text" and "next" are translation keys (tr returns the key when a lesson
	# still passes an English sentence that is not in the CSV). "icon" draws
	# a finger prompt above a short caption: "tap" or "double".
	_text.text = tr(str(step["text"]))
	_glyph.kind = str(step.get("icon", ""))
	_glyph_row.visible = _glyph.kind != ""
	if _glyph.kind != "":
		_glyph.queue_redraw()
	var next_key := str(step.get("next", ""))
	if next_key == "":
		next_key = "TUT_GOT_IT" if step_index == steps.size() - 1 else "TUT_NEXT"
	_next.text = tr(next_key)
	_skip.text = tr("TUT_SKIP")
	var gated: bool = step.get("gate", false)
	_next.visible = not gated
	_skip.visible = not gated and not step.has("action")
	if gated:
		var shown := step_index
		get_tree().create_timer(GATE_SKIP_SECONDS).timeout.connect(func():
			if visible and step_index == shown and steps[step_index].get("gate", false):
				_skip.visible = true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if gated else Control.MOUSE_FILTER_STOP
	for m in _masks:
		m.mouse_filter = Control.MOUSE_FILTER_STOP if gated else Control.MOUSE_FILTER_IGNORE
	_caption.mouse_filter = Control.MOUSE_FILTER_STOP if gated else Control.MOUSE_FILTER_PASS
	_caption.reset_size()
	var x := clampf(hole.get_center().x - _caption.size.x * 0.5, 16.0, vp.x - _caption.size.x - 16.0)
	var below := hole.end.y + GAP
	var above := hole.position.y - GAP - _caption.size.y
	_caption.position = Vector2(x, below if below + _caption.size.y <= vp.y - 16.0 else maxf(above, 16.0))
	step_shown.emit(step_index, str(step.get("id", "")))


## A fingertip and one ring ("tap") or two ("double"), drawn in the caption.
class FingerGlyph extends Control:
	var kind := ""

	func _draw() -> void:
		if kind == "":
			return
		var s := size
		if s.x < 1.0:
			s = custom_minimum_size
		var c := Vector2(s.x * 0.5, s.y * 0.62)
		draw_circle(c, 16.0, TSUI.PINK)
		draw_arc(c, 16.0, 0.0, TAU, 24, TSUI.INK, 3.5, true)
		# A short stem so it reads as a finger, not a dot.
		draw_line(c + Vector2(-6, -4), c + Vector2(-8, -28), TSUI.INK, 7.0, true)
		var rings := 2 if kind == "double" else 1
		for i in rings:
			draw_arc(c, 28.0 + float(i) * 12.0, -2.4, 0.8, 18, TSUI.SKY.darkened(0.15), 3.5, true)
