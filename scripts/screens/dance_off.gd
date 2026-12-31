extends TSScreen

## The Dance-Off (TSDanceOff), the New Year season's event, from its tile on
## Home: a card with how it goes, the dance (TSDanceGame) under a pill for each
## round, then the coins, and another go if today has one left. Leaving in the
## middle pays the rounds danced so far.

var game: TSDanceGame
var _hud: Control
var _pips: Array[Panel] = []
var _status: Label
var _coins_label: Label
var _heart: TSIcon
var _start_card: Dictionary
var _result: Dictionary
var _running := false          # a dance is on, not yet paid


func build() -> void:
	TSProfile.ensure_loaded()
	var night := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.2, 0.15, 0.42), Color(0.55, 0.38, 0.72)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0, 1)
	night.texture = tex
	night.stretch_mode = TextureRect.STRETCH_SCALE
	night.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(night)
	move_child(night, 1)
	add_header("Dance-Off", true)
	_build_hud()
	game = TSDanceGame.new()
	game.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game.setup(TSProfile.avatar(), _dancers(), _critter("Firework"))
	game.round_started.connect(_on_round)
	game.your_turn.connect(func() -> void: _say("Your turn!"))
	game.round_danced.connect(_on_danced)
	game.stumbled.connect(func() -> void:
		_heart.modulate = Color(0.62, 0.58, 0.66, 0.4)
		_say("Oops! Watch it again."))
	game.finished.connect(_on_finished)
	content.add_child(game)
	_show_start()


## The Dance-Off's own song (SceneFlow asks).
func music_mode() -> String:
	return "dance"


func _critter(key: String) -> int:
	for i in TSProfile.CRITTERS.size():
		if TSProfile.critter_key(i) == key:
			return i
	return 0


## Two of the player's own critters to dance beside theirs (Party Penny and
## Goldie fill in for a player with too few).
func _dancers() -> Array:
	var owned: Array = range(TSProfile.critter_unlocked.size()).filter(func(c: int) -> bool: return TSProfile.is_critter_unlocked(c) and c != TSProfile.avatar())
	owned.shuffle()
	for key in ["Party", "Goldie"]:
		if not owned.has(_critter(key)):
			owned.append(_critter(key))
	return owned.slice(0, 2)


func _build_hud() -> void:
	_hud = TSUI.card(TSUI.CARD, 24, 14, 4)
	var v := TSUI.vbox(10)
	_hud.add_child(v)
	var row := TSUI.hbox(10)
	v.add_child(row)
	_heart = TSIcon.make("heart", 44)
	row.add_child(_heart)
	_status = TSUI.label("", 30, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	TSUI.expand(_status)
	row.add_child(_status)
	row.add_child(TSIcon.make("coin", 36))
	_coins_label = TSUI.label("0", 28)
	_coins_label.custom_minimum_size = Vector2(78, 0)
	row.add_child(_coins_label)
	var pips := TSUI.hbox(6)
	v.add_child(pips)
	for i in TSDanceOff.ROUNDS:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(0, 18)
		TSUI.expand(p)
		pips.add_child(p)
		_pips.append(p)
	_light_pips(0)
	content.add_child(_hud)


func _light_pips(n: int) -> void:
	for i in _pips.size():
		var c: Color = TSDanceGame.COLOURS[i % 4] if i < n else TSUI.GREY
		_pips[i].add_theme_stylebox_override("panel", TSUI.sb(c, 9, 2, 0, 0))
	_coins_label.text = TSProfile.fmt_coins(TSDanceOff.coins_for(n))


func _say(text: String) -> void:
	_status.text = text
	_status.pivot_offset = _status.size * 0.5
	_status.scale = Vector2.ONE * 1.18
	_status.create_tween().tween_property(_status, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# -- the start card -----------------------------------------------------------------

func _show_start() -> void:
	_say("Dance-Off")
	_start_card = TSUI.dialog(self, 580)
	var v: VBoxContainer = _start_card["box"]
	v.add_child(TSUI.ribbon("Copy the moves!", TSUI.PINK, 36, 480))
	var demo := Demo.new()
	demo.custom_minimum_size = Vector2(0, 110)
	v.add_child(demo)
	v.add_child(TSUI.wrap(TSUI.label("Watch the tiles light up, then tap them in the same order. Every round adds one more move!", 25, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var prize := TSUI.hbox(8)
	prize.alignment = BoxContainer.ALIGNMENT_CENTER
	prize.add_child(TSIcon.make("coin", 40))
	prize.add_child(TSUI.label("%d coins a round" % TSDanceOff.COINS_PER_ROUND, 28))
	v.add_child(prize)
	v.add_child(TSUI.wrap(TSUI.label("Dance all %d rounds for %d bonus coins. One wrong tap is forgiven." % [TSDanceOff.ROUNDS, TSDanceOff.PERFECT_COINS], 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	if TSDanceOff.tile_due():
		v.add_child(TSUI.label("Dances left today: %d" % TSDanceOff.left(), 22, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
		var go := TSUI.button("Dance!", TSUI.GREEN, 32, Vector2(0, 88))
		go.pressed.connect(_on_start)
		v.add_child(go)
	else:
		v.add_child(TSUI.wrap(TSUI.label("That's all for today. Come back tomorrow for more dancing!", 24, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER)))
	var no := TSUI.button("Not now", TSUI.GREY, 24, Vector2(0, 64))
	no.pressed.connect(go_home)
	v.add_child(no)
	TSUI.juice(v)
	TSUI.reveal(_start_card["root"], _start_card["panel"])


func _on_start() -> void:
	if _running or not TSDanceOff.start():
		return
	TSUI.conceal(_start_card["root"])
	_running = true
	_light_pips(0)
	_heart.modulate = Color.WHITE
	game.begin()


# -- the dance ----------------------------------------------------------------------

func _on_round(n: int) -> void:
	_say("Round %d: watch!" % n)


func _on_danced(n: int) -> void:
	_light_pips(n)


func _on_finished(rounds: int) -> void:
	if not _running:
		return
	_running = false
	var coins := TSDanceOff.pay(rounds)
	_say("Perfect dance!" if rounds >= TSDanceOff.ROUNDS else "What a dance!")
	# The screen's own tween, so it goes with the screen if the player leaves now.
	create_tween().tween_callback(_show_result.bind(rounds, coins)).set_delay(1.1)


func _show_result(rounds: int, coins: int) -> void:
	_result = TSUI.dialog(self, 580)
	var v: VBoxContainer = _result["box"]
	var perfect := rounds >= TSDanceOff.ROUNDS
	v.add_child(TSUI.ribbon("Perfect dance!" if perfect else "What a dance!", TSUI.GOLD if perfect else TSUI.PINK, 38, 500))
	var star := TSUI.halo(TSIcon.make("critter", 170, TSProfile.avatar()), 230.0, TSUI.GOLD if perfect else TSUI.LILAC)
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(star)
	v.add_child(TSUI.label("Rounds danced: %d of %d" % [rounds, TSDanceOff.ROUNDS], 28, TSUI.INK, HORIZONTAL_ALIGNMENT_CENTER))
	var pay := TSUI.hbox(10)
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	pay.add_child(TSIcon.make("coin", 56))
	pay.add_child(TSUI.label("+" + TSProfile.fmt_coins(coins), 44))
	pay.visible = coins > 0
	v.add_child(pay)
	var again := TSDanceOff.tile_due()
	if not again:
		v.add_child(TSUI.wrap(TSUI.label("Come back tomorrow for %d more dances!" % TSDanceOff.PLAYS, 22, TSUI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var buttons: Array[Button] = []
	if again:
		var b := TSUI.button("Dance again", TSUI.PINK, 30)
		v.add_child(b)
		buttons.append(b)
	var ok := TSUI.button("Collect" if coins > 0 else "Done", TSUI.GREEN, 30)
	v.add_child(ok)
	buttons.append(ok)
	for b in buttons:
		b.pressed.connect(func() -> void:
			for other in buttons:
				other.disabled = true
			if coins > 0:
				wallet.receive(pay.get_global_rect(), TSProfile.coin_count - coins, TSProfile.coin_count)
			TSUI.conceal(_result["root"])
			create_tween().tween_callback(_on_start if b != ok else go_home).set_delay(1.0 if coins > 0 else 0.3))
	TSUI.juice(v)
	TSUI.reveal(_result["root"], _result["panel"])
	TSSfx.play("win")
	if perfect:
		TSFX.confetti(_result["root"])


## Leaving in the middle: the rounds danced so far are paid.
func _exit_tree() -> void:
	TSSfx.music_speed("dance", 1.0)
	if _running:
		_running = false
		TSDanceOff.pay(game.rounds)


## The start card's picture: three tiles lighting up in a row, then a finger
## tapping the same three.
class Demo extends Control:
	const ROW := [0, 2, 3]
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta, 4.4)
		queue_redraw()

	func _draw() -> void:
		var px := 84.0
		var left := (size.x - px * 4.0 - 16.0 * 3.0) * 0.5
		var step := int(_t / 0.6)
		var within := fmod(_t, 0.6) / 0.6
		var now := -1
		var tapping := false
		if step < 3:
			now = ROW[step]
		elif step >= 4 and step < 7:
			now = ROW[step - 4]
			tapping = true
		for i in 4:
			var r := Rect2(left + (px + 16.0) * i, 6.0, px, px)
			var c: Color = TSDanceGame.COLOURS[i]
			var on := i == now and within < 0.7
			draw_style_box(TSUI.sb(c.lerp(Color.WHITE, 0.5) if on else c.darkened(0.12), 20, 3, 4, 0), r.grow(4.0 if on else 0.0))
			TSDanceGame._mark(self, i, r.get_center(), 22.0, Color.WHITE)
		if tapping:
			var tip := Vector2(left + (px + 16.0) * now + px * 0.62, 66.0 + (0.0 if within < 0.5 else -8.0))
			draw_circle(tip, 17.0, TSUI.INK, true, -1.0, true)
			draw_circle(tip, 13.5, Color(1.0, 0.9, 0.8), true, -1.0, true)
