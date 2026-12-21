class_name TSCritterStage
extends Control

## Cute goings-on behind the egg in a level: now and then (every GAP seconds,
## while `allowed`) a few critters come out on the ground below the egg and
## get up to something, then are gone for a while. Drawn in a SIZE strip, its
## ground at FEET; the game wears it on a quad behind the egg (as it does the
## sleigh) and reads `playing` to show and redraw it.
##
## Some are for any time (GENERIC); the rest go with the time of year, by the
## real date (SEASONAL, and HOLIDAYS for a few weeks): snowball fights and
## snowmen in winter, flowers and kites in spring, ice cream and beach balls in
## summer, leaf piles and pumpkins in autumn, a ghost at Halloween, presents
## at Christmas. Over half the time it is one of the season's.
##
## Who comes out suits what they do (FANS: a pirate digs up the treasure), this
## planet's season's new critters before any others (_cast). A big combo
## (cheer()) has whoever is out jump for joy, or brings three out to.

const SIZE := Vector2(720.0, 260.0)
const FEET := 238.0       # where the ground is in the strip
const PX := 76.0          # a critter, small and far off
## name: [seconds, critters in it]
const EVENTS := {
	"parade": [7.5, 4], "chase": [6.0, 2], "ball": [7.5, 2], "dance": [6.5, 2], "tumble": [4.5, 1], "butterfly": [6.5, 1], "balloon": [8.0, 1],
	"snowballs": [7.5, 2], "snowman": [8.0, 1], "sled": [4.0, 1], "presents": [7.5, 3],
	"flowers": [7.5, 1], "kite": [7.0, 1], "rain": [8.0, 1],
	"icecream": [7.5, 1], "beachball": [7.5, 2], "sprinkler": [7.5, 1],
	"leaves": [7.0, 1], "pumpkin": [6.5, 1], "ghost": [7.5, 2],
	"panic": [6.5, 3], "cower": [7.0, 3], "flee": [5.5, 3],
	# One or two beats named by a 2027 pack (TSSeasons.events_for).
	"clover": [7.0, 1], "rainbow": [7.0, 1], "eggroll": [7.0, 1], "hop": [6.5, 1],
	"vine": [7.0, 1], "whistle": [6.5, 1], "splash": [7.0, 1], "surf": [7.0, 1],
	"ringtoss": [7.5, 2], "cotton": [6.5, 1], "digbone": [7.0, 1], "roar": [6.0, 1],
	"plane": [7.0, 1], "pencil": [6.5, 1], "treasure": [7.0, 1], "parrot": [6.5, 1],
	"boo": [6.5, 2], "pumpkin_carry": [7.0, 1], "pie": [6.5, 1], "toast": [6.5, 2],
	"angel": [7.0, 1], "wrap": [7.0, 1], "confetti": [6.5, 1], "clink": [6.5, 2],
	"shootingstar": [8.0, 1],   # New Year 2027 (seasons/3.json)
	"cheer": [3.4, 3],          # a big combo (cheer()); never drawn by chance
}
const GENERIC := ["parade", "chase", "ball", "dance", "tumble", "butterfly", "balloon"]
const SEASONAL := {
	"winter": ["snowballs", "snowman", "sled"],
	"spring": ["flowers", "kite", "rain", "butterfly"],
	"summer": ["icecream", "beachball", "sprinkler"],
	"autumn": ["leaves", "pumpkin"],
}
## On a boss egg, only these: three critters scared of the Shell Keeper.
const BOSS := ["panic", "cower", "flee"]
const SWEAT := Color(0.6, 0.84, 1.0)
const FLEE_FREEZE := 2.0   # in "flee", when they see the Keeper
## Who each one suits, by critter name (TSProfile.CRITTERS): one of them takes
## the lead, and the other parts too while there are enough.
const FANS := {
	"parade": ["Mayor", "Party", "King", "Princess", "Scout", "Nutcracker"],
	"chase": ["Puppy", "Kitty", "Jogger", "Whiskers", "Super Pup", "Labby", "Zippy", "Mischief"],
	"ball": ["Puppy", "Labby", "Super Pup", "Buff", "Jogger", "Juggler", "Popper"],
	"dance": ["Groovy", "Party", "Princess", "Shades", "Maskie", "Duchess", "Streamer"],
	"tumble": ["Panda", "Mischief", "Zippy", "Skater", "Juggler"],
	"butterfly": ["Fairy", "Blossom", "Violet", "Kitty", "Rosie", "Explorer", "Daffodil"],
	"balloon": ["Party", "Baby", "Popcorn", "Popper", "Ferris", "Cotton"],
	"snowballs": ["Flurry", "Polar", "Snowman", "Skier", "Boarder", "Cocoa", "Mittens"],
	"snowman": ["Snowman", "Flurry", "Polar", "Knitter", "Frost Queen", "Mittens"],
	"sled": ["Sledder", "Boarder", "Skier", "Polar", "Zippy"],
	"presents": ["Santa", "Elf", "Rudy", "Ginger", "Postie", "Toy Maker", "Tinsel"],
	"flowers": ["Gardy", "Blossom", "Sprout", "Violet", "Rosie", "Daffodil", "Fern"],
	"kite": ["Sunny", "Sprout", "Baby", "Zippy", "Lambkin"],
	"rain": ["Puddles", "Ribbit", "Sprout", "Hood"],
	"icecream": ["Berry", "Donut", "Tourist", "Sunny", "Choco", "Cotton", "Sandy"],
	"beachball": ["Surfer", "Sharky", "Sunny", "Shades", "Tourist", "Sandy", "Crabby", "Lifeguard"],
	"sprinkler": ["Puppy", "Puddles", "Scrubby", "Diver", "Wavey"],
	"leaves": ["Autumn", "Turkey", "Hood", "Camper", "Acorn", "Scarecrow"],
	"pumpkin": ["Patch", "Pie", "Autumn", "Pilgrim", "Pumpkin Pal", "Farmer"],
	"ghost": ["Ghosty", "Witch", "Imp", "Shadow", "Bat", "Count Fluff"],
	"clover": ["Clover", "Shamrock", "Lucky Charm", "Mossy", "Sprout"],
	"rainbow": ["Rainbow", "Gold Keeper", "Lucky Charm", "Clover"],
	"eggroll": ["Egg Hunter", "Eggbert", "Jelly Bean", "Chick"],
	"hop": ["Bunny", "Lambkin", "Jelly Bean", "Chick"],
	"vine": ["Canopy King", "Sprig", "Fern", "Explorer"],
	"whistle": ["Toucan", "Ribbit", "Chick"],
	"splash": ["Wavey", "Crabby", "Sharky", "Diver", "Lifeguard"],
	"surf": ["Surfer", "Wavey", "Sandy", "Shades"],
	"ringtoss": ["Juggler", "Popper", "Carnival King", "Ferris"],
	"cotton": ["Cotton", "Popper", "Baby"],
	"digbone": ["Digger", "Stego", "Amber", "Puppy", "Explorer"],
	"roar": ["Rexy", "Dino", "Rawr", "Stego", "Dragon"],
	"plane": ["Doodle", "Scout", "Teacher", "Grad"],
	"pencil": ["Crayon", "Doodle", "Teacher", "Professor", "Artist", "Bookworm"],
	"treasure": ["Pirate", "Matey", "Admiral", "Deckhand", "Krakie"],
	"parrot": ["Parrot", "Matey", "Pirate", "Admiral"],
	"boo": ["Ghosty", "Bat", "Count Fluff", "Webster", "Witch"],
	"pumpkin_carry": ["Pumpkin Pal", "Candy Corn", "Patch"],
	"pie": ["Pie", "Farmer", "Chef", "Corn Cob", "Turkey"],
	"toast": ["Harvest Queen", "Farmer", "Acorn", "Gent"],
	"angel": ["Mittens", "Peppermint", "Tinsel", "Flurry", "Polar"],
	"wrap": ["Toy Maker", "Tinsel", "Elf", "Santa"],
	"confetti": ["Confetti", "Streamer", "Party", "Firework"],
	"clink": ["Duchess", "Maskie", "Chime", "Gent", "Party"],
	"shootingstar": ["Firework", "Goldie", "Party", "Flurry", "Wizard", "Captain", "Fairy"],
}
## How often the lead is one of the season's new critters: when one of them
## suits it, and when none does (or it suits no one in particular).
const SEASON_FAN_CHANCE := 0.75
const SEASON_LEAD_CHANCE := 0.4
# The shooting star, in seconds: it comes down, hits, and is picked up.
const STAR_FALLS := 1.6
const STAR_HITS := 2.3
const STAR_LIES := 3.1     # done bouncing, it lies there while the critter sees stars
const STAR_PICKED := 4.4
const STAR_GOLD := Color(1.0, 0.86, 0.34)
const CHEER_SECONDS := 2.0   # the jumping, for critters already out
const SEASON_CHANCE := 0.6
const FIRST_WAIT := Vector2(6.0, 12.0)
const GAP := Vector2(12.0, 24.0)
const INK := TSToon.INK
const TINTS := [Color(1.0, 0.55, 0.62), Color(0.55, 0.78, 1.0), Color(1.0, 0.84, 0.4), Color(0.65, 0.88, 0.6)]
const SNOW := Color(0.97, 0.98, 1.0)
const WATER := Color(0.5, 0.75, 1.0)
const LEAF_COLORS := [Color(0.95, 0.55, 0.2), Color(0.9, 0.35, 0.2), Color(0.98, 0.75, 0.25), Color(0.75, 0.45, 0.2)]
const PUMPKIN := Color(1.0, 0.58, 0.18)

var allowed := true       # the host turns it off when the egg isn't in play
var boss := false         # a boss egg: only the scared ones (BOSS)
var playing := false
var event := ""
var _t := 0.0
var _len := 0.0
var _wait := 0.0
var _dir := 1.0           # which way they go: 1 to the right
var _actors: Array = []   # TSIcon, one per critter in it
var _ball := Vector2(-999.0, 0.0)
var _puff := Vector2(-999.0, 0.0)   # a snowball bursting on a catch, and how old it is (y in _puff_t)
var _puff_t := 0.0
var _tint := Color.WHITE
var _bits: Array = []     # per event: leaves' throws, and the like
var _rng := RandomNumberGenerator.new()
var _was: Array = []      # per critter: [x, lift] last frame (dust, landings)
var _landed: Array = []   # per critter: when it last touched down
var _dust: Array = []     # [where, when]: little puffs kicked up behind running feet
var _cheer_at := -99.0    # when (_t) the critters out began to cheer
const SQUASH_SECONDS := 0.13


func _ready() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	_wait = _rng.randf_range(FIRST_WAIT.x, FIRST_WAIT.y)


## The time of year by the real date (the northern one): winter, spring,
## summer or autumn.
static func season() -> String:
	var m := int(Time.get_datetime_dict_from_unix_time(int(TSClock.now()))["month"])
	if m == 12 or m <= 2:
		return "winter"
	if m <= 5:
		return "spring"
	if m <= 8:
		return "summer"
	return "autumn"


## Those just now: the season's, and a holiday's for a few weeks (Halloween,
## Christmas).
static func seasonal_now() -> Array:
	var themed := TSSeasons.events_for(TSProfile.planet_theme)
	if not themed.is_empty():
		return themed
	var list: Array = SEASONAL[season()].duplicate()
	var d := Time.get_datetime_dict_from_unix_time(int(TSClock.now()))
	var m := int(d["month"])
	var day := int(d["day"])
	if m == 10 and day >= 15:
		list.append("ghost")
	if m == 12 and day <= 26:
		list.append("presents")
	return list


func _process(delta: float) -> void:
	if not playing:
		if allowed:
			_wait -= delta
			if _wait <= 0.0:
				start()
		return
	_t += delta
	if _t >= _len:
		_end()
		return
	for icon: TSIcon in _actors:
		icon.visible = true
	_pose()
	_jump_for_joy()
	_feel(delta)
	queue_redraw()


## Life on top of the poses: a squash as a critter lands from a hop, and
## puffs of dust behind running feet.
func _feel(delta: float) -> void:
	while _was.size() < _actors.size():
		_was.append(Vector2(-9999.0, 0.0))
		_landed.append(-9.0)
	for k in _actors.size():
		var icon: TSIcon = _actors[k]
		var x := icon.position.x + PX * 0.5
		var lift := FEET - PX - icon.position.y
		var was: Vector2 = _was[k]
		if lift < 2.0 and was.y >= 2.0:
			_landed[k] = _t
		var since := _t - float(_landed[k])
		if since < SQUASH_SECONDS and icon.visible:
			var sq := sin(since / SQUASH_SECONDS * PI) * 0.16
			icon.scale *= Vector2(1.0 + sq, 1.0 - sq)
			icon.position.y += PX * sq * 0.5   # feet kept on the ground
		if icon.visible and lift < 4.0 and was.x > -9000.0 and absf(x - was.x) > 60.0 * delta and _rng.randf() < delta * 9.0:
			_dust.append([Vector2(x - signf(x - was.x) * PX * 0.22, FEET - 4.0), _t])
		_was[k] = Vector2(x, lift)
	while not _dust.is_empty() and _t - float(_dust[0][1]) > 0.5:
		_dust.pop_front()


## Starts one (if `which` is empty: one of the season's, or one for any time).
func start(which := "") -> void:
	_clear()
	if EVENTS.has(which):
		event = which
	elif boss:
		event = BOSS[_rng.randi_range(0, BOSS.size() - 1)]
	else:
		var list: Array = seasonal_now() if _rng.randf() < SEASON_CHANCE else GENERIC
		event = list[_rng.randi_range(0, list.size() - 1)]
	_len = float(EVENTS[event][0])
	_t = 0.0
	_cheer_at = 0.0 if event == "cheer" else -99.0
	_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_tint = TINTS[_rng.randi_range(0, TINTS.size() - 1)]
	_bits.clear()
	for k in 16:
		_bits.append(Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.6, 1.0), _rng.randf_range(0.0, TAU)))
	for c: int in _cast(event, int(EVENTS[event][1])):
		var icon := TSIcon.make("critter", PX, c)
		icon.size = Vector2.ONE * PX
		icon.pivot_offset = icon.size * 0.5
		add_child(icon)
		_actors.append(icon)
	playing = true
	_pose()
	queue_redraw()


## The critters for `what`: `n`, all different. The lead is one it suits
## (FANS), a new critter of this planet's season before any other; the rest
## are suited to it too while there are any. Only critters the player could
## know: not ones held back for a later season.
func _cast(what: String, n: int) -> Array:
	var fresh := TSProfile.season_new_critters(TSProfile.planet_season if TSProfile.planet_season > 0 else TSProfile.battle_pass_season_number())
	var fans: Array = []
	var season_fans: Array = []
	var others: Array = []
	var names: Array = FANS.get(what, [])
	for i in TSProfile.CRITTERS.size():
		var new: bool = fresh.has(i)
		if not new and not TSProfile.is_critter_listed(i):
			continue
		if not names.has(TSProfile.CRITTERS[i]["name"]):
			others.append(i)
		elif new:
			season_fans.append(i)
		else:
			fans.append(i)
	for list: Array in [fresh, fans, season_fans, others]:
		_mix(list)
	var order: Array = []
	if not season_fans.is_empty() and (fans.is_empty() or _rng.randf() < SEASON_FAN_CHANCE):
		order = season_fans + fans
	elif not fans.is_empty():
		order = fans + season_fans
	elif _rng.randf() < SEASON_LEAD_CHANCE or what == "cheer":
		order = fresh.duplicate()
	var out: Array = []
	for c: int in order + others:
		if out.size() < n and not out.has(c):
			out.append(c)
	return out


func _mix(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var was: Variant = list[i]
		list[i] = list[j]
		list[j] = was


## A big combo: whoever is out jumps for joy, or with no one out three run in
## to cheer. Not on a boss egg (they're too scared).
func cheer() -> void:
	if boss or not allowed:
		return
	if not playing:
		start("cheer")
	elif event != "cheer" and _t - _cheer_at > CHEER_SECONDS:
		_cheer_at = _t


## Critters out on something else, cheering: big hops on top of what they do.
func _jump_for_joy() -> void:
	if event == "cheer" or _t - _cheer_at > CHEER_SECONDS:
		return
	for k in _actors.size():
		var icon: TSIcon = _actors[k]
		icon.position.y -= absf(sin((_t - _cheer_at) * PI * 2.5 + float(k) * 0.5)) * 34.0



func _end() -> void:
	playing = false
	_clear()
	if event != "cheer":   # a cheer doesn't put off the next one
		_wait = _rng.randf_range(GAP.x, GAP.y)
	queue_redraw()


func _clear() -> void:
	_was.clear()
	_landed.clear()
	_dust.clear()
	for a: Node in _actors:
		a.queue_free()
	_actors.clear()
	_ball = Vector2(-999.0, 0.0)
	_puff = Vector2(-999.0, 0.0)


# -- posing -----------------------------------------------------------------------

## Stands critter `i` with its feet at `x` on the ground, `lift` above it.
func _put(i: int, x: float, lift := 0.0, rot := 0.0, face := 1.0, squash := Vector2.ONE) -> void:
	var icon: TSIcon = _actors[i]
	icon.position = Vector2(x - PX * 0.5, FEET - PX - lift)
	icon.rotation = rot
	icon.scale = Vector2(face * squash.x, squash.y)


## Where something is `along` the way across (0 off one side, 1 off the other).
func _across(along: float) -> float:
	var x := lerpf(-PX, SIZE.x + PX, along)
	return x if _dir > 0.0 else SIZE.x - x


func _hop(speed: float, high: float, phase := 0.0) -> float:
	return absf(sin(_t * speed + phase)) * high


## A spot out to one side, clear of the egg in the middle: the near side (the
## one they come in from) unless `far`.
func _side(far := false, inset := 0.14) -> float:
	var left := (_dir > 0.0) != far
	return SIZE.x * (inset if left else 1.0 - inset)


## Walking in to `spot_x` over `secs`, and on out the far side over the last
## `secs`: [x, on the move, facing].
func _in_out(spot_x: float, secs: float, from_far := false) -> Array:
	var side_in := (-PX if (_dir > 0.0) != from_far else SIZE.x + PX)
	var side_out := (SIZE.x + PX if (_dir > 0.0) != from_far else -PX)
	if _t < secs:
		return [lerpf(side_in, spot_x, _t / secs), true, signf(spot_x - side_in)]
	if _t > _len - secs:
		return [lerpf(spot_x, side_out, (_t - (_len - secs)) / secs), true, signf(side_out - spot_x)]
	return [spot_x, false, 0.0]


## Walks critter `i` in to `spot_x`, stays (facing `stay_face`, hopping
## `stay_hop` high), and walks on out.
func _visit(i: int, spot_x: float, stay_face: float, stay_hop := 0.0, from_far := false, secs := 1.2) -> bool:
	var at := _in_out(spot_x, secs, from_far)
	if bool(at[1]):
		_put(i, at[0], _hop(12.0, 8.0, float(i)), 0.0, float(at[2]))
		return false
	_put(i, at[0], _hop(9.0, stay_hop, float(i)), 0.0, stay_face)
	return true


func _face(i: int) -> float:
	return signf((_actors[i] as TSIcon).scale.x)


func _hand(i: int, out := 0.38, down := 0.5) -> Vector2:
	var icon: TSIcon = _actors[i]
	return icon.position + Vector2(PX * (0.5 + out * _face(i)), PX * down)


func _head(i: int) -> Vector2:
	return (_actors[i] as TSIcon).position + Vector2(PX * 0.5, 0.0)


## Two at the sides tossing something back and forth (over the egg): sets
## _ball, and _puff on each catch when `burst`.
func _toss(burst: bool) -> void:
	var a_x := _side(false, 0.12)
	var b_x := _side(true, 0.12)
	_visit(0, a_x, signf(b_x - a_x), 0.0, false, 1.2)
	_visit(1, b_x, signf(a_x - b_x), 0.0, true, 1.2)
	_ball = Vector2(-999.0, 0.0)
	if _t <= 1.3 or _t >= _len - 1.3:
		return
	var throw := 1.15
	var n := int((_t - 1.3) / throw)
	var w := fmod(_t - 1.3, throw) / throw
	var from_k := n % 2
	var from := a_x if from_k == 0 else b_x
	var to := b_x if from_k == 0 else a_x
	var y0 := FEET - PX * 0.55
	_ball = Vector2(lerpf(from, to, w), y0 - sin(w * PI) * 150.0)
	if w < 0.18:   # the thrower stretches up as it lets go
		var icon: TSIcon = _actors[from_k]
		icon.scale.y = 1.12
		icon.position.y -= 6.0
	if burst and n > 0 and w < 0.25:   # the last one burst on the catcher
		_puff = Vector2(from, y0 - 10.0)
		_puff_t = w / 0.25
		var hit: TSIcon = _actors[from_k]
		hit.scale = Vector2(signf(hit.scale.x) * 1.15, 0.85)
	else:
		_puff = Vector2(-999.0, 0.0)


func _pose() -> void:
	var u := _t / _len
	match event:
		"parade", "presents":   # hopping in a line, the first one waving a flag (or each with a gift)
			for k in _actors.size():
				_put(k, _across(u * 1.45 - float(k) * 0.12), _hop(9.0, 13.0, float(k) * 0.9), sin(_t * 9.0 + float(k)) * 0.08, _dir)
		"chase":   # one runs, the other after it -- then back the other way, the other way round
			var back := u >= 0.5
			var v := fmod(u, 0.5) / 0.5
			var d := -_dir if back else _dir
			for k in 2:
				var lead := (k == 0) != back
				var x := lerpf(-PX, SIZE.x + PX, v * 1.25 - (0.0 if lead else 0.16))
				_put(k, x if d > 0.0 else SIZE.x - x, _hop(14.0, 10.0, float(k)), d * 0.12, d)
		"ball", "beachball":
			_toss(false)
		"snowballs":
			_toss(true)
		"dance":   # in together to one side, a dance -- hops, spins, turns -- and off
			for k in 2:
				var spot := _side(false, 0.1 + 0.13 * float(k))
				var at := _in_out(spot, 1.2)
				if bool(at[1]):
					_put(k, at[0], _hop(12.0, 8.0, float(k)), 0.0, float(at[2]))
				else:
					var beat := _t * 2.2
					var move := int(beat) % 4
					var turn := sin(_t * 12.0) * 0.25 if move == 1 else (fposmod(beat, 1.0) * TAU if move == 3 and k == int(beat / 4.0) % 2 else 0.0)
					var face := (1.0 if k == 0 else -1.0) * (1.0 if move != 2 else -1.0) * _dir
					_put(k, at[0], _hop(PI * 2.2, 16.0, float(k) * PI * 0.5), turn, face)
		"tumble":   # rolls across like a ball, bouncing
			_put(0, _across(u), _hop(6.0, 26.0), _dir * _t * 9.0, _dir)
		"cheer":   # in from both sides at a run, jumping for joy, and off
			for k in 3:
				var from_far := k == 1
				var spot := _side(from_far, 0.23 if k == 2 else 0.09)
				var at := _in_out(spot, 0.5, from_far)
				if _t > _len - 0.5:   # back the way they came
					at = [lerpf(spot, -PX if spot < SIZE.x * 0.5 else SIZE.x + PX, (_t - _len + 0.5) / 0.5), true, -1.0 if spot < SIZE.x * 0.5 else 1.0]
				if bool(at[1]):
					_put(k, at[0], _hop(16.0, 10.0, float(k)), 0.0, float(at[2]))
				else:
					var beat := (_t - 0.5) * PI * 2.0 + float(k) * 0.7
					_put(k, spot, absf(sin(beat)) * 44.0, sin(beat) * 0.16, 1.0 if spot < SIZE.x * 0.5 else -1.0)
		"shootingstar":   # strolls in, a star comes down on its head; dizzy, then off with the star, glowing
			var spot := _side(false, 0.15)
			if _t < STAR_FALLS or _t > _len - 1.3:
				var at := _in_out(spot, 1.3)
				var glad := _t > STAR_FALLS
				_put(0, at[0], _hop(9.0, 20.0 if glad else 7.0), 0.0, _dir)
			elif _t < STAR_HITS:   # what's that? up on its toes
				_put(0, spot, 0.0, -_dir * 0.1, _dir, Vector2(0.97, 1.05))
			elif _t < STAR_HITS + 0.45:   # bonk: squashed flat, and springs back
				var w := (_t - STAR_HITS) / 0.45
				var sq := cos(w * PI * 2.5) * (1.0 - w) * 0.42
				_put(0, spot, -PX * sq * 0.5, 0.0, _dir, Vector2(1.0 + sq, 1.0 - sq))
			elif _t < STAR_PICKED:   # seeing stars
				var w := (_t - STAR_HITS - 0.45) / (STAR_PICKED - STAR_HITS - 0.45)
				_put(0, spot + sin(_t * 5.0) * 5.0 * (1.0 - w), 0.0, sin(_t * 5.0) * 0.2 * (1.0 - w), _dir)
			else:   # it's a star!
				_put(0, spot, _hop(8.0, 40.0), 0.0, _dir)
		"sled":   # whizzes across on a sled
			_put(0, _across(u * 1.05), absf(sin(_t * 7.0)) * 4.0, -_dir * 0.08, _dir)
		"butterfly":   # chases a butterfly across, jumping for it
			_put(0, _across(u * 1.1 - 0.06), _hop(5.0, 34.0), sin(_t * 5.0) * 0.1, _dir)
		"balloon":   # bobs across holding a balloon, its feet barely touching
			_put(0, _across(u), 10.0 + sin(_t * 2.6) * 10.0, sin(_t * 2.6) * 0.1, _dir)
		"kite":   # runs across, a kite flying behind it
			_put(0, _across(u * 1.1), _hop(11.0, 9.0), _dir * 0.1, _dir)
		"rain", "icecream":   # strolls across, under an umbrella (or with a cone, licking)
			_put(0, _across(u), _hop(7.0, 6.0), sin(_t * 3.5) * 0.06, _dir)
		"pumpkin":   # pushes a rolling pumpkin across
			_put(0, _across(u * 1.15 - 0.1), _hop(9.0, 4.0), _dir * 0.22, _dir)
		"snowman", "flowers":   # in to one side, builds a snowman (or waters flowers), cheers, and off
			var stay := _visit(0, _side(false, 0.1), _dir, 0.0)
			if stay and _t > _len - 2.4:
				_put(0, _side(false, 0.1), _hop(9.0, 22.0), 0.0, _dir)   # all done: happy hops
		"sprinkler":   # runs in and out of the spray, jumping
			var spot := _side(false, 0.16)
			var at := _in_out(spot, 1.2)
			if bool(at[1]):
				_put(0, at[0], _hop(12.0, 8.0), 0.0, float(at[2]))
			else:
				var x := spot + sin((_t - 1.2) * 2.4) * 58.0
				_put(0, x, _hop(8.0, 26.0), 0.0, signf(cos((_t - 1.2) * 2.4)) if cos((_t - 1.2) * 2.4) != 0.0 else 1.0)
		"leaves":   # runs in, dives into a leaf pile (leaves everywhere), pops out and off
			var pile := _side(false, 0.15)
			if _t < 1.2:
				_put(0, lerpf(-PX if _dir > 0.0 else SIZE.x + PX, pile - _dir * 70.0, _t / 1.2), _hop(12.0, 8.0), 0.0, _dir)
			elif _t < 1.7:
				var w := (_t - 1.2) / 0.5
				_put(0, lerpf(pile - _dir * 70.0, pile, w), sin(w * PI) * 60.0, _dir * w * 0.6, _dir)
			elif _t < 2.6:
				_put(0, pile, -PX * 0.6, 0.0, _dir)   # buried
				(_actors[0] as TSIcon).visible = false
			elif _t < 3.0:
				_put(0, pile, sin((_t - 2.6) / 0.4 * PI) * 40.0, 0.0, _dir)
			else:
				var w := (_t - 3.0) / (_len - 3.0)
				_put(0, lerpf(pile, SIZE.x + PX if _dir > 0.0 else -PX, w), _hop(12.0, 10.0), 0.0, _dir)
		"panic":   # three run in and dash about every which way, then bolt off
			for k in 3:
				var off := -PX if k % 2 == 0 else SIZE.x + PX
				var x := SIZE.x * 0.5 + sin(_t * (3.1 + float(k) * 0.9) + float(k) * 2.1) * SIZE.x * 0.43
				var face := signf(cos(_t * (3.1 + float(k) * 0.9) + float(k) * 2.1))
				if _t < 0.8:
					x = lerpf(off, x, smoothstep(0.0, 1.0, _t / 0.8))
				elif _t > _len - 0.8:
					x = lerpf(x, off, smoothstep(0.0, 1.0, (_t - (_len - 0.8)) / 0.8))
					face = signf(off - x)
				_put(k, x, _hop(17.0, 12.0, float(k) * 1.3), face * 0.16, face if face != 0.0 else 1.0)
		"cower":   # scurry in, huddle shaking, one peeks now and then and ducks, then scurry back off
			var spot := _side(false, 0.13)
			var off := -PX * 2.0 if _dir > 0.0 else SIZE.x + PX * 2.0
			for k in 3:
				var home := spot + _dir * (float(k) - 1.0) * PX * 0.55
				if _t < 1.0 or _t > _len - 0.9:
					var w := _t / 1.0 if _t < 1.0 else 1.0 - (_t - (_len - 0.9)) / 0.9
					var x := lerpf(off, home, smoothstep(0.0, 1.0, w))
					_put(k, x, _hop(19.0, 6.0, float(k)), 0.0, _dir if _t < 1.0 else -_dir)
				else:
					var shake := sin(_t * 58.0 + float(k) * 1.7) * 2.5
					var peek := int((_t - 1.0) / 1.5) % 3 == k
					var w := fmod(_t - 1.0, 1.5) / 1.5
					if peek and w < 0.45:
						var up := sin(w / 0.45 * PI)
						_put(k, home + shake * 0.4, up * 16.0, 0.0, _dir, Vector2(0.94, 1.0 + 0.12 * up))
					else:
						_put(k, home + shake, 0.0, shake * 0.01, _dir, Vector2(1.08, 0.86))
		"flee":   # three stroll in, see the Keeper, jump out of their skins and run back the way they came
			for k in 3:
				var stroll := _across(minf(_t, FLEE_FREEZE) * 0.11 - float(k) * 0.1)
				if _t < FLEE_FREEZE:
					_put(k, stroll, _hop(7.0, 6.0, float(k)), sin(_t * 3.5 + float(k)) * 0.05, _dir)
				elif _t < FLEE_FREEZE + 0.5:
					var w := (_t - FLEE_FREEZE - float(k) * 0.06) / 0.44
					var j := sin(clampf(w, 0.0, 1.0) * PI)
					_put(k, stroll + sin(_t * 60.0) * 2.0, j * 48.0, 0.0, -_dir, Vector2(1.0 - 0.14 * j, 1.0 + 0.2 * j))
				else:
					var run := (_t - FLEE_FREEZE - 0.5) * (560.0 + float(k) * 40.0)
					_put(k, stroll - _dir * run, _hop(18.0, 10.0, float(k)), -_dir * 0.2, -_dir)
		"clover", "rainbow", "eggroll", "hop", "vine", "whistle", "splash", "surf", "cotton", "digbone", "roar", "plane", "pencil", "treasure", "parrot", "pumpkin_carry", "pie", "angel", "wrap", "confetti":
			_put(0, _across(u * 1.05), _hop(9.0, 14.0), sin(_t * 6.0) * 0.08, _dir)
		"ringtoss", "boo", "toast", "clink":
			_toss(false)
		"ghost":   # one under a sheet creeps up on another -- BOO! -- and it jumps and runs
			var mark := _side(true, 0.13)
			var boo := _len * 0.55
			var ghost_x := lerpf(-PX if _dir > 0.0 else SIZE.x + PX, mark - _dir * PX * 1.0, minf(_t / boo, 1.0))
			if _t > boo + 0.8:
				ghost_x = lerpf(mark - _dir * PX, SIZE.x + PX if _dir > 0.0 else -PX, (_t - boo - 0.8) / (_len - boo - 0.8))
			_put(0, ghost_x, 6.0 + sin(_t * 3.0) * 6.0, sin(_t * 2.0) * 0.08, _dir)
			(_actors[0] as TSIcon).visible = false   # under the sheet
			if _t < boo:
				_visit(1, mark, -_dir, 0.0, true, 1.0)
				(_actors[1] as TSIcon).rotation = sin(_t * 1.5) * 0.06
			else:
				var w := (_t - boo) / (_len - boo)
				var x := lerpf(mark, SIZE.x + PX * 2.0 if _dir > 0.0 else -PX * 2.0, clampf((w - 0.12) * 1.4, 0.0, 1.0))
				_put(1, x, sin(clampf(w / 0.15, 0.0, 1.0) * PI) * 60.0 + _hop(16.0, 8.0), 0.0, _dir if w > 0.12 else -_dir)


func _draw_season_prop() -> void:
	var at := _head(0) + Vector2(_dir * 36.0, -20.0 + sin(_t * 5.0) * 6.0)
	match event:
		"clover":
			TSSeasonFx.draw_fall(self, at, 16.0, _t, Color(0.2, 0.65, 0.35), "clover")
		"rainbow":
			draw_arc(at + Vector2(0, 10), 28.0, PI, TAU, 12, Color(0.9, 0.35, 0.4), 3.0, true)
			draw_arc(at + Vector2(0, 14), 20.0, PI, TAU, 10, Color(0.95, 0.8, 0.3), 3.0, true)
		"eggroll":
			draw_circle(_head(0) + Vector2(_dir * 40.0, 20.0), 14.0, Color(0.98, 0.75, 0.82), true, -1.0, true)
		"hop":
			_shout(_head(0) + Vector2(0, -18), "hop!", 22)
		"vine":
			draw_line(_hand(0), at + Vector2(0, -40), Color(0.25, 0.55, 0.3), 3.0, true)
		"whistle":
			_shout(_head(0) + Vector2(0, -16), "tweet!", 20)
		"splash", "surf":
			draw_circle(at + Vector2(0, 30), 16.0, Color(0.45, 0.75, 0.95, 0.8), true, -1.0, true)
		"cotton":
			draw_circle(at, 12.0 + sin(_t * 6.0) * 3.0, Color(0.98, 0.75, 0.85), true, -1.0, true)
		"digbone", "roar":
			draw_line(at + Vector2(-12, 4), at + Vector2(12, -4), Color(0.95, 0.92, 0.84), 5.0, true)
			if event == "roar":
				_shout(_head(0) + Vector2(0, -16), "roar!", 22)
		"plane":
			TSSeasonFx.draw_fall(self, at, 16.0, _t, Color(0.95, 0.95, 0.9), "plane")
		"pencil":
			draw_line(at + Vector2(0, 12), at + Vector2(0, -16), Color(0.95, 0.8, 0.25), 5.0, true)
		"treasure":
			draw_circle(at, 8.0, Color(0.95, 0.8, 0.25), true, -1.0, true)
		"parrot":
			_shout(_head(0) + Vector2(0, -16), "ahoy!", 20)
		"pumpkin_carry":
			draw_circle(_head(0) + Vector2(_dir * 28.0, 16.0), 16.0, Color(0.95, 0.5, 0.15), true, -1.0, true)
		"pie":
			draw_circle(at + Vector2(0, 16), 12.0, Color(0.85, 0.5, 0.25), true, -1.0, true)
		"angel":
			draw_circle(at, 8.0, SNOW, true, -1.0, true)
		"wrap":
			draw_rect(Rect2(at + Vector2(-10, -8), Vector2(20, 16)), Color(0.8, 0.22, 0.28))
		"confetti":
			TSSeasonFx.draw_fall(self, at, 12.0, _t, _tint, "confetti")
		"ringtoss", "boo", "toast", "clink":
			if _ball.x > -900.0:
				var col := Color(0.95, 0.8, 0.3) if event != "boo" else Color(0.95, 0.95, 1.0)
				draw_circle(_ball, 8.0, col, true, -1.0, true)
				if event == "boo":
					_shout(_head(0) + Vector2(0, -16), "boo!", 24)


# -- drawing ----------------------------------------------------------------------

func _draw() -> void:
	if not playing or _actors.is_empty():
		return
	# Soft shadows on the ground, smaller as they go up; the dust behind them.
	for icon: TSIcon in _actors:
		var lift := FEET - PX - icon.position.y
		if lift < -PX * 0.3:
			continue   # buried
		var k := clampf(1.0 - lift / 140.0, 0.35, 1.0)
		draw_set_transform(Vector2(icon.position.x + PX * 0.5, FEET - 1.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, PX * 0.36 * k, Color(0.25, 0.15, 0.3, 0.16 * k), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	for d: Array in _dust:
		var age := (_t - float(d[1])) / 0.5
		draw_circle(d[0] + Vector2(0.0, -age * 10.0), 4.0 + age * 6.0, Color(1.0, 0.98, 0.95, 0.75 * (1.0 - age)), true, -1.0, true)
	var u := _t / _len
	if _t - _cheer_at < CHEER_SECONDS + 0.8:
		_confetti(_t - _cheer_at - (0.5 if event == "cheer" else 0.0))
	_draw_season_prop()
	match event:
		"shootingstar":
			_draw_shooting_star()
		"parade":
			var hand := _hand(0, 0.38, 0.55)
			var top := hand + Vector2(0.0, -66.0)
			draw_line(hand, top, INK, 3.0, true)
			var wave := sin(_t * 8.0) * 6.0
			draw_colored_polygon(PackedVector2Array([top, top + Vector2(-_dir * 36.0, 10.0 + wave), top + Vector2(0.0, 22.0)]), _tint)
		"presents":
			for k in _actors.size():
				_gift(_head(k) + Vector2(0.0, -12.0 + sin(_t * 9.0 + float(k)) * 2.0), TINTS[(k + 1) % TINTS.size()], TINTS[(k + 2) % TINTS.size()])
		"chase":
			var chaser: TSIcon = _actors[0 if u >= 0.5 else 1]
			_shout(chaser.position + Vector2(PX * 0.5, -14.0), "!")
		"ball":
			if _ball.x > -900.0:
				draw_circle(_ball, 12.0, Color(1.0, 0.45, 0.45), true, -1.0, true)
				draw_arc(_ball, 12.0, 0.0, TAU, 20, INK, 2.5, true)
				draw_arc(_ball, 8.0, -0.6 + _t * 6.0, 0.9 + _t * 6.0, 8, Color(1, 1, 1, 0.8), 2.0, true)
		"beachball":
			if _ball.x > -900.0:
				for k in 6:
					var a := _t * 5.0 + float(k) * TAU / 6.0
					draw_colored_polygon(PackedVector2Array([_ball, _ball + Vector2(cos(a), sin(a)) * 16.0, _ball + Vector2(cos(a + TAU / 6.0), sin(a + TAU / 6.0)) * 16.0]),
						[Color(1.0, 0.4, 0.4), Color.WHITE, Color(0.4, 0.65, 1.0), Color.WHITE, Color(1.0, 0.85, 0.3), Color.WHITE][k])
				draw_arc(_ball, 16.0, 0.0, TAU, 24, INK, 2.5, true)
		"snowballs":
			if _ball.x > -900.0:
				draw_circle(_ball, 10.0, SNOW, true, -1.0, true)
				draw_arc(_ball, 10.0, 0.0, TAU, 18, INK, 2.0, true)
			if _puff.x > -900.0:
				for k in 6:
					var a := float(k) * TAU / 6.0
					draw_circle(_puff + Vector2(cos(a), sin(a)) * (10.0 + _puff_t * 26.0), 8.0 * (1.0 - _puff_t) + 2.0, Color(SNOW, 1.0 - _puff_t), true, -1.0, true)
		"dance":
			if _t > 1.2 and _t < _len - 1.2:
				var mid := (_side(false, 0.1) + _side(false, 0.23)) * 0.5
				for k in 3:
					var age := fposmod(_t * 0.6 + float(k) / 3.0, 1.0)
					var at := Vector2(mid + sin(age * 9.0 + float(k) * 2.0) * 40.0 + (float(k) - 1.0) * 50.0, FEET - PX - 10.0 - age * 80.0)
					_note(at, Color(INK, 1.0 - age))
		"tumble":
			_shout(_head(0) + Vector2(0.0, -24.0), "wheee!", 24)
		"sled":
			var icon: TSIcon = _actors[0]
			var base := Vector2(icon.position.x + PX * 0.5, FEET - 2.0 - absf(sin(_t * 7.0)) * 4.0)
			draw_rect(Rect2(base + Vector2(-PX * 0.55, -14.0), Vector2(PX * 1.1, 12.0)), Color(0.85, 0.3, 0.3))
			draw_line(base + Vector2(-PX * 0.6, 2.0), base + Vector2(PX * 0.55, 2.0), INK, 3.0, true)
			draw_arc(base + Vector2(PX * 0.55 * _dir, -6.0), 8.0, -PI * 0.5 if _dir > 0.0 else PI * 0.5, PI * 0.5 if _dir > 0.0 else PI * 1.5, 10, INK, 3.0, true)
			_shout(_head(0) + Vector2(0.0, -22.0), "wheee!", 24)
			for k in 4:   # a spray of snow behind
				var back := fposmod(_t * 3.0 + float(k) * 0.25, 1.0)
				draw_circle(base + Vector2(-_dir * (PX * 0.6 + back * 50.0), -back * 24.0), 5.0 * (1.0 - back) + 1.0, Color(SNOW, 1.0 - back), true, -1.0, true)
		"butterfly":
			var bx := _head(0).x + _dir * (70.0 + sin(_t * 1.7) * 18.0)
			var by := FEET - PX - 50.0 + sin(_t * 3.1) * 22.0
			_butterfly(Vector2(bx, by))
		"balloon":
			var hand := _hand(0, 0.3, 0.35)
			var top := hand + Vector2(-_dir * 12.0 + sin(_t * 2.0) * 6.0, -90.0)
			draw_line(hand, top + Vector2(0.0, 27.0), INK, 2.0, true)
			_balloon(top, _tint)
		"kite":
			var hand := _hand(0, 0.35, 0.45)
			var kite := hand + Vector2(-_dir * 150.0 + sin(_t * 1.8) * 14.0, -150.0 + sin(_t * 2.3) * 12.0)
			draw_polyline(PackedVector2Array([hand, (hand + kite) * 0.5 + Vector2(0.0, 22.0), kite]), INK, 1.5, true)
			var tilt := sin(_t * 2.0) * 0.2
			draw_set_transform(kite, tilt)
			var dia := PackedVector2Array([Vector2(0, -26), Vector2(18, 0), Vector2(0, 30), Vector2(-18, 0)])
			draw_colored_polygon(dia, _tint)
			draw_polyline(PackedVector2Array([Vector2(0, -26), Vector2(18, 0), Vector2(0, 30), Vector2(-18, 0), Vector2(0, -26)]), INK, 2.5, true)
			draw_line(Vector2(0, -26), Vector2(0, 30), INK, 1.5, true)
			draw_line(Vector2(-18, 0), Vector2(18, 0), INK, 1.5, true)
			for k in 3:   # the tail's bows
				var p := Vector2(sin(_t * 4.0 + float(k)) * 8.0, 40.0 + float(k) * 16.0)
				# A bow-tie (points crossing) never triangulates. This order is a plain quad.
				draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -4), p + Vector2(7, -4), p + Vector2(7, 4), p + Vector2(-7, 4)]), TINTS[(k + 1) % TINTS.size()])
			draw_set_transform(Vector2.ZERO)
		"rain":
			var top := _head(0) + Vector2(0.0, -18.0)
			# the cloud over it, and its rain onto the umbrella
			var cloud := top + Vector2(0.0, -78.0)
			for k in 12:
				var age := fposmod(_t * 2.2 + float(k) / 12.0, 1.0)
				var x := cloud.x - 34.0 + fposmod(float(k) * 23.0, 68.0)
				var y := cloud.y + 10.0 + age * 60.0
				draw_line(Vector2(x, y), Vector2(x, y + 9.0), Color(WATER, 0.9), 2.0, true)
			for p: Vector2 in [Vector2(-22, 2), Vector2(0, -8), Vector2(22, 2), Vector2(-8, 6), Vector2(10, 6)]:
				draw_circle(cloud + p, 18.0, Color(0.88, 0.9, 0.96), true, -1.0, true)
			draw_line(top + Vector2(0, -38), top + Vector2(0, 26), INK, 3.0, true)
			var dome := PackedVector2Array()
			for k in 17:
				var a := PI + PI * float(k) / 16.0
				dome.append(top + Vector2(cos(a) * 48.0, -38.0 + sin(a) * 30.0 + 30.0))
			draw_colored_polygon(dome, _tint)
			dome.append(dome[0])
			draw_polyline(dome, INK, 2.5, true)
		"icecream":
			var top := _hand(0, 0.42, 0.25)
			var lick := clampf(u * 1.2, 0.0, 0.7)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-10, 0), top + Vector2(10, 0), top + Vector2(0, 30)]), Color(0.95, 0.72, 0.42))
			draw_polyline(PackedVector2Array([top + Vector2(-10, 0), top + Vector2(0, 30), top + Vector2(10, 0)]), INK, 2.0, true)
			draw_circle(top + Vector2(0, -6), 12.0 * (1.0 - lick * 0.5), Color(1.0, 0.7, 0.8), true, -1.0, true)
			if lick < 0.5:
				draw_circle(top + Vector2(0, -20), 10.0 * (1.0 - lick * 1.6), Color(0.65, 0.9, 0.7), true, -1.0, true)
			if fposmod(_t, 1.6) < 0.5:
				_heart(_head(0) + Vector2(_dir * 30.0, -10.0 - fposmod(_t, 1.6) * 30.0), 8.0, Color(1.0, 0.5, 0.6))
		"snowman":
			var x := _side(false, 0.1) + _dir * PX * 0.95
			var b := clampf((_t - 1.3) / 3.2, 0.0, 1.0)
			var fade := clampf((_len - _t) / 0.8, 0.0, 1.0)
			var r := [24.0 * clampf(b / 0.33, 0.0, 1.0), 18.0 * clampf((b - 0.33) / 0.33, 0.0, 1.0), 13.0 * clampf((b - 0.66) / 0.3, 0.0, 1.0)]
			var y := FEET
			for k in 3:
				var rr: float = r[k]
				if rr <= 0.5:
					break
				var c := Vector2(x, y - rr)
				draw_circle(c, rr, Color(SNOW, fade), true, -1.0, true)
				draw_arc(c, rr, 0.0, TAU, 24, Color(INK, fade), 2.5, true)
				y -= rr * 1.75
			if b >= 1.0:
				var head := Vector2(x, FEET - 24.0 * 1.75 - 18.0 * 1.75 - 13.0)
				draw_circle(head + Vector2(-4, -3), 2.0, Color(INK, fade))
				draw_circle(head + Vector2(4, -3), 2.0, Color(INK, fade))
				draw_colored_polygon(PackedVector2Array([head + Vector2(0, 0), head + Vector2(0, 5), head + Vector2(-_dir * 14.0, 3)]), Color(1.0, 0.55, 0.2, fade))
				draw_rect(Rect2(head + Vector2(-9, -20), Vector2(18, 10)), Color(INK, fade))
				draw_rect(Rect2(head + Vector2(-13, -11), Vector2(26, 3)), Color(INK, fade))
		"flowers":
			var x := _side(false, 0.1) + _dir * PX * 0.95
			var b := clampf((_t - 1.6) / 3.0, 0.0, 1.0)
			if _t > 1.2 and _t < _len - 2.4:   # the can, tipped, and its drops
				var hand := _hand(0, 0.4, 0.45)
				draw_set_transform(hand, _dir * 0.5)
				draw_rect(Rect2(Vector2(-10, -10), Vector2(20, 18)), Color(0.55, 0.75, 0.9))
				draw_line(Vector2(_dir * 10.0, -4), Vector2(_dir * 24.0, -14), Color(0.55, 0.75, 0.9), 4.0, true)
				draw_set_transform(Vector2.ZERO)
				for k in 5:
					var age := fposmod(_t * 2.5 + float(k) / 5.0, 1.0)
					draw_circle(hand + Vector2(_dir * (24.0 + float(k) * 3.0), -2.0 + age * (FEET - hand.y)), 3.0, WATER, true, -1.0, true)
			var fade := clampf((_len - _t) / 0.8, 0.0, 1.0)
			for k in 3:
				var grow := clampf(b * 3.0 - float(k), 0.0, 1.0)
				if grow <= 0.0:
					continue
				var fx := x + (float(k) - 1.0) * 24.0
				var top := Vector2(fx, FEET - 34.0 * grow - float(k % 2) * 8.0)
				draw_line(Vector2(fx, FEET), top, Color(0.4, 0.7, 0.35, fade), 3.0, true)
				for p in 5:
					var a := float(p) * TAU / 5.0 + _t
					draw_circle(top + Vector2(cos(a), sin(a)) * 7.0 * grow, 5.0 * grow, Color(TINTS[k], fade), true, -1.0, true)
				draw_circle(top, 4.0 * grow, Color(1.0, 0.9, 0.4, fade), true, -1.0, true)
		"sprinkler":
			var spot := _side(false, 0.16)
			if _t > 1.0 and _t < _len - 1.0:
				draw_rect(Rect2(Vector2(spot - 8.0, FEET - 10.0), Vector2(16, 10)), Color(0.5, 0.6, 0.7))
				for k in 14:
					var age := fposmod(_t * 1.4 + float(k) / 14.0, 1.0)
					var side := -1.0 if k % 2 == 0 else 1.0
					var spread := 40.0 + float(k % 4) * 22.0
					var p := Vector2(spot + side * spread * age, FEET - 12.0 - sin(age * PI) * (90.0 + float(k % 3) * 20.0))
					draw_circle(p, 3.5, Color(WATER, 0.9), true, -1.0, true)
		"leaves":
			var pile := _side(false, 0.15)
			var burst_t := _t - 1.7
			var left := 1.0 if burst_t < 0.0 else clampf(1.0 - burst_t * 0.25, 0.4, 1.0)
			var mound := PackedVector2Array()
			for k in 17:
				var a := PI + PI * float(k) / 16.0
				mound.append(Vector2(pile + cos(a) * 62.0, FEET + sin(a) * 38.0 * left))
			draw_colored_polygon(mound, LEAF_COLORS[0])
			draw_polyline(mound, INK, 2.5, true)
			for k in 14:   # leaves on it
				var a := PI + PI * (0.08 + 0.84 * fposmod(float(k) * 0.618, 1.0))
				var depth := 0.35 + 0.6 * fposmod(float(k) * 0.37, 1.0)
				var p := Vector2(pile + cos(a) * 62.0 * depth, FEET + sin(a) * 38.0 * left * depth)
				draw_set_transform(p, float(k) * 1.3)
				draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(0, -5), Vector2(8, 0), Vector2(0, 5)]), LEAF_COLORS[(k + 1) % LEAF_COLORS.size()])
				draw_set_transform(Vector2.ZERO)
			if burst_t > 0.0 and burst_t < 2.5:
				for k in _bits.size():
					var b: Vector3 = _bits[k]
					var vx := b.x * 160.0
					var vy := -b.y * 300.0
					var drift := sin(burst_t * 5.0 + b.z) * 12.0
					var p := Vector2(pile + vx * burst_t + drift, FEET - 20.0 + vy * burst_t + 220.0 * burst_t * burst_t)
					if p.y > FEET - 3.0:
						p.y = FEET - 3.0
					draw_set_transform(p, b.z + burst_t * 6.0)
					draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(0, -4), Vector2(7, 0), Vector2(0, 4)]), LEAF_COLORS[k % LEAF_COLORS.size()])
					draw_set_transform(Vector2.ZERO)
		"pumpkin":
			var icon: TSIcon = _actors[0]
			var c := Vector2(icon.position.x + PX * 0.5 + _dir * PX * 0.78, FEET - 24.0)
			draw_set_transform(c, _dir * _t * 5.5, Vector2(1.15, 1.0))
			for k in 3:
				var o := (float(k) - 1.0) * 10.0
				draw_circle(Vector2(o, 0), 22.0 - absf(o) * 0.3, PUMPKIN.darkened(0.08 * float(k % 2)), true, -1.0, true)
			draw_arc(Vector2.ZERO, 23.0, 0.0, TAU, 24, INK, 2.5, true)
			draw_line(Vector2(0, -22), Vector2(3, -32), Color(0.4, 0.6, 0.3), 5.0, true)
			draw_set_transform(Vector2.ZERO)
		"panic":
			for k in 3:
				_sweat(k, 2.6)
		"cower":
			if _t > 1.0 and _t < _len - 0.9:
				for k in 3:
					_sweat(k, 1.4)
					var icon: TSIcon = _actors[k]
					var mid := icon.position + Vector2(PX * 0.5, PX * 0.55)
					var a := 0.5 + 0.5 * sin(_t * 30.0 + float(k))
					for side: float in [-1.0, 1.0]:   # shaking lines
						var x := mid.x + side * (PX * 0.52 + 4.0 * a)
						draw_arc(Vector2(x - side * 10.0, mid.y), 12.0, -0.6 if side > 0.0 else PI - 0.6, 0.6 if side > 0.0 else PI + 0.6, 6, Color(INK, 0.6), 2.0, true)
		"flee":
			if _t > FLEE_FREEZE - 0.05 and _t < FLEE_FREEZE + 0.7:
				var w := (_t - FLEE_FREEZE + 0.05) / 0.75
				for k in 3:   # a jolt of fright off each head
					var top := _head(k) + Vector2(0.0, 2.0)
					for r in 3:
						var a := -PI * 0.5 + (float(r) - 1.0) * 0.6
						var d := Vector2(cos(a), sin(a))
						draw_line(top + d * (14.0 + 10.0 * w), top + d * (26.0 + 14.0 * w), Color(INK, 1.0 - w), 3.0, true)
			elif _t >= FLEE_FREEZE + 0.7:
				for k in 3:
					_sweat(k, 3.0)
		"ghost":
			var icon: TSIcon = _actors[0]
			var c := icon.position + Vector2(PX * 0.5, PX * 0.5)
			var sheet := PackedVector2Array()
			for k in 13:
				var a := PI + PI * float(k) / 12.0
				sheet.append(c + Vector2(cos(a) * PX * 0.5, sin(a) * PX * 0.55 - 4.0))
			for k in 7:   # the wavy hem
				var x := c.x + PX * 0.5 - float(k) * PX / 6.0
				sheet.append(Vector2(x, c.y + PX * 0.45 + (6.0 if k % 2 == 0 else -2.0) + sin(_t * 6.0 + float(k)) * 2.0))
			draw_colored_polygon(sheet, Color(0.98, 0.98, 1.0))
			sheet.append(sheet[0])
			draw_polyline(sheet, INK, 2.5, true)
			draw_circle(c + Vector2(-10, -12), 5.0, INK)
			draw_circle(c + Vector2(10, -12), 5.0, INK)
			draw_circle(c + Vector2(0, 6), 5.0 + sin(_t * 4.0) * 1.5, INK)
			var boo := _len * 0.55
			if _t > boo and _t < boo + 1.0:
				_shout(c + Vector2(0.0, -PX * 0.62), "BOO!", 30)
				_shout(_head(1) + Vector2(0.0, -14.0), "!", 30)


## Beads of sweat flying off critter `i`'s head, `rate` a second each side.
func _sweat(i: int, rate: float) -> void:
	var head := _head(i) + Vector2(0.0, PX * 0.18)
	for j in 2:
		var p := fposmod(_t * rate + float(i) * 0.37 + float(j) * 0.5, 1.0)
		var side := -1.0 if j == 0 else 1.0
		var at := head + Vector2(side * (PX * 0.3 + p * 24.0), -sin(p * PI) * 18.0 + p * 14.0)
		var c := Color(SWEAT, 1.0 - p * p)
		var tip := at + Vector2(-side * 3.0, -9.0)
		draw_colored_polygon(PackedVector2Array([tip, at + Vector2(4.5, 0.0), at + Vector2(-4.5, 0.0)]), c)
		draw_circle(at, 4.5, c, true, -1.0, true)
		draw_arc(at, 4.5, 0.0, PI, 8, Color(INK, 0.7 * (1.0 - p * p)), 1.5, true)


## A word called out over a critter: inked hand lettering, centred on `at`.
func _shout(at: Vector2, text: String, px := 30) -> void:
	text = TSLang.t(text)
	var font := TSToon.hand_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-w * 0.5, 0.0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color.WHITE)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


func _note(at: Vector2, colour: Color) -> void:
	draw_set_transform(at, -0.3, Vector2(1.0, 0.75))
	draw_circle(Vector2.ZERO, 7.0, colour, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(at + Vector2(6.0, -1.0), at + Vector2(6.0, -26.0), colour, 3.0, true)
	draw_line(at + Vector2(6.0, -26.0), at + Vector2(15.0, -19.0), colour, 3.0, true)


func _balloon(at: Vector2, colour: Color) -> void:
	draw_set_transform(at, sin(_t * 2.0) * 0.1, Vector2(1.0, 1.18))
	draw_circle(Vector2.ZERO, 23.0, colour, true, -1.0, true)
	draw_arc(Vector2.ZERO, 23.0, 0.0, TAU, 28, INK, 2.5, true)
	draw_circle(Vector2(-8.0, -8.0), 5.0, Color(1, 1, 1, 0.7), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## Confetti going up from over each critter, `age` seconds ago, and fluttering down.
func _confetti(age: float) -> void:
	if age < 0.0 or age > 2.2:
		return
	for i in _actors.size():
		if not (_actors[i] as TSIcon).visible:
			continue
		var from := Vector2(_head(i).x, FEET - PX - 6.0)
		for k in _bits.size():
			var b: Vector3 = _bits[k]
			var p := from + Vector2(b.x * 85.0 * (1.0 - exp(-age * 2.5)) + sin(age * 6.0 + b.z) * 5.0, -b.y * 260.0 * age + 190.0 * age * age)
			p.y = minf(p.y, FEET - 2.0)
			draw_set_transform(p, b.z + age * 7.0, Vector2(1.0, 0.35 + 0.65 * absf(sin(age * 8.0 + b.z))))
			draw_rect(Rect2(-5.0, -3.5, 10.0, 7.0), Color(TINTS[(k + i) % TINTS.size()], clampf((2.2 - age) / 0.6, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)


func _star(at: Vector2, r: float, rot := 0.0, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := rot - PI * 0.5 + float(k) * TAU / 10.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.52))
	draw_colored_polygon(pts, Color(STAR_GOLD, alpha))
	pts.append(pts[0])
	draw_polyline(pts, Color(INK, alpha), 2.5 if r > 9.0 else 1.5, true)


## The shooting star: down in a streak onto the critter's head, a bounce, lying
## there twinkling, then held up over the head, the two of them glowing.
func _draw_shooting_star() -> void:
	if _t < STAR_FALLS:
		return
	var spot := _side(false, 0.15)
	var hit := Vector2(spot, FEET - PX - 8.0)
	var rest := Vector2(spot + _dir * 74.0, FEET - 14.0)
	if _t < STAR_HITS:
		var w := (_t - STAR_FALLS) / (STAR_HITS - STAR_FALLS)
		var from := hit + Vector2(_dir * 330.0, -150.0)
		var at := from.lerp(hit, w * w)
		var back := (from - hit).normalized()
		var side := back.orthogonal()
		var tail := 130.0 * minf(w * 2.0, 1.0)
		for k in 3:   # the tail, in three bands narrowing to a point
			var wide := 13.0 - float(k) * 4.0
			draw_colored_polygon(PackedVector2Array([at + side * wide, at - side * wide, at + back * (tail - float(k) * 22.0 + 4.0)]),
				Color([TINTS[1], STAR_GOLD, Color.WHITE][k], 0.75 * minf(w * 4.0, 1.0)))
		_star(at, 17.0, -_dir * _t * 14.0, minf(w * 4.0, 1.0))
		return
	var since := _t - STAR_HITS
	if since < 0.4:   # the hit: a flash and rays
		var w := since / 0.4
		draw_circle(hit, 14.0 + 40.0 * w, Color(1.0, 0.97, 0.75, 0.8 * (1.0 - w)), true, -1.0, true)
		for k in 9:
			var a := PI + PI * float(k) / 8.0
			var d := Vector2(cos(a), sin(a))
			draw_line(hit + d * (20.0 + 34.0 * w), hit + d * (34.0 + 50.0 * w), Color(STAR_GOLD, 1.0 - w), 4.0, true)
	if _t < STAR_PICKED:
		if since > 0.45:   # little stars round its head
			var head := _head(0) + Vector2(0.0, 0.0)
			for k in 4:
				var a := _t * 5.0 + float(k) * TAU / 4.0
				_star(head + Vector2(cos(a) * 36.0, -8.0 + sin(a) * 9.0), 7.0, a, clampf((STAR_PICKED - _t) / 0.4, 0.0, 1.0))
		if _t < STAR_LIES:   # off its head and down beside it
			var w := since / (STAR_LIES - STAR_HITS)
			_star(hit.lerp(rest, w) - Vector2(0.0, sin(w * PI) * 60.0), 17.0, _dir * w * TAU)
		else:
			_star(rest, 17.0 + sin(_t * 8.0) * 1.5)
		return
	var icon: TSIcon = _actors[0]
	var mid := icon.position + Vector2.ONE * PX * 0.5
	var glow := clampf((_t - STAR_PICKED) / 0.5, 0.0, 1.0)
	for k in 9:   # soft at the edge, and inside the strip
		draw_circle(mid, 57.0 - float(k) * 3.5 + sin(_t * 6.0) * 2.0, Color(1.0, 0.92, 0.5, 0.075 * glow), true, -1.0, true)
	_star(rest.lerp(_head(0) + Vector2(0.0, -20.0), smoothstep(0.0, 1.0, glow)), 17.0, sin(_t * 5.0) * 0.2)
	for k in 5:   # stardust trailing off it
		var age := fposmod(_t * 1.1 + float(k) / 5.0, 1.0)
		var b: Vector3 = _bits[k]
		_star(mid + Vector2(b.x * 44.0, -PX * 0.5 + age * 60.0), 5.0, b.z + _t * 3.0, glow * (1.0 - age))


func _butterfly(at: Vector2) -> void:
	var flap := absf(sin(_t * 18.0))
	for side in [-1.0, 1.0]:
		draw_set_transform(at, 0.0, Vector2(side * (0.35 + 0.65 * flap), 1.0))
		draw_circle(Vector2(7.0, -4.0), 8.0, _tint, true, -1.0, true)
		draw_circle(Vector2(5.0, 6.0), 5.5, _tint.lightened(0.3), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(at + Vector2(0.0, -7.0), at + Vector2(0.0, 9.0), INK, 3.0, true)


func _gift(bottom: Vector2, box: Color, ribbon: Color) -> void:
	var r := Rect2(bottom + Vector2(-17, -30), Vector2(34, 30))
	draw_rect(r, box)
	draw_rect(Rect2(bottom + Vector2(-3, -30), Vector2(6, 30)), ribbon)
	draw_rect(r, INK, false, 2.5)
	draw_circle(bottom + Vector2(-6, -33), 6.0, ribbon, true, -1.0, true)
	draw_circle(bottom + Vector2(6, -33), 6.0, ribbon, true, -1.0, true)


func _heart(at: Vector2, s: float, colour: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * float(i) / 24.0
		pts.append(at + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * s / 16.0)
	draw_colored_polygon(pts, colour)
