class_name TSShipScene
extends Control

## The lift-off animation (launch) has finished: the ship is out of sight.
signal launched
## A camp spot's or ship part's build node was tapped (TSProfile.PARTS index).
signal part_tapped(part: int)
signal mine_tapped
## The platform of the season's new critters was tapped.
signal stage_tapped
## The expeditions' flag (kind "") or the fuel tank ("fuel") was tapped.
signal expedition_tapped(kind: String)
## A present on a Christmas planet was tapped (`at` on screen): Home decides
## whether there's something in it (TSProfile.open_present).
signal present_tapped(at: Vector2)

## Home's backdrop: a little planet, seen in three-quarter view, where a
## cartoon spaceship has crash-landed nose-first in a heap of dirt (its
## engine smoking until it is fixed), with the critters the player owns busy
## all over the crash site. It is a world bigger than the screen: drag any
## empty part of Home to look around, and tap a critter to make it hop. The
## menus stay put on top.
##
## The avatar critter comes first, flying the ship; then each finished camp
## building gets a critter at a job that suits it (SPOT_JOBS: a nap by the
## tent, a watering can in the garden, cookies by the oven); everyone else
## takes the next job in JOBS --
## flying it (dizzily), fixing the engine up a ladder, digging the nose out,
## fishing in a crater pond, toasting a marshmallow, and so on down to the
## silly ones. A lone critter just strolls about. Nearer things are drawn
## bigger and in front, each on its own soft shadow. The camp spots and ship parts
## (TSProfile.PARTS) look as far as they are built -- broken, fixed or
## upgraded, from a smoking engine to rainbow thrusters. Everything is drawn
## in code, in the menus' hand-drawn style, and animated from one clock in
## _process.
##
## Build nodes float over every camp spot (and, once the camp is finished,
## every ship part) that has a step left: a hammer to build or fix it, an
## arrow to upgrade it, with the price under it. Tapping one fires
## `part_tapped`; Home opens the card that spends the coins. Nodes off the
## open part of Home (`node_area`) are gathered into an arrow at its edge,
## which glides the world over to them.

const W := 2600.0                # the world, in the menus' 720-wide units
const H := 2900.0                # deep enough to scroll the far south (the village square and the hot spring) up over the chest tray (home_test checks)
const INK := Color(0.27, 0.16, 0.19)
const GLASS := Color(0.62, 0.84, 1.0)
const DIRT := Color(0.74, 0.58, 0.44)
const WATER := Color(0.60, 0.82, 1.0)
const WOOD := Color(0.64, 0.44, 0.30)
const BUTTER := Color(1.0, 0.86, 0.45)
const SHADOW := Color(0.27, 0.16, 0.19, 0.16)
## A new planet's colours after every launch (TSProfile.planet_number), in turn.
const PLANETS := [
	{"ground": Color(0.72, 0.88, 0.70), "ground_dark": Color(0.60, 0.79, 0.61), "sky_top": Color(0.90, 0.86, 1.0), "sky_low": Color(1.0, 0.95, 0.88)},
	{"ground": Color(0.96, 0.80, 0.70), "ground_dark": Color(0.88, 0.68, 0.60), "sky_top": Color(0.80, 0.88, 1.0), "sky_low": Color(1.0, 0.94, 0.90)},
	{"ground": Color(0.80, 0.76, 0.96), "ground_dark": Color(0.68, 0.64, 0.88), "sky_top": Color(1.0, 0.86, 0.92), "sky_low": Color(1.0, 0.96, 0.90)},
	{"ground": Color(0.98, 0.90, 0.64), "ground_dark": Color(0.90, 0.80, 0.52), "sky_top": Color(0.78, 0.92, 0.94), "sky_low": Color(1.0, 0.97, 0.88)},
]
const GOLD := Color(1.0, 0.8, 0.3)
const CHROME := Color(0.88, 0.9, 0.96)
const ACCENT := Color(0.62, 0.8, 1.0)     # the hull's racing stripe, the fins' stripes

# The ship is drawn in its own coordinates (the flying pose, nose right) and
# placed by _xf: tipped nose-down and dropped so the nose is in the ground and
# the bottom fin rests on it.
const SHIP_TILT := 0.3                        # the crashed pose (see _set_pose)
const SHIP_PIN := Vector2(270.0, 200.0)     # ship point that lands at SHIP_AT
const SHIP_AT := Vector2(1300.0, 720.0)
const SHIP_DEPTH := SHIP_AT.y + 55.0         # where the crashed ship meets the ground
const PAD := SHIP_AT + Vector2(0.0, 40.0)    # the launch pad's middle, once the ship is readied
const LAUNCH_RUMBLE := 1.0                    # seconds of rumble on the pad before lift-off
const LAUNCH_ACCEL := 700.0                   # how hard the ship climbs, world units / s²
const LAUNCH_SECONDS := 4.2                   # from the button to `launched`
const DECK_Y := 145.0
const DOME := Vector2(360.0, 145.0)
const DOME_R := 44.0
const HATCH := Vector2(232.0, 145.0)
const PORTHOLES := [Vector2(196.0, 204.0), Vector2(256.0, 204.0), Vector2(316.0, 204.0)]
const PORTHOLE_R := 19.0
const NOZZLE := Vector2(66.0, 200.0)
const ANTENNA_TIP := Vector2(154.0, 106.0)    # bent; ANTENNA_UP once fixed
const ANTENNA_UP := Vector2(176.0, 96.0)
const FIN_TIP := Vector2(109.0, 96.0)
const PATCH := Vector2(290.0, 176.0)        # the sticking plaster over a dent

# Scenery, in world coordinates. The jobs are spread over the planet in
# little neighbourhoods round the crash: the ship itself; a pond to the west
# with a reader and, farther out, a kite flyer; a camp to the east with the
# campfire, a dancer and a juggler, and a stargazer out beyond it; and a
# crater field to the south.
const PLANET := Vector2(1900.0, 170.0)
const SUN := Vector2(1100.0, 290.0)   # the time of day's sun or moon, in view as Home opens
const SUN_R := 62.0
const SPOT_BEAM := Color(0.95, 0.95, 0.84)   # the floodlights on the ship at night: a cool white
const KITE_SKY := Vector2(340.0, 250.0)     # where the kite flies
const POND := Vector2(560.0, 1000.0)
const MOUND := SHIP_AT + Vector2(195.0, 62.0)
## The camp spots are spread SPREAD times as far from SPREAD_FROM as first
## laid out, a little more room between them. The ship, the mine, the pond and
## its dock stay put.
const SPREAD_FROM := Vector2(1300.0, 1300.0)
const SPREAD := 1.07
const FIRE := SPREAD_FROM + (Vector2(1040.0, 1040.0) - SPREAD_FROM) * SPREAD   # the heart of the camp, by the ship: in view as Home opens, over the chest tray
const CRATER := Vector2(640.0, 2160.0)
# The camp spots (TSProfile.PARTS), in neighbourhoods that make sense. The
# first wave round the ship, where Home opens (the band between the top bar
# and the chest tray is world y 310-1065 at ZOOM): the workbench by the engine it is
# fixing, the fire, the tent on the far side; the garden and its well just
# below, a short pan down.
const TENT := SPREAD_FROM + (Vector2(1665.0, 1035.0) - SPREAD_FROM) * SPREAD
const BENCH := SPREAD_FROM + (Vector2(940.0, 940.0) - SPREAD_FROM) * SPREAD
const GARDEN := SPREAD_FROM + (Vector2(975.0, 1380.0) - SPREAD_FROM) * SPREAD
const WELL := SPREAD_FROM + (Vector2(1310.0, 1480.0) - SPREAD_FROM) * SPREAD
const LOOKOUT := SPREAD_FROM + (Vector2(2160.0, 640.0) - SPREAD_FROM) * SPREAD   # up on the north-east rise, the telescope beside it
const SOLAR := Vector2(880.0, 690.0)     # by the ship's tail, which it powers
# Home life to the east, by the tent: the picnic table by the fire, washing
# out beside the tent, the hammock past it, the mailbox where the path leaves
# for the square.
const PICNIC := SPREAD_FROM + (Vector2(1640.0, 1420.0) - SPREAD_FROM) * SPREAD
const CLOTHESLINE := SPREAD_FROM + (Vector2(1980.0, 905.0) - SPREAD_FROM) * SPREAD
const HAMMOCK := SPREAD_FROM + (Vector2(1960.0, 1220.0) - SPREAD_FROM) * SPREAD
const MAILBOX := SPREAD_FROM + (Vector2(1085.0, 1645.0) - SPREAD_FROM) * SPREAD   # down-left of the well, clear of it
# The farm to the west, past the garden: windmill and greenhouse in the fields;
# the dock on the pond.
const WINDMILL := SPREAD_FROM + (Vector2(420.0, 1440.0) - SPREAD_FROM) * SPREAD
const GREENHOUSE := SPREAD_FROM + (Vector2(760.0, 1600.0) - SPREAD_FROM) * SPREAD
const DOCK := Vector2(470.0, 1070.0)
# The play corner to the south-east, and the village square to the south:
# the market, the bakery's oven and the statue in the middle.
const TREEHOUSE := SPREAD_FROM + (Vector2(2230.0, 1460.0) - SPREAD_FROM) * SPREAD
const PLAYGROUND := SPREAD_FROM + (Vector2(1960.0, 1730.0) - SPREAD_FROM) * SPREAD
const STALL := SPREAD_FROM + (Vector2(1640.0, 1880.0) - SPREAD_FROM) * SPREAD
const OVEN := SPREAD_FROM + (Vector2(1000.0, 1880.0) - SPREAD_FROM) * SPREAD
const STATUE := SPREAD_FROM + (Vector2(1320.0, 1980.0) - SPREAD_FROM) * SPREAD
# Out in the meadow: the hot spring in the far south-east, the observatory
# up on the north-west hill where the sky is clear.
const SPRING := SPREAD_FROM + (Vector2(2110.0, 1905.0) - SPREAD_FROM) * SPREAD
const OBSERVATORY := SPREAD_FROM + (Vector2(560.0, 640.0) - SPREAD_FROM) * SPREAD
## The materials mine: a cart under the ship that fills by itself
## (TSProfile.mine_stored), its node floating just over it.
const MINE := Vector2(1300.0, 985.0)
const MINE_NODE := MINE + Vector2(0.0, -90.0)
const MINE_HIT := -1             # the mine's entry in _node_hits
## The platform under the mine cart: a place each for the season's new critters
## the planet's trophy needs (TSProfile.season_stage). Not there when it needs none.
const STAGE := Vector2(1320.0, 1135.0)
const STAGE_GAP := 92.0
const STAGE_HIT := -4
const STAGE_DROP := 0.5          # seconds a newcomer takes to land on it
## The expeditions' flag, right of the ship, and the fuel tank on its left
## (TSExpeditions), with their entries in _node_hits.
const FLAG := Vector2(1790.0, 610.0)   # out past the ship's nose, on its own patch of dirt
const FLAG_SCALE := 1.3
const FUEL_TANK := Vector2(735.0, 500.0)   # up past the solar panels, clear of the ship's build nodes
const FLAG_HIT := -2
const TANK_HIT := -3
const FUEL := Color(1.0, 0.62, 0.25)
const LEAF := Color(0.48, 0.78, 0.5)
## The seasons a planet can be dressed for (TSProfile.planet_theme -- the
## season it was reached in): the ground's tint (and how far), the trees'
## four crown colours, what drifts down ("leaf" shapes in the crown colours,
## "snow", or "star": shooting stars), and the clutter strewn about.
## - autumn: golden grass, orange and red trees, fallen leaves and pumpkins;
## - christmas: snow on the ground, snowy pines, snowdrifts and presents, snowfall;
## - newyear: twilight-violet grass, silver and gold trees, stars and confetti;
## - valentine: pink grass, cherry-blossom trees, hearts and petals falling.
const THEMES := {
	"autumn": {"ground": Color(0.9, 0.76, 0.46), "tint": 0.6, "leaves": [Color(1.0, 0.56, 0.22), Color(0.94, 0.36, 0.26), Color(1.0, 0.78, 0.3), Color(0.86, 0.46, 0.2)],
		"fall": "leaf", "scatter": ["crater", "pebble", "leaves", "leaves", "pumpkin", "pebble"]},
	"christmas": {"ground": Color(0.96, 0.97, 1.0), "tint": 0.88, "leaves": [Color(0.26, 0.6, 0.38), Color(0.97, 0.98, 1.0), Color(0.2, 0.5, 0.32), Color(0.36, 0.7, 0.46)],
		"fall": "snow", "scatter": ["crater", "pebble", "snowdrift", "present", "snowdrift", "present"]},
	"newyear": {"ground": Color(0.7, 0.64, 0.9), "tint": 0.65, "leaves": [Color(0.86, 0.72, 1.0), Color(1.0, 0.84, 0.36), Color(0.62, 0.8, 1.0), Color(0.9, 0.9, 0.96)],
		"fall": "star", "scatter": ["crater", "pebble", "star", "confetti", "star", "pebble"]},
	"valentine": {"ground": Color(1.0, 0.8, 0.86), "tint": 0.6, "leaves": [Color(1.0, 0.72, 0.82), Color(1.0, 0.86, 0.9), Color(0.98, 0.56, 0.7), Color(1.0, 0.95, 0.96)],
		"fall": "leaf", "scatter": ["crater", "pebble", "heart", "leaves", "heart", "pebble"]},
}


## Worksites dressed for a season: [part, half-width of its roof]. At
## Christmas, a cap of snow on top (once built) and a string of coloured
## lights hung under it.
const SEASON_DRESS := {"christmas": {1: [50.0, 78.0, false], 2: [62.0, 0.0, true], 4: [62.0, 0.0, true], 5: [56.0, 34.0, true],
	18: [24.0, 34.0, true], 23: [74.0, 0.0, true], 24: [72.0, 0.0, true], 27: [44.0, 44.0, true]}}   # part: [half-width, how far under its top, snow?]
const LIGHTS := [Color(1.0, 0.36, 0.42), Color(1.0, 0.84, 0.36), Color(0.42, 0.78, 1.0), Color(0.5, 0.88, 0.56)]


## One worksite's seasonal dressing, sitting on what stands there now.
func _draw_dress(ci: CanvasItem, part: int) -> void:
	if _lv(part) < 1:
		return   # a heap of rubble gets no decorations
	var at: Vector2 = GROUND_NODES[part]
	var cfg: Array = SEASON_DRESS["christmas"][part]
	var top := at - Vector2(0.0, float((SPOT_TOPS[part] as Array)[clampi(_lv(part), 0, 4)]) - float(cfg[1]))
	var w: float = cfg[0]
	if not cfg[2]:
		top.y -= 22.0   # lights only: hung where the snow would have been
	if cfg[2]:
		_draw_snow_cap(ci, top, w)
	_draw_string_lights(ci, top, w, part)


func _draw_snow_cap(ci: CanvasItem, top: Vector2, w: float) -> void:
	# Snow on the top: a soft cap with a lumpy edge and a drip or two.
	var cap := PackedVector2Array()
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		cap.append(top + Vector2(cos(a) * w, sin(a) * 10.0 + 6.0))
	for k in 9:
		var x := w - 2.0 * w * float(k) / 8.0
		cap.append(top + Vector2(x, 10.0 + (5.0 if k % 2 == 1 else 0.0)))
	ci.draw_colored_polygon(cap, Color(0.99, 0.99, 1.0))
	var rim := cap.duplicate()
	rim.append(cap[0])
	ci.draw_polyline(rim, Color(INK, 0.55), 2.5, true)
	_ellipse(ci, top + Vector2(-w * 0.55, 18.0), 4.0, 6.0, Color(0.99, 0.99, 1.0))


func _draw_string_lights(ci: CanvasItem, top: Vector2, w: float, part: int) -> void:
	# Lights strung under the top, twinkling.
	var y := top.y + 22.0
	var prev := Vector2(top.x - w * 0.9, y)
	for k in 7:
		var x := top.x - w * 0.9 + w * 1.8 * float(k) / 6.0
		var p := Vector2(x, y + sin(float(k) / 6.0 * PI) * 9.0)
		ci.draw_line(prev, p, Color(INK, 0.6), 2.0, true)
		prev = p
		var on := 0.65 + 0.35 * sin(_t * 3.0 + float(k) * 1.7 + float(part))
		var bulb: Color = LIGHTS[(k + part) % LIGHTS.size()]
		ci.draw_circle(p + Vector2(0, 5), 5.0, Color(bulb, on), true, -1.0, true)


## A present on the ground, its foot at `p`.
func _draw_present(ci: CanvasItem, p: Vector2, k: float) -> void:
	_ellipse(ci, p + Vector2(0, 3.0 * k), 22.0 * k, 5.0 * k, SHADOW, false)
	var wrap: Color = [Color(1.0, 0.4, 0.46), Color(0.42, 0.72, 1.0), Color(0.5, 0.82, 0.56)][int(p.x) % 3]
	_box(ci, Rect2(p + Vector2(-16.0, -28.0) * k, Vector2(32.0, 28.0) * k), wrap)
	ci.draw_line(p + Vector2(0, -28.0) * k, p, BUTTER, 5.0 * k, true)
	ci.draw_line(p + Vector2(-16.0, -15.0) * k, p + Vector2(16.0, -15.0) * k, BUTTER, 5.0 * k, true)
	for side in [-1.0, 1.0]:
		_ellipse(ci, p + Vector2(side * 7.0, -32.0) * k, 7.0 * k, 4.5 * k, BUTTER)


## A tapped present rattles side to side on its foot, with a little hop.
func _shake(box: Control) -> void:
	if box.has_meta("shaking"):
		return
	box.set_meta("shaking", true)
	var t := box.create_tween()
	for a in [0.28, -0.24, 0.18, -0.12, 0.06, 0.0]:
		t.tween_property(box, "rotation", a, 0.06)
	t.parallel().tween_property(box, "position:y", box.position.y, 0.36).from(box.position.y - 6.0)
	t.tween_callback(func() -> void: box.remove_meta("shaking"))


## The theme the critters' planet is dressed for (its THEMES entry's key).
static func theme_name() -> String:
	var t := TSProfile.planet_theme
	if THEMES.has(t) or TSSeasons.has_theme(t):
		return t
	return "autumn"


static func theme() -> Dictionary:
	var t := theme_name()
	if THEMES.has(t):
		return THEMES[t]
	var look := TSSeasons.look_for(t)
	return look if not look.is_empty() else THEMES["autumn"]


## The camp set to draw for the planet on screen (a returning holiday points
## at its 2026 camp). Empty when that set is the original autumn camp.
static func camp_set() -> String:
	var set_name := TSSeasons.sites_set(theme_name())
	return set_name if TSSites.has(set_name) else ""


## Planet `number`'s colours (PLANETS, in turn), tinted for `season` (THEMES).
static func planet_colours(number: int, season: String) -> Dictionary:
	var look: Dictionary = THEMES.get(season, {})
	if look.is_empty():
		look = TSSeasons.look_for(season)
	if look.is_empty():
		look = THEMES["autumn"]
	var out: Dictionary = (PLANETS[(maxi(number, 1) - 1) % PLANETS.size()] as Dictionary).duplicate()
	out["ground"] = (out["ground"] as Color).lerp(look["ground"], float(look["tint"]))
	out["ground_dark"] = (out["ground_dark"] as Color).lerp((look["ground"] as Color).darkened(0.14), float(look["tint"]))
	return out


var _leaves: Array = THEMES["autumn"]["leaves"]   # this planet's crown colours

## The jobs, in the order critters take them.
const JOBS := [
	"pilot", "walk", "mechanic", "dig", "fish", "campfire", "campfire_b", "nap", "bounce",
	"peek", "flag", "kite", "telescope", "carry", "paint", "juggle", "sweep",
	"chase", "read", "dance", "crater", "swing", "perch", "bubbles", "stroll",
]
## Jobs on the ship, and their critters' sizes. Everyone else is on the ground.
const ON_SHIP := {"pilot": 56.0, "peek": 36.0, "nap": 60.0, "bounce": 58.0, "swing": 52.0, "perch": 56.0, "bubbles": 52.0, "mechanic": 62.0}
const GROUND_SIZE := 76.0        # a ground critter's size where it is nearest
## Where each standing job's feet go.
const FEET := {
	"flag": Vector2(1600, 770), "dig": Vector2(1400, 832), "paint": Vector2(1200, 830),
	"telescope": Vector2(1990, 700), "kite": Vector2(280, 760), "read": Vector2(700, 880),
	"fish": Vector2(800, 1016), "sweep": Vector2(1470, 1230), "campfire": FIRE + Vector2(-128, 36),
	"campfire_b": FIRE + Vector2(118, 36),
	"dance": Vector2(2390, 1000), "juggle": Vector2(2150, 1020), "crater": CRATER,
}
## The walkers: [from x, to x, feet y, speed].
const PATHS := {
	"walk": [600.0, 900.0, 1300.0, 0.07], "carry": [1700.0, 2000.0, 1520.0, 0.06],
	"stroll": [1500.0, 1900.0, 2070.0, 0.05],
}
const CHASE := Vector2(1060.0, 2230.0)       # the middle of the bug chase's loop

## Finished buildings: a camp spot at its top level becomes a camp job of its
## own, "spot<part>", worked beside it -- where the critter's feet go, from
## the spot's foot (it faces the building), and what it does there. A season
## that makes the spot something else can make the job something else too
## (SPOT_KIND_WORDS): an Ice Fishing Hut gets an angler, a Skating Rink a
## skater. These jobs are handed out before the everyday ones (_job_order).
const SPOT_JOBS := {
	0: [Vector2(105, 16), "cocoa"],        # Campfire: a warm mug
	1: [Vector2(-150, 28), "snooze"],      # Tent: a nap outside it
	2: [Vector2(-115, 30), "hammer"],      # Workbench: tapping away
	3: [Vector2(-125, 22), "water"],       # Garden: a watering can
	4: [Vector2(-115, 22), "bucket"],      # Well: a bucket drawn up
	5: [Vector2(-110, 24), "spyglass"],    # Lookout: binoculars
	15: [Vector2(-170, 26), "lounge"],     # Hammock: feet up with a drink
	16: [Vector2(125, 20), "munch"],       # Picnic Table: a sandwich
	17: [Vector2(0, 34), "hang"],          # Clothesline: hanging a sock up
	18: [Vector2(85, 22), "letter"],       # Mailbox: a letter to post
	19: [Vector2(115, 26), "pinwheel"],    # Windmill: a pinwheel of its own
	20: [Vector2(125, 18), "rod"],         # Dock: fishing off it
	21: [Vector2(-150, 24), "play"],       # Playground: bouncing about
	22: [Vector2(-95, 26), "climb"],       # Treehouse: up and down the rope
	23: [Vector2(125, 22), "sell"],        # Market Stall: coins changing hands
	24: [Vector2(125, 20), "pot"],         # Greenhouse: a seedling in a pot
	25: [Vector2(-130, 22), "soak"],       # Hot Spring: a towel on its head
	26: [Vector2(130, 22), "stargaze"],    # Observatory: looking up at the stars
	27: [Vector2(115, 22), "bake"],        # Oven: a tray of cookies
	28: [Vector2(-105, 22), "polish"],     # Statue: polishing it
}
## A season's building that holds more than one critter, by its name on the
## planet: {suffix: [feet from the spot's foot, kind, and true when it stands up on the building]}. "" is the spot's own
## job (its feet and kind replaced); the others are extra jobs, "spot<part><suffix>",
## handed out after every finished building has its critter (_job_order).
const SPOT_CREW := {
	"Dance Floor": {"": [Vector2(-62, -26), "boogie", true], "_2": [Vector2(58, -40), "boogie", true], "_dj": [Vector2(140, -96), "dj"]},   # New Year: two dancers, and the DJ behind the booth, head and headphones over it
	"Karaoke Stage": {"": [Vector2(-10, -30), "sing", true], "_a": [Vector2(-70, 70), "cheer"], "_b": [Vector2(75, 85), "cheer"]},   # New Year: a singer up on the stage, mic in hand, and two in the crowd
}

## A season's building named with one of these words gets that job instead
## (checked in order, against the name the spot has on this planet).
const SPOT_KIND_WORDS := [
	["Fishing", "rod"], ["Skating", "skate"], ["Cauldron", "stir"], ["Potion", "stir"],
	["Reading", "book"], ["Book", "book"], ["Homework", "book"], ["Dance", "boogie"],
	["Stage", "boogie"], ["Gazebo", "boogie"], ["Ferris", "play"], ["Sleigh Pad", "cheer"],
	["Mud Bath", "soak"], ["Jelly Pool", "soak"], ["Jungle Pool", "soak"], ["Tide Pool", "soak"],
	["Cocoa Fountain", "cocoa"], ["Sled", "play"],
]

# Left alone, Home runs at IDLE_FPS: the camp's crew and flames don't need
# 60, and every frame repaints whatever moves on screen (the battery and the
# phone's warmth thank it). Any touch -- a card, a button, a drag -- brings
# back the full rate for AWAKE_SECONDS, as do a pan's glide and the launch.
const IDLE_FPS := 30
const AWAKE_SECONDS := 3.0

var _t := 0.0
var _awake_until := AWAKE_SECONDS   # in _t: full rate as Home opens, for its pop-ups
var _painted := -1.0            # in _t: the moving layers' last repaint
var _xf := Transform2D()        # ship coordinates -> world coordinates
var _world: Control             # everything that pans
var _sky_layer: Control         # the sky: its time of day (drawn once)
var _stars_layer: Control       # its twinkling stars or dots, the one part that moves
var _sky_bodies: Control        # the sun or moon (drawn once)
var _fireworks: TSFireworks       # New Year: fireworks bursting now and then in the sky
var _shooting: Control           # New Year: shooting stars in place of the leaves
var _ground: Control            # ground, scenery and shadows
var _lights: Control            # night only: the fire's glow, the ship's lights, lanterns
var _painters: Array = []       # layers that redraw every frame
var _ship_layer: Control
var _props_layer: Control       # over the ship: the heap, ladder and flag
var _glass_layer: Control       # the dome glass and porthole rims, over the crew inside
var _lip_layer: Control         # the crater's front lip
var _stage_places := 0          # how many places the platform has (0: no platform)
var _stage_crew: Array = []     # who stands there: _crew entries, left to right
var _stage_show := INF           # in _t: when the view moves to the platform, for a newcomer
var _overlay: Control           # tools, lines, smoke: over everything
var _crew_key := ""             # builders and expeditions when the camp jobs were last handed out
var _spot_kinds := {}           # "spot<part>" -> its job's kind (SPOT_JOBS), as this planet names the spot
var _crew: Array = []           # {icon, job, size, phase, centre, feet} (and antic, antic_at while it does one)
## Antics: now and then (every ANTIC_GAP seconds) a ground critter in view
## breaks off its job to do something silly for a moment -- a backflip, a
## sneeze, a spin till it's dizzy, a trip, a wave, a doze, a jelly wobble,
## hiccups, a moonwalk, puffing up -- then gets back to it.
const ANTICS := {"flip": 0.9, "sneeze": 1.6, "spin": 2.4, "trip": 2.4, "wave": 2.0, "doze": 3.2,
	"jelly": 1.4, "hiccup": 2.0, "moonwalk": 2.4, "puff": 1.8}
const ANTIC_GAP := Vector2(4.0, 10.0)
var _next_antic := 3.0
var _antic_rng := RandomNumberGenerator.new()
var _jobs := {}                 # job -> its crew entry, for the props
var _hull := Color(1.0, 0.74, 0.82)   # the ship's pink and cream
var _trim := Color(1.0, 0.97, 0.9)
var _stars: Array = []          # [position, size, phase]
var _levels: Array = []         # each ship part's level (TSProfile.PARTS): 0 broken
var _planet: Dictionary = PLANETS[0]   # this planet's colours
var _sky: Dictionary = TSToon.SKIES[0]   # the time of day, as on the current level
## How far launch prep has come: 0 crashed, 1 righted on its legs amid
## scaffolding, 2 upright on the launch pad (every part fixed).
var _stage := 0
var _tilt := SHIP_TILT          # the ship's pose for the stage
var _ship_at := SHIP_AT
var _ship_depth := SHIP_DEPTH   # where the ship meets the ground, for draw order
var _pose := Transform2D()      # _xf before any lift-off
var _launch_start := -1.0       # when lift-off began (see launch), or -1
var _pad_layer: Control         # behind the ship: scaffolding, launch pad, gantry
var _scatter: Array = []        # ground decoration: [kind, position, size]
var _presents := {}             # scatter index -> its own layer, so a tapped present can shake
var _trees: Array = []          # autumn trees in the meadow: [position, size, colour index]
var _falling: Array = []        # drifting leaves: [x, y, fall speed, sway phase, colour index, size]

## Where the build nodes on the ground float, in world coordinates (above each
## camp spot, and the solar panels' stand), by TSProfile.PARTS index.
## Each camp spot's build node (and the solar panels'): just under where the
## spot stands, so it stays put however tall the spot is built up.
const GROUND_NODES := {0: FIRE, 1: TENT, 2: BENCH, 3: GARDEN, 4: WELL, 5: LOOKOUT, 14: SOLAR,
	15: HAMMOCK, 16: PICNIC, 17: CLOTHESLINE, 18: MAILBOX, 19: WINDMILL, 20: DOCK, 21: PLAYGROUND, 22: TREEHOUSE, 23: STALL,
	24: GREENHOUSE, 25: SPRING, 26: OBSERVATORY, 27: OVEN, 28: STATUE, 29: FUEL_TANK}
## How tall each of those is drawn at levels 0-4, in world units over its
## spot -- measured by tools/measure_camp_tops.gd (rerun it after redrawing one).
const SPOT_TOPS := {
	0: [9, 59, 59, 72, 128],   # Campfire
	1: [42, 106, 149, 149, 168],   # Tent
	2: [35, 60, 109, 109, 139],   # Workbench
	3: [38, 38, 47, 47, 135],   # Garden
	4: [56, 72, 170, 170, 170],   # Well
	5: [43, 138, 156, 225, 260],   # Lookout
	14: [19, 82, 82, 92, 93],   # Solar Panels
	15: [107, 107, 107, 182, 182],   # Hammock
	16: [35, 64, 70, 75, 110],   # Picnic Table
	17: [119, 123, 123, 123, 138],   # Clothesline
	18: [11, 102, 102, 117, 117],   # Mailbox
	19: [79, 261, 260, 260, 260],   # Windmill
	20: [18, 65, 104, 152, 152],   # Dock
	21: [11, 174, 174, 174, 174],   # Playground
	22: [320, 378, 378, 378, 378],   # Treehouse
	23: [82, 172, 193, 193, 233],   # Market Stall
	24: [24, 194, 194, 194, 194],   # Greenhouse
	25: [11, 46, 46, 46, 124],   # Hot Spring
	26: [48, 125, 219, 276, 276],   # Observatory
	27: [46, 91, 188, 188, 188],   # Oven
	28: [136, 136, 157, 201, 201],   # Statue
	29: [14, 150, 150, 150, 150],   # Fuel Tank (one level)
}
const NODE_GAP := 10.0           # on screen, between a spot's top and its node's rim
## The ship parts' nodes ring the ship (too many to sit on the hull itself):
## each at its own angle round SHIP_MIDDLE, in ship coordinates (0 towards the
## nose, 90 the belly), on an oval SHIP_RING across, with a dotted line in to
## where its part is (SHIP_SPOTS). The belly's gap is the mine's (MINE_NODE).
const SHIP_MIDDLE := Vector2(270.0, 180.0)
const SHIP_RING := Vector2(270.0, 190.0)
const SHIP_SLOTS := {12: 10.0, 13: 55.0, 11: 125.0, 6: 160.0, 10: 200.0, 9: 240.0, 7: 280.0, 8: 320.0}
const SHIP_SPOTS := {6: NOZZLE, 7: PATCH, 8: DOME, 9: ANTENNA_UP, 10: FIN_TIP, 11: Vector2(256.0, 204.0), 12: Vector2(466.0, 200.0), 13: Vector2(270.0, 262.0)}
const NODE_R := 32.0            # a node's circle, on screen
const GROUND_TILES := Vector2i(4, 5)   # the still ground's clutter, in tiles the renderer can skip out of view
const SPOT_REACH := 520.0       # how far round its spot a camp spot draws (a windmill's sails, a treehouse's crown)
const EDGE_INSET := 44.0        # how far inside node_area an edge arrow sits

## Home turns the nodes on (once the camp is open to the player) and says
## which part of the screen its menus leave open, in this control's space.
var nodes_enabled := false
var nodes_hushed := false       # the nodes hidden and untappable for a moment (the first campfire just lit)
var node_area := Rect2()
var _nodes: Control             # the build nodes and edge arrows, over the world
var _node_hits: Array = []      # [rect, part] for the nodes drawn last frame
var _edge_hits: Array = []      # [rect, part] for the edge arrows
var _glide_to = null            # an offset the world is gliding to, or null
var _builder_icons := {}        # part -> the TSIcon of the critter building it

var _offset := Vector2.ZERO     # where the world sits on screen
const SKY_ABOVE := 120.0         # how far past the world's top the view may rise: more sky
const ZOOM := 0.78              # the world as Home opens: drawn a little small, so more of the camp shows
const ZOOM_MIN := 0.7           # the furthest a pinch zooms out
const ZOOM_MAX := 1.6           # and the closest it zooms in
var _zoom := ZOOM               # the zoom now (pinch, or the mouse wheel)
var _touches := {}              # finger index -> where it is, for the pinch
var _pinch_from := 0.0          # the fingers' spread as the pinch began, and the zoom then
var _pinch_zoom := ZOOM
var _pinch_mid := Vector2.ZERO   # the fingers' middle at the last pinch step
var _velocity := Vector2.ZERO   # a flick's glide
var _dragging := false
var _drag_moved := 0.0
var _press_at := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for i in TSProfile.PART_COUNT:
		_levels.append(TSProfile.part_level_of(i))
	_leaves = theme()["leaves"]
	_planet = planet_colours(TSProfile.planet_number, theme_name())
	_sky = TSToon.sky_for_level(TSProfile.last_level)
	_set_pose()
	_make_scenery()

	_world = Control.new()
	_world.size = Vector2(W, H)
	_world.scale = Vector2.ONE * _zoom
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	# The sky in three layers, so only its twinkling stars repaint each frame
	# (the whole sky did, 60 times a second, for a few stars).
	_sky_layer = _layer(_draw_sky, -2.0)
	_stars_layer = _layer(_draw_stars, -1.99)
	_sky_bodies = _layer(_draw_sky_bodies, -1.98)
	_painters.erase(_sky_layer)
	_painters.erase(_sky_bodies)
	if TSSeasons.wants_fireworks(theme_name()):
		_make_fireworks()
	# At Christmas, now and then, Santa's sleigh across the sky in view.
	if TSSleigh.in_season():
		var sleigh := TSSleigh.new()
		sleigh.set_meta("depth", -1.97)
		sleigh.area = func() -> Rect2:
			var v := _visible_world()
			var low := minf(_horizon(v.get_center().x) + 30.0, v.end.y)   # down to the treetops (they stand in front)
			var high := maxf(v.position.y + 40.0, 20.0)
			return Rect2(v.position.x, high, v.size.x, low - high) if low - high > 120.0 else Rect2()
		_world.add_child(sleigh)
	# The ground itself -- its colours, horizon, trees on it and everything
	# strewn about -- never changes, so it is drawn once; the pond's shimmer and
	# the moving shadows go on the layer above it, redrawn every frame.
	var ground_still := _spot_layer(_draw_ground_still, -1.5)
	_painters.erase(ground_still)
	for tx in GROUND_TILES.x:
		for ty in GROUND_TILES.y:
			var tile := Rect2(W * tx / GROUND_TILES.x, H * ty / GROUND_TILES.y, W / GROUND_TILES.x, H / GROUND_TILES.y)
			_area_layer(tile.grow(170.0), func(ci: Control): _draw_ground_tile(ci, tile), -1.4)   # still: drawn once
	# Presents each on a layer of their own (still, drawn once), pivoting at
	# their foot, so a tap can shake one.
	for n in _scatter.size():
		var item: Array = _scatter[n]
		if item[0] != "present":
			continue
		var foot: Vector2 = item[1]
		var k: float = float(item[2]) * _depth_scale(foot.y)
		var box := _area_layer(Rect2(foot - Vector2(40, 50) * k, Vector2(80, 60) * k), func(ci: Control): _draw_present(ci, foot, k), foot.y)
		box.pivot_offset = Vector2(40, 50) * k
		_presents[n] = box
	_ground = _layer(_draw_ground, -1.0)
	_pad_layer = _spot_layer(_draw_pad, _ship_depth - 2.0)
	_ship_layer = _layer(_draw_ship, _ship_depth)
	_props_layer = _layer(_draw_ship_props, _ship_depth + 1.0)
	_glass_layer = _layer(_draw_ship_glass, _ship_depth + 3.0)
	_overlay = _layer(_draw_overlay, 99999.0)
	if str(theme().get("fall", "")) == "star":
		_shooting = _layer(_draw_shooting_stars, 99999.5)
	# Off on an expedition, or building (at the build, _sync_builders): not at a camp job.
	var owned := _owned_critters().filter(func(c: int) -> bool: return not TSExpeditions.is_away(c) and not TSExpeditions.is_building(c))
	_make_stage()
	owned = owned.filter(func(c: int) -> bool: return not _stage_crew.any(func(e: Dictionary) -> bool: return int(e["who"]) == c))   # on the platform instead
	if owned.is_empty():
		owned = [TSProfile.avatar()]
	var order := _job_order()
	for i in mini(owned.size(), order.size()):
		_add_crew(int(owned[i]), "walk" if owned.size() == 1 else str(order[i]), i)
	_prefer_campfire_friends()
	# The camp spots and the solar panels, each sorted in where it stands.
	for spot in [[_draw_campfire, FIRE], [_draw_tent, TENT], [_draw_bench, BENCH], [_draw_garden, GARDEN], [_draw_well, WELL], [_draw_lookout, LOOKOUT], [_draw_solar, SOLAR],
			[_draw_hammock, HAMMOCK], [_draw_picnic, PICNIC], [_draw_clothesline, CLOTHESLINE], [_draw_mailbox, MAILBOX], [_draw_windmill, WINDMILL],
			[_draw_dock, DOCK], [_draw_playground, PLAYGROUND], [_draw_treehouse, TREEHOUSE], [_draw_stall, STALL], [_draw_greenhouse, GREENHOUSE],
			[_draw_spring, SPRING], [_draw_observatory, OBSERVATORY], [_draw_oven, OVEN], [_draw_statue, STATUE], [_draw_mine, MINE], [_draw_fuel_tank, FUEL_TANK]]:
		var at: Vector2 = spot[1]
		var painter: Callable = spot[0]
		# On a season's planet each camp spot is that season's work site (TSSites).
		var part := _camp_part_at(at)
		if part >= 0 and part != TSProfile.CAMP_FUEL_TANK and camp_set() != "":
			painter = func(ci: Control) -> void: _draw_site(ci, part)
		var layer := _area_layer(Rect2(at - Vector2(SPOT_REACH, SPOT_REACH), Vector2(SPOT_REACH * 2.0, SPOT_REACH + 140.0)), painter, at.y)
		layer.set_meta("at", at)
		_painters.append(layer)
	# The fuel line from the tank to the ship, under everything past the tank.
	_spot_layer(_draw_fuel_line, FUEL_TANK.y - 1.0)
	# The expeditions' flag, once the camp is open (nodes_enabled).
	_spot_layer(_draw_flag, FLAG.y)
	# The season's dressing on some worksites, over each one (snow and lights at Christmas).
	if SEASON_DRESS.has(theme_name()) and camp_set() == "":
		for part: int in SEASON_DRESS[theme_name()]:
			var spot_at: Vector2 = GROUND_NODES[part]
			var dress := _area_layer(Rect2(spot_at - Vector2(SPOT_REACH, SPOT_REACH), Vector2(SPOT_REACH * 2.0, SPOT_REACH + 140.0)), func(ci: Control): _draw_dress(ci, part), spot_at.y + 0.5)
			_painters.append(dress)
	for tree in _trees:
		var foot: Vector2 = tree[0]
		_area_layer(Rect2(foot - Vector2(190, 300), Vector2(380, 340)), func(ci: Control): _draw_tree(ci, tree), foot.y)   # still: drawn once
	if _jobs.has("crater"):
		_lip_layer = _layer(_draw_crater_lip, CRATER.y + 1.0)
	# The time of day, as on the player's current level (TSToon.SKIES): the
	# sky draws itself, and everything under it takes the light -- moonlit at
	# night, warm at sunset.
	# Two floodlights stand on the ground by the ship at night (their beams
	# are on the lights layer); the lamps themselves take the moonlight.
	if float(_sky["stars"]) > 0.5:
		_spot_layer(_draw_spot_lamps, _ship_depth + 40.0)
	for child in _world.get_children():
		if child != _sky_layer and child != _stars_layer and child != _sky_bodies and child != _fireworks and child != _shooting:
			(child as CanvasItem).modulate = _sky["world"]
	# At night the camp lights up: the fire, the ship, lanterns. Added on
	# top, untinted, brightening what is under them.
	if float(_sky["stars"]) > 0.5:
		_spot_layer(_draw_wolf_eyes, -1.39)   # just over the far trees; untinted, so they glow
		_lights = _layer(_draw_lights, 1.0e9)
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lights.material = add
		if _fireworks != null:
			_fireworks.material = add
	# The build nodes: on screen, over the world (and its night tint).
	_nodes = Control.new()
	_nodes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nodes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nodes.draw.connect(_draw_nodes)
	add_child(_nodes)
	_home_view()
	_last_view = _view_size()
	resized.connect(_refit)
	_process(0.0)


## The platform and who stands on it. Anyone new drops in from above, one
## after another, a moment after Home opens.
func _make_stage() -> void:
	_stage_places = TSProfile.season_critters_needed() if TSNav.collection_unlocked() else 0
	if _stage_places == 0:
		return
	_area_layer(Rect2(STAGE - Vector2(220.0, 70.0), Vector2(440.0, 130.0)), _draw_stage, STAGE.y - 14.0)   # still: drawn once
	var stage := TSProfile.season_stage()
	var on: Array = stage["on"]
	var came := 0
	for i in on.size():
		var s := GROUND_SIZE * _depth_scale(STAGE.y)
		var icon := TSIcon.make("critter", s, on[i])
		icon.size = Vector2(s, s)
		icon.pivot_offset = Vector2(s, s) * 0.5
		if TSExpeditions.is_away(on[i]):   # its place is kept
			icon.self_modulate.a = 0.4
		_world.add_child(icon)
		var entry := {"icon": icon, "job": "stage", "who": on[i], "size": s, "phase": float(i) * 1.7, "centre": Vector2.ZERO, "feet": _stage_place(i) + Vector2(0.0, 12.0)}
		if (stage["new"] as Array).has(on[i]):
			entry["lands"] = 1.2 + 0.6 * came + STAGE_DROP
			came += 1
			_stage_show = 0.5
			_awake_until = maxf(_awake_until, float(entry["lands"]) + 1.0)
		_crew.append(entry)
		_stage_crew.append(entry)


## Where place `i` on the platform is, in world coordinates.
func _stage_place(i: int) -> Vector2:
	return STAGE + Vector2((i - (_stage_places - 1) * 0.5) * STAGE_GAP, -4.0)


## A low round platform in the season's colours with a ringed place for each
## critter, a question mark on it until someone comes.
func _draw_stage(ci: Control) -> void:
	var rx := _stage_places * STAGE_GAP * 0.5 + 28.0
	var top: Color = (_leaves[0] as Color).lerp(Color.WHITE, 0.35)
	_ellipse(ci, STAGE + Vector2(0.0, 22.0), rx + 8.0, 34.0, SHADOW, false)
	_ellipse(ci, STAGE + Vector2(0.0, 13.0), rx, 34.0, top.darkened(0.25))
	_ellipse(ci, STAGE, rx, 34.0, top)
	var font := TSToon.hand_font()
	for i in _stage_places:
		var p := _stage_place(i) + Vector2(0.0, 4.0)
		_ellipse(ci, p, 36.0, 17.0, BUTTER)
		_ellipse(ci, p, 28.0, 12.0, Color(1.0, 0.98, 0.93), false)
		if i >= _stage_crew.size():
			ci.draw_string_outline(font, p + Vector2(-40.0, 6.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 46, 12, INK)
			ci.draw_string(font, p + Vector2(-40.0, 6.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 46, Color.WHITE)


## Taps on the platform or anyone on it.
func _add_stage_hit(inner: Rect2) -> void:
	if _stage_places == 0:
		return
	var half := _stage_places * STAGE_GAP * 0.5 + 28.0
	var r := Rect2(_world.position + (STAGE + Vector2(-half, -70.0)) * _zoom, Vector2(half * 2.0, 118.0) * _zoom).intersection(inner.grow(NODE_R))
	if r.has_area():
		_node_hits.append([r, STAGE_HIT])


## A layer whose painter draws on it (it is passed the layer).
func _spot_layer(painter: Callable, depth: float) -> Control:
	var c := Control.new()
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter.bind(c))
	c.set_meta("depth", depth)
	_world.add_child(c)
	_painters.append(c)
	return c


func _layer(painter: Callable, depth: float) -> Control:
	var c := Control.new()
	c.size = Vector2(W, H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	c.set_meta("depth", depth)
	_world.add_child(c)
	_painters.append(c)
	return c


## A layer covering only `area` of the world -- it draws in world coordinates
## all the same -- so the renderer skips it whenever that area is out of view.
## (A layer the size of the world is drawn every frame, seen or not.)
func _area_layer(area: Rect2, painter: Callable, depth: float) -> Control:
	var c := Control.new()
	c.position = area.position
	c.size = area.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_set_transform(-c.position)
		painter.call(c))
	c.set_meta("depth", depth)
	_world.add_child(c)
	return c


func _make_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	while _stars.size() < 160:   # up into the sky past the top (SKY_ABOVE) too
		var p := Vector2(rng.randf_range(10.0, W - 10.0), rng.randf_range(10.0 - SKY_ABOVE, 300.0))
		if p.y < _horizon(p.x) - 24.0:
			_stars.append([p, rng.randf_range(3.0, 8.0), rng.randf() * TAU])
	# The meadow's clutter and trees keep clear of everything built or worked at.
	var keep_clear := [SHIP_AT, POND, MOUND, FIRE, CRATER, Vector2(1250, 930), STAGE, CHASE, TENT, BENCH, GARDEN, WELL, LOOKOUT, SOLAR, FLAG, FUEL_TANK,
		HAMMOCK, PICNIC, CLOTHESLINE, MAILBOX, WINDMILL, DOCK, PLAYGROUND, TREEHOUSE, STALL, GREENHOUSE, SPRING, OBSERVATORY, OVEN, STATUE]
	while _scatter.size() < 150:
		var p := Vector2(rng.randf_range(20.0, W - 20.0), rng.randf_range(_horizon(W * 0.5) + 30.0, H - 20.0))
		if p.y < _horizon(p.x) + 20.0:
			continue
		var clear := true
		for q in keep_clear:
			clear = clear and p.distance_to(q) > 170.0
		if not clear:
			continue
		var kinds: Array = theme()["scatter"]
		var kind: String = kinds[rng.randi() % kinds.size()]
		_scatter.append([kind, p, rng.randf_range(0.7, 1.3)])
	_scatter.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Vector2).y < (b[1] as Vector2).y)
	# The season's trees round the meadow, clear of everything built or worked
	# at: neither crown nor trunk over a spot, nor a spot standing in front of a
	# crown (a crown rises about 340 over its foot; a spot up to about 260).
	var shade: Array = keep_clear + FEET.values() + [SHIP_AT - Vector2(0.0, 270.0)]   # nor over a critter at work, or behind the ship
	var tries := 0
	while _trees.size() < 9 and tries < 1000:
		tries += 1
		var p := Vector2(rng.randf_range(80.0, W - 80.0), rng.randf_range(_horizon(W * 0.5) + 120.0, H - 120.0))
		var clear := true
		for q in shade:
			clear = clear and p.distance_to(q) > 240.0 and (absf(p.x - q.x) > 300.0 or q.y < p.y - 340.0 or q.y > p.y + 260.0)
		for t in _trees:
			clear = clear and p.distance_to(t[0]) > 300.0
		if clear:
			_trees.append([p, rng.randf_range(0.85, 1.15), rng.randi() % _leaves.size()])
	# Leaves drifting down all over.
	for n in 70:
		_falling.append([rng.randf_range(0.0, W), rng.randf_range(0.0, H), rng.randf_range(28.0, 55.0), rng.randf() * TAU, rng.randi() % _leaves.size(), rng.randf_range(9.0, 15.0)])


## The avatar first, then every other critter the player owns.
static func _owned_critters() -> Array:
	var out: Array = [TSProfile.avatar()]
	for i in TSProfile.CRITTER_COUNT:
		if i != TSProfile.avatar() and TSProfile.is_critter_unlocked(i):
			out.append(i)
	return out


## Where the planet meets the sky: it curves away at the edges of the world.
func _horizon(x: float) -> float:
	var u := (x - W * 0.5) / (W * 0.5)
	return 330.0 + u * u * 70.0


## Nearer (lower) things are drawn bigger: the three-quarter view's depth.
func _depth_scale(y: float) -> float:
	return clampf(lerpf(0.8, 1.12, (y - 420.0) / 1200.0), 0.8, 1.12)


# -- panning -------------------------------------------------------------------

## Starts with the ship in the open middle of Home, between the top bar and
## the chest tray.
func _home_view() -> void:
	var view := _view_size()
	# Centred on the ship as it stands (tall when it is upright on the pad).
	_offset = Vector2(view.x * 0.56, view.y * (0.42 if _stage < 2 else 0.36)) - (_ship_at + Vector2(-10.0, -10.0)) * _zoom
	_clamp_offset()


## The screen changed size (a foldable opened or closed): the world point that
## was in the middle stays in the middle, zoomed in if the ground would now
## run short of the wider screen.
var _last_view := Vector2.ZERO
func _refit() -> void:
	var view := _view_size()
	if _last_view == Vector2.ZERO or view.is_equal_approx(_last_view):
		return
	var middle := (_last_view * 0.5 - _offset) / _zoom
	_last_view = view
	_zoom = maxf(_zoom, maxf(ZOOM_MIN, maxf(view.x / W, view.y / H)))
	_world.scale = Vector2.ONE * _zoom
	_offset = view * 0.5 - middle * _zoom
	_glide_to = null
	_velocity = Vector2.ZERO
	_clamp_offset()
	_world.position = _offset.round()
	_process(0.0)


func _view_size() -> Vector2:
	return size if size.x > 0.0 else Vector2(720.0, 1280.0)


## The part of the world on screen now, in world coordinates.
func _visible_world() -> Rect2:
	return Rect2(-_world.position / _zoom, _view_size() / _zoom)


func _clamp_offset() -> void:
	var view := _view_size()
	_offset.x = clampf(_offset.x, view.x - W * _zoom, 0.0)
	_offset.y = clampf(_offset.y, view.y - H * _zoom, SKY_ABOVE * _zoom)


## Any input at all, menus' included (it isn't taken): the full frame rate.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask == 0):
		_awake_until = _t + AWAKE_SECONDS


func _exit_tree() -> void:
	Engine.max_fps = 0


## The frame rate for now: full while anything is being touched or moving.
func _pace() -> void:
	var busy := _t < _awake_until or _dragging or not _touches.is_empty() or _velocity.length() > 5.0 \
		or _glide_to != null or _launch_start >= 0.0 or not is_visible_in_tree()
	var fps := 0 if busy else IDLE_FPS
	if Engine.max_fps != fps:
		Engine.max_fps = fps


# Drags on any part of Home the menus leave uncovered (the buttons and cards
# take their own touches first) pan the world; a quick tap on a critter
# makes it hop.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Zooming: two fingers pinch (about their middle), or the mouse wheel and a
	# trackpad pinch (about the pointer).
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and get_global_rect().has_point(mb.position):
			zoom_at(_zoom * (1.1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), mb.position)
			return
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_at(_zoom * mg.factor, mg.position)
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var at: Vector2 = event.position
		var idx: int = event.index
		if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
			_touches.erase(idx)
		elif event is InputEventScreenDrag or get_global_rect().has_point(at):
			_touches[idx] = at
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var spread := (pts[0] as Vector2).distance_to(pts[1])
			var middle := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			if event is InputEventScreenTouch:
				# The second finger down: a pinch begins, and the drag (or a tap) ends.
				_pinch_from = spread
				_pinch_zoom = _zoom
				_pinch_mid = middle
				_dragging = false
				_velocity = Vector2.ZERO
			elif _pinch_from > 0.0:
				# The camp follows the fingers' middle as it moves, and zooms about it.
				_offset += middle - _pinch_mid
				_pinch_mid = middle
				_clamp_offset()
				zoom_at(_pinch_zoom * spread / _pinch_from, middle)
				_world.position = _offset.round()
			return
		_pinch_from = 0.0
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index != 0:
			return
		if touch.pressed:
			if not get_global_rect().has_point(touch.position):
				return
			_dragging = true
			_drag_moved = 0.0
			_velocity = Vector2.ZERO
			_glide_to = null
			_press_at = touch.position
		elif _dragging:
			_dragging = false
			if _drag_moved < 12.0:
				_poke(touch.position)
	elif event is InputEventScreenDrag and _dragging:
		var drag := event as InputEventScreenDrag
		if drag.index != 0:
			return
		_offset += drag.relative
		_drag_moved += drag.relative.length()
		_velocity = drag.velocity
		_clamp_offset()


## Zooms the world to `z` (kept between ZOOM_MIN and ZOOM_MAX, and never so far
## out that the ground runs short of the screen), keeping the world point under
## `at` (a screen point) where it is.
func zoom_at(z: float, at: Vector2) -> void:
	var view := _view_size()
	var lowest := maxf(ZOOM_MIN, maxf(view.x / W, view.y / H))
	z = clampf(z, lowest, ZOOM_MAX)
	if is_equal_approx(z, _zoom):
		return
	var local := at - get_global_rect().position
	_offset = local - (local - _offset) * (z / _zoom)
	_zoom = z
	_world.scale = Vector2.ONE * _zoom
	_glide_to = null
	_clamp_offset()
	_world.position = _offset.round()


func _poke(at: Vector2) -> void:
	for hit in _node_hits:
		if (hit[0] as Rect2).has_point(at):
			TSSfx.play("tap")
			if int(hit[1]) == MINE_HIT:
				mine_tapped.emit()
			elif int(hit[1]) == STAGE_HIT:
				for c in _stage_crew:
					c["hop"] = _t
				stage_tapped.emit()
			elif int(hit[1]) == FLAG_HIT:
				expedition_tapped.emit("")
			elif int(hit[1]) == TANK_HIT:
				expedition_tapped.emit("fuel")
			else:
				part_tapped.emit(int(hit[1]))
			return
	for hit in _edge_hits:
		if (hit[0] as Rect2).has_point(at):
			TSSfx.play("tap")
			glide_to_part(int(hit[1]))
			return
	# A present on the ground: a little hop of sparkle, and Home sees what's in it.
	for n in _presents:
		var item: Array = _scatter[n]
		var on_screen: Vector2 = _world.position + ((item[1] as Vector2) + Vector2(0, -14.0)) * _zoom
		if on_screen.distance_to(at) < 34.0 * _zoom * float(item[2]) + 10.0:
			TSSfx.play("tap")
			_shake(_presents[n])
			present_tapped.emit(on_screen)
			return
	for c in _crew:
		var icon: TSIcon = c["icon"]
		if icon.get_global_rect().abs().has_point(at):   # abs: a crew member facing left is flipped (negative scale)
			c["hop"] = _t
			TSSfx.play("tap")
			return


# -- build nodes ------------------------------------------------------------------

## Which parts show a node now: camp spots with a step left and -- only once
## the camp is finished -- ship parts with one left. None during lift-off.
func _node_parts() -> Array:
	var out: Array = []
	if not nodes_enabled or _launch_start != -1.0:
		return out
	for i in TSProfile.PART_COUNT:
		if TSProfile.is_part_available(i) and not TSProfile.is_part_max_level(i):
			out.append(i)
	return out


## Where a part's node floats, in world coordinates.
func _node_world(i: int) -> Vector2:
	if GROUND_NODES.has(i):   # the spot's foot (the node sits just under it: _node_lift)
		return GROUND_NODES[i] as Vector2
	var a := deg_to_rad(float(SHIP_SLOTS[i]))
	return _xf * (SHIP_MIDDLE + Vector2(cos(a) * SHIP_RING.x, sin(a) * SHIP_RING.y))


## Where a part's node is on screen (this control's space).
func node_screen_position(i: int) -> Vector2:
	return _world.position + _node_world(i) * _zoom - _node_lift(i)


## The camp spot standing at `at` (a GROUND_NODES place), or -1 (the solar
## panels, the mine).
func _camp_part_at(at: Vector2) -> int:
	for i: int in GROUND_NODES:
		if GROUND_NODES[i] == at and TSProfile.is_camp(i):
			return i
	return -1


## A season's work site for camp spot `part` (TSSites), once its wave is open.
func _draw_site(ci: Control, part: int) -> void:
	if not _spot_open(part):
		return
	var at: Vector2 = GROUND_NODES[part]
	TSSites.draw(self, ci, camp_set(), part, _lv(part), at, _depth_scale(at.y))


## A camp spot's node sits on screen just under the spot's foot, whatever the
## zoom (so a tall building never pushes it off the top of the screen); a
## ship part's sits on its ring. (Negative: it drops the node.)
func _node_lift(i: int) -> Vector2:
	return Vector2(0.0, -(NODE_R + 4.0 + NODE_GAP)) if GROUND_NODES.has(i) else Vector2.ZERO


## The ship and its scaffold on screen (a walkthrough's spotlight), in the
## world's own coordinates at its current zoom.
func ship_screen_rect() -> Rect2:
	var at := _world.position + (_xf * SHIP_MIDDLE) * _zoom
	var size := Vector2(560.0, 410.0) * _zoom
	return Rect2(at - size * 0.5 - Vector2(0.0, 35.0 * _zoom), size)


## The open part of Home the nodes keep to.
func _area() -> Rect2:
	return node_area if node_area.has_area() else Rect2(Vector2.ZERO, _view_size())


## Glides the world over so a part's node sits in the middle of the open area
## (for a ship part, the ship and its whole ring of nodes).
func glide_to_part(i: int) -> void:
	var at := _xf * SHIP_MIDDLE if SHIP_SLOTS.has(i) else _node_world(i)
	var o := _area().get_center() - at * _zoom
	var view := _view_size()
	_glide_to = Vector2(clampf(o.x, view.x - W * _zoom, 0.0), clampf(o.y, view.y - H * _zoom, 0.0))
	_velocity = Vector2.ZERO


## Still on its way to a glide_to_part (or an edge arrow's) spot.
func is_gliding() -> bool:
	return _glide_to != null


## The part levels have changed (a node was spent): the scene catches up --
## and if enough of the ship is fixed, it is righted or set on its pad.
func refresh_parts() -> void:
	for i in TSProfile.PART_COUNT:
		_levels[i] = TSProfile.part_level_of(i)
	_prefer_campfire_friends()
	if launch_stage() != _stage:
		_set_pose()
		_pad_layer.set_meta("depth", _ship_depth - 2.0)
		_ship_layer.set_meta("depth", _ship_depth)
		_props_layer.set_meta("depth", _ship_depth + 1.0)
		_glass_layer.set_meta("depth", _ship_depth + 3.0)


func _draw_nodes() -> void:
	_node_hits.clear()
	_edge_hits.clear()
	if nodes_hushed:
		return
	var area := _area()
	var inner := area.grow(-NODE_R - 6.0)
	# The mine under the ship, whenever the nodes are out.
	if nodes_enabled and _launch_start == -1.0:
		var mp := _world.position + MINE_NODE * _zoom
		if inner.has_point(mp):
			_draw_mine_node(mp + Vector2(0.0, sin(_t * 2.4) * 4.0))
		_draw_expedition_nodes(inner)
		_add_stage_hit(inner)
	var parts := _node_parts()
	if parts.is_empty():
		return
	var off := {}   # side -> [how many, the nearest part, its distance]
	# The ship's dotted lines first, under every node.
	for i in parts:
		if SHIP_SPOTS.has(i) and inner.has_point(node_screen_position(i)):
			_leader(node_screen_position(i), _world.position + _xf * (SHIP_SPOTS[i] as Vector2) * _zoom)
	for i in parts:
		var p := node_screen_position(i)
		if inner.has_point(p):
			_draw_node(i, p + Vector2(0.0, sin(_t * 2.4 + float(i)) * 4.0))
			continue
		var side := _side_of(p, inner)
		var d := p.distance_to(inner.get_center())
		if not off.has(side):
			off[side] = [0, i, d]
		off[side][0] += 1
		if d < float(off[side][2]):
			off[side][1] = i
			off[side][2] = d
	for side in off:
		_draw_edge_arrow(side, area, int(off[side][0]), int(off[side][1]))


## Which edge of the open area a point past it lies beyond (the farther-out one).
func _side_of(p: Vector2, inner: Rect2) -> Vector2:
	var past := Vector2(minf(p.x - inner.position.x, 0.0) + maxf(p.x - inner.end.x, 0.0), minf(p.y - inner.position.y, 0.0) + maxf(p.y - inner.end.y, 0.0))
	if absf(past.x) >= absf(past.y):
		return Vector2(signf(past.x), 0.0)
	return Vector2(0.0, signf(past.y))


## One node. Ready to start: a plus on a disc -- green when the coins,
## materials and a free critter are all there, grey when not (its card has
## the price) -- on a pale halo so it stands out from the ship and the
## ground behind, a green one sending out a ring every second or so. Under way: a ring filling round a clock, the time left below,
## its builder beside it (_sync_builders). Done: a bouncing green tick to
## collect it.
func _draw_node(i: int, p: Vector2) -> void:
	var ci := _nodes
	var font := TSToon.hand_font()
	var r := NODE_R
	if TSProfile.is_part_building(i):
		var done := TSProfile.is_part_build_done(i)
		if done:
			p.y -= absf(sin(_t * 5.0)) * 8.0
		_ellipse(ci, p + Vector2(0.0, r + 6.0), r * 0.8, 7.0, SHADOW, false)
		ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
		ci.draw_circle(p, r, Color(0.56, 0.87, 0.58) if done else Color(1.0, 0.98, 0.93), true, -1.0, true)
		var text := "Done!"
		if done:
			var tick := PackedVector2Array([p + Vector2(-13, 0), p + Vector2(-3, 11), p + Vector2(15, -12)])
			ci.draw_polyline(tick, INK, 11.0, true)
			ci.draw_polyline(tick, Color.WHITE, 6.0, true)
		else:
			var left := TSProfile.part_build_seconds_left(i)
			var frac := 1.0 - float(left) / float(maxi(1, TSProfile.part_build_seconds(i)))
			ci.draw_arc(p, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, Color(0.56, 0.87, 0.58), 8.0, true)
			ci.draw_line(p, p + Vector2(0, -r * 0.5), INK, 3.0, true)
			ci.draw_line(p, p + Vector2(r * 0.35, 0).rotated(_t * 2.0), INK, 3.0, true)
			text = _short_time(left)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var pill := Rect2(p + Vector2(-(tw + 20.0) * 0.5, r + 2.0), Vector2(tw + 20.0, 28.0))
		_round_rect(ci, pill, 14.0, Color(0.56, 0.87, 0.58) if done else Color(1.0, 0.98, 0.93), INK)
		ci.draw_string(font, pill.position + Vector2(10.0, 21.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
		_node_hits.append([Rect2(p - Vector2(r + 8.0, r + 8.0), Vector2(2.0 * r + 16.0, 2.0 * r + 46.0)), i])
		return
	var block := TSProfile.part_build_block(i)
	var can := block == ""
	r = NODE_R * (1.0 + 0.06 * sin(_t * 5.0) if can else 1.0)
	_ellipse(ci, p + Vector2(0.0, r + 6.0), r * 0.8, 7.0, SHADOW, false)
	if can:
		var ping := fmod(_t + float(i) * 0.37, 1.3) / 1.3
		ci.draw_arc(p, r + 6.0 + ping * 26.0, 0.0, TAU, 40, Color(1.0, 1.0, 0.85, 0.85 * (1.0 - ping)), 6.0 - 3.0 * ping, true)
	ci.draw_circle(p, r + 12.0, Color(1.0, 1.0, 0.92, 0.55), true, -1.0, true)
	ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
	ci.draw_circle(p, r, Color(0.56, 0.87, 0.58) if can else Color(0.86, 0.84, 0.86), true, -1.0, true)
	ci.draw_arc(p + Vector2(-4.0, -5.0), r * 0.62, PI * 1.05, PI * 1.55, 10, Color(1, 1, 1, 0.55), 4.0, true)
	if block == "season":   # not till next season: a padlock, not a +
		ci.draw_arc(p + Vector2(0.0, -4.0), r * 0.3, PI, TAU, 12, INK, 5.0, true)
		_round_rect(ci, Rect2(p + Vector2(-r * 0.42, -4.0), Vector2(r * 0.84, r * 0.62)), 4.0, Color(1.0, 0.78, 0.3), INK)
	else:
		_plus(ci, p, r * 0.5)
	_node_hits.append([Rect2(p - Vector2(r + 8.0, r + 8.0), Vector2(2.0 * r + 16.0, 2.0 * r + 16.0)), i])


## The mine's node: a ring filling round a heap of materials as the mine fills
## up (six hours to full), what it holds on a pill below. Full, it turns gold
## and bounces. Tapping it empties the mine.
func _draw_mine_node(p: Vector2) -> void:
	var ci := _nodes
	var font := TSToon.hand_font()
	var r := NODE_R
	var full := TSProfile.is_mine_full()
	var frac := float(TSProfile.mine_seconds()) / float(TSProfile.MINE_CAP_SECONDS)
	if full:
		p.y -= absf(sin(_t * 5.0)) * 8.0
	_ellipse(ci, p + Vector2(0.0, r + 6.0), r * 0.8, 7.0, SHADOW, false)
	ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
	ci.draw_circle(p, r, BUTTER if full else Color(1.0, 0.98, 0.93), true, -1.0, true)
	ci.draw_arc(p, r - 6.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, Color(0.56, 0.87, 0.58), 8.0, true)
	# A heap: a stone behind two crossed planks.
	ci.draw_circle(p + Vector2(5.0, -4.0), 9.0, INK, true, -1.0, true)
	ci.draw_circle(p + Vector2(5.0, -4.0), 6.5, Color(0.74, 0.72, 0.78), true, -1.0, true)
	for turn in [-0.5, 0.5]:
		var d := Vector2(12.0, 0.0).rotated(turn)
		var at := p + Vector2(-2.0, 4.0)
		ci.draw_line(at - d, at + d, INK, 9.0, true)
		ci.draw_line(at - d, at + d, Color(0.82, 0.6, 0.4), 5.0, true)
	var text := TSLang.t(("Full! +%d" if full else "+%d") % TSProfile.mine_stored())
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var pill := Rect2(p + Vector2(-(tw + 20.0) * 0.5, r + 2.0), Vector2(tw + 20.0, 28.0))
	_round_rect(ci, pill, 14.0, BUTTER if full else Color(1.0, 0.98, 0.93), INK)
	ci.draw_string(font, pill.position + Vector2(10.0, 21.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	_node_hits.append([Rect2(p - Vector2(r + 8.0, r + 8.0), Vector2(2.0 * r + 16.0, 2.0 * r + 46.0)), MINE_HIT])


## The flag's and the tank's nodes. Over the flag: a bouncing tick when an
## expedition is back, a clock and the time left while one is out, a
## pulsing ring when one could go. Under the tank: its fuel, out of the goal.
## Tapping either -- or the flag or tank themselves -- opens the expeditions.
func _draw_expedition_nodes(inner: Rect2) -> void:
	var ci := _nodes
	var font := TSToon.hand_font()
	var flag := _world.position + FLAG * _zoom
	var top := _world.position + (FLAG + Vector2(0.0, -175.0 * FLAG_SCALE)) * _zoom
	if inner.grow(60.0).has_point(flag):
		_node_hits.append([Rect2(flag + Vector2(-80.0, -175.0 * FLAG_SCALE) * _zoom, Vector2(220.0, 175.0 * FLAG_SCALE + 30.0) * _zoom), FLAG_HIT])
		var r := 24.0
		var p := top + Vector2(0.0, -r - 6.0)
		var text := ""
		var back := TSExpeditions.any_back()
		if back:
			p.y -= absf(sin(_t * 5.0)) * 8.0
			ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
			ci.draw_circle(p, r, Color(0.56, 0.87, 0.58), true, -1.0, true)
			var tick := PackedVector2Array([p + Vector2(-10, 0), p + Vector2(-2, 8), p + Vector2(11, -9)])
			ci.draw_polyline(tick, INK, 9.0, true)
			ci.draw_polyline(tick, Color.WHITE, 5.0, true)
			text = "Back!"
		else:
			var soonest := -1
			for k: String in TSExpeditions.KINDS:
				if TSExpeditions.is_out(k):
					var left := TSExpeditions.seconds_left(k)
					soonest = left if soonest < 0 else mini(soonest, left)
			if soonest >= 0:
				ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
				ci.draw_circle(p, r, Color(1.0, 0.98, 0.93), true, -1.0, true)
				ci.draw_line(p, p + Vector2(0, -r * 0.55), INK, 3.0, true)
				ci.draw_line(p, p + Vector2(r * 0.4, 0).rotated(_t * 2.0), INK, 3.0, true)
				text = _short_time(soonest)
			elif TSExpeditions.any_ready():
				var ping := fmod(_t, 1.3) / 1.3
				ci.draw_arc(p, r + 6.0 + ping * 22.0, 0.0, TAU, 40, Color(1.0, 1.0, 0.85, 0.85 * (1.0 - ping)), 6.0 - 3.0 * ping, true)
				ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
				ci.draw_circle(p, r * (1.0 + 0.06 * sin(_t * 5.0)), BUTTER, true, -1.0, true)
				# a little compass needle
				var d := Vector2(0.0, -r * 0.6).rotated(sin(_t * 1.5) * 0.4)
				ci.draw_colored_polygon(PackedVector2Array([p + d, p + d.orthogonal() * 0.3, p - d * 0.2, p - d.orthogonal() * 0.3]), Color(1.0, 0.45, 0.5))
				ci.draw_colored_polygon(PackedVector2Array([p - d, p + d.orthogonal() * 0.3, p - d * 0.2, p - d.orthogonal() * 0.3]), Color.WHITE)
				ci.draw_circle(p, 3.5, INK, true, -1.0, true)
			elif not TSProfile.expeditions_open():
				# Not open till next season: a padlock badge (the flag still opens the card that says so).
				ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
				ci.draw_circle(p, r, Color(1.0, 0.98, 0.93), true, -1.0, true)
				ci.draw_arc(p + Vector2(0.0, -3.0), 7.0, PI, TAU, 12, INK, 4.0, true)
				_round_rect(ci, Rect2(p + Vector2(-10.0, -3.0), Vector2(20.0, 15.0)), 3.0, Color(1.0, 0.78, 0.3), INK)
				text = TSLang.t("Next season")
		if text != "":
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var pill := Rect2(p + Vector2(-(tw + 18.0) * 0.5, r + 2.0), Vector2(tw + 18.0, 26.0))
			_round_rect(ci, pill, 13.0, Color(0.56, 0.87, 0.58) if back else Color(1.0, 0.98, 0.93), INK)
			ci.draw_string(font, pill.position + Vector2(9.0, 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
		if text != "" or TSExpeditions.any_ready():
			_node_hits.append([Rect2(p - Vector2(r + 8.0, r + 8.0), Vector2(2.0 * r + 16.0, 2.0 * r + 40.0)), FLAG_HIT])
	var tank := _world.position + FUEL_TANK * _zoom
	if _tank_up() and inner.grow(60.0).has_point(tank):   # unbuilt, its build node is there instead
		_node_hits.append([Rect2(tank + Vector2(-55.0, -160.0) * _zoom, Vector2(110.0, 170.0) * _zoom), TANK_HIT])
		var full := TSExpeditions.fuel_full()
		var text := TSLang.t("%s/%s" % [TSProfile.fmt_coins(mini(TSProfile.fuel, TSExpeditions.FUEL_GOAL)), TSProfile.fmt_coins(TSExpeditions.FUEL_GOAL)])
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var pill := Rect2(tank + Vector2(-(tw + 44.0) * 0.5, 8.0), Vector2(tw + 44.0, 28.0))
		_round_rect(ci, pill, 14.0, BUTTER if full else Color(1.0, 0.98, 0.93), INK)
		# a fuel drop before the numbers
		var dc := pill.position + Vector2(16.0, 16.0)
		var drop := PackedVector2Array([dc + Vector2(0, -12)])
		for k in 11:
			var a := -PI * 0.15 + PI * 1.3 * float(k) / 10.0
			drop.append(dc + Vector2(cos(a), sin(a)) * 7.0)
		ci.draw_colored_polygon(drop, FUEL)
		drop.append(drop[0])
		ci.draw_polyline(drop, INK, 2.0, true)
		ci.draw_string(font, pill.position + Vector2(30.0, 21.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
		_node_hits.append([pill.grow(6.0), TANK_HIT])


## The expeditions' flag: a pole planted in a cairn of stones, a pennant
## rippling in the wind with a star on it, a little map case at its foot.
## Only once the camp is open.
func _draw_flag(ci: Control) -> void:
	if not nodes_enabled:
		return
	var foot := FLAG
	var k := _depth_scale(foot.y) * FLAG_SCALE
	_dirt_patch(ci, foot + Vector2(14.0, 4.0) * k, 92.0 * k)
	# a glow on the dirt that pulses when a team could go, or one is back
	if TSExpeditions.any_back() or TSExpeditions.any_ready():
		var ping := fmod(_t, 1.6) / 1.6
		_ellipse(ci, foot + Vector2(14.0, 4.0) * k, (70.0 + 40.0 * ping) * k, (17.0 + 10.0 * ping) * k, Color(1.0, 0.92, 0.5, 0.55 * (1.0 - ping)), false)
	_ellipse(ci, foot + Vector2(10.0, 6.0) * k, 60.0 * k, 14.0 * k, SHADOW, false)
	# the cairn
	for st in [[Vector2(-26, -6), 18.0], [Vector2(18, -4), 20.0], [Vector2(-4, -20), 17.0], [Vector2(2, 2), 15.0]]:
		_ellipse(ci, foot + (st[0] as Vector2) * k, float(st[1]) * k, float(st[1]) * 0.7 * k, Color(0.78, 0.76, 0.82))
	var top := foot + Vector2(0.0, -170.0) * k
	ci.draw_line(foot + Vector2(0.0, -16.0) * k, top, INK, 9.0 * k, true)
	ci.draw_line(foot + Vector2(0.0, -16.0) * k, top, WOOD, 5.0 * k, true)
	# the pennant, waving: its far edge ripples
	var pts := PackedVector2Array()
	var n := 10
	for i in n + 1:
		var u := float(i) / float(n)
		pts.append(top + Vector2(u * 95.0, 4.0 + u * 22.0 + sin(_t * 4.0 - u * 5.0) * 7.0 * u) * k)
	for i in range(n, -1, -1):
		var u := float(i) / float(n)
		pts.append(top + Vector2(u * 95.0, 56.0 - u * 22.0 + sin(_t * 4.0 - u * 5.0) * 7.0 * u) * k)
	ci.draw_colored_polygon(pts, Color(1.0, 0.62, 0.74))
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, INK, 3.5 * k, true)
	var mid := top + Vector2(38.0, 30.0 + sin(_t * 4.0 - 2.0) * 3.0) * k
	var star := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * float(i) / 5.0
		star.append(mid + Vector2(cos(a), sin(a)) * (12.0 if i % 2 == 0 else 5.0) * k)
	ci.draw_colored_polygon(star, BUTTER)
	ci.draw_circle(top, 8.0 * k, INK, true, -1.0, true)
	ci.draw_circle(top, 5.5 * k, GOLD, true, -1.0, true)
	# a rolled-up map leaning on the cairn
	var a0 := foot + Vector2(30.0, -6.0) * k
	var a1 := foot + Vector2(52.0, -44.0) * k
	ci.draw_line(a0, a1, INK, 15.0 * k, true)
	ci.draw_line(a0, a1, Color(1.0, 0.95, 0.82), 10.0 * k, true)
	ci.draw_line(a0.lerp(a1, 0.45), a0.lerp(a1, 0.55), Color(1.0, 0.45, 0.5), 10.0 * k, true)


## A round patch of bare, trodden dirt, a few pebbles in it, for a spot to
## stand on (the flag, the fuel tank).
func _dirt_patch(ci: Control, c: Vector2, r: float) -> void:
	_ellipse(ci, c + Vector2(0.0, r * 0.06), r * 1.04, r * 0.3, SHADOW, false)
	_ellipse(ci, c, r, r * 0.26, DIRT)
	_ellipse(ci, c + Vector2(-r * 0.12, -r * 0.03), r * 0.72, r * 0.16, DIRT.lightened(0.12), false)
	for p: Array in [[-0.62, 0.06, 0.07], [0.5, 0.1, 0.055], [0.2, -0.12, 0.045], [-0.3, 0.14, 0.05]]:
		_ellipse(ci, c + Vector2(float(p[0]), float(p[1])) * r, float(p[2]) * r, float(p[2]) * r * 0.55, DIRT.darkened(0.16), false)

## Whether the fuel tank stands. An older save may have it built before
## expeditions open; it isn't there till then.
func _tank_up() -> bool:
	return _lv(TSProfile.CAMP_FUEL_TANK) >= 1 and TSProfile.expeditions_open()


## The fuel tank: a round-topped tank on short legs, a gauge window up its
## front showing how full it is (TSExpeditions.fuel_fraction) -- the fuel
## sloshing gently -- and a dial on top. A camp spot of one level
## (TSProfile.CAMP_FUEL_TANK): unbuilt, or before its season, an empty concrete
## pad marked out for it.
func _draw_fuel_tank(ci: Control) -> void:
	var foot := FUEL_TANK
	var k := _depth_scale(foot.y)
	if _lv(TSProfile.CAMP_FUEL_TANK) < 1:
		if not _spot_open(TSProfile.CAMP_FUEL_TANK):
			return
	_dirt_patch(ci, foot + Vector2(0.0, 4.0) * k, 96.0 * k)
	if not _tank_up():
		_ellipse(ci, foot + Vector2(0.0, 2.0) * k, 62.0 * k, 16.0 * k, Color(0.8, 0.8, 0.86))
		for n in 8:
			var a := TAU * float(n) / 8.0
			ci.draw_line(foot + Vector2(cos(a) * 40.0, 2.0 + sin(a) * 10.0) * k, foot + Vector2(cos(a) * 52.0, 2.0 + sin(a) * 13.0) * k, Color(1, 1, 1, 0.85), 4.0 * k, true)
		return
	var w := 46.0 * k
	var body_bottom := foot.y - 14.0 * k
	var body_top := foot.y - 118.0 * k
	_ellipse(ci, foot + Vector2(0.0, 4.0) * k, 60.0 * k, 13.0 * k, SHADOW, false)
	for sx in [-0.7, 0.7]:
		ci.draw_line(Vector2(foot.x + w * sx, body_bottom), Vector2(foot.x + w * sx * 1.15, foot.y), INK, 7.0 * k, true)
	var body := Rect2(Vector2(foot.x - w, body_top), Vector2(w * 2.0, body_bottom - body_top))
	ci.draw_rect(body, Color(0.94, 0.94, 0.98))
	ci.draw_circle(Vector2(foot.x, body_top), w, Color(0.94, 0.94, 0.98), true, -1.0, true)
	ci.draw_arc(Vector2(foot.x, body_top), w, PI, TAU, 24, INK, 4.0 * k, true)
	ci.draw_line(body.position, body.position + Vector2(0.0, body.size.y), INK, 4.0 * k, true)
	ci.draw_line(body.position + Vector2(body.size.x, 0.0), body.end, INK, 4.0 * k, true)
	ci.draw_line(Vector2(body.position.x, body.end.y), body.end, INK, 4.0 * k, true)
	# a red band round it, and a highlight down the side
	ci.draw_rect(Rect2(body.position + Vector2(2.0 * k, body.size.y * 0.72), Vector2(body.size.x - 4.0 * k, 12.0 * k)), Color(1.0, 0.45, 0.5))
	ci.draw_line(body.position + Vector2(9.0 * k, 4.0 * k), body.position + Vector2(9.0 * k, body.size.y * 0.66), Color(1, 1, 1, 0.8), 5.0 * k, true)
	# the gauge window and the fuel in it
	var glass := Rect2(Vector2(foot.x - 12.0 * k, body_top - 22.0 * k), Vector2(24.0 * k, 92.0 * k))
	ci.draw_rect(glass, Color(0.36, 0.33, 0.42))
	var f := TSExpeditions.fuel_fraction()
	if f > 0.0:
		var level := glass.end.y - glass.size.y * f
		var slosh := PackedVector2Array()
		for i in 7:
			var u := float(i) / 6.0
			slosh.append(Vector2(glass.position.x + glass.size.x * u, level + sin(_t * 3.0 + u * 4.0) * 2.0 * k * float(f < 1.0)))
		slosh.append(glass.end)
		slosh.append(Vector2(glass.position.x, glass.end.y))
		ci.draw_colored_polygon(slosh, FUEL)
		ci.draw_rect(Rect2(glass.position + Vector2(3.0 * k, maxf(level - glass.position.y, 0.0) + 4.0 * k), Vector2(4.0 * k, maxf(glass.size.y * f - 8.0 * k, 0.0))), Color(1.0, 0.86, 0.6))
	for i in range(1, 4):
		var y := glass.end.y - glass.size.y * float(i) / 4.0
		ci.draw_line(Vector2(glass.position.x, y), Vector2(glass.position.x + 7.0 * k, y), Color(1, 1, 1, 0.7), 2.0 * k, true)
	ci.draw_rect(glass, INK, false, 3.5 * k)
	# the cap on top, glinting gold once it's full
	var cap := Vector2(foot.x, body_top - w)
	ci.draw_rect(Rect2(cap + Vector2(-10.0, -8.0) * k, Vector2(20.0, 12.0) * k), GOLD if TSExpeditions.fuel_full() else Color(0.78, 0.76, 0.86))
	ci.draw_rect(Rect2(cap + Vector2(-10.0, -8.0) * k, Vector2(20.0, 12.0) * k), INK, false, 3.0 * k)
	if TSExpeditions.fuel_full():
		_sparkle(ci, cap + Vector2(22.0, -18.0) * k + Vector2(0.0, sin(_t * 3.0) * 3.0), 9.0 * k, Color(1.0, 1.0, 0.85))


## "45s", "12m", "1h 20m": short enough for a node's pill.
static func _short_time(s: int) -> String:
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %02ds" % [s / 60, s % 60] if s < 600 else "%dm" % ceili(s / 60.0)
	return "%dh %02dm" % [s / 3600, (s % 3600) / 60]


## A critter at a camp job: `job` from JOBS, `i` staggering its motion.
func _add_crew(who: int, job: String, i: int) -> void:
	var feet := _feet(job, 0.0)
	var s: float = ON_SHIP.get(job, GROUND_SIZE * _depth_scale(feet.y))
	var icon := TSIcon.make("critter", s, who)
	icon.size = Vector2(s, s)
	icon.pivot_offset = Vector2(s, s) * 0.5
	_world.add_child(icon)
	var entry := {"icon": icon, "job": job, "who": who, "size": s, "phase": float(i) * 1.7, "centre": Vector2.ZERO, "feet": feet}
	if job.begins_with("spot"):
		entry["kind"] = _spot_kind(job)
	_crew.append(entry)
	_jobs[job] = entry


## Building comes first: a critter that starts a build leaves its camp job (it
## is at the build, _sync_builders), and once the build is done -- or when a
## new critter is bought -- it takes the first camp job free. With nobody left
## at camp, the avatar walks about.
func _sync_crew_jobs() -> void:
	if _launch_start >= 0.0:
		return
	# Only when who is building or away has changed.
	var builders: Array = []
	for b in TSProfile.part_builds.values():
		builders.append(int(b["critter"]))
	var owned := _owned_critters()
	var order := _job_order()
	var key := str(builders) + str(TSExpeditions.away()) + str(owned.size()) + str(order.size())
	if key == _crew_key:
		return
	_crew_key = key
	for entry: Dictionary in _crew.duplicate():
		var job := str(entry["job"])
		if job == "stage" or not TSExpeditions.is_building(int(entry.get("who", -1))):
			continue
		_crew.erase(entry)
		_jobs.erase(job)
		(entry["icon"] as Node).queue_free()
	var here := {}
	for entry: Dictionary in _crew:
		here[int(entry.get("who", -1))] = true
	for c: int in owned:
		if here.has(c) or TSExpeditions.is_away(c) or TSExpeditions.is_building(c):
			continue
		for i in order.size():
			var job: String = order[i]
			if not _jobs.has(job) and job != "crater":
				_add_crew(c, job, i)
				break
	# A building just finished with nobody free for it: the critter at the
	# least of the everyday jobs moves over to it.
	for job: String in order:
		if not job.begins_with("spot") or _jobs.has(job):
			continue
		var moved := false
		for n in range(order.size() - 1, -1, -1):
			var from: String = order[n]
			if from.begins_with("spot") or from == "pilot" or not _jobs.has(from):
				continue
			var entry: Dictionary = _jobs[from]
			_crew.erase(entry)
			_jobs.erase(from)
			(entry["icon"] as Node).queue_free()
			_add_crew(int(entry["who"]), job, order.find(job))
			moved = true
			break
		if not moved:
			break
	# Nobody left at camp (everyone building or away): the avatar strolls about,
	# as on a first visit with one critter.
	if _crew.all(func(e: Dictionary) -> bool: return str(e["job"]) == "stage"):
		_add_crew(TSProfile.avatar(), "walk", 0)
	_prefer_campfire_friends()


## After the campfire is lit, Blu sits by it on the first Home visits, and
## Doc Hart joins the other side once adopted.
func _prefer_campfire_friends() -> void:
	if _lv(TSProfile.CAMP_FIRE) < 1:
		return
	if TSProfile.last_level <= 6:
		_assign_crew_job(TSProfile.avatar(), "campfire")
	if TSProfile.is_critter_unlocked(24) and not TSExpeditions.is_away(24) and not TSExpeditions.is_building(24):
		_assign_crew_job(24, "campfire_b")


func _assign_crew_job(who: int, job: String) -> void:
	var mine: Dictionary = {}
	var holder: Dictionary = {}
	for entry: Dictionary in _crew:
		if int(entry.get("who", -1)) == who:
			mine = entry
		if str(entry.get("job", "")) == job:
			holder = entry
	if mine.is_empty() or str(mine.get("job", "")) == job:
		return
	if not holder.is_empty() and int(holder.get("who", -1)) != who:
		var other_job := str(mine["job"])
		_jobs.erase(str(holder["job"]))
		holder["job"] = other_job
		holder["feet"] = _feet(other_job, 0.0)
		_jobs[other_job] = holder
	_jobs.erase(str(mine["job"]))
	mine["job"] = job
	mine["feet"] = _feet(job, 0.0)
	_jobs[job] = mine
	if job == "campfire_b" and who == 24:
		_ensure_cozy_bubble(mine)


func _ensure_cozy_bubble(entry: Dictionary) -> void:
	var icon: TSIcon = entry["icon"]
	if icon.has_meta("cozy"):
		return
	var bub := TSUI.pill("cozy!", TSUI.PAPER, 16)
	bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bub.z_index = 2
	icon.add_child(bub)
	icon.set_meta("cozy", bub)
	bub.position = Vector2(icon.size.x * 0.35, -18.0)


## The camp jobs in the order critters take them: flying the ship, then the
## finished buildings (SPOT_JOBS, in the order of the camp's spots), then the
## everyday jobs (JOBS).
func _job_order() -> Array:
	var order: Array = ["pilot"]
	for part: int in SPOT_JOBS:
		if _lv(part) >= TSProfile.part_max_level(part):
			order.append("spot%d" % part)
	for part: int in SPOT_JOBS:   # then the extra places at the buildings that hold more
		if _lv(part) >= TSProfile.part_max_level(part):
			for suffix: String in _spot_crew(part):
				if suffix != "":
					order.append("spot%d%s" % [part, suffix])
	for job: String in JOBS:
		if job != "pilot":
			order.append(job)
	return order


## A spot job's building: "spot21" and "spot21_dj" are both 21.
func _spot_part(job: String) -> int:
	return job.substr(4).get_slice("_", 0).to_int()


## A spot job's suffix: "" for the building's own job, "_dj" for an extra one.
func _spot_suffix(job: String) -> String:
	var at := job.find("_")
	return "" if at < 0 else job.substr(at)


## This planet's crew for a building that holds more than one (SPOT_CREW), or {}.
func _spot_crew(part: int) -> Dictionary:
	if camp_set() == "":
		return {}
	var row := TSSites.row(camp_set(), part)
	return SPOT_CREW.get(str(row[0]), {}) if not row.is_empty() else {}


## Whether a spot job stands up on its building (SPOT_CREW), drawn over it.
func _spot_on(job: String) -> bool:
	var crew := _spot_crew(_spot_part(job))
	var entry: Array = crew.get(_spot_suffix(job), [])
	return entry.size() > 2 and bool(entry[2])


## Where a spot job's feet go, from the building's foot.
func _spot_offset(job: String) -> Vector2:
	var part := _spot_part(job)
	var crew := _spot_crew(part)
	if crew.has(_spot_suffix(job)):
		return crew[_spot_suffix(job)][0]
	return SPOT_JOBS[part][0]


## What a finished building's critter does there (SPOT_JOBS): the spot's own
## job, unless this planet's name for the spot asks for another.
func _spot_kind(job: String) -> String:
	if _spot_kinds.has(job):
		return _spot_kinds[job]
	var part := _spot_part(job)
	var crew := _spot_crew(part)
	if crew.has(_spot_suffix(job)):
		_spot_kinds[job] = crew[_spot_suffix(job)][1]
		return _spot_kinds[job]
	var kind: String = SPOT_JOBS[part][1]
	var row := TSSites.row(camp_set(), part) if camp_set() != "" else []
	if not row.is_empty():
		var name := str(row[0])
		for pair: Array in SPOT_KIND_WORDS:
			if name.contains(str(pair[0])):
				kind = pair[1]
				break
	_spot_kinds[job] = kind
	return kind


## Each build under way shows its critter working beside its node: the
## builder's portrait, hopping as it hammers. (Kept in step every frame,
## outside drawing.)
func _sync_builders() -> void:
	_sync_crew_jobs()
	var inner := _area().grow(-NODE_R - 6.0)
	var shown := {}
	if nodes_enabled and _launch_start == -1.0:
		for i in TSProfile.part_builds.keys():
			var p := node_screen_position(int(i))
			if not inner.has_point(p):
				continue
			var c := TSProfile.part_builder(int(i))
			var icon: TSIcon = _builder_icons.get(i)
			if icon == null or int(icon.get_meta("critter", -1)) != c:
				if icon != null:
					icon.queue_free()
				icon = TSIcon.make("critter", 40, c)
				icon.size = Vector2(40, 40)
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				icon.set_meta("critter", c)
				_nodes.add_child(icon)
				_builder_icons[i] = icon
			var hop := 0.0 if TSProfile.is_part_build_done(int(i)) else absf(sin(_t * 6.0 + float(i))) * 6.0
			icon.position = p + Vector2(NODE_R + 2.0, -10.0 - hop)
			shown[i] = true
	for i in _builder_icons.keys():
		if not shown.has(i):
			(_builder_icons[i] as TSIcon).queue_free()
			_builder_icons.erase(i)


## Nodes past an edge of the open area: an arrow at that edge, with how many,
## that glides the world to the nearest.
func _draw_edge_arrow(side: Vector2, area: Rect2, count: int, nearest: int) -> void:
	if TSProfile.last_level <= 5:
		return
	var ci := _nodes
	# Left and right arrows sit high, in the sky, clear of the ship's ring of
	# nodes; up is top middle, down the bottom right corner.
	var p := Vector2(area.get_center().x, area.position.y + EDGE_INSET)
	if side.x < 0.0:
		p = Vector2(area.position.x + EDGE_INSET, area.position.y + EDGE_INSET + 30.0)
	elif side.x > 0.0:
		p = Vector2(area.end.x - EDGE_INSET, area.position.y + EDGE_INSET + 30.0)
	elif side.y > 0.0:
		p = area.end - Vector2(EDGE_INSET, EDGE_INSET)
	p += side * (3.0 + 3.0 * sin(_t * 4.0))
	var r := 28.0
	ci.draw_circle(p, r + 4.0, INK, true, -1.0, true)
	ci.draw_circle(p, r, BUTTER, true, -1.0, true)
	var tip := p + side * r * 0.55
	var back := p - side * r * 0.35
	var across := Vector2(-side.y, side.x) * r * 0.5
	ci.draw_colored_polygon(PackedVector2Array([tip, back + across, back - across]), INK)
	# How many are that way.
	var badge := p + Vector2(r * 0.75, -r * 0.75)
	ci.draw_circle(badge, 13.0, INK, true, -1.0, true)
	ci.draw_circle(badge, 10.5, Color(1.0, 0.45, 0.5), true, -1.0, true)
	var font := TSToon.hand_font()
	var n := str(count)
	ci.draw_string(font, badge + Vector2(-font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, 6.0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	_edge_hits.append([Rect2(p - Vector2(r + 10.0, r + 10.0), Vector2(2.0 * r + 20.0, 2.0 * r + 20.0)), nearest])


## A dotted line from a ship node in to its part, ending in a small ring.
func _leader(from: Vector2, to: Vector2) -> void:
	var d := to - from
	var n := int(d.length() / 14.0)
	for k in range(2, n):
		_nodes.draw_circle(from + d * float(k) / float(n), 3.0, Color(INK, 0.55), true, -1.0, true)
	_nodes.draw_arc(to, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.9), 4.0, true)
	_nodes.draw_arc(to, 9.0, 0.0, TAU, 20, Color(INK, 0.6), 2.0, true)


## A chunky white plus, inked round.
func _plus(ci: CanvasItem, c: Vector2, s: float) -> void:
	for d in [Vector2(s, 0.0), Vector2(0.0, s)]:
		ci.draw_line(c - d, c + d, INK, s * 0.62, true)
	for d in [Vector2(s, 0.0), Vector2(0.0, s)]:
		ci.draw_line(c - d, c + d, Color.WHITE, s * 0.38, true)


func _round_rect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, line: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


# -- the crew ------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not _dragging and _velocity.length() > 5.0:
		_offset += _velocity * delta
		_velocity = _velocity.lerp(Vector2.ZERO, minf(1.0, delta * 5.0))
		_clamp_offset()
	if _glide_to != null and not _dragging:
		_offset = _offset.lerp(_glide_to, minf(1.0, delta * 6.0))
		_clamp_offset()
		if _offset.distance_to(_glide_to) < 1.0:
			_glide_to = null
	_world.position = _offset.round()
	# Lift-off: a rumble on the pad, then the climb, crew and all.
	_xf = _pose
	if _launch_start >= 0.0:
		var since := _t - _launch_start
		if since < LAUNCH_RUMBLE:
			_xf.origin.x += sin(_t * 70.0) * 3.0
		_xf.origin.y -= _launch_lift()
		if since >= LAUNCH_SECONDS:
			_launch_start = -2.0   # done: the ship stays gone
			launched.emit()
	elif _launch_start < -1.0:
		_xf.origin.y -= 100000.0
	if _fireworks != null:
		_fireworks.step(delta)
	if _t >= _stage_show:   # someone new is about to land on the platform: bring it into view
		_stage_show = INF
		if not _area().grow(-50.0).has_point(_world.position + STAGE * _zoom):
			var o := _area().get_center() - STAGE * _zoom
			var view := _view_size()
			_glide_to = Vector2(clampf(o.x, view.x - W * _zoom, 0.0), clampf(o.y, view.y - H * _zoom, 0.0))
			_velocity = Vector2.ZERO
	_pick_antic()
	for c in _crew:
		_place(c)
	_sort()
	# Repaint what moves, IDLE_FPS times a second at most (a pan just moves the
	# layers, so it stays smooth at the full rate); a camp spot well out of view
	# keeps its last frame.
	if _t - _painted >= 0.9 / IDLE_FPS or delta == 0.0 or _launch_start >= 0.0:
		_painted = _t
		var seen := _visible_world().grow(SPOT_REACH)
		for p in _painters:
			if (p as Control).has_meta("at") and not seen.has_point((p as Control).get_meta("at")):
				continue
			(p as Control).queue_redraw()
	_sync_builders()
	_nodes.queue_redraw()
	_pace()


# Draw order: farther back first, so nearer things stand in front.
func _sort() -> void:
	var kids := _world.get_children()
	kids.sort_custom(func(a: Node, b: Node) -> bool: return float(a.get_meta("depth", 0.0)) < float(b.get_meta("depth", 0.0)))
	for i in kids.size():
		if kids[i].get_index() != i:
			_world.move_child(kids[i], i)


func _feet(job: String, t: float) -> Vector2:
	if job.begins_with("spot"):
		var part := _spot_part(job)
		if _spot_kind(job) == "skate":   # out on the ice, gliding to and fro
			return GROUND_NODES[part] + Vector2(sin(t * 0.9) * 70.0, -18.0)
		return GROUND_NODES[part] + _spot_offset(job)
	if PATHS.has(job):
		var path: Array = PATHS[job]
		var u := pingpong(t * float(path[3]), 1.0)
		return Vector2(lerpf(path[0], path[1], u), path[2])
	if job == "chase":
		var a := t * 0.9
		return CHASE + Vector2(cos(a) * 90.0, sin(a) * 14.0)
	return FEET.get(job, SHIP_AT + Vector2(0, 300))


# Where each critter is this frame: `centre` is the middle of its body.
func _place(c: Dictionary) -> void:
	var icon: TSIcon = c["icon"]
	var s: float = c["size"]
	var t: float = _t + float(c["phase"])
	var job: String = c["job"]
	var stand := s * 0.43          # from the feet up to the middle of the body
	var feet: Vector2 = c["feet"] if job == "stage" else _feet(job, t)
	var centre := feet + Vector2(0.0, -stand)
	var depth := feet.y
	icon.rotation = 0.0
	icon.scale = Vector2.ONE
	match job:
		"stage":
			centre.y -= absf(sin(t * 2.2)) * 4.0
			icon.rotation = sin(t * 1.1) * 0.06
			if c.has("lands"):
				var left := (float(c["lands"]) - _t) / STAGE_DROP   # 1 as it starts to fall, 0 as it lands
				icon.visible = left <= 1.0
				centre.y -= 420.0 * (1.0 - pow(1.0 - clampf(left, 0.0, 1.0), 2.0))
				if left <= 0.0:
					c.erase("lands")
					c["hop"] = _t   # a happy hop and a spin
					TSSfx.play("pop")
		"pilot":
			centre = _xf * (DOME + Vector2(sin(t * 0.9) * 8.0, -22.0))
			icon.rotation = _tilt + sin(t * 1.3) * 0.2
			depth = _ship_depth + 2.0
		"peek":
			centre = _xf * (PORTHOLES[1] + Vector2(sin(t * 0.8) * 5.0, 3.0 + sin(t * 1.4) * 6.0))
			icon.rotation = _tilt
			depth = _ship_depth + 2.0
		"bounce":
			var h := absf(sin(t * 2.6))
			centre = _xf * (DOME + Vector2(0.0, -DOME_R)) + Vector2(0.0, -stand - h * 60.0)
			var squash := maxf(0.0, 1.0 - h * 5.0)
			icon.scale = Vector2(1.0 + 0.18 * squash, 1.0 - 0.18 * squash)
			depth = _ship_depth + 4.0
		"nap":
			centre = _xf * Vector2(284.0, DECK_Y) + _ship_up() * (s * 0.36)
			icon.rotation = _tilt - PI * 0.5
			icon.scale = Vector2(1.0, 1.0 + sin(t * 1.5) * 0.04)
			depth = _ship_depth + 4.0
		"swing":
			centre = _xf * _antenna_tip() + Vector2(0.0, 30.0 + stand).rotated(sin(t * 1.8) * 0.5)
			icon.rotation = sin(t * 1.8) * 0.5
			depth = _ship_depth + 4.0
		"perch":
			centre = _xf * FIN_TIP + Vector2(0.0, -stand + 2.0)
			icon.rotation = sin(t * 0.7) * 0.08
			depth = _ship_depth + 4.0
		"bubbles":
			centre = _xf * HATCH + _ship_up() * (stand + 2.0)
			icon.rotation = _tilt * 0.5
			depth = _ship_depth + 4.0
		"mechanic":
			centre = _mechanic_spot() + Vector2(0.0, sin(t * 1.6) * 2.0)
			icon.rotation = -0.15 + sin(t * 6.0) * 0.05
			depth = _ship_depth + 4.0
		"walk", "stroll", "carry":
			var path: Array = PATHS[job]
			var right := fposmod(t * float(path[3]), 2.0) < 1.0
			centre.y -= absf(sin(t * 9.0)) * 5.0
			icon.scale.x = 1.0 if right else -1.0
		"chase":
			centre.y -= absf(sin(t * 10.0)) * 4.0
			icon.scale.x = -1.0 if sin(t * 0.9) > 0.0 else 1.0
		"crater":
			# Popping up out of a hole, and ducking back in.
			var up := clampf(sin(t * 1.1) * 1.6, -1.0, 1.0) * 0.5 + 0.5
			centre = CRATER + Vector2(0.0, s * 0.35 - up * s * 0.62)
		"dance":
			centre += Vector2(sin(t * 3.0) * 8.0, -absf(sin(t * 6.0)) * 10.0)
			icon.rotation = sin(t * 3.0) * 0.25
			icon.scale.x = 1.0 if sin(t * 1.5) > 0.0 else -1.0
		"juggle":
			centre.y -= absf(sin(t * 4.0)) * 4.0
		"dig":
			icon.rotation = sin(t * 4.0) * 0.12
		"sweep":
			centre.x += sin(t * 2.0) * 14.0
			icon.rotation = sin(t * 4.0) * 0.08
		"fish", "telescope":
			icon.scale.x = -1.0
		"flag":
			centre.y -= absf(sin(t * 3.0)) * 10.0
		"read":
			icon.rotation = sin(t * 0.6) * 0.06
	if c.has("kind"):
		centre = _spot_pose(c, icon, centre, feet, s, t)
	# Upright on the pad, the deck and dome face sideways, so the critters that
	# lounged on them move to the gantry and the pad. They stay behind at
	# lift-off; the pilot, the peeker and the antenna swinger ride along.
	if _stage == 2:
		match job:
			"bounce":
				var h := absf(sin(t * 2.6))
				centre = PAD + Vector2(120.0, -stand - h * 60.0)
				depth = PAD.y + 1.0
			"nap":
				centre = Vector2(PAD.x + 160.0, PAD.y - 150.0 - s * 0.36)
				icon.rotation = -PI * 0.5
				depth = PAD.y + 1.0
			"bubbles":
				centre = Vector2(PAD.x + 160.0, PAD.y - 330.0 - stand)
				icon.rotation = 0.0
				depth = PAD.y + 1.0
			"perch":
				centre = Vector2(PAD.x + 180.0, PAD.y - 520.0 - stand)
				depth = PAD.y + 1.0
	if c.has("antic"):
		centre = _antic_pose(c, icon, centre, s)
	# A tapped critter hops and spins.
	if c.has("hop"):
		var since := _t - float(c["hop"])
		if since < 0.6:
			centre.y -= sin(since / 0.6 * PI) * 50.0
			icon.rotation += since / 0.6 * TAU
		else:
			c.erase("hop")
	# TSIcon draws a critter's body a little below the icon's middle.
	icon.position = centre - Vector2(s * 0.5, s * 0.56)
	if job.begins_with("spot") and _spot_on(job):   # up on its building: drawn over it
		depth = maxf(depth, (GROUND_NODES[_spot_part(job)] as Vector2).y + 1.0)
	icon.set_meta("depth", depth)
	c["centre"] = centre
	c["feet"] = feet


## Which way a building's critter faces: towards its building.
func _spot_dir(c: Dictionary) -> float:
	return -1.0 if _spot_offset(str(c["job"])).x > 0.0 else 1.0


## A finished building's critter at work (SPOT_JOBS): its body's pose. The
## things it holds are drawn over it (_draw_spot_prop).
func _spot_pose(c: Dictionary, icon: TSIcon, centre: Vector2, feet: Vector2, s: float, t: float) -> Vector2:
	var dir := _spot_dir(c)
	icon.scale.x = dir
	match str(c["kind"]):
		"snooze":
			centre = feet + Vector2(0.0, -s * 0.3)
			icon.rotation = -PI * 0.5 * dir
			icon.scale.y = 1.0 + sin(t * 1.5) * 0.04
		"hammer", "polish":
			icon.rotation = (0.12 + sin(t * 6.0) * 0.05) * dir
		"water":
			icon.rotation = 0.18 * dir
		"bucket":
			centre.y -= absf(sin(t * 1.6)) * 6.0
		"spyglass":
			icon.rotation = sin(t * 0.5) * 0.12
		"lounge":
			icon.rotation = -0.35 * dir + sin(t * 1.2) * 0.05
			centre.y += s * 0.08
		"munch":
			icon.scale.y = 1.0 + sin(t * 8.0) * 0.04
		"hang":
			centre.y -= absf(sin(t * 1.5)) * 14.0
		"play":
			var h := absf(sin(t * 2.2))
			centre.y -= h * 70.0
			icon.rotation = TAU * smoothstep(0.75, 1.0, h) * dir * float(fmod(t * 2.2 / PI, 2.0) < 1.0)
		"climb":
			centre.y -= (0.5 - 0.5 * cos(t * 0.5)) * 130.0
			icon.rotation = sin(t * 3.0) * 0.08
		"sell", "cheer":
			centre.y -= absf(sin(t * 3.0)) * 12.0
		"soak":
			icon.scale = Vector2(dir * (1.0 + sin(t * 1.0) * 0.03), 1.0 - sin(t * 1.0) * 0.03)
		"stargaze":
			icon.rotation = -0.28 * dir
		"skate":
			icon.rotation = sin(t * 0.9 + PI * 0.5) * 0.18
			icon.scale.x = 1.0 if cos(t * 0.9) > 0.0 else -1.0
		"stir":
			icon.rotation = sin(t * 3.0) * 0.08
		"book":
			icon.rotation = sin(t * 0.6) * 0.06
		"boogie":
			centre.y -= absf(sin(t * 4.0)) * 10.0
			icon.rotation = sin(t * 4.0) * 0.25
		"sing":   # swaying, belting it out
			centre.y -= absf(sin(t * 2.0)) * 5.0
			icon.rotation = sin(t * 1.6) * 0.15
		"dj":   # nodding along at the booth
			centre.y -= absf(sin(t * 5.0)) * 4.0
			icon.rotation = sin(t * 2.5) * 0.12
		_:
			icon.rotation = sin(t * 0.8) * 0.05
	return centre


## A ship part's level (TSProfile.PARTS), as it was when Home opened.
func _lv(part: int) -> int:
	return int(_levels[part]) if part < _levels.size() else 0


func _antenna_tip() -> Vector2:
	return ANTENNA_TIP if _lv(TSProfile.PART_ANTENNA) == 0 else ANTENNA_UP


func _ship_up() -> Vector2:
	return Vector2(0.0, -1.0).rotated(_tilt)


func _mechanic_spot() -> Vector2:
	# On the pad the engine is at the bottom, so the mechanic stands beside it.
	if _stage == 2:
		return _xf * NOZZLE + Vector2(80.0, 10.0)
	return _xf * NOZZLE + Vector2(16.0, 70.0)


# -- launch prep ------------------------------------------------------------------

## The stage of launch prep: crashed until half the ship's parts are fixed,
## then righted on its legs amid scaffolding, then -- every part fixed --
## upright on the launch pad.
static func launch_stage() -> int:
	if TSProfile.is_ship_ready():
		return 2
	var fixed := 0
	var parts := 0
	for i in TSProfile.PART_COUNT:
		if not TSProfile.is_camp(i):
			parts += 1
			if TSProfile.is_part_fixed(i):
				fixed += 1
	return 1 if fixed * 2 >= parts else 0


# Where the ship sits for the stage: tipped nose-down in the dirt, level on
# its legs, or standing nose-up on the pad (the ship is drawn flying right, so
# upright is a quarter turn back).
func _set_pose() -> void:
	_stage = launch_stage()
	match _stage:
		0:
			_tilt = SHIP_TILT
			_ship_at = SHIP_AT
			_ship_depth = SHIP_DEPTH
		1:
			_tilt = 0.0
			_ship_at = SHIP_AT + Vector2(0.0, -24.0)
			_ship_depth = SHIP_AT.y + 70.0
		_:
			_tilt = -PI * 0.5
			_ship_at = PAD + Vector2(0.0, -250.0)
			_ship_depth = PAD.y
	_pose = Transform2D(_tilt, Vector2.ONE, 0.0, Vector2.ZERO)
	_pose.origin = _ship_at - _pose.basis_xform(SHIP_PIN)
	_xf = _pose


## Lift-off: the ship roars up out of sight with its crew aboard, then
## `launched` fires. Only once it is on the pad.
func launch() -> void:
	if _stage == 2 and _launch_start < 0.0:
		_launch_start = _t


func _launch_lift() -> float:
	if _launch_start < 0.0:
		return 0.0
	var since := _t - _launch_start
	var burn := maxf(since - LAUNCH_RUMBLE, 0.0)
	return 0.5 * LAUNCH_ACCEL * burn * burn


# Behind the ship: the scaffolding while it is righted, and the launch pad,
# gantry, fuel hose and countdown board once it is on the pad -- with bunting
# when it is nearly done and sweeping searchlights when it is fully upgraded.
func _draw_pad(ci: Control) -> void:
	var readiness := TSProfile.ship_readiness()
	if _stage == 1:
		for x in [-230.0, -60.0, 110.0, 250.0]:
			ci.draw_line(_ship_at + Vector2(x, 100), _ship_at + Vector2(x, -120), WOOD, 8.0, true)
		for y in [-100.0, 10.0]:
			ci.draw_line(_ship_at + Vector2(-250, y), _ship_at + Vector2(270, y), WOOD.lightened(0.1), 10.0, true)
		for x in [-230.0, 110.0]:
			ci.draw_line(_ship_at + Vector2(x, -100), _ship_at + Vector2(x + 170, 10), WOOD.darkened(0.1), 5.0, true)
		_sign(ci, _ship_at + Vector2(-60.0, -100.0), "LAUNCH PREP", ACCENT)   # up on the scaffold, clear of the crew
		return
	if _stage != 2:
		return
	if readiness >= 1.0 and _launch_start < 0.0:
		for side in [-1.0, 1.0]:
			var sweep := sin(_t * 0.6 + side) * 0.35
			var foot := PAD + Vector2(side * 150.0, 0.0)
			var dir := Vector2(0.0, -1.0).rotated(sweep + side * 0.25)
			var beam := PackedVector2Array([foot, foot + dir.rotated(-0.08) * 900.0, foot + dir.rotated(0.08) * 900.0])
			ci.draw_colored_polygon(beam, Color(1.0, 0.97, 0.7, 0.18))
	# The gantry: a lattice tower with arms reaching to the ship.
	var gx := PAD.x + 180.0
	var top := PAD.y - 520.0
	for x in [gx - 30.0, gx + 30.0]:
		ci.draw_line(Vector2(x, PAD.y), Vector2(x, top), INK, 9.0, true)
		ci.draw_line(Vector2(x, PAD.y), Vector2(x, top), Color(1.0, 0.6, 0.4), 5.0, true)
	for n in 8:
		var y0 := PAD.y - n * 65.0
		ci.draw_line(Vector2(gx - 30, y0), Vector2(gx + 30, y0 - 65), Color(1.0, 0.6, 0.4), 3.0, true)
	for y in [PAD.y - 150.0, PAD.y - 330.0]:
		ci.draw_line(Vector2(gx - 30, y), Vector2(PAD.x + 80.0, y), INK, 8.0, true)
		ci.draw_line(Vector2(gx - 30, y), Vector2(PAD.x + 80.0, y), CHROME, 4.0, true)
	if readiness >= 0.75:
		var colours := [Color(1.0, 0.62, 0.74), BUTTER, ACCENT, Color(0.62, 0.9, 0.66)]
		for side in [-1.0, 1.0]:
			var from := Vector2(gx, top)
			var to := PAD + Vector2(side * 260.0 + (80.0 if side > 0 else 0.0), 20.0)
			for n in 10:
				var u := (float(n) + 0.5) / 10.0
				var p := from.lerp(to, u) + Vector2(0.0, sin(u * PI) * 40.0)
				_blob(ci, [p + Vector2(-8, 0), p + Vector2(8, 0), p + Vector2(0, 14)], colours[n % 4], false)
	# The pad, with a fuel tank and hose.
	_ellipse(ci, PAD + Vector2(0, 14), 220.0, 44.0, SHADOW, false)
	_ellipse(ci, PAD, 200.0, 40.0, Color(0.8, 0.8, 0.86))
	_ellipse(ci, PAD, 130.0, 24.0, Color(0.9, 0.9, 0.94), false)
	for n in 6:
		var a := TAU * float(n) / 6.0 + 0.3
		ci.draw_line(PAD + Vector2(cos(a) * 140.0, sin(a) * 28.0), PAD + Vector2(cos(a) * 190.0, sin(a) * 38.0), BUTTER, 6.0, true)
	var tank := FUEL_TANK + Vector2(10.0, -30.0)   # the hose runs from the fuel tank (_draw_fuel_tank)
	var hose := PackedVector2Array()
	for n in 9:
		var u := float(n) / 8.0
		hose.append((tank + Vector2(30.0, -20.0)).lerp(_ship_at + Vector2(-70.0, 120.0), u) + Vector2(0.0, sin(u * PI) * 30.0))
	if _launch_start < 0.0:
		ci.draw_polyline(hose, INK, 7.0, true)
		ci.draw_polyline(hose, Color(0.5, 0.52, 0.6), 4.0, true)
	# The countdown board, bolted across the gantry and out past its right leg
	# so it shows in Home's opening view.
	var lines: Array[String] = []
	var colour := ACCENT
	# The ship flies on to a new planet when the season turns.
	var days := TSProfile.days_to_voyage()
	lines = [TSLang.t("LIFT-OFF IN"), TSLang.t("%d DAY%s" % [days, "" if days == 1 else "S"])]
	if days <= 1:
		colour = Color(1.0, 0.45, 0.5) if fposmod(_t, 1.0) < 0.6 else BUTTER
	_gantry_board(ci, Vector2(gx - 30.0, PAD.y - 505.0), lines, colour)


# A board bolted to the gantry at `left_top`, its lines shrunk to fit.
func _gantry_board(ci: Control, left_top: Vector2, lines: Array[String], colour: Color) -> void:
	var font := TSToon.hand_font()
	var width := 200.0
	var fs := 40
	for line in lines:
		while fs > 14 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width - 20.0:
			fs -= 1
	var line_h := float(fs) + 6.0
	var board := Rect2(left_top, Vector2(width, line_h * lines.size() + 18.0))
	ci.draw_rect(board, colour)
	ci.draw_rect(board, INK, false, 4.0)
	for n in lines.size():
		var w := font.get_string_size(lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, Vector2(board.get_center().x - w * 0.5, board.position.y + 9.0 + line_h * (n + 1) - 6.0), lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)


# A signboard on a post.
func _sign(ci: Control, foot: Vector2, text: String, colour: Color) -> void:
	text = TSLang.t(text)
	var font := TSToon.hand_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 36.0
	ci.draw_line(foot, foot + Vector2(0, -80), WOOD, 8.0, true)
	var board := Rect2(foot + Vector2(-width * 0.5, -140), Vector2(width, 64))
	ci.draw_rect(board, colour)
	ci.draw_rect(board, INK, false, 4.0)
	ci.draw_string(font, board.position + Vector2(18.0, 43.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, INK)


# -- the world ------------------------------------------------------------------

## The sky at the time of day of the player's current level, as in the game
## (TSToon.SKIES): its colours top to horizon, soft sparkles by day that turn
## into bright twinkling stars at night, the sun -- or a crescent moon -- and
## fireworks now and then at New Year.
func _draw_sky() -> void:
	var ci := _sky_layer
	var top: Color = _sky["top"]
	var low: Color = _sky["bottom"]
	ci.draw_polygon(PackedVector2Array([Vector2(0, -SKY_ABOVE), Vector2(W, -SKY_ABOVE), Vector2(W, 420), Vector2(0, 420)]),
		PackedColorArray([top, top, low, low]))


func _draw_stars() -> void:
	var ci := _stars_layer
	var night := float(_sky["stars"]) > 0.5
	for st in _stars:
		var r: float = float(st[1]) * (0.7 + 0.3 * sin(_t * 2.2 + float(st[2])))
		_sparkle(ci, st[0], r, Color(1.0, 0.9, 0.6, 0.95) if night else Color(_sky["dots"], 0.9))


func _draw_sky_bodies() -> void:
	var ci := _sky_bodies
	var top: Color = _sky["top"]
	var low: Color = _sky["bottom"]
	var orb: Color = _sky["orb"]
	if orb.a > 0.0:
		ci.draw_circle(SUN, SUN_R * 1.8, Color(orb, 0.2 * orb.a), true, -1.0, true)
		ci.draw_circle(SUN, SUN_R, Color(orb, orb.a), true, -1.0, true)
		if float(_sky["crescent"]) > 0.5:
			# The bite out of the moon: a disc of the sky behind it.
			var bite := SUN + Vector2(SUN_R * 0.45, -SUN_R * 0.3)
			ci.draw_circle(bite, SUN_R * 0.82, top.lerp(low, bite.y / 420.0), true, -1.0, true)


## New Year's fireworks over the camp (TSFireworks), in the clear sky between
## Home's top bar and the horizon, in front of the far trees.
const TOP_BAR := 175.0   # Home's coins and camp pills, in view units
func _make_fireworks() -> void:
	_fireworks = TSFireworks.new()
	_fireworks.size = Vector2(W, H)
	_fireworks.night = float(_sky["stars"]) > 0.5
	_fireworks.ground = _horizon
	_fireworks.area = func() -> Rect2:
		var v := _visible_world()
		var from := Vector2(v.position.x + 110.0 / _zoom, maxf(v.position.y + TOP_BAR / _zoom, 60.0 - SKY_ABOVE))
		var to := Vector2(v.end.x - 60.0 / _zoom, _horizon(v.get_center().x) + 10.0)
		return Rect2(from, to - from) if to.y - from.y > 60.0 and to.y < v.end.y else Rect2()
	_fireworks.set_meta("depth", -1.385)
	_world.add_child(_fireworks)
	_painters.append(_fireworks)


## Shooting stars, in place of leaves: each slants down out of the sky on a
## long tail, lands somewhere on the camp's ground with a puff of sparkles,
## and after a while falls again somewhere else.
const SHOOTING_STARS := 24   # over the whole world: one in view every couple of seconds
const SHOOT_SECONDS := 1.3
const SHOOT_PATH := Vector2(420.0, 1000.0)
const SHOOT_SMALLEST := 1.5   # smaller, far down the map, the engine can't fill it (an error)
const SHOOT_GOLD := Color(1.0, 0.82, 0.3)
func _draw_shooting_stars() -> void:
	var ci := _shooting
	if _launch_start >= 0.0:
		return
	var night := float(_sky["stars"]) > 0.5
	var seen := _visible_world().grow(40.0)
	for n in SHOOTING_STARS:
		var period := 8.0 + 6.0 * _star_hash(n, 1.0)
		var turn := _t / period + _star_hash(n, 2.0)
		var since := fposmod(turn, 1.0) * period
		var lap := floorf(turn)
		var x := W * _star_hash(n, 3.0 + lap)
		var land := Vector2(x, lerpf(_horizon(x) + 40.0, H, _star_hash(n, 90.0 + lap)))
		if since < SHOOT_SECONDS:
			var head := land - SHOOT_PATH * (1.0 - since / SHOOT_SECONDS)
			var tail := head - SHOOT_PATH * 0.17 * minf(since / 0.2, 1.0)
			if not seen.has_point(head) and not seen.has_point(tail):
				continue
			var side := SHOOT_PATH.orthogonal().normalized() * 7.0
			ci.draw_primitive(PackedVector2Array([head + side, head - side, tail]),
				PackedColorArray([Color(SHOOT_GOLD, 0.85), Color(SHOOT_GOLD, 0.85), Color(1.0, 0.95, 0.75, 0.0)]), PackedVector2Array())
			_shooting_star(ci, head, 13.0, _t * 5.0 + n, night)
		elif since < SHOOT_SECONDS + 0.7 and seen.has_point(land):
			var u := (since - SHOOT_SECONDS) / 0.7
			_ellipse(ci, land, 34.0 * u + 8.0, (34.0 * u + 8.0) * 0.4, Color(SHOOT_GOLD, 0.45 * (1.0 - u)), false)
			for k in 5:
				var a := PI + PI * (k + 0.5) / 5.0
				var at := land + Vector2(cos(a) * 44.0, sin(a) * 44.0) * (1.0 - pow(1.0 - u, 2.0)) + Vector2(0.0, 26.0 * u * u)
				_shooting_star(ci, at, 6.0 * (1.0 - u), a + u * 3.0, night)


func _star_hash(n: int, salt: float) -> float:
	return fposmod(sin(float(n) * 127.1 + salt * 311.7) * 43758.5453, 1.0)


static func _star_shape(at: Vector2, r: float, turn: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		pts.append(at + Vector2.from_angle(turn + TAU * k / 10.0) * (r if k % 2 == 0 else r * 0.5))
	return pts


## A five-pointed star: gold with an ink rim, or bare and bright at night.
func _shooting_star(ci: CanvasItem, at: Vector2, r: float, turn: float, night: bool) -> void:
	if r < SHOOT_SMALLEST:
		return
	var pts := _star_shape(at, r, turn)
	ci.draw_colored_polygon(pts, SHOOT_GOLD.lightened(0.25) if night else SHOOT_GOLD)
	pts.append(pts[0])
	if not night:
		ci.draw_polyline(pts, INK, minf(2.6, r * 0.3), true)


## The camp's lights at night, drawn additively over the moonlit world. Each
## is a faint halo where it hangs and a pool of light it casts on the ground
## below, flattened to lie on the floor: a big warm flickering one round the
## campfire (bigger once upgraded), a lantern's at every camp spot built, and
## a faint one under the ship from its lit portholes -- with red and green
## lights blinking on its fins and a red one on the antenna.
func _draw_lights() -> void:
	var ci := _lights
	var flick := 0.9 + 0.07 * sin(_t * 9.0) + 0.03 * sin(_t * 23.0)
	var fire := _lv(TSProfile.CAMP_FIRE)
	if fire >= 1:
		var k := _depth_scale(FIRE.y)
		var reach := (440.0 if fire >= 4 else 340.0) * flick * k
		_pool(ci, FIRE + Vector2(0, 6) * k, reach, Color(1.0, 0.58, 0.25), 0.34)
		glow(ci, FIRE + Vector2(0, -26) * k, 90.0 * flick * k, Color(1.0, 0.7, 0.35), 0.22)
	if _launch_start < 0.0:
		if _lv(TSProfile.PART_PORTHOLES) >= 1:
			_pool(ci, Vector2(_ship_at.x, _ship_depth), 300.0, Color(1.0, 0.8, 0.5), 0.12)
			for p in PORTHOLES:
				glow(ci, _xf * (p as Vector2), 40.0, Color(1.0, 0.8, 0.45), 0.18)
		var blink := fposmod(_t, 1.2) < 0.6
		glow(ci, _xf * FIN_TIP, 24.0, Color(1.0, 0.25, 0.25) if blink else Color(0.25, 1.0, 0.4), 0.45)
		glow(ci, _xf * Vector2(100.0, 306.0), 24.0, Color(0.25, 1.0, 0.4) if blink else Color(1.0, 0.25, 0.25), 0.45)
		if _lv(TSProfile.PART_ANTENNA) >= 1 and fposmod(_t, 0.9) < 0.3:
			glow(ci, _xf * _antenna_tip(), 20.0, Color(1.0, 0.3, 0.3), 0.5)
		# The floodlights' beams: bright at the lens, fading as they widen up
		# to the hull, where each leaves a lit patch drifting along it.
		for s in _spotlights():
			var lamp: Vector2 = s[0]
			var aim: Vector2 = s[1]
			var dir := (aim - lamp).normalized()
			var across := Vector2(-dir.y, dir.x)
			var lens := lamp + dir * 18.0
			ci.draw_polygon(PackedVector2Array([lens + across * 9.0, lens - across * 9.0, aim - across * 80.0, aim + across * 80.0]),
				PackedColorArray([Color(SPOT_BEAM, 0.32), Color(SPOT_BEAM, 0.32), Color(SPOT_BEAM, 0.05), Color(SPOT_BEAM, 0.05)]))
			glow(ci, aim, 100.0, SPOT_BEAM, 0.3)
			glow(ci, lens, 24.0, Color(1.0, 1.0, 0.92), 0.7)
			_pool(ci, lamp + Vector2(0, 30), 110.0, SPOT_BEAM, 0.14)
	for spot in [[TSProfile.CAMP_TENT, TENT, Vector2(-66, -70)], [TSProfile.CAMP_BENCH, BENCH, Vector2(70, -60)],
			[TSProfile.CAMP_GARDEN, GARDEN, Vector2(-70, -50)], [TSProfile.CAMP_WELL, WELL, Vector2(0, -130)],
			[TSProfile.CAMP_LOOKOUT, LOOKOUT, Vector2(0, -175)], [TSProfile.CAMP_HAMMOCK, HAMMOCK, Vector2(-110, -104)],
			[TSProfile.CAMP_PICNIC, PICNIC, Vector2(0, -90)], [TSProfile.CAMP_MAILBOX, MAILBOX, Vector2(0, -120)],
			[TSProfile.CAMP_WINDMILL, WINDMILL, Vector2(0, -120)], [TSProfile.CAMP_DOCK, DOCK, Vector2(30, -146)],
			[TSProfile.CAMP_TREEHOUSE, TREEHOUSE, Vector2(0, -182)], [TSProfile.CAMP_STALL, STALL, Vector2(80, -150)],
			[TSProfile.CAMP_GREENHOUSE, GREENHOUSE, Vector2(0, -60)], [TSProfile.CAMP_SPRING, SPRING, Vector2(0, -20)],
			[TSProfile.CAMP_OBSERVATORY, OBSERVATORY, Vector2(0, -60)], [TSProfile.CAMP_OVEN, OVEN, Vector2(0, -12)],
			[TSProfile.CAMP_STATUE, STATUE, Vector2(0, -60)]]:
		if _lv(int(spot[0])) < 1:
			continue
		var at: Vector2 = spot[1]
		var k := _depth_scale(at.y)
		var lamp: Vector2 = at + (spot[2] as Vector2) * k
		_pool(ci, Vector2(lamp.x, at.y + 6.0 * k), 190.0 * flick * k, Color(1.0, 0.75, 0.42), 0.24)
		glow(ci, lamp, 56.0 * flick * k, Color(1.0, 0.75, 0.4), 0.2)
		ci.draw_circle(lamp, 5.0 * k, Color(1.0, 0.88, 0.6, 0.7), true, -1.0, true)


## Night only: wolves' eyes in the dark between the far trees along the
## horizon. Each pair comes and goes on its own clock -- glows up, watches the
## camp a while (blinking), and fades away -- so one or two are there at once.
## [the gap between horizon trees n and n+1, its clock's length, its offset]
const WOLF_EYES := [[1, 11.0, 0.0], [4, 13.0, 5.5], [8, 12.0, 2.5], [11, 14.0, 9.0], [13, 10.5, 7.0]]
const WOLF_EYE := Color(1.0, 0.82, 0.25)
func _draw_wolf_eyes(ci: Control) -> void:
	for w: Array in WOLF_EYES:
		var n := int(w[0])
		var x_a := 70.0 + float(n) * 165.0 + sin(float(n) * 2.3) * 40.0
		var x_b := 70.0 + float(n + 1) * 165.0 + sin(float(n + 1) * 2.3) * 40.0
		var x := (x_a + x_b) * 0.5
		var at := Vector2(x, _horizon(x) - 22.0)
		var c := fposmod(_t + float(w[2]), float(w[1]))   # where on its clock
		var on := 5.0                                     # seconds watching
		if c > on + 1.2:
			continue
		var a := clampf(c / 0.6, 0.0, 1.0) * clampf((on + 1.2 - c) / 0.6, 0.0, 1.0)
		# a blink now and then: the eyes squeeze shut for a moment
		var b := fposmod(c, 2.3)
		var open := 0.12 if b > 1.95 and b < 2.1 else 1.0
		var look := clampf((W * 0.5 - x) / (W * 0.5), -1.0, 1.0) * 1.6   # glancing toward the camp
		glow(ci, at, 26.0, WOLF_EYE, 0.35 * a * open)   # a faint glow round the pair
		for side: float in [-1.0, 1.0]:
			var e := at + Vector2(side * 10.0, 0.0)
			ci.draw_set_transform(e, side * -0.3, Vector2(1.0, 0.55 * open))
			ci.draw_circle(Vector2.ZERO, 6.0, Color(WOLF_EYE, a), true, -1.0, true)
			ci.draw_set_transform(e + Vector2(look, 0.0), 0.0, Vector2(0.35, 0.55 * open))
			ci.draw_circle(Vector2.ZERO, 4.5, Color(0.1, 0.05, 0.05, a), true, -1.0, true)
			ci.draw_set_transform(Vector2.ZERO)


## The ship's two floodlights at night: [where the lamp stands, the point on
## the hull it lights], one each side in front of the ship, their aim drifting
## slowly along the hull. They follow the ship's pose (_xf).
func _spotlights() -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		var s: float = side
		var lamp := Vector2(_ship_at.x + s * 330.0, _ship_depth + 70.0)
		var aim := _xf * Vector2(245.0 + s * 80.0 + sin(_t * 0.5 + s) * 35.0, 200.0)
		out.append([lamp, aim])
	return out


## The floodlights themselves: a lamp on a little stand, turned to its aim.
func _draw_spot_lamps(ci: Control) -> void:
	for s in _spotlights():
		var lamp: Vector2 = s[0]
		var aim: Vector2 = s[1]
		for leg in [-16.0, 16.0]:
			ci.draw_line(lamp, lamp + Vector2(leg, 36.0), INK, 5.0, true)
		ci.draw_set_transform(lamp, (aim - lamp).angle(), Vector2.ONE)
		_blob(ci, [Vector2(-20, -14), Vector2(16, -18), Vector2(16, 18), Vector2(-20, 14)], Color(0.38, 0.39, 0.46))
		ci.draw_rect(Rect2(14.0, -16.0, 6.0, 32.0), Color(0.96, 0.95, 0.84))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# A soft halo of light: rings of `colour`, adding up to `strength` at the
# middle and fading smoothly to nothing at `radius` (on the additive layer).
## A soft halo: one quad of a radial fade, tinted. (It was ten stacked
## antialiased discs; the night camp drew some fifty a frame, a few
## milliseconds of the frame on its own.)
static var _glow_tex: GradientTexture2D

static func glow(ci: CanvasItem, at: Vector2, radius: float, colour: Color, strength: float) -> void:
	if _glow_tex == null:
		var g := Gradient.new()
		# The old ten discs' falloff: strong in the middle, fading out to the rim.
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.5))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	ci.draw_texture_rect(_glow_tex, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(colour, strength))


# The light a lamp casts on the ground: a halo squashed flat to lie on the
# floor, as seen from the camera's low angle.
func _pool(ci: CanvasItem, at: Vector2, radius: float, colour: Color, strength: float) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.34))
	glow(ci, Vector2.ZERO, radius, colour, strength)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The still ground, drawn once: the planet's surface curving away and its
## horizon band. What stands or lies on it is drawn in tiles (_draw_ground_tile).
func _draw_ground_still(ci: Control) -> void:
	# The planet's surface, curving away at the edges of the world.
	var ground := PackedVector2Array()
	for k in 41:
		var x := W * float(k) / 40.0
		ground.append(Vector2(x, _horizon(x)))
	var rim := ground.duplicate()
	ground.append(Vector2(W, H))
	ground.append(Vector2(0.0, H))
	ci.draw_colored_polygon(ground, _planet["ground"])
	# A darker band along the horizon, for depth.
	var band := rim.duplicate()
	for k in range(40, -1, -1):
		var x := W * float(k) / 40.0
		band.append(Vector2(x, _horizon(x) + 26.0))
	ci.draw_colored_polygon(band, _planet["ground_dark"])
	ci.draw_polyline(rim, INK, 5.0, true)
	_draw_landmark(ci)


## One tile of the still ground's clutter: the autumn trees along the horizon
## and everything strewn about that stand in `tile`. Each tile is its own
## canvas item, so the ones out of view are skipped when drawing (one layer
## over the whole world cost a third of every frame, seen or not).
func _draw_ground_tile(ci: Control, tile: Rect2) -> void:
	# A line of the season's trees along the horizon, paled by the distance.
	for n in 16:
		var x := 70.0 + float(n) * 165.0 + sin(float(n) * 2.3) * 40.0
		if tile.has_point(Vector2(x, _horizon(x))):
			_canopy(ci, Vector2(x, _horizon(x) + 4.0), 0.5 + 0.08 * sin(float(n) * 1.7), n, 0.3)
	for item in _scatter:
		var p: Vector2 = item[1]
		if not tile.has_point(p):
			continue
		var k: float = float(item[2]) * _depth_scale(p.y)
		match item[0]:
			"crater":
				_ellipse(ci, p, 46.0 * k, 12.0 * k, _planet["ground_dark"], false)
				ci.draw_arc(p + Vector2(0, 2.0 * k), 40.0 * k, PI * 1.1, PI * 1.9, 12, Color(INK, 0.25), 3.0, true)
			"pebble":
				_ellipse(ci, p, 12.0 * k, 7.0 * k, Color(0.78, 0.76, 0.82))
			"sprout":
				ci.draw_line(p, p + Vector2(0, -20.0 * k), Color(0.36, 0.62, 0.44), 4.0, true)
				ci.draw_circle(p + Vector2(0, -23.0 * k), 6.5 * k, Color(1.0, 0.62, 0.74), true, -1.0, true)
			"leaves":
				for n in 3:
					_leaf(ci, p + Vector2(float(n - 1) * 16.0, float(n % 2) * 6.0) * k, 11.0 * k, float(n) * 1.9 + p.x, _leaves[(int(p.x) + n) % _leaves.size()])
			"snowdrift":
				_ellipse(ci, p, 40.0 * k, 13.0 * k, Color(0.99, 0.99, 1.0))
				_ellipse(ci, p + Vector2(18.0, -6.0) * k, 20.0 * k, 9.0 * k, Color(0.99, 0.99, 1.0))
				ci.draw_arc(p + Vector2(-8.0, 2.0) * k, 26.0 * k, PI * 1.15, PI * 1.6, 8, Color(0.78, 0.84, 0.96), 3.0, true)
			"present":
				pass   # on a layer of its own (_presents), to shake when tapped
			"star":
				var spts := PackedVector2Array()
				for n in 10:
					var a := -PI * 0.5 + TAU * float(n) / 10.0 + p.x
					spts.append(p + Vector2(cos(a), sin(a) * 0.5) * (16.0 if n % 2 == 0 else 7.0) * k)
				ci.draw_colored_polygon(spts, Color(1.0, 0.84, 0.36))
				spts.append(spts[0])
				ci.draw_polyline(spts, INK, 2.0, true)
			"confetti":
				for n in 5:
					var at := p + Vector2(float(n - 2) * 12.0, float((n * 7) % 5) * 3.0 - 6.0) * k
					ci.draw_rect(Rect2(at, Vector2(7.0, 4.0) * k), _leaves[(int(p.x) + n) % _leaves.size()])
			"heart":
				_heart(ci, p + Vector2(0, -10.0) * k, 14.0 * k, Color(0.98, 0.42, 0.56))
			"pumpkin":
				_ellipse(ci, p + Vector2(0, 3.0 * k), 22.0 * k, 5.0 * k, SHADOW, false)
				_ellipse(ci, p + Vector2(0, -12.0 * k), 22.0 * k, 16.0 * k, Color(1.0, 0.6, 0.24))
				for dx in [-8.0, 8.0]:
					ci.draw_line(p + Vector2(dx, -25.0) * k, p + Vector2(dx, 1.0) * k, Color(INK, 0.3), 2.0, true)
				ci.draw_line(p + Vector2(0, -27.0) * k, p + Vector2(3.0, -35.0) * k, Color(0.4, 0.6, 0.32), 5.0 * k, true)
			"clover", "mushroom", "egg", "tulip", "fern", "shell", "palm", "bone", "pencil", "plane", "chest", "hay", "mask", "lantern", "bat":
				_draw_scatter_kind(ci, str(item[0]), p, k)


func _draw_scatter_kind(ci: CanvasItem, kind: String, p: Vector2, k: float) -> void:
	var col: Color = _leaves[int(p.x) % maxi(_leaves.size(), 1)]
	match kind:
		"clover":
			TSSeasonFx.draw_fall(ci, p + Vector2(0, -8) * k, 14.0 * k, 0.0, Color(0.2, 0.62, 0.32), "clover")
		"mushroom":
			_ellipse(ci, p + Vector2(0, -6) * k, 14.0 * k, 6.0 * k, Color(0.85, 0.25, 0.28))
			ci.draw_line(p, p + Vector2(0, -10) * k, Color(0.95, 0.9, 0.8), 4.0 * k, true)
		"egg":
			_ellipse(ci, p + Vector2(0, -8) * k, 8.0 * k, 11.0 * k, col)
		"tulip":
			ci.draw_line(p, p + Vector2(0, -22) * k, Color(0.3, 0.6, 0.35), 3.0, true)
			ci.draw_circle(p + Vector2(0, -26) * k, 7.0 * k, col, true, -1.0, true)
		"fern":
			TSSeasonFx.draw_fall(ci, p + Vector2(0, -10) * k, 16.0 * k, -0.4, Color(0.25, 0.55, 0.28), "leaf")
		"shell":
			_ellipse(ci, p + Vector2(0, -4) * k, 12.0 * k, 7.0 * k, Color(0.95, 0.85, 0.7))
		"palm":
			ci.draw_line(p, p + Vector2(4, -36) * k, Color(0.55, 0.38, 0.22), 4.0, true)
			for a in 4:
				TSSeasonFx.draw_fall(ci, p + Vector2(4, -36) * k, 14.0 * k, float(a), Color(0.2, 0.55, 0.3), "leaf")
		"bone":
			_ellipse(ci, p + Vector2(0, -4) * k, 16.0 * k, 5.0 * k, Color(0.95, 0.92, 0.84))
		"pencil":
			_box(ci, Rect2(p + Vector2(-3, -28) * k, Vector2(6, 24) * k), Color(0.95, 0.8, 0.25))
		"plane":
			TSSeasonFx.draw_fall(ci, p + Vector2(0, -8) * k, 14.0 * k, 0.4, Color(0.95, 0.95, 0.9), "plane")
		"chest":
			_box(ci, Rect2(p + Vector2(-12, -16) * k, Vector2(24, 14) * k), Color(0.62, 0.4, 0.22))
		"hay":
			_ellipse(ci, p + Vector2(0, -8) * k, 18.0 * k, 12.0 * k, Color(0.86, 0.7, 0.28))
		"mask":
			_ellipse(ci, p + Vector2(0, -8) * k, 12.0 * k, 8.0 * k, Color(0.9, 0.78, 0.35))
		"lantern":
			ci.draw_circle(p + Vector2(0, -10) * k, 7.0 * k, Color(1.0, 0.8, 0.35), true, -1.0, true)
		"bat":
			TSSeasonFx.draw_fall(ci, p + Vector2(0, -8) * k, 12.0 * k, 0.2, Color(0.15, 0.1, 0.18), "bat")


func _draw_landmark(ci: CanvasItem) -> void:
	var mark := TSSeasons.landmark_for(theme_name())
	if mark == "":
		return
	var at := Vector2(W * 0.72, _horizon(W * 0.72) - 20.0)
	match mark:
		"rainbow":
			for i in 4:
				ci.draw_arc(at + Vector2(0, 20), 90.0 - i * 10.0, PI, TAU, 16, [Color(0.9, 0.3, 0.35), Color(0.95, 0.75, 0.3), Color(0.35, 0.7, 0.4), Color(0.35, 0.55, 0.9)][i], 6.0, true)
		"wheel":
			ci.draw_arc(at + Vector2(0, -40), 70.0, 0.0, TAU, 20, Color(0.9, 0.2, 0.28), 6.0, true)
			for k in 6:
				var a := TAU * float(k) / 6.0
				ci.draw_line(at + Vector2(0, -40), at + Vector2(0, -40) + Vector2(cos(a), sin(a)) * 70.0, Color(0.95, 0.85, 0.4), 3.0, true)
		"volcano":
			_blob(ci, [at + Vector2(-80, 10), at + Vector2(80, 10), at + Vector2(16, -120), at + Vector2(-16, -120)], Color(0.4, 0.24, 0.18))
			_blob(ci, [at + Vector2(-16, -120), at + Vector2(16, -120), at + Vector2(0, -150)], Color(0.95, 0.4, 0.15), false)
		"galleon":
			_blob(ci, [at + Vector2(-70, 8), at + Vector2(70, 8), at + Vector2(50, -30), at + Vector2(-50, -30)], Color(0.4, 0.26, 0.16))
			ci.draw_line(at + Vector2(0, -30), at + Vector2(0, -110), INK, 4.0, true)
			_blob(ci, [at + Vector2(0, -100), at + Vector2(46, -70), at + Vector2(0, -50)], Color(0.92, 0.9, 0.82))
		"workshop":
			_box(ci, Rect2(at + Vector2(-50, -70), Vector2(100, 70)), Color(0.75, 0.28, 0.28))
			_blob(ci, [at + Vector2(-60, -70), at + Vector2(60, -70), at + Vector2(0, -120)], Color(0.95, 0.95, 1.0))
		"masks":
			_ellipse(ci, at + Vector2(-30, -40), 22.0, 16.0, Color(0.95, 0.82, 0.35))
			_ellipse(ci, at + Vector2(30, -30), 18.0, 14.0, Color(0.75, 0.75, 0.85))


## What moves on the ground, repainted every frame: the pond's shimmer, the
## crater's hole while someone pops out of it, and the soft shadows under
## the ship and everyone standing about.
func _draw_ground() -> void:
	var ci := _ground
	# The crater pond.
	_ellipse(ci, POND, 170.0, 42.0, WATER)
	var shimmer := sin(_t * 1.5) * 10.0
	ci.draw_line(POND + Vector2(-60 + shimmer, -4), POND + Vector2(-26 + shimmer, -4), Color(1, 1, 1, 0.7), 4.0, true)
	ci.draw_line(POND + Vector2(16 - shimmer, 8), POND + Vector2(46 - shimmer, 8), Color(1, 1, 1, 0.6), 4.0, true)
	if _jobs.has("crater"):
		_ellipse(ci, CRATER, 50.0, 15.0, INK.lightened(0.25), false)
	# Soft shadows: under the ship, and under everyone standing on the ground.
	if _stage < 2:
		_ellipse(ci, Vector2(_ship_at.x - 20.0, _ship_depth + 13.0), 250.0, 30.0, SHADOW, false)
	for c in _crew:
		if ON_SHIP.has(c["job"]) or c["job"] == "crater":
			continue
		var s: float = c["size"]
		var lift := (c["feet"] as Vector2).y - ((c["centre"] as Vector2).y + s * 0.43)
		var shrink := clampf(1.0 - lift / 120.0, 0.5, 1.0)
		_ellipse(ci, c["feet"], s * 0.36 * shrink, s * 0.09 * shrink, SHADOW, false)


func _draw_ship() -> void:
	var ci := _ship_layer
	# Landing legs, behind the hull: standing once fixed, with springs, foot
	# lights and gold as they are upgraded. (Snapped, one lies in the dirt;
	# see _draw_ship_props.)
	var legs := _lv(TSProfile.PART_LEGS)
	if legs >= 1:
		var leg_col := GOLD if legs >= 4 else CHROME
		var hips := [Vector2(96.0, 150.0), Vector2(96.0, 250.0)] if _stage == 2 else [Vector2(210.0, 250.0), Vector2(330.0, 254.0)]
		for leg_i in hips.size():
			var hip: Vector2 = hips[leg_i]
			var top: Vector2 = _xf * hip
			var foot := top + Vector2(-50.0 if leg_i == 0 else 50.0, 60.0) if _stage == 2 else Vector2(top.x - 14.0, _ship_depth + (26.0 if _stage == 0 else 10.0))
			ci.draw_line(top, foot, INK, 12.0, true)
			ci.draw_line(top, foot, leg_col, 7.0, true)
			if legs >= 2:
				var coil := PackedVector2Array()
				for n in 9:
					var u := 0.25 + 0.3 * float(n) / 8.0
					coil.append(top.lerp(foot, u) + Vector2(9.0 if n % 2 == 0 else -9.0, 0.0))
				ci.draw_polyline(coil, INK, 3.0, true)
			_ellipse(ci, foot, 22.0, 7.0, leg_col)
			if legs >= 3:
				var on := fposmod(_t + hip.x * 0.01, 1.0) < 0.5
				ci.draw_circle(foot + Vector2(0, -6), 5.0, Color(0.6, 1.0, 0.6) if on else Color(0.4, 0.5, 0.4), true, -1.0, true)
	ci.draw_set_transform_matrix(_xf)
	var engine := _lv(TSProfile.PART_ENGINE)
	var fins := _lv(TSProfile.PART_FINS)
	var antenna := _lv(TSProfile.PART_ANTENNA)
	var hull_lv := _lv(TSProfile.PART_HULL)
	var ports := _lv(TSProfile.PART_PORTHOLES)
	# Engine: a flame once it runs (rainbow at the top), twin boosters, and a
	# nozzle that goes from sooty to clean to chrome.
	if engine >= 1:
		var flick := 1.0 + 0.2 * sin(_t * 23.0) + 0.1 * sin(_t * 37.0)
		var reach := (22.0 if engine < 4 else 44.0) * flick
		if _launch_start >= 0.0:
			reach = (70.0 if _t - _launch_start < LAUNCH_RUMBLE else 190.0) * flick   # lift-off!
		var outer := Color.from_hsv(fposmod(_t * 0.3, 1.0), 0.55, 1.0) if engine >= 4 else Color(1.0, 0.6, 0.3, 0.9)
		_blob(ci, [NOZZLE + Vector2(0, -16), NOZZLE + Vector2(-reach, 0), NOZZLE + Vector2(0, 16)], outer, false)
		_blob(ci, [NOZZLE + Vector2(0, -8), NOZZLE + Vector2(-reach * 0.55, 0), NOZZLE + Vector2(0, 8)], BUTTER, false)
	var nozzle_col := Color(0.62, 0.6, 0.68) if engine == 0 else (Color(0.8, 0.78, 0.86) if engine == 1 else CHROME)
	if engine >= 3:
		for y in [-46.0, 46.0]:
			var b := Vector2(0.0, y)
			_blob(ci, [Vector2(98, 188) + b, Vector2(80, 184) + b, Vector2(80, 216) + b, Vector2(98, 212) + b], nozzle_col)
			var r := 12.0 * (1.0 + 0.2 * sin(_t * 29.0 + y))
			_blob(ci, [Vector2(80, 192) + b, Vector2(80 - r, 200) + b, Vector2(80, 208) + b], Color(1.0, 0.7, 0.4, 0.9), false)
	_blob(ci, [Vector2(92, 176), Vector2(66, 166), Vector2(66, 234), Vector2(92, 224)], nozzle_col)
	if engine >= 2:
		ci.draw_line(Vector2(72, 174), Vector2(72, 196), Color(1, 1, 1, 0.8), 3.0, true)
	# Fins, behind the hull: the top one bent until fixed; stripes, tip lights
	# and gold as they are upgraded.
	var fin_col := GOLD if fins >= 4 else _trim
	var top_fin := [Vector2(118, 152), Vector2(88, 108), FIN_TIP, Vector2(128, 104), Vector2(196, 150)] if fins == 0 \
		else [Vector2(118, 152), Vector2(90, 96), Vector2(128, 96), Vector2(196, 150)]
	_blob(ci, top_fin, fin_col)
	_blob(ci, [Vector2(118, 248), Vector2(90, 306), Vector2(128, 306), Vector2(196, 250)], fin_col)
	if fins >= 2:
		ci.draw_line(Vector2(108, 128), Vector2(150, 128), ACCENT, 6.0, true)
		ci.draw_line(Vector2(108, 272), Vector2(150, 272), ACCENT, 6.0, true)
	if fins >= 3:
		var on := fposmod(_t, 1.2) < 0.6
		for tip in [Vector2(109, 96), Vector2(109, 304)]:
			ci.draw_circle(tip, 7.0, INK, true, -1.0, true)
			ci.draw_circle(tip, 5.0, Color(0.6, 1.0, 0.6) if on else Color(0.5, 0.6, 0.5), true, -1.0, true)
	# Antenna: bent and flickering until fixed; then a steady blink, a dish, a
	# second mast, and a glowing orb.
	var tip := _antenna_tip()
	if antenna == 0:
		ci.draw_polyline(PackedVector2Array([Vector2(176, DECK_Y), Vector2(176, 122), tip]), INK, 5.0, true)
		var flicker := 0.5 + 0.5 * sin(_t * 7.0) if fposmod(_t, 3.0) < 1.2 else 0.0
		ci.draw_circle(tip, 9.0, INK, true, -1.0, true)
		ci.draw_circle(tip, 6.5, Color(0.7, 0.66, 0.72).lerp(Color(1.0, 0.45, 0.55), flicker), true, -1.0, true)
	else:
		if antenna >= 3:
			ci.draw_line(Vector2(198, DECK_Y), Vector2(198, 112), INK, 4.0, true)
			ci.draw_circle(Vector2(198, 110), 6.0, Color(0.62, 0.8, 1.0), true, -1.0, true)
		if antenna >= 2:
			ci.draw_line(Vector2(150, DECK_Y), Vector2(150, 128), INK, 4.0, true)
			ci.draw_arc(Vector2(150, 122), 13.0, PI * 0.8, PI * 2.2, 14, INK, 7.0, true)
			ci.draw_arc(Vector2(150, 122), 13.0, PI * 0.8, PI * 2.2, 14, CHROME, 4.0, true)
		ci.draw_line(Vector2(176, DECK_Y), tip, INK, 5.0, true)
		var glow := 0.5 + 0.5 * sin(_t * 2.0)
		if antenna >= 4:
			ci.draw_circle(tip, 20.0, Color(1.0, 0.9, 0.5, 0.25 + 0.2 * glow), true, -1.0, true)
			ci.draw_circle(tip, 12.0, INK, true, -1.0, true)
			ci.draw_circle(tip, 9.5, BUTTER.lerp(Color.WHITE, glow * 0.5), true, -1.0, true)
		else:
			ci.draw_circle(tip, 9.0, INK, true, -1.0, true)
			ci.draw_circle(tip, 6.5, Color(1.0, 0.45, 0.55).lerp(Color(1.0, 0.8, 0.85), glow), true, -1.0, true)
	# The hull: a rounded tail, a flat deck on top and a rounded nose.
	var hull := PackedVector2Array()
	for k in 17:
		var a := PI * 0.5 + PI * float(k) / 16.0
		hull.append(Vector2(145.0, 200.0) + Vector2(cos(a), sin(a)) * 55.0)
	for k in 17:
		var u := float(k) / 16.0
		hull.append(Vector2(380.0, DECK_Y).lerp(Vector2(470.0, 200.0), u) + Vector2(sin(u * PI) * 16.0, -sin(u * PI) * 6.0))
	for k in 17:
		var u := float(k) / 16.0
		hull.append(Vector2(470.0, 200.0).lerp(Vector2(380.0, 255.0), u) + Vector2(sin(u * PI) * 16.0, sin(u * PI) * 6.0))
	ci.draw_colored_polygon(hull, _hull)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(104, 226), Vector2(452, 226), Vector2(446, 238), Vector2(112, 238)]), GOLD if hull_lv >= 4 else _trim)
	if hull_lv >= 2:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(108, 212), Vector2(456, 212), Vector2(454, 218), Vector2(110, 218)]), ACCENT)
	ci.draw_line(Vector2(150, 158), Vector2(330, 158), Color(1, 1, 1, 0.55 if hull_lv < 4 else 0.9), 5.0, true)
	if hull_lv == 0:
		for spot in [[Vector2(118, 186), 12.0], [Vector2(132, 214), 8.0]]:
			ci.draw_circle(spot[0], spot[1], Color(INK, 0.22), true, -1.0, true)
	if hull_lv >= 3:
		for decal in [Vector2(150, 180), Vector2(400, 176), Vector2(428, 202)]:
			_sparkle(ci, decal, 11.0, BUTTER)
	hull.append(hull[0])
	ci.draw_polyline(hull, INK, 5.0, true)
	if hull_lv == 0:
		# A dent with a sticking plaster over it.
		for turn in [0.6, -0.6]:
			var band := PackedVector2Array()
			for corner in [Vector2(-22, -7), Vector2(22, -7), Vector2(22, 7), Vector2(-22, 7)]:
				band.append(PATCH + (corner as Vector2).rotated(turn))
			ci.draw_colored_polygon(band, Color(1.0, 0.86, 0.72))
			band.append(band[0])
			ci.draw_polyline(band, INK, 3.0, true)
	# The nose cone, once dug out: painted, then a racing stripe, a blinking
	# nose light and a gold tip.
	var nose := _lv(TSProfile.PART_NOSE)
	if nose >= 1:
		var cone := [Vector2(438, 150), Vector2(466, 166), Vector2(486, 200), Vector2(466, 234), Vector2(438, 250)]
		_blob(ci, cone, GOLD if nose >= 4 else _trim)
		if nose >= 2:
			ci.draw_line(Vector2(452, 158), Vector2(452, 242), ACCENT, 7.0, true)
		if nose >= 3:
			var on := fposmod(_t, 1.0) < 0.5
			ci.draw_circle(Vector2(482, 200), 8.0, INK, true, -1.0, true)
			ci.draw_circle(Vector2(482, 200), 5.5, Color(1.0, 0.45, 0.55) if on else Color(0.6, 0.4, 0.45), true, -1.0, true)
	# Deck hatch, open.
	ci.draw_rect(Rect2(HATCH + Vector2(-16, -6), Vector2(32, 8)), INK)
	ci.draw_line(HATCH + Vector2(16, -2), HATCH + Vector2(30, -20), _trim, 7.0, true)
	# Portholes: dark (cracked) glass, then clean, then lit warm from inside.
	for hole in PORTHOLES:
		ci.draw_circle(hole, PORTHOLE_R, Color(1.0, 0.86, 0.5) if ports >= 2 else Color(0.26, 0.3, 0.5), true, -1.0, true)
	# The back of the cockpit dome, behind the pilot.
	ci.draw_colored_polygon(_half_circle(DOME, DOME_R), Color(0.42, 0.56, 0.82))
	ci.draw_set_transform_matrix(Transform2D())


# Over the ship: the heap round its nose, and the mechanic's ladder and the
# claimed flag.
func _draw_ship_props() -> void:
	var ci := _props_layer
	# The heap the nose ploughed into: half of it dug away once the nose cone
	# is fixed.
	var dug: float = [1.0 if _lv(TSProfile.PART_NOSE) == 0 else 0.55, 0.45, 0.3][_stage]
	# A proper mound however far it is dug: it narrows and settles a little,
	# rather than flattening to a sliver (which left the scaffold's post and
	# brace looking sliced off where they met it).
	var w := 104.0 * (0.78 + 0.22 * dug)
	var h := 58.0 * (0.72 + 0.28 * dug)
	var mid := MOUND + Vector2(20.0 * (1.0 - dug), 14.0)
	# Its top, then a shallow rounded base sunk into the ground, so the hull
	# ploughed into it never shows underneath.
	var heap := PackedVector2Array()
	for k in 25:
		var a := PI + PI * float(k) / 24.0
		heap.append(mid + Vector2(cos(a) * w, sin(a) * h))
	for k in range(1, 24):
		var a := PI * float(k) / 24.0
		heap.append(mid + Vector2(cos(a) * w, sin(a) * h * 0.14))
	ci.draw_colored_polygon(heap, DIRT)
	# Light on its upper slope, shade at its foot, so it reads as a heap.
	var lit := PackedVector2Array()
	for k in 13:
		var a := PI * 1.12 + PI * 0.5 * float(k) / 12.0
		lit.append(mid + Vector2(cos(a) * w * 0.72, sin(a) * h * 0.78))
	ci.draw_polyline(lit, DIRT.lightened(0.25), 7.0, true)
	_ellipse(ci, mid + Vector2(0.0, 2.0), w * 1.04, h * 0.2, SHADOW, false)   # its shadow on the ground, under the foot
	# Only its top is inked: it rises out of the ground, no edge along its foot.
	ci.draw_polyline(heap.slice(0, 25), INK, 5.0, true)
	for clod in [Vector2(-0.5, -0.45), Vector2(0.12, -0.78), Vector2(0.52, -0.38), Vector2(-0.18, -0.2)]:
		ci.draw_circle(mid + Vector2(clod.x * w, clod.y * h), 7.0, DIRT.darkened(0.2), true, -1.0, true)
	if _lv(TSProfile.PART_LEGS) == 0:
		# A snapped landing leg in the dirt beside the ship.
		var leg := SHIP_AT + Vector2(-120.0, 100.0)
		ci.draw_line(leg, leg + Vector2(-70, -10), INK, 11.0, true)
		ci.draw_line(leg, leg + Vector2(-70, -10), Color(0.7, 0.7, 0.76), 6.0, true)
		ci.draw_line(leg + Vector2(12, 4), leg + Vector2(60, 16), INK, 11.0, true)
		ci.draw_line(leg + Vector2(12, 4), leg + Vector2(60, 16), Color(0.7, 0.7, 0.76), 6.0, true)
		_ellipse(ci, leg + Vector2(66, 18), 18.0, 6.0, Color(0.7, 0.7, 0.76))
	if _jobs.has("mechanic") and _stage < 2:
		var top := _mechanic_spot() + Vector2(0.0, 28.0)
		var foot := Vector2(top.x - 18.0, _ship_depth + 45.0)
		for side in [-13.0, 13.0]:
			ci.draw_line(foot + Vector2(side, 0), top + Vector2(side, 0), WOOD, 6.0, true)
		for k in 5:
			var p := foot.lerp(top, (float(k) + 0.5) / 5.0)
			ci.draw_line(p + Vector2(-13, 0), p + Vector2(13, 0), WOOD, 5.0, true)
	if _jobs.has("flag"):
		var base := MOUND + Vector2(14.0, -26.0)
		var top := base + Vector2(0.0, -90.0)
		ci.draw_line(base, top, INK, 5.0, true)
		var cloth := PackedVector2Array()
		for k in 7:
			var u := float(k) / 6.0
			cloth.append(top + Vector2(u * 54.0, sin(u * 5.0 - _t * 6.0) * 5.0 * u))
		for k in range(6, -1, -1):
			var u := float(k) / 6.0
			cloth.append(top + Vector2(u * 54.0, 32.0 + sin(u * 5.0 - _t * 6.0) * 5.0 * u))
		ci.draw_colored_polygon(cloth, Color(1.0, 0.62, 0.74))
		ci.draw_polyline(cloth, INK, 3.5, true)
		ci.draw_circle(top + Vector2(22.0, 16.0), 6.0, Color.WHITE, true, -1.0, true)


# The dome's glass and the porthole rims, over the critters inside: cracked
# until fixed, then clear, tinted, a headlamp and gold; porthole cracks and a
# boarded-up window until fixed, then curtains and gold rims.
func _draw_ship_glass() -> void:
	var ci := _glass_layer
	var cockpit := _lv(TSProfile.PART_COCKPIT)
	var ports := _lv(TSProfile.PART_PORTHOLES)
	ci.draw_set_transform_matrix(_xf)
	var glass := _half_circle(DOME, DOME_R)
	ci.draw_colored_polygon(glass, Color(GLASS.darkened(0.15), 0.5) if cockpit >= 2 else Color(GLASS, 0.35))
	var frame := GOLD if cockpit >= 4 else _trim
	ci.draw_polyline(glass, INK, 5.0, true)
	if cockpit >= 4:
		ci.draw_polyline(glass, GOLD, 2.5, true)
	ci.draw_arc(DOME, DOME_R - 10.0, PI * 1.2, PI * 1.45, 8, Color(1, 1, 1, 0.8), 4.0, true)
	if cockpit >= 2:
		ci.draw_arc(DOME, DOME_R - 18.0, PI * 1.25, PI * 1.4, 6, Color(1, 1, 1, 0.7), 3.0, true)
	if cockpit == 0:
		ci.draw_polyline(PackedVector2Array([DOME + Vector2(14, -40), DOME + Vector2(8, -28), DOME + Vector2(18, -20), DOME + Vector2(10, -10)]), Color.WHITE, 2.5, true)
	if cockpit >= 3:
		# A headlamp on top, its beam sweeping ahead.
		var lamp := DOME + Vector2(0.0, -DOME_R - 4.0)
		var sweep := sin(_t * 0.8) * 0.25
		var beam := PackedVector2Array([lamp, lamp + Vector2(160, -40).rotated(sweep), lamp + Vector2(160, 30).rotated(sweep)])
		ci.draw_colored_polygon(beam, Color(1.0, 0.95, 0.6, 0.22))
		ci.draw_circle(lamp, 9.0, INK, true, -1.0, true)
		ci.draw_circle(lamp, 6.5, BUTTER, true, -1.0, true)
	ci.draw_line(DOME + Vector2(-DOME_R - 6.0, 0), DOME + Vector2(DOME_R + 6.0, 0), frame, 8.0, true)
	ci.draw_line(DOME + Vector2(-DOME_R - 6.0, 4), DOME + Vector2(DOME_R + 6.0, 4), INK, 3.0, true)
	var rim := GOLD if ports >= 4 else _trim
	for k in PORTHOLES.size():
		var hole: Vector2 = PORTHOLES[k]
		if ports == 0:
			ci.draw_polyline(PackedVector2Array([hole + Vector2(-8, -12), hole + Vector2(0, -2), hole + Vector2(-6, 6), hole + Vector2(4, 14)]), Color(1, 1, 1, 0.8), 2.0, true)
			if k == 2:
				# Boarded up.
				ci.draw_rect(Rect2(hole + Vector2(-PORTHOLE_R - 4, -5), Vector2(PORTHOLE_R * 2 + 8, 10)), WOOD)
				ci.draw_rect(Rect2(hole + Vector2(-PORTHOLE_R - 4, -5), Vector2(PORTHOLE_R * 2 + 8, 10)), INK, false, 2.5)
		if ports >= 3:
			# Little pink curtains, tied back.
			for side in [-1.0, 1.0]:
				_blob(ci, [hole + Vector2(side * PORTHOLE_R * 0.95, -PORTHOLE_R * 0.7), hole + Vector2(side * 4.0, -PORTHOLE_R * 0.8), hole + Vector2(side * PORTHOLE_R * 0.7, PORTHOLE_R * 0.5)], Color(1.0, 0.62, 0.74), false)
		ci.draw_arc(hole, PORTHOLE_R, 0.0, TAU, 28, rim, 7.0, true)
		ci.draw_arc(hole, PORTHOLE_R + 4.0, 0.0, TAU, 28, INK, 3.0, true)
		ci.draw_arc(hole, PORTHOLE_R - 6.0, PI * 1.15, PI * 1.45, 6, Color(1, 1, 1, 0.7), 3.0, true)
	ci.draw_set_transform_matrix(Transform2D())


# -- the camp (TSProfile.PARTS' camp spots) and the ground-side ship parts ----------
# Each spot is drawn at its level: 0 is a wreck or a heap of makings, 1 built,
# and each upgrade adds something. `ci` is the spot's own layer, sorted into
# the scene by how far back it stands.

func _draw_campfire(ci: Control) -> void:
	var lv := _lv(TSProfile.CAMP_FIRE)
	var k := _depth_scale(FIRE.y)
	_ellipse(ci, FIRE + Vector2(0, 8) * k, 50.0 * k, 12.0 * k, SHADOW, false)
	if lv >= 2:
		for n in 8:
			var a := TAU * float(n) / 8.0
			_ellipse(ci, FIRE + Vector2(cos(a) * 44.0, sin(a) * 12.0 + 6.0) * k, 11.0 * k, 7.0 * k, Color(0.74, 0.72, 0.78))
	for turn in [0.4, -0.4]:
		ci.draw_line(FIRE + Vector2(-26, 6).rotated(turn) * k, FIRE + Vector2(26, 6).rotated(turn) * k, WOOD.darkened(0.45) if lv == 0 else WOOD, 10.0 * k, true)
	if lv == 0:
		_ellipse(ci, FIRE + Vector2(0, 4) * k, 24.0 * k, 7.0 * k, Color(0.7, 0.68, 0.72), false)
		var age := fposmod(_t * 0.25, 1.0)
		ci.draw_circle(FIRE + Vector2(sin(age * 6.0) * 8.0, -20.0 - age * 70.0) * k, (6.0 + age * 12.0) * k, Color(0.66, 0.64, 0.7, (1.0 - age) * 0.5), true, -1.0, true)
		return
	var big := 1.6 if lv >= 4 else 1.0
	var flick := (1.0 + 0.15 * sin(_t * 17.0)) * big
	_blob(ci, [FIRE + Vector2(-20 * big, 0) * k, FIRE + Vector2(0, -50.0 * flick) * k, FIRE + Vector2(20 * big, 0) * k], Color(1.0, 0.55, 0.3))
	_blob(ci, [FIRE + Vector2(-10 * big, 0) * k, FIRE + Vector2(0, -26.0 * flick) * k, FIRE + Vector2(10 * big, 0) * k], BUTTER, false)
	if lv >= 3:
		# A pot on a tripod, bubbling.
		for leg in [-1.0, 1.0]:
			ci.draw_line(FIRE + Vector2(leg * 40.0, 8.0) * k, FIRE + Vector2(0, -70.0) * k, INK, 4.0 * k, true)
		var pot := FIRE + Vector2(0, -44.0) * k
		ci.draw_line(FIRE + Vector2(0, -70.0) * k, pot + Vector2(0, -12.0) * k, INK, 2.0 * k, true)
		_blob(ci, [pot + Vector2(-18, -10) * k, pot + Vector2(18, -10) * k, pot + Vector2(14, 12) * k, pot + Vector2(-14, 12) * k], Color(0.42, 0.4, 0.5))
		for n in 3:
			var age := fposmod(_t * 0.6 + float(n) / 3.0, 1.0)
			ci.draw_arc(pot + Vector2(-8.0 + n * 8.0, -16.0 - age * 30.0) * k, (3.0 + age * 4.0) * k, 0.0, TAU, 10, Color(1, 1, 1, 1.0 - age), 2.0, true)
	if lv >= 4:
		for n in 4:
			var age := fposmod(_t * 0.7 + float(n) / 4.0, 1.0)
			_sparkle(ci, FIRE + Vector2(sin(age * 9.0 + n) * 20.0, -60.0 - age * 90.0) * k, 5.0 * k * (1.0 - age), Color(1.0, 0.7, 0.3))


func _draw_tent(ci: Control) -> void:
	var lv := _lv(TSProfile.CAMP_TENT)
	var k := _depth_scale(TENT.y)
	var w := (100.0 if lv >= 4 else 80.0) * k
	var h := (130.0 if lv >= 4 else 110.0) * k
	_ellipse(ci, TENT + Vector2(0, 6) * k, w * 1.15, 16.0 * k, SHADOW, false)
	if lv == 0:
		ci.draw_line(TENT + Vector2(-50, 0) * k, TENT + Vector2(-40, -44) * k, WOOD, 5.0 * k, true)
		_blob(ci, [TENT + Vector2(-90, 4) * k, TENT + Vector2(-40, -40) * k, TENT + Vector2(30, -14) * k, TENT + Vector2(90, 6) * k], Color(0.84, 0.72, 0.76))
		ci.draw_line(TENT + Vector2(-20, -20) * k, TENT + Vector2(10, -4) * k, INK, 2.0, true)
		return
	var canvas := Color(1.0, 0.62, 0.74)
	_blob(ci, [TENT + Vector2(-w, 0), TENT + Vector2(0, -h), TENT + Vector2(w, 0)], canvas)
	_blob(ci, [TENT + Vector2(-22, 0) * k, TENT + Vector2(0, -h * 0.55), TENT + Vector2(22, 0) * k], Color(0.5, 0.3, 0.34) if lv < 4 else Color(1.0, 0.86, 0.5))
	if lv >= 2:
		var top := TENT + Vector2(0, -h)
		ci.draw_line(top, top + Vector2(0, -44) * k, INK, 4.0 * k, true)
		var cloth := PackedVector2Array()
		for n in 5:
			var u := float(n) / 4.0
			cloth.append(top + Vector2(u * 34.0, -44.0 + sin(u * 5.0 - _t * 6.0) * 3.0 * u) * k)
		for n in range(4, -1, -1):
			var u := float(n) / 4.0
			cloth.append(top + Vector2(u * 34.0, -26.0 + sin(u * 5.0 - _t * 6.0) * 3.0 * u) * k)
		ci.draw_colored_polygon(cloth, ACCENT)
		ci.draw_polyline(cloth, INK, 2.5, true)
	if lv >= 3:
		var bulbs := [Color(1.0, 0.86, 0.4), Color(0.62, 0.8, 1.0), Color(1.0, 0.62, 0.74), Color(0.62, 0.9, 0.66)]
		for side in [-1.0, 1.0]:
			for n in 5:
				var u := (float(n) + 0.5) / 5.0
				var p := TENT + Vector2(side * w * (1.0 - u), -h * u)
				var on := fposmod(_t * 2.0 + n + side, 2.0) < 1.4
				ci.draw_circle(p, 5.0 * k, bulbs[n % 4] if on else bulbs[n % 4].darkened(0.4), true, -1.0, true)
	if lv >= 4:
		# A lantern by the door, glowing.
		var lamp := TENT + Vector2(-w - 16.0 * k, -40.0 * k)
		ci.draw_line(lamp + Vector2(0, 40) * k, lamp, WOOD, 4.0 * k, true)
		ci.draw_circle(lamp, 16.0 * k, Color(1.0, 0.9, 0.5, 0.3 + 0.1 * sin(_t * 3.0)), true, -1.0, true)
		ci.draw_circle(lamp, 7.0 * k, BUTTER, true, -1.0, true)


func _draw_bench(ci: Control) -> void:
	var lv := _lv(TSProfile.CAMP_BENCH)
	var k := _depth_scale(BENCH.y)
	var plank := Color(0.78, 0.56, 0.38)
	_ellipse(ci, BENCH + Vector2(0, 6) * k, 90.0 * k, 14.0 * k, SHADOW, false)
	if lv == 0:
		for n in 3:
			var at := BENCH + Vector2(-60.0 + n * 30.0, -4.0 - n * 6.0) * k
			var pts: Array = []
			for c in [Vector2(-40, -6), Vector2(40, -6), Vector2(40, 6), Vector2(-40, 6)]:
				pts.append(at + (c as Vector2).rotated(-0.3 + n * 0.3) * k)
			_blob(ci, pts, plank.darkened(0.15))
		return
	if lv >= 4:
		# A striped awning over it all.
		for x in [-80.0, 80.0]:
			ci.draw_line(BENCH + Vector2(x, 0) * k, BENCH + Vector2(x, -130) * k, WOOD, 5.0 * k, true)
		for n in 6:
			var x0 := -90.0 + n * 30.0
			_blob(ci, [BENCH + Vector2(x0, -140) * k, BENCH + Vector2(x0 + 30, -140) * k, BENCH + Vector2(x0 + 30, -118) * k, BENCH + Vector2(x0 + 15, -110) * k, BENCH + Vector2(x0, -118) * k], Color(1.0, 0.62, 0.74) if n % 2 == 0 else Color.WHITE)
	if lv >= 2:
		# A tool rack behind: a wrench and a hammer.
		_blob(ci, [BENCH + Vector2(-60, -110) * k, BENCH + Vector2(60, -110) * k, BENCH + Vector2(60, -62) * k, BENCH + Vector2(-60, -62) * k], plank.darkened(0.2))
		ci.draw_line(BENCH + Vector2(-30, -100) * k, BENCH + Vector2(-30, -70) * k, CHROME, 6.0 * k, true)
		ci.draw_line(BENCH + Vector2(20, -100) * k, BENCH + Vector2(20, -72) * k, WOOD, 5.0 * k, true)
		ci.draw_line(BENCH + Vector2(8, -100) * k, BENCH + Vector2(32, -100) * k, Color(0.5, 0.5, 0.56), 8.0 * k, true)
	for x in [-56.0, 56.0]:
		ci.draw_line(BENCH + Vector2(x, 0) * k, BENCH + Vector2(x, -48) * k, INK, 9.0 * k, true)
		ci.draw_line(BENCH + Vector2(x, 0) * k, BENCH + Vector2(x, -48) * k, plank, 5.0 * k, true)
	_blob(ci, [BENCH + Vector2(-72, -60) * k, BENCH + Vector2(72, -60) * k, BENCH + Vector2(72, -46) * k, BENCH + Vector2(-72, -46) * k], plank)
	if lv >= 3:
		var lamp := BENCH + Vector2(46, -76) * k
		ci.draw_circle(lamp, 22.0 * k, Color(1.0, 0.9, 0.5, 0.25 + 0.1 * sin(_t * 2.5)), true, -1.0, true)
		ci.draw_line(BENCH + Vector2(46, -60) * k, lamp, INK, 3.0 * k, true)
		ci.draw_circle(lamp, 8.0 * k, BUTTER, true, -1.0, true)


func _draw_garden(ci: Control) -> void:
	var lv := _lv(TSProfile.CAMP_GARDEN)
	var k := _depth_scale(GARDEN.y)
	_ellipse(ci, GARDEN, 110.0 * k, 36.0 * k, Color(0.66, 0.5, 0.38))
	if lv == 0:
		return
	for row in 3:
		for n in 5:
			var p := GARDEN + Vector2(-72.0 + n * 36.0 + row * 6.0, -18.0 + row * 16.0) * k
			var sway := sin(_t * 1.5 + n + row) * 2.0
			ci.draw_line(p, p + Vector2(sway, -16) * k, Color(0.36, 0.62, 0.44), 3.0 * k, true)
			_ellipse(ci, p + Vector2(sway - 5, -16) * k, 6.0 * k, 3.0 * k, Color(0.56, 0.86, 0.5), false)
			_ellipse(ci, p + Vector2(sway + 5, -16) * k, 6.0 * k, 3.0 * k, Color(0.56, 0.86, 0.5), false)
			var kind := (n + row) % 3
			if lv >= 2 and kind == 0:
				ci.draw_circle(p + Vector2(sway, -22) * k, 6.0 * k, [Color(1.0, 0.62, 0.74), BUTTER][n % 2], true, -1.0, true)
			if lv >= 3 and kind == 1:
				_blob(ci, [p + Vector2(-5, -2) * k, p + Vector2(5, -2) * k, p + Vector2(0, 10) * k], Color(1.0, 0.6, 0.3), false)
	if lv >= 4:
		for p in [GARDEN + Vector2(-100, 20) * k, GARDEN + Vector2(96, 16) * k]:
			_ellipse(ci, p, 22.0 * k, 16.0 * k, Color(1.0, 0.6, 0.3))
			ci.draw_line(p + Vector2(0, -16) * k, p + Vector2(4, -24) * k, Color(0.36, 0.62, 0.44), 4.0 * k, true)
		var stem := GARDEN + Vector2(0, -20) * k
		ci.draw_line(stem, stem + Vector2(0, -90) * k, Color(0.36, 0.62, 0.44), 5.0 * k, true)
		for n in 10:
			var a := TAU * float(n) / 10.0 + _t * 0.2
			ci.draw_circle(stem + Vector2(0, -90) * k + Vector2(cos(a), sin(a)) * 16.0 * k, 8.0 * k, BUTTER, true, -1.0, true)
		ci.draw_circle(stem + Vector2(0, -90) * k, 10.0 * k, Color(0.5, 0.34, 0.24), true, -1.0, true)


func _draw_well(ci: Control) -> void:
	var lv := _lv(TSProfile.CAMP_WELL)
	var k := _depth_scale(WELL.y)
	var stone := Color(0.74, 0.72, 0.78)
	_ellipse(ci, WELL + Vector2(0, 6) * k, 70.0 * k, 14.0 * k, SHADOW, false)
	if lv == 0:
		for p in [Vector2(-30, -4), Vector2(0, 0), Vector2(30, -6), Vector2(-14, -24), Vector2(16, -26), Vector2(0, -46)]:
			_ellipse(ci, WELL + p * k, 18.0 * k, 12.0 * k, stone)
		return
	# The stone ring: its back rim, the water, then the front wall.
	_ellipse(ci, WELL + Vector2(0, -60) * k, 52.0 * k, 16.0 * k, stone)
	_ellipse(ci, WELL + Vector2(0, -60) * k, 40.0 * k, 10.0 * k, Color(0.36, 0.5, 0.8), false)
	_blob(ci, [WELL + Vector2(-52, -60) * k, WELL + Vector2(52, -60) * k, WELL + Vector2(52, 0) * k, WELL + Vector2(-52, 0) * k], stone)
	for row in 2:
		for n in 3:
			ci.draw_line(WELL + Vector2(-52 + n * 35 + row * 16, -40 + row * 20) * k, WELL + Vector2(-52 + n * 35 + row * 16, -20 + row * 20) * k, Color(INK, 0.35), 2.0, true)
	if lv >= 2:
		for x in [-44.0, 44.0]:
			ci.draw_line(WELL + Vector2(x, -60) * k, WELL + Vector2(x, -150) * k, WOOD, 6.0 * k, true)
		_blob(ci, [WELL + Vector2(-66, -140) * k, WELL + Vector2(0, -180) * k, WELL + Vector2(66, -140) * k], Color(1.0, 0.62, 0.58))
		var crank := _t * 1.5 if lv >= 3 else 0.0
		var drop := 30.0 + (sin(crank) * 18.0 if lv >= 3 else 0.0)
		ci.draw_line(WELL + Vector2(-44, -120) * k, WELL + Vector2(44, -120) * k, WOOD, 5.0 * k, true)
		ci.draw_line(WELL + Vector2(0, -120) * k, WELL + Vector2(0, -120 + drop) * k, INK, 2.0, true)
		var bucket := WELL + Vector2(0, -120 + drop) * k
		_blob(ci, [bucket + Vector2(-10, 0) * k, bucket + Vector2(10, 0) * k, bucket + Vector2(8, 16) * k, bucket + Vector2(-8, 16) * k], GOLD if lv >= 4 else CHROME)
		if lv >= 3:
			var handle := WELL + Vector2(52, -120) * k
			ci.draw_line(handle, handle + Vector2(cos(crank), sin(crank)) * 16.0 * k, INK, 4.0 * k, true)
	if lv >= 4:
		for side in [-1.0, 1.0]:
			var box := WELL + Vector2(side * 70.0, -8.0) * k
			_blob(ci, [box + Vector2(-16, -6) * k, box + Vector2(16, -6) * k, box + Vector2(16, 8) * k, box + Vector2(-16, 8) * k], WOOD)
			for n in 3:
				ci.draw_circle(box + Vector2(-10 + n * 10, -12) * k, 5.0 * k, [Color(1.0, 0.62, 0.74), BUTTER, Color(0.8, 0.7, 0.98)][n], true, -1.0, true)


## A camp spot shows once its wave is open (TSProfile.CAMP_WAVES): until then
## the ground there is bare.
func _spot_open(i: int) -> bool:
	return _lv(i) > 0 or TSProfile.is_part_available(i)


func _draw_lookout(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_LOOKOUT):
		return
	var lv := _lv(TSProfile.CAMP_LOOKOUT)
	var k := _depth_scale(LOOKOUT.y)
	_ellipse(ci, LOOKOUT + Vector2(0, 6) * k, 70.0 * k, 14.0 * k, SHADOW, false)
	if lv == 0:
		for n in 3:
			var y := -8.0 - n * 16.0
			_blob(ci, [LOOKOUT + Vector2(-60 + n * 8, y - 8) * k, LOOKOUT + Vector2(60 - n * 8, y - 8) * k, LOOKOUT + Vector2(60 - n * 8, y + 8) * k, LOOKOUT + Vector2(-60 + n * 8, y + 8) * k], WOOD)
		return
	var deck := -150.0
	for x in [-44.0, 44.0]:
		ci.draw_line(LOOKOUT + Vector2(x, 0) * k, LOOKOUT + Vector2(x * 0.8, deck) * k, INK, 10.0 * k, true)
		ci.draw_line(LOOKOUT + Vector2(x, 0) * k, LOOKOUT + Vector2(x * 0.8, deck) * k, WOOD, 6.0 * k, true)
	ci.draw_line(LOOKOUT + Vector2(-40, -50) * k, LOOKOUT + Vector2(38, -100) * k, WOOD, 4.0 * k, true)
	if lv >= 2:
		# A ladder up the front, and a rail round the deck.
		for x in [-12.0, 12.0]:
			ci.draw_line(LOOKOUT + Vector2(x - 20, 4) * k, LOOKOUT + Vector2(x, deck) * k, WOOD.lightened(0.15), 4.0 * k, true)
		for n in 6:
			var u := (float(n) + 0.5) / 6.0
			var p := (LOOKOUT + Vector2(-20, 4) * k).lerp(LOOKOUT + Vector2(0, deck) * k, u)
			ci.draw_line(p + Vector2(-12, 0) * k, p + Vector2(12, 0) * k, WOOD.lightened(0.15), 3.0 * k, true)
		for x in [-40.0, 0.0, 40.0]:
			ci.draw_line(LOOKOUT + Vector2(x, deck) * k, LOOKOUT + Vector2(x, deck - 30) * k, WOOD, 4.0 * k, true)
		ci.draw_line(LOOKOUT + Vector2(-44, deck - 30) * k, LOOKOUT + Vector2(44, deck - 30) * k, WOOD, 4.0 * k, true)
	_blob(ci, [LOOKOUT + Vector2(-50, deck - 8) * k, LOOKOUT + Vector2(50, deck - 8) * k, LOOKOUT + Vector2(50, deck + 8) * k, LOOKOUT + Vector2(-50, deck + 8) * k], WOOD)
	if lv >= 3:
		for x in [-40.0, 40.0]:
			ci.draw_line(LOOKOUT + Vector2(x, deck) * k, LOOKOUT + Vector2(x, deck - 70) * k, WOOD, 4.0 * k, true)
		_blob(ci, [LOOKOUT + Vector2(-62, deck - 66) * k, LOOKOUT + Vector2(0, deck - 110) * k, LOOKOUT + Vector2(62, deck - 66) * k], ACCENT)
	if lv >= 4:
		var top := LOOKOUT + Vector2(0, deck - 110) * k
		ci.draw_line(top, top + Vector2(0, -40) * k, INK, 3.0 * k, true)
		_blob(ci, [top + Vector2(0, -40) * k, top + Vector2(30, -32 + sin(_t * 5.0) * 3.0) * k, top + Vector2(0, -24) * k], Color(1.0, 0.62, 0.74))
		for n in 7:
			var u := float(n) / 6.0
			var p := (LOOKOUT + Vector2(-62, deck - 66) * k).lerp(LOOKOUT + Vector2(62, deck - 66) * k, u) + Vector2(0, sin(u * PI) * 10.0 * k)
			ci.draw_circle(p, 5.0 * k, [Color(1.0, 0.62, 0.74), BUTTER, ACCENT][n % 3], true, -1.0, true)


## The solar panels stand on the ground by the tail, wired to the ship --
## shards until fixed, then one panel, two, tracking the sun, gold frames.
func _draw_solar(ci: Control) -> void:
	var lv := _lv(TSProfile.PART_SOLAR)
	var k := _depth_scale(SOLAR.y)
	var panel := Color(0.36, 0.5, 0.9)
	_ellipse(ci, SOLAR + Vector2(20, 6) * k, 110.0 * k, 14.0 * k, SHADOW, false)
	if lv == 0:
		for n in 4:
			var at := SOLAR + Vector2(-60.0 + n * 40.0, -4.0 + (n % 2) * 8.0) * k
			var pts: Array = []
			for c in [Vector2(-18, -8), Vector2(14, -10), Vector2(18, 6), Vector2(-14, 10)]:
				pts.append(at + (c as Vector2).rotated(n * 0.9) * k)
			_blob(ci, pts, panel.darkened(0.3))
		return
	# A cable from the panels to the tail -- unplugged once the ship lifts off.
	var tail := _pose * Vector2(100.0, 250.0)
	var cable := PackedVector2Array()
	for n in 9:
		var u := float(n) / 8.0
		cable.append(SOLAR.lerp(tail, u) + Vector2(0, sin(u * PI) * 30.0))
	if _launch_start == -1.0:
		ci.draw_polyline(cable, INK, 3.0, true)
	for n in (2 if lv >= 2 else 1):
		var base := SOLAR + Vector2(-50.0 + n * 100.0, 0.0) * k
		var tilt := sin(_t * 0.4 + n) * 0.25 if lv >= 3 else 0.0
		ci.draw_line(base, base + Vector2(0, -60) * k, INK, 5.0 * k, true)
		var c := base + Vector2(0, -74) * k
		var pts: Array = []
		for p in [Vector2(-46, -18), Vector2(46, -18), Vector2(40, 18), Vector2(-40, 18)]:
			pts.append(c + (p as Vector2).rotated(tilt) * k)
		_blob(ci, pts, panel)
		if lv >= 4:
			var ring := PackedVector2Array(pts)
			ring.append(pts[0])
			ci.draw_polyline(ring, GOLD, 5.0, true)
		for x in [-15.0, 15.0]:
			ci.draw_line(c + Vector2(x, -18).rotated(tilt) * k, c + Vector2(x * 0.9, 18).rotated(tilt) * k, Color(0.7, 0.8, 1.0), 1.5, true)
		ci.draw_line(c + Vector2(-44, 0).rotated(tilt) * k, c + Vector2(44, 0).rotated(tilt) * k, Color(0.7, 0.8, 1.0), 1.5, true)
		if lv >= 3:
			var glint := fposmod(_t * 0.5 + n * 0.5, 1.0)
			_sparkle(ci, c + Vector2(lerpf(-40.0, 40.0, glint), -8).rotated(tilt) * k, 7.0 * k, Color(1, 1, 1, 0.9))


# -- the camp's later waves ---------------------------------------------------------
# Each starts as its makings (level 0) and gains a piece at every level, like
# the first camp spots; each shows only once its wave is open (_spot_open).

## A wooden post or plank, outlined.
func _post(ci: CanvasItem, a: Vector2, b: Vector2, width: float, col := WOOD) -> void:
	ci.draw_line(a, b, INK, width + 5.0, true)
	ci.draw_line(a, b, col, width, true)


## An outlined box.
func _box(ci: CanvasItem, r: Rect2, fill: Color) -> void:
	_blob(ci, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], fill)


## Little lights along a line, twinkling in turn.
func _fairy_lights(ci: CanvasItem, a: Vector2, b: Vector2, sag: float, n: int, k: float) -> void:
	var cols := [Color(1.0, 0.62, 0.74), BUTTER, ACCENT, Color(0.62, 0.9, 0.66)]
	var line := PackedVector2Array()
	for j in n + 1:
		var u := float(j) / float(n)
		line.append(a.lerp(b, u) + Vector2(0.0, sin(u * PI) * sag))
	ci.draw_polyline(line, INK, 2.0, true)
	for j in range(1, n):
		var on := fposmod(_t * 1.5 + float(j) * 0.37, 1.0) < 0.7
		ci.draw_circle(line[j] + Vector2(0, 4) * k, 5.0 * k, (cols[j % 4] as Color) if on else Color(0.5, 0.5, 0.55), true, -1.0, true)


func _draw_hammock(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_HAMMOCK):
		return
	var lv := _lv(TSProfile.CAMP_HAMMOCK)
	var p := HAMMOCK
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 6) * k, 130.0 * k, 16.0 * k, SHADOW, false)
	if lv == 0:
		_post(ci, p + Vector2(-110, 0) * k, p + Vector2(-110, -100) * k, 10.0 * k)
		_post(ci, p + Vector2(20, 4) * k, p + Vector2(120, -6) * k, 10.0 * k)   # the other post, fallen
		var knot := PackedVector2Array()
		for j in 14:
			knot.append(p + Vector2(-60 + j * 6, -4 + sin(j * 2.1) * 8) * k)
		ci.draw_polyline(knot, Color(0.9, 0.84, 0.7), 4.0 * k, true)
		return
	var a := p + Vector2(-110, -100) * k
	var b := p + Vector2(110, -100) * k
	if lv >= 3:
		_blob(ci, [a + Vector2(-20, -30) * k, b + Vector2(20, -30) * k, p + Vector2(0, -170) * k], ACCENT)
	for post in [a, b]:
		_post(ci, Vector2(post.x, p.y), post, 10.0 * k)
	var sway := sin(_t * 1.2) * 4.0 * k
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for j in 9:
		var u := float(j) / 8.0
		top.append(a.lerp(b, u) + Vector2(sway, 20.0 * k + sin(u * PI) * 40.0 * k))
		low.append(a.lerp(b, 1.0 - u) + Vector2(sway, 20.0 * k + sin((1.0 - u) * PI) * 64.0 * k))
	var cloth := Array(top) + Array(low)
	_blob(ci, cloth, Color(1.0, 0.8, 0.86))
	ci.draw_line(a, top[0], INK, 3.0, true)
	ci.draw_line(b, top[8], INK, 3.0, true)
	if lv >= 2:
		_ellipse(ci, top[1] + Vector2(10, 14) * k, 22.0 * k, 12.0 * k, Color(1.0, 0.98, 0.9))
	if lv >= 4:
		_fairy_lights(ci, a + Vector2(0, -4) * k, b + Vector2(0, -4) * k, 26.0 * k, 9, k)


func _draw_picnic(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_PICNIC):
		return
	var lv := _lv(TSProfile.CAMP_PICNIC)
	var p := PICNIC
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 110.0 * k, 16.0 * k, SHADOW, false)
	if lv <= 1:
		if lv == 1:
			for x in [-60.0, 60.0]:
				_box(ci, Rect2(p + Vector2(x - 14, -26) * k, Vector2(28, 26) * k), WOOD.darkened(0.15))
		var y := -40.0 if lv == 1 else -14.0
		_blob(ci, [p + Vector2(-90, y - 16) * k, p + Vector2(90, y - 16) * k, p + Vector2(90, y + 14) * k, p + Vector2(-90, y + 14) * k], WOOD)
		_ellipse(ci, p + Vector2(90, y - 1) * k, 9.0 * k, 15.0 * k, Color(0.9, 0.76, 0.56))
		return
	for x in [-80.0, 80.0]:
		_post(ci, p + Vector2(x * 0.8, 0) * k, p + Vector2(x * 0.7, -50) * k, 8.0 * k)
	for y in [-22.0, 10.0]:
		_box(ci, Rect2(p + Vector2(-100, y - 2) * k, Vector2(200, 10) * k), WOOD.darkened(0.1))   # the benches
	var top := Rect2(p + Vector2(-90, -62) * k, Vector2(180, 18) * k)
	_box(ci, top, WOOD)
	if lv >= 3:
		_box(ci, Rect2(top.position + Vector2(-6, -4) * k, top.size + Vector2(12, 8) * k), Color.WHITE)
		for j in 6:
			ci.draw_rect(Rect2(top.position + Vector2(-6 + j * 32, -4) * k, Vector2(16, 26) * k), Color(1.0, 0.55, 0.6, 0.8))
	if lv >= 4:
		_ellipse(ci, p + Vector2(-40, -72) * k, 26.0 * k, 9.0 * k, Color(0.96, 0.78, 0.45))
		for j in 3:
			ci.draw_circle(p + Vector2(20 + j * 16, -72) * k, 8.0 * k, Color(1.0, 0.42, 0.42), true, -1.0, true)
		_box(ci, Rect2(p + Vector2(62, -98) * k, Vector2(20, 30) * k), Color(0.7, 0.86, 1.0))


func _draw_clothesline(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_CLOTHESLINE):
		return
	var lv := _lv(TSProfile.CAMP_CLOTHESLINE)
	var p := CLOTHESLINE
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 6) * k, 120.0 * k, 12.0 * k, SHADOW, false)
	var a := p + Vector2(-100, -130) * k
	var b := p + Vector2(100, -130) * k
	if lv == 0:
		_post(ci, Vector2(a.x, p.y), a, 8.0 * k)
		_post(ci, p + Vector2(40, 2) * k, p + Vector2(130, -30) * k, 8.0 * k)   # leaning over
		var loose := PackedVector2Array([a, p + Vector2(-40, -10) * k, p + Vector2(20, 0) * k, p + Vector2(70, -14) * k])
		ci.draw_polyline(loose, Color(0.95, 0.95, 0.95), 3.0, true)
		return
	for post in [a, b]:
		_post(ci, Vector2(post.x, p.y), post, 8.0 * k)
		_post(ci, post + Vector2(-16, 0) * k, post + Vector2(16, 0) * k, 6.0 * k)
	var wind := sin(_t * 1.6) * 6.0 * k
	var line := PackedVector2Array()
	for j in 9:
		var u := float(j) / 8.0
		line.append(a.lerp(b, u) + Vector2(0, sin(u * PI) * 20.0 * k))
	ci.draw_polyline(line, INK, 3.0, true)
	if lv >= 2:
		for j in [2, 3]:
			var at: Vector2 = line[j]
			_blob(ci, [at + Vector2(-6, 0) * k, at + Vector2(6, 0) * k, at + Vector2(6 + wind * 0.3, 26) * k, at + Vector2(18 + wind * 0.3, 32) * k, at + Vector2(16 + wind * 0.3, 40) * k, at + Vector2(-6 + wind * 0.3, 34) * k], Color(1.0, 0.62, 0.74) if j == 2 else ACCENT)
	if lv >= 3:
		var s0: Vector2 = line[5]
		var s1: Vector2 = line[7]
		_blob(ci, [s0, s1, s1 + Vector2(wind, 70) * k, s0 + Vector2(wind * 1.4, 64) * k], Color(1.0, 0.98, 0.92))
	if lv >= 4:
		for j in 8:
			var u := (float(j) + 0.5) / 8.0
			var at := a.lerp(b, u) + Vector2(0, -24.0 * k + sin(u * PI) * 10.0 * k)
			_blob(ci, [at + Vector2(-9, 0) * k, at + Vector2(9, 0) * k, at + Vector2(0, 16) * k], [Color(1.0, 0.62, 0.74), BUTTER, ACCENT, Color(0.62, 0.9, 0.66)][j % 4], false)


func _draw_mailbox(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_MAILBOX):
		return
	var lv := _lv(TSProfile.CAMP_MAILBOX)
	var p := MAILBOX
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 4) * k, 36.0 * k, 9.0 * k, SHADOW, false)
	if lv == 0:
		_blob(ci, [p + Vector2(-26, -2) * k, p + Vector2(18, -10) * k, p + Vector2(24, 6) * k, p + Vector2(-20, 10) * k], Color(0.66, 0.66, 0.72))
		return
	_post(ci, p, p + Vector2(0, -70) * k, 8.0 * k)
	var body := Color(1.0, 0.6, 0.7) if lv >= 2 else Color(0.74, 0.74, 0.8)
	_blob(ci, [p + Vector2(-30, -70) * k, p + Vector2(30, -70) * k, p + Vector2(30, -100) * k, p + Vector2(20, -112) * k, p + Vector2(-20, -112) * k, p + Vector2(-30, -100) * k], body)
	ci.draw_circle(p + Vector2(-30, -88) * k, 4.0 * k, INK, true, -1.0, true)
	if lv >= 3:
		var wave := sin(_t * 3.0) * 0.1
		_post(ci, p + Vector2(30, -78) * k, p + Vector2(30, -128) * k, 3.0 * k, CHROME)
		_blob(ci, [p + Vector2(30, -128) * k, p + Vector2(54, -122 + wave * 40) * k, p + Vector2(30, -112) * k], Color(1.0, 0.36, 0.42))
	if lv >= 4:
		_box(ci, Rect2(p + Vector2(18, -26) * k, Vector2(34, 26) * k), Color(0.86, 0.68, 0.48))
		_box(ci, Rect2(p + Vector2(24, -46) * k, Vector2(22, 20) * k), Color(0.96, 0.86, 0.6))
		ci.draw_line(p + Vector2(35, -46) * k, p + Vector2(35, -26) * k, Color(1.0, 0.45, 0.5), 3.0, true)


func _draw_windmill(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_WINDMILL):
		return
	var lv := _lv(TSProfile.CAMP_WINDMILL)
	var p := WINDMILL
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 70.0 * k, 14.0 * k, SHADOW, false)
	var h := 90.0 if lv == 0 else 210.0
	_blob(ci, [p + Vector2(-46, 0) * k, p + Vector2(46, 0) * k, p + Vector2(26, -h) * k, p + Vector2(-26, -h) * k], Color(1.0, 0.95, 0.86))
	if lv == 0:
		for j in 2:
			_post(ci, p + Vector2(40 + j * 30, 4 + j * 6) * k, p + Vector2(120 + j * 20, -20 + j * 20) * k, 8.0 * k, Color(0.84, 0.8, 0.78))
		return
	_blob(ci, [p + Vector2(-34, -h) * k, p + Vector2(34, -h) * k, p + Vector2(0, -h - 40) * k], Color(1.0, 0.6, 0.68))
	if lv >= 3:
		_blob(ci, [p + Vector2(-14, 0) * k, p + Vector2(14, 0) * k, p + Vector2(14, -36) * k, p + Vector2(0, -46) * k, p + Vector2(-14, -36) * k], WOOD)
		ci.draw_circle(p + Vector2(0, -120) * k, 11.0 * k, INK, true, -1.0, true)
		ci.draw_circle(p + Vector2(0, -120) * k, 8.0 * k, Color(1.0, 0.86, 0.5), true, -1.0, true)
	if lv >= 4:
		for j in 7:
			ci.draw_circle(p + Vector2(-48 + j * 16, -2) * k, 7.0 * k, [Color(1.0, 0.62, 0.74), BUTTER, ACCENT][j % 3], true, -1.0, true)
	var hub := p + Vector2(0, -h + 10) * k
	var spin := _t * (1.8 if lv >= 2 else 1.0)
	for j in 4:
		var d := Vector2.from_angle(spin + j * PI * 0.5)
		var across := Vector2(-d.y, d.x) * 14.0 * k
		var fill := (Color(1.0, 0.7, 0.78) if j % 2 == 0 else Color.WHITE) if lv >= 2 else Color(0.86, 0.8, 0.72)
		_blob(ci, [hub + d * 18.0 * k, hub + d * 100.0 * k, hub + d * 100.0 * k + across, hub + d * 18.0 * k + across], fill)
	ci.draw_circle(hub, 9.0 * k, INK, true, -1.0, true)


func _draw_dock(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_DOCK):
		return
	var lv := _lv(TSProfile.CAMP_DOCK)
	var p := DOCK
	var k := _depth_scale(p.y)
	if lv == 0:
		for j in 3:
			var at := p + Vector2(-50 + j * 44, -6 + (j % 2) * 10) * k
			_post(ci, at, at + Vector2(34, -6 + j * 4) * k, 7.0 * k, Color(0.8, 0.7, 0.6))
		return
	if lv >= 2:
		var bob := sin(_t * 1.4) * 3.0
		var boat := Vector2(380.0, 1000.0 + bob)
		_blob(ci, [boat + Vector2(-50, -8), boat + Vector2(50, -8), boat + Vector2(36, 12), boat + Vector2(-36, 12)], Color(1.0, 0.7, 0.55))
		_post(ci, boat + Vector2(-10, -10), boat + Vector2(40, -30), 4.0, WOOD)
	for x in [-26.0, 26.0]:
		_post(ci, p + Vector2(x, 10) * k, p + Vector2(x, -66) * k, 7.0 * k, WOOD.darkened(0.2))
	for j in 6:
		var y := -10.0 - j * 11.0
		_box(ci, Rect2(p + Vector2(-34, y) * k, Vector2(68, 9) * k), WOOD)
	if lv >= 3:
		_post(ci, p + Vector2(30, -70) * k, p + Vector2(30, -140) * k, 5.0 * k, INK)
		ci.draw_circle(p + Vector2(30, -146) * k, 10.0 * k, INK, true, -1.0, true)
		ci.draw_circle(p + Vector2(30, -146) * k, 7.0 * k, BUTTER, true, -1.0, true)
	if lv >= 4:
		var ring := Vector2(640.0, 1012.0 + sin(_t * 2.0) * 3.0)
		ci.draw_arc(ring, 16.0, 0.0, TAU, 20, INK, 14.0, true)
		ci.draw_arc(ring, 16.0, 0.0, TAU, 20, BUTTER, 9.0, true)
		ci.draw_circle(ring + Vector2(0, -20), 9.0, BUTTER, true, -1.0, true)
		ci.draw_circle(ring + Vector2(7, -20), 4.0, Color(1.0, 0.6, 0.3), true, -1.0, true)


func _draw_playground(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_PLAYGROUND):
		return
	var lv := _lv(TSProfile.CAMP_PLAYGROUND)
	var p := PLAYGROUND
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 140.0 * k, 18.0 * k, SHADOW, false)
	if lv == 0:
		_box(ci, Rect2(p + Vector2(-40, -8) * k, Vector2(80, 12) * k), WOOD)
		var rope := PackedVector2Array()
		for j in 12:
			rope.append(p + Vector2(-60 + j * 10, 10 + sin(j * 1.7) * 6) * k)
		ci.draw_polyline(rope, Color(0.9, 0.84, 0.7), 4.0 * k, true)
		return
	var top_y := -150.0
	for x in [-90.0, 90.0]:
		_post(ci, p + Vector2(x - 30, 0) * k, p + Vector2(x, top_y) * k, 8.0 * k, Color(1.0, 0.6, 0.4))
		_post(ci, p + Vector2(x + 30, 0) * k, p + Vector2(x, top_y) * k, 8.0 * k, Color(1.0, 0.6, 0.4))
	_post(ci, p + Vector2(-96, top_y) * k, p + Vector2(96, top_y) * k, 8.0 * k, CHROME)
	var swings := [-40.0] if lv == 1 else [-45.0, 35.0]
	for j in swings.size():
		var x: float = swings[j]
		var a := sin(_t * 1.6 + j * 1.3) * 0.35
		var seat := p + Vector2(x, top_y) * k + Vector2(0, 120.0 * k).rotated(a)
		for side in [-14.0, 14.0]:
			ci.draw_line(p + Vector2(x + side, top_y) * k, seat + Vector2(side, 0) * k, INK, 2.5, true)
		_box(ci, Rect2(seat + Vector2(-18, -4) * k, Vector2(36, 8) * k), WOOD)
	if lv >= 3:
		var s := p + Vector2(150, 0) * k
		_post(ci, s + Vector2(0, 0) * k, s + Vector2(0, -110) * k, 6.0 * k, CHROME)
		_post(ci, s + Vector2(20, 0) * k, s + Vector2(20, -110) * k, 6.0 * k, CHROME)
		_blob(ci, [s + Vector2(20, -110) * k, s + Vector2(34, -110) * k, s + Vector2(130, -6) * k, s + Vector2(110, 0) * k], Color(0.62, 0.9, 0.66))
	if lv >= 4:
		var s := p + Vector2(-60, 40) * k
		var tip := sin(_t * 1.3) * 0.25
		_blob(ci, [s + Vector2(-10, 0) * k, s + Vector2(10, 0) * k, s + Vector2(0, -22) * k], WOOD.darkened(0.2))
		var plank := Vector2(80, 0).rotated(tip) * k
		ci.draw_line(s + Vector2(0, -22) * k - plank, s + Vector2(0, -22) * k + plank, INK, 12.0 * k, true)
		ci.draw_line(s + Vector2(0, -22) * k - plank, s + Vector2(0, -22) * k + plank, Color(1.0, 0.86, 0.45), 7.0 * k, true)


func _draw_treehouse(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_TREEHOUSE):
		return
	var lv := _lv(TSProfile.CAMP_TREEHOUSE)
	var p := TREEHOUSE
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 110.0 * k, 20.0 * k, SHADOW, false)
	_blob(ci, [p + Vector2(-26, 0) * k, p + Vector2(26, 0) * k, p + Vector2(16, -250) * k, p + Vector2(-16, -250) * k], WOOD.darkened(0.1))
	for b in [[Vector2(0, -170), Vector2(-90, -230)], [Vector2(0, -200), Vector2(80, -260)], [Vector2(0, -240), Vector2(-30, -300)]]:
		_post(ci, p + (b[0] as Vector2) * k, p + (b[1] as Vector2) * k, 9.0 * k, WOOD.darkened(0.1))
	if lv == 0:
		return
	for c in [Vector2(-80, -250), Vector2(70, -270), Vector2(0, -300), Vector2(-30, -240), Vector2(40, -230)]:
		ci.draw_circle(p + c * k, 58.0 * k, INK, true, -1.0, true)
	var clumps := [Vector2(-80, -250), Vector2(70, -270), Vector2(0, -300), Vector2(-30, -240), Vector2(40, -230)]
	for n in clumps.size():
		var leaf: Color = _leaves[n % _leaves.size()]   # its tree turns with the season
		ci.draw_circle(p + clumps[n] * k, 54.0 * k, leaf, true, -1.0, true)
	_box(ci, Rect2(p + Vector2(-80, -150) * k, Vector2(160, 14) * k), WOOD)
	if lv >= 2:
		_box(ci, Rect2(p + Vector2(-50, -216) * k, Vector2(100, 66) * k), Color(1.0, 0.86, 0.66))
		_blob(ci, [p + Vector2(-62, -214) * k, p + Vector2(62, -214) * k, p + Vector2(0, -262) * k], Color(1.0, 0.5, 0.56))
		ci.draw_rect(Rect2(p + Vector2(-14, -196) * k, Vector2(28, 28) * k), Color(0.36, 0.42, 0.62))
	if lv >= 3:
		for side in [-70.0, -50.0]:
			ci.draw_line(p + Vector2(side, -136) * k, p + Vector2(side, -10) * k, Color(0.9, 0.84, 0.7), 3.0, true)
		for j in 5:
			ci.draw_line(p + Vector2(-70, -116 + j * 22) * k, p + Vector2(-50, -116 + j * 22) * k, WOOD, 4.0, true)
	if lv >= 4:
		var a := sin(_t * 1.2) * 0.2
		var hang := p + Vector2(70, -150) * k
		var tire := hang + Vector2(0, 100.0 * k).rotated(a)
		ci.draw_line(hang, tire, INK, 2.5, true)
		ci.draw_arc(tire + Vector2(0, 16) * k, 16.0 * k, 0.0, TAU, 20, INK, 10.0 * k, true)


func _draw_stall(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_STALL):
		return
	var lv := _lv(TSProfile.CAMP_STALL)
	var p := STALL
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 6) * k, 100.0 * k, 14.0 * k, SHADOW, false)
	if lv == 0:
		_box(ci, Rect2(p + Vector2(-60, -44) * k, Vector2(50, 44) * k), WOOD)
		_box(ci, Rect2(p + Vector2(-4, -36) * k, Vector2(44, 36) * k), WOOD.darkened(0.1))
		_box(ci, Rect2(p + Vector2(-40, -80) * k, Vector2(40, 36) * k), WOOD.lightened(0.1))
		return
	for x in [-80.0, 80.0]:
		_post(ci, p + Vector2(x, -60) * k, p + Vector2(x, -170) * k, 7.0 * k)
	_box(ci, Rect2(p + Vector2(-90, -64) * k, Vector2(180, 64) * k), WOOD)
	if lv >= 2:
		for j in 6:
			var x0 := -100.0 + j * 33.4
			_blob(ci, [p + Vector2(x0, -190) * k, p + Vector2(x0 + 33.4, -190) * k, p + Vector2(x0 + 33.4, -160) * k, p + Vector2(x0 + 16.7, -150) * k, p + Vector2(x0, -160) * k], Color(1.0, 0.6, 0.68) if j % 2 == 0 else Color.WHITE)
	if lv >= 3:
		for j in 3:
			var c := p + Vector2(-56 + j * 56, -70) * k
			_ellipse(ci, c, 22.0 * k, 9.0 * k, WOOD.lightened(0.2))
			for f in 3:
				ci.draw_circle(c + Vector2(-10 + f * 10, -8) * k, 8.0 * k, [Color(1.0, 0.42, 0.42), Color(1.0, 0.7, 0.3), Color(0.62, 0.9, 0.5)][j], true, -1.0, true)
	if lv >= 4:
		_box(ci, Rect2(p + Vector2(-50, -230) * k, Vector2(100, 34) * k), Color(1.0, 0.98, 0.9))
		_text(ci, p + Vector2(-46, -205) * k, "MARKET", 22.0 * k, INK)
		var ring := sin(_t * 6.0) * 0.3 if fposmod(_t, 4.0) < 0.6 else 0.0
		var bell := p + Vector2(80, -150) * k
		_blob(ci, [bell + Vector2(-10, 0).rotated(ring) * k, bell + Vector2(10, 0).rotated(ring) * k, bell + Vector2(14, 22).rotated(ring) * k, bell + Vector2(-14, 22).rotated(ring) * k], GOLD)


func _draw_greenhouse(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_GREENHOUSE):
		return
	var lv := _lv(TSProfile.CAMP_GREENHOUSE)
	var p := GREENHOUSE
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 120.0 * k, 16.0 * k, SHADOW, false)
	if lv == 0:
		for j in 6:
			var at := p + Vector2(-70 + j * 28, -4 + (j % 3) * 6) * k
			_blob(ci, [at, at + Vector2(16, -6) * k, at + Vector2(8, 8) * k], Color(0.8, 0.92, 1.0))
		_sparkle(ci, p + Vector2(20, -16) * k, 6.0 * k * (0.6 + 0.4 * sin(_t * 3.0)), Color.WHITE)
		return
	var house := [p + Vector2(-100, 0) * k, p + Vector2(100, 0) * k, p + Vector2(100, -100) * k, p + Vector2(0, -170) * k, p + Vector2(-100, -100) * k]
	if lv >= 2:
		ci.draw_colored_polygon(PackedVector2Array(house), Color(0.78, 0.92, 1.0, 0.6))
	if lv >= 3:
		for j in 4:
			var pot := p + Vector2(-66 + j * 44, -6) * k
			_blob(ci, [pot + Vector2(-12, -18) * k, pot + Vector2(12, -18) * k, pot + Vector2(8, 0) * k, pot + Vector2(-8, 0) * k], Color(0.86, 0.5, 0.36))
			ci.draw_circle(pot + Vector2(0, -32) * k, 16.0 * k, LEAF, true, -1.0, true)
			if lv >= 4:
				ci.draw_circle(pot + Vector2(6, -40) * k, 6.0 * k, [Color(1.0, 0.62, 0.74), BUTTER, Color(1.0, 0.5, 0.5)][j % 3], true, -1.0, true)
	var frame := PackedVector2Array(house)
	frame.append(house[0])
	ci.draw_polyline(frame, INK, 6.0, true)
	ci.draw_polyline(frame, Color.WHITE, 3.0, true)
	for x in [-50.0, 0.0, 50.0]:
		ci.draw_line(p + Vector2(x, 0) * k, p + Vector2(x, -100.0 - (50.0 - absf(x)) * 1.4) * k, Color.WHITE, 3.0, true)
	ci.draw_line(p + Vector2(-100, -100) * k, p + Vector2(100, -100) * k, Color.WHITE, 3.0, true)
	if lv >= 4:
		_sparkle(ci, p + Vector2(60, -130) * k, 7.0 * k * (0.6 + 0.4 * sin(_t * 2.6)), Color.WHITE)


func _draw_spring(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_SPRING):
		return
	var lv := _lv(TSProfile.CAMP_SPRING)
	var p := SPRING
	var k := _depth_scale(p.y)
	if lv == 0:
		_ellipse(ci, p, 40.0 * k, 10.0 * k, WATER, false)
		return
	if lv >= 4:
		for j in 11:
			var x := -110.0 + j * 22.0
			_post(ci, p + Vector2(x, -16) * k, p + Vector2(x, -90 - (j % 3) * 10) * k, 7.0 * k, Color(0.56, 0.8, 0.48))
	_ellipse(ci, p, 100.0 * k, 28.0 * k, Color(0.62, 0.88, 0.94))
	for j in 12:
		var a := TAU * float(j) / 12.0
		_ellipse(ci, p + Vector2(cos(a) * 104.0, sin(a) * 30.0) * k, 16.0 * k, 10.0 * k, Color(0.74, 0.72, 0.8))
	if lv >= 2:
		for j in 3:
			var age := fposmod(_t * 0.4 + float(j) / 3.0, 1.0)
			ci.draw_arc(p + Vector2(-40 + j * 40 + sin(age * 6.0) * 10.0, -20 - age * 80.0) * k, (10.0 + age * 14.0) * k, 0.0, TAU, 14, Color(1, 1, 1, 0.6 * (1.0 - age)), 4.0, true)
	if lv >= 3:
		var duck := p + Vector2(30.0 + sin(_t * 0.7) * 30.0, -6.0) * k
		_ellipse(ci, duck, 14.0 * k, 9.0 * k, BUTTER)
		ci.draw_circle(duck + Vector2(8, -12) * k, 8.0 * k, BUTTER, true, -1.0, true)
		ci.draw_circle(duck + Vector2(15, -12) * k, 3.5 * k, Color(1.0, 0.6, 0.3), true, -1.0, true)


func _draw_observatory(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_OBSERVATORY):
		return
	var lv := _lv(TSProfile.CAMP_OBSERVATORY)
	var p := OBSERVATORY
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 100.0 * k, 16.0 * k, SHADOW, false)
	if lv == 0:
		for c in [Vector2(-40, 0), Vector2(10, -6), Vector2(50, 2), Vector2(-10, -26)]:
			_ellipse(ci, p + c * k, 26.0 * k, 16.0 * k, Color(0.78, 0.76, 0.84))
		return
	_box(ci, Rect2(p + Vector2(-80, -110) * k, Vector2(160, 110) * k), Color(0.96, 0.94, 1.0))
	ci.draw_rect(Rect2(p + Vector2(-16, -60) * k, Vector2(32, 60) * k), Color(0.5, 0.4, 0.5))
	if lv >= 2:
		var dome := _half_circle(p + Vector2(0, -110) * k, 84.0 * k)
		_blob(ci, Array(dome), Color(0.62, 0.66, 0.9))
		ci.draw_line(p + Vector2(0, -112) * k, p + Vector2(0, -190) * k, Color(0.3, 0.3, 0.5), 10.0 * k, true)
	if lv >= 3:
		_post(ci, p + Vector2(0, -150) * k, p + Vector2(70, -240) * k, 14.0 * k, CHROME)
	if lv >= 4:
		_post(ci, p + Vector2(-70, -110) * k, p + Vector2(-70, -230) * k, 3.0 * k, INK)
		var wave := sin(_t * 2.5) * 6.0
		_blob(ci, [p + Vector2(-70, -230) * k, p + Vector2(-10, -222 + wave) * k, p + Vector2(-70, -190) * k], Color(0.36, 0.42, 0.82))
		_sparkle(ci, p + Vector2(-52, -212) * k, 7.0 * k, BUTTER)


func _draw_oven(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_OVEN):
		return
	var lv := _lv(TSProfile.CAMP_OVEN)
	var p := OVEN
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 90.0 * k, 14.0 * k, SHADOW, false)
	var clay := Color(0.88, 0.58, 0.44)
	if lv == 0:
		_ellipse(ci, p + Vector2(0, -14) * k, 50.0 * k, 26.0 * k, clay.darkened(0.15))
		return
	if lv >= 2:
		_box(ci, Rect2(p + Vector2(20, -150) * k, Vector2(24, 70) * k), clay.darkened(0.1))
		for j in 3:
			var age := fposmod(_t * 0.3 + float(j) / 3.0, 1.0)
			ci.draw_circle(p + Vector2(32 + sin(age * 5.0) * 10.0, -160 - age * 80.0) * k, (8.0 + age * 14.0) * k, Color(0.9, 0.9, 0.94, 0.6 * (1.0 - age)), true, -1.0, true)
	_blob(ci, Array(_half_circle(p, 80.0 * k)), clay)
	_blob(ci, Array(_half_circle(p, 34.0 * k)), Color(0.32, 0.22, 0.24))
	ci.draw_circle(p + Vector2(0, -12) * k, 12.0 * k, Color(1.0, 0.6, 0.3, 0.6 + 0.3 * sin(_t * 9.0)), true, -1.0, true)
	if lv >= 3:
		_box(ci, Rect2(p + Vector2(-130, -30) * k, Vector2(60, 30) * k), WOOD)
		for j in 2:
			_ellipse(ci, p + Vector2(-114 + j * 28, -38) * k, 14.0 * k, 9.0 * k, Color(0.86, 0.62, 0.36))
	if lv >= 4:
		_box(ci, Rect2(p + Vector2(90, -60) * k, Vector2(70, 60) * k), WOOD.lightened(0.1))
		for j in 2:
			_ellipse(ci, p + Vector2(108 + j * 34, -66) * k, 16.0 * k, 6.0 * k, Color(0.96, 0.74, 0.42))
			_ellipse(ci, p + Vector2(108 + j * 34, -70) * k, 12.0 * k, 4.0 * k, Color(0.9, 0.36, 0.5), false)


## The mine under the ship: a mine cart on its wheels, a pickaxe leaning on
## it, heaping up with planks and stones as the mine fills.
func _draw_mine(ci: Control) -> void:
	var k := _depth_scale(MINE.y)
	var c := MINE
	_ellipse(ci, c + Vector2(0, 4) * k, 84.0 * k, 14.0 * k, SHADOW, false)
	# The pickaxe, leaning on its far side.
	ci.draw_line(c + Vector2(66, 0) * k, c + Vector2(92, -96) * k, INK, 9.0 * k, true)
	ci.draw_line(c + Vector2(66, 0) * k, c + Vector2(92, -96) * k, WOOD, 5.0 * k, true)
	ci.draw_arc(c + Vector2(98, -70) * k, 30.0 * k, PI * 1.2, PI * 1.75, 12, INK, 10.0 * k, true)
	ci.draw_arc(c + Vector2(98, -70) * k, 30.0 * k, PI * 1.2, PI * 1.75, 12, CHROME, 5.0 * k, true)
	# The load, heaping as the mine fills (empty until the nodes are out).
	var fill := float(TSProfile.mine_seconds()) / float(TSProfile.MINE_CAP_SECONDS) if nodes_enabled else 0.0
	if fill > 0.05:
		var heap := 34.0 * fill
		for s in [[-34.0, Color(0.74, 0.72, 0.78)], [24.0, Color(0.74, 0.72, 0.78)], [-6.0, Color(0.66, 0.64, 0.7)]]:
			_ellipse(ci, c + Vector2(s[0], -64.0 - heap * 0.5) * k, 22.0 * k, (10.0 + heap * 0.6) * k, s[1])
		for x in [-24.0, 14.0]:
			var a := c + Vector2(x - 20.0, -66.0 - heap * 0.7) * k
			var b := c + Vector2(x + 22.0, -70.0 - heap * 1.1) * k
			ci.draw_line(a, b, INK, 11.0 * k, true)
			ci.draw_line(a, b, Color(0.86, 0.66, 0.46), 7.0 * k, true)
	# The cart: a tub wider at the top, bands round it, on two wheels.
	_blob(ci, [c + Vector2(-64, -70) * k, c + Vector2(64, -70) * k, c + Vector2(50, -18) * k, c + Vector2(-50, -18) * k], Color(0.56, 0.6, 0.7))
	for y in [-56.0, -32.0]:
		ci.draw_line(c + Vector2(-58.0 + (y + 70.0) * 0.25, y) * k, c + Vector2(58.0 - (y + 70.0) * 0.25, y) * k, Color(INK, 0.4), 3.0, true)
	for x in [-34.0, 34.0]:
		_ellipse(ci, c + Vector2(x, -14) * k, 16.0 * k, 16.0 * k, Color(0.4, 0.36, 0.42))
		_ellipse(ci, c + Vector2(x, -14) * k, 5.0 * k, 5.0 * k, CHROME)


func _draw_statue(ci: Control) -> void:
	if not _spot_open(TSProfile.CAMP_STATUE):
		return
	var lv := _lv(TSProfile.CAMP_STATUE)
	var p := STATUE
	var k := _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 8) * k, 70.0 * k, 14.0 * k, SHADOW, false)
	var stone := GOLD if lv >= 4 else Color(0.8, 0.8, 0.86)
	var base := p
	if lv >= 3:
		_box(ci, Rect2(p + Vector2(-56, -40) * k, Vector2(112, 40) * k), Color(0.92, 0.9, 0.96))
		base = p + Vector2(0, -40) * k
	if lv <= 1:
		_blob(ci, [base + Vector2(-50, 0) * k, base + Vector2(50, 0) * k, base + Vector2(40, -90) * k, base + Vector2(0, -120) * k, base + Vector2(-44, -84) * k], stone)
		if lv == 1:
			ci.draw_arc(base + Vector2(0, -60) * k, 24.0 * k, PI * 0.2, PI * 0.8, 10, INK, 3.0, true)
			ci.draw_line(base + Vector2(-20, -100) * k, base + Vector2(-8, -84) * k, INK, 3.0, true)
		return
	# A critter, carved: round, with ears and a smile.
	var c := base + Vector2(0, -58) * k
	for side in [-1.0, 1.0]:
		_blob(ci, [c + Vector2(side * 22, -48) * k, c + Vector2(side * 46, -78) * k, c + Vector2(side * 50, -30) * k], stone)
	ci.draw_circle(c, 60.0 * k, INK, true, -1.0, true)
	ci.draw_circle(c, 56.0 * k, stone, true, -1.0, true)
	for side in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(side * 18, -8) * k, 5.0 * k, INK, true, -1.0, true)
	ci.draw_arc(c + Vector2(0, 6) * k, 12.0 * k, PI * 0.15, PI * 0.85, 10, INK, 3.0, true)
	if lv >= 4:
		_sparkle(ci, c + Vector2(40, -50) * k, 8.0 * k * (0.6 + 0.4 * sin(_t * 3.0)), Color.WHITE)


func _draw_crater_lip() -> void:
	var ci := _lip_layer
	var lip := PackedVector2Array()
	for k in 17:
		var a := PI * float(k) / 16.0
		lip.append(CRATER + Vector2(cos(a) * 50.0, sin(a) * 15.0))
	for k in range(16, -1, -1):
		var a := PI * float(k) / 16.0
		lip.append(CRATER + Vector2(cos(a) * 60.0, sin(a) * 15.0 + 14.0))
	ci.draw_colored_polygon(lip, _planet["ground"])
	ci.draw_arc(CRATER, 50.0, 0.0, PI, 16, INK, 4.0, true)


# Over everything: smoke, tools, lines and fun.
# -- autumn -----------------------------------------------------------------------

## A fallen or falling leaf: a pointed oval with a midrib, `s` long.
func _leaf(ci: CanvasItem, c: Vector2, s: float, rot: float, colour: Color) -> void:
	var shape := [Vector2(0, -1), Vector2(0.55, -0.3), Vector2(0.45, 0.4), Vector2(0, 0.8), Vector2(-0.45, 0.4), Vector2(-0.55, -0.3)]
	var pts := PackedVector2Array()
	for v in shape:
		pts.append(c + (v as Vector2).rotated(rot) * s)
	ci.draw_colored_polygon(pts, colour)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 2.0, true)
	ci.draw_line(c + Vector2(0, -0.8).rotated(rot) * s, c + Vector2(0, 1.2).rotated(rot) * s, Color(INK, 0.5), 1.5, true)


## A tree's crown: clumps of autumn leaves in turn, `pale` toward the sky for
## a far one. Its foot is at `foot`.
func _canopy(ci: CanvasItem, foot: Vector2, k: float, colour: int, pale := 0.0) -> void:
	var haze: Color = _sky["bottom"]
	var clumps := [[Vector2(0, -150), 52.0], [Vector2(-44, -112), 46.0], [Vector2(44, -112), 46.0], [Vector2(-18, -86), 40.0], [Vector2(22, -84), 38.0]]
	ci.draw_line(foot, foot + Vector2(0, -90) * k, INK.lerp(haze, pale), 20.0 * k, true)
	ci.draw_line(foot, foot + Vector2(0, -90) * k, WOOD.lerp(haze, pale), 13.0 * k, true)
	for n in clumps.size():
		var at: Vector2 = foot + (clumps[n][0] as Vector2) * k
		var r: float = float(clumps[n][1]) * k
		ci.draw_circle(at, r + 3.0, INK.lerp(haze, pale), true, -1.0, true)
	for n in clumps.size():
		var at: Vector2 = foot + (clumps[n][0] as Vector2) * k
		var r: float = float(clumps[n][1]) * k
		var leaf: Color = _leaves[(colour + n) % _leaves.size()]
		ci.draw_circle(at, r, leaf.lerp(haze, pale), true, -1.0, true)
		ci.draw_arc(at + Vector2(-r * 0.3, -r * 0.3), r * 0.5, PI * 1.1, PI * 1.6, 8, Color(1, 1, 1, 0.35 * (1.0 - pale)), 4.0 * k, true)


## A tree in the meadow: its shadow, then its trunk and crown, with a few of
## its leaves already down at its foot.
func _draw_tree(ci: Control, tree: Array) -> void:
	var p: Vector2 = tree[0]
	var k: float = float(tree[1]) * _depth_scale(p.y)
	_ellipse(ci, p + Vector2(0, 6) * k, 110.0 * k, 22.0 * k, SHADOW, false)
	if str(theme().get("fall", "")) == "snow":
		_ellipse(ci, p + Vector2(0, 4) * k, 90.0 * k, 18.0 * k, Color(0.99, 0.99, 1.0))   # snow banked at its foot
	for n in (0 if str(theme().get("fall", "")) == "snow" else 4):
		_leaf(ci, p + Vector2(-70.0 + float(n) * 46.0, 10.0 + float(n % 2) * 8.0) * k, 11.0 * k, float(n) * 2.1, _leaves[(int(tree[2]) + n) % _leaves.size()])
	_canopy(ci, p, k * 1.3, int(tree[2]))


## Leaves drifting down all over the world, swaying and turning as they fall.
func _draw_falling_leaves(ci: CanvasItem) -> void:
	var kind := str(theme().get("fall", "leaf"))
	var seen := _visible_world().grow(30.0)   # only the ones in view are drawn
	for leaf in _falling:
		var y := fposmod(float(leaf[1]) + _t * float(leaf[2]), H)
		var phase: float = leaf[3]
		var x := fposmod(float(leaf[0]) + sin(_t * 0.9 + phase) * 46.0 + _t * 10.0, W)
		if not seen.has_point(Vector2(x, y)):
			continue
		var col: Color = _leaves[int(leaf[4]) % _leaves.size()]
		if kind == "leaf":
			_leaf(ci, Vector2(x, y), float(leaf[5]), sin(_t * 1.6 + phase) * 1.2 + phase, col)
		else:
			TSSeasonFx.draw_fall(ci, Vector2(x, y), float(leaf[5]), sin(_t * 1.6 + phase) + phase, col, kind)


func _draw_overlay() -> void:
	var ci := _overlay
	_draw_antics(ci)
	if _launch_start < 0.0 and _shooting == null:
		_draw_falling_leaves(ci)
	var nozzle := _xf * NOZZLE
	# Smoke puffs from the engine while it is broken.
	for k in (6 if _lv(TSProfile.PART_ENGINE) == 0 else 0):
		var age := fposmod(_t * 0.35 + float(k) / 6.0, 1.0)
		var p := nozzle + Vector2(-age * 70.0 + sin(age * 7.0 + k) * 10.0, -age * 190.0)
		ci.draw_circle(p, 12.0 + age * 26.0, Color(0.62, 0.6, 0.66, (1.0 - age) * 0.55), true, -1.0, true)
	# Lift-off: smoke billowing across the pad, and a trail behind the climb.
	if _launch_start >= 0.0:
		var since := _t - _launch_start
		for n in 14:
			var spread := minf(since * 1.2, 1.0)
			var side := -1.0 if n % 2 == 0 else 1.0
			var p := PAD + Vector2(side * (40.0 + float(n) * 26.0) * spread, -20.0 - float(n % 3) * 18.0)
			ci.draw_circle(p, 40.0 + float(n % 4) * 14.0, Color(0.94, 0.93, 0.96, 0.85), true, -1.0, true)
		var tail := _xf * NOZZLE
		for n in 10:
			var u := float(n) / 10.0
			ci.draw_circle(tail.lerp(PAD, u) + Vector2(sin(u * 12.0 + _t * 6.0) * 14.0, 0.0), 26.0 + u * 30.0, Color(0.9, 0.9, 0.94, 0.7 - u * 0.4), true, -1.0, true)
	for c in _crew:
		var centre: Vector2 = c["centre"]
		var s: float = c["size"]
		var k := s / 44.0              # tools scale with their critter
		if _launch_start >= 0.0 and (c["job"] == "mechanic" or c["job"] == "paint"):
			continue   # the ship has gone: no wrench or brush to reach it
		var t: float = _t + float(c["phase"])
		if c.has("kind"):
			_draw_spot_prop(ci, c, centre, s, k, t)
			continue
		match c["job"]:
			"pilot":
				for i in 3:
					var a := t * 3.0 + TAU * float(i) / 3.0
					_sparkle(ci, centre + Vector2(cos(a) * 22.0, -s * 0.55 + sin(a) * 6.0), 7.0, BUTTER)
			"mechanic":
				var turn := sin(t * 6.0) * 0.6
				var head := nozzle + Vector2(14.0, 16.0)
				var hand := centre + Vector2(-10.0, -14.0)
				ci.draw_line(hand, head, INK, 11.0, true)
				ci.draw_line(hand, head, Color(0.8, 0.8, 0.86), 6.0, true)
				ci.draw_arc(head, 9.0, turn - PI * 0.8, turn + PI * 0.8, 10, INK, 7.0, true)
				if sin(t * 6.0) > 0.85:
					for i in 3:
						var a := PI + (float(i) - 1.0) * 0.6
						_sparkle(ci, head + Vector2(cos(a), sin(a)) * 22.0, 7.0, Color(1.0, 0.8, 0.3))
			"dig":
				var dig := sin(t * 4.0)
				var blade := centre + Vector2(46.0, 18.0 + dig * 8.0) * k
				ci.draw_line(centre + Vector2(8, -14) * k, blade, WOOD, 5.0, true)
				_blob(ci, [blade + Vector2(-8, -3) * k, blade + Vector2(10, -8) * k, blade + Vector2(16, 10) * k, blade + Vector2(-2, 14) * k], Color(0.8, 0.8, 0.86))
				for i in 3:
					var age := fposmod(t * 0.8 + float(i) / 3.0, 1.0)
					var p := MOUND + Vector2(-50.0 - age * 110.0, -16.0 - sin(age * PI) * 80.0)
					ci.draw_circle(p, 6.0, DIRT.darkened(0.15), true, -1.0, true)
			"fish":
				var grip := centre + Vector2(-12.0, -6.0) * k
				var tip := grip + Vector2(-64.0, -50.0)
				ci.draw_line(grip, tip, WOOD, 5.0, true)
				var bob := POND + Vector2(80.0, -4.0 + sin(t * 2.4) * 4.0)
				ci.draw_line(tip, bob, Color(INK, 0.7), 2.0, true)
				ci.draw_circle(bob, 7.0, Color(1.0, 0.45, 0.55), true, -1.0, true)
				ci.draw_arc(bob, 7.0, 0.0, TAU, 12, INK, 2.5, true)
			"campfire", "campfire_b":
				var end := FIRE + Vector2(-6.0 if c["job"] == "campfire" else 6.0, -40.0)
				ci.draw_line(centre + Vector2(10, -2) * k, end, WOOD, 4.5, true)
				var toast := Color(1.0, 0.98, 0.94).lerp(Color(0.86, 0.62, 0.4), 0.5 + 0.5 * sin(t * 0.7))
				ci.draw_rect(Rect2(end + Vector2(-9, -7), Vector2(18, 14)), toast)
				ci.draw_rect(Rect2(end + Vector2(-9, -7), Vector2(18, 14)), INK, false, 2.5)
			"nap":
				for i in 3:
					var age := fposmod(t * 0.4 + float(i) / 3.0, 1.0)
					_text(ci, centre + Vector2(14.0 + age * 34.0, -24.0 - age * 60.0), "z", 20.0 + age * 16.0, Color(INK, 1.0 - age))
			"swing":
				ci.draw_line(_xf * _antenna_tip(), centre + Vector2(0.0, -s * 0.4).rotated(sin(t * 1.8) * 0.5), INK, 3.0, true)
			"bubbles":
				for i in 4:
					var age := fposmod(t * 0.35 + float(i) / 4.0, 1.0)
					var p := centre + Vector2(16.0 + sin(age * 6.0 + i) * 14.0, -20.0 - age * 140.0)
					var r := 6.0 + age * 10.0
					ci.draw_arc(p, r, 0.0, TAU, 16, Color(0.5, 0.7, 1.0, 1.0 - age), 2.5, true)
					ci.draw_arc(p, r * 0.6, PI * 1.1, PI * 1.5, 6, Color(1, 1, 1, 1.0 - age), 2.0, true)
			"kite":
				var kite := KITE_SKY + Vector2(sin(t * 0.7) * 40.0, sin(t * 1.1) * 18.0)
				var line := PackedVector2Array()
				for i in 13:
					var u := float(i) / 12.0
					line.append(centre.lerp(kite, u) + Vector2(sin(u * PI) * 24.0, 0.0))
				ci.draw_polyline(line, Color(INK, 0.7), 2.0, true)
				var tilt := sin(t * 1.3) * 0.25
				var pts: Array = []
				for d in [Vector2(0, -26), Vector2(19, 0), Vector2(0, 32), Vector2(-19, 0)]:
					pts.append(kite + (d as Vector2).rotated(tilt))
				_blob(ci, pts, Color(0.62, 0.8, 1.0))
				for i in 3:
					_sparkle(ci, kite + Vector2(sin(t * 3.0 + i) * 9.0, 38.0 + i * 15.0).rotated(tilt), 6.0, Color(1.0, 0.62, 0.74))
			"telescope":
				# A spyglass on a tripod, trained on the ringed planet.
				var eye := centre + Vector2(-12.0, -10.0) * k
				var lens := eye + (PLANET - eye).normalized() * 50.0 * k
				for leg in [-12.0, 12.0]:
					ci.draw_line(eye.lerp(lens, 0.4), Vector2(eye.lerp(lens, 0.4).x + leg, (c["feet"] as Vector2).y), WOOD, 4.0, true)
				ci.draw_line(eye, lens, INK, 15.0, true)
				ci.draw_line(eye, lens, Color(0.66, 0.62, 0.9), 9.0, true)
				ci.draw_circle(lens, 8.0, INK, true, -1.0, true)
			"carry":
				var box := Rect2(centre + Vector2(-20.0, -s * 0.5 - 30.0), Vector2(40, 30))
				ci.draw_rect(box, Color(0.86, 0.68, 0.48))
				ci.draw_rect(box, INK, false, 3.5)
				ci.draw_line(box.position + Vector2(0, 10), box.position + Vector2(40, 10), INK, 2.5, true)
			"paint":
				var dab := _xf * Vector2(250.0, 244.0)
				var brush := dab + Vector2(sin(t * 3.0) * 12.0, 4.0)
				ci.draw_line(centre + Vector2(6, -16) * k, brush, WOOD, 4.5, true)
				ci.draw_circle(dab, 18.0, _hull.lightened(0.15), true, -1.0, true)
				ci.draw_circle(brush, 6.0, _hull.darkened(0.1), true, -1.0, true)
				_blob(ci, [centre + Vector2(12, 20) * k, centre + Vector2(38, 20) * k, centre + Vector2(36, 2) * k, centre + Vector2(14, 2) * k], Color(0.86, 0.86, 0.9))
			"juggle":
				for i in 3:
					var a := t * 3.2 + TAU * float(i) / 3.0
					var p := centre + Vector2(cos(a) * 26.0, -s * 0.6 - absf(sin(a)) * 44.0)
					ci.draw_circle(p, 8.0, [Color(1.0, 0.62, 0.74), BUTTER, Color(0.62, 0.8, 1.0)][i], true, -1.0, true)
					ci.draw_arc(p, 8.0, 0.0, TAU, 12, INK, 2.5, true)
			"sweep":
				var swish := sin(t * 4.0) * 0.4
				var head := centre + Vector2(30.0, 26.0) * k + Vector2(swish * 14.0, 0.0)
				ci.draw_line(centre + Vector2(4, -12) * k, head, WOOD, 5.0, true)
				_blob(ci, [head + Vector2(-11, -3), head + Vector2(11, -3), head + Vector2(16, 11), head + Vector2(-16, 11)], BUTTER)
				ci.draw_circle(head + Vector2(26, 8), 6.0 + absf(swish) * 9.0, Color(0.7, 0.62, 0.56, 0.4), true, -1.0, true)
			"chase":
				var a := t * 0.9 + 0.5
				var bug := CHASE + Vector2(cos(a) * 90.0, sin(a) * 14.0 - 40.0 + sin(t * 9.0) * 6.0)
				ci.draw_circle(bug, 11.0, Color(1.0, 0.95, 0.6, 0.4), true, -1.0, true)
				ci.draw_circle(bug, 5.0, BUTTER, true, -1.0, true)
				for side in [-1.0, 1.0]:
					ci.draw_circle(bug + Vector2(side * 6.0, -6.0 + sin(t * 30.0) * 2.0), 3.5, Color(1, 1, 1, 0.8), true, -1.0, true)
			"read":
				var book := centre + Vector2(0.0, 8.0) * k
				for side in [-1.0, 1.0]:
					_blob(ci, [book, book + Vector2(side * 20.0, -4.0), book + Vector2(side * 20.0, 16.0), book + Vector2(0.0, 20.0)], Color(1.0, 0.98, 0.94))
			"dance":
				for i in 2:
					var age := fposmod(t * 0.5 + float(i) * 0.5, 1.0)
					_text(ci, centre + Vector2(-30.0 + i * 44.0, -40.0 - age * 50.0), "♪", 28.0, Color(INK, 1.0 - age))


## What a finished building's critter holds or makes (SPOT_JOBS), over it.
func _draw_spot_prop(ci: CanvasItem, c: Dictionary, centre: Vector2, s: float, k: float, t: float) -> void:
	var dir := _spot_dir(c)
	var feet: Vector2 = c["feet"]
	var hand := centre + Vector2(dir * 18.0, 2.0) * k
	match str(c["kind"]):
		"cocoa":
			var mug := Rect2(hand + Vector2(-9, -10) * k, Vector2(18, 20) * k)
			ci.draw_rect(mug, Color(1.0, 0.62, 0.74))
			ci.draw_rect(mug, INK, false, 2.5)
			var turn := 0.0 if dir > 0.0 else PI
			ci.draw_arc(hand + Vector2(dir * 11.0, 0.0) * k, 5.0 * k, turn - PI * 0.5, turn + PI * 0.5, 8, INK, 2.5, true)
			_steam(ci, hand + Vector2(0.0, -14.0) * k, t, k)
		"snooze":
			for i in 3:
				var age := fposmod(t * 0.4 + float(i) / 3.0, 1.0)
				_text(ci, centre + Vector2(dir * (14.0 + age * 30.0), -20.0 - age * 60.0), "z", 20.0 + age * 16.0, Color(INK, 1.0 - age))
		"hammer":
			var swing := -0.9 + absf(sin(t * 6.0)) * 1.3
			var head := hand + Vector2(dir * 30.0, 0.0).rotated(-swing * dir) * k
			ci.draw_line(hand, head, WOOD, 5.0 * k, true)
			ci.draw_rect(Rect2(head - Vector2(8, 6) * k, Vector2(16, 12) * k), CHROME)
			ci.draw_rect(Rect2(head - Vector2(8, 6) * k, Vector2(16, 12) * k), INK, false, 2.5)
			if sin(t * 6.0) > 0.9:
				_sparkle(ci, head + Vector2(dir * 14.0, 8.0) * k, 8.0, BUTTER)
		"water":
			var can := hand + Vector2(dir * 6.0, -4.0) * k
			_blob(ci, [can + Vector2(-11, -10) * k, can + Vector2(11, -10) * k, can + Vector2(11, 10) * k, can + Vector2(-11, 10) * k], Color(0.55, 0.78, 0.62))
			var spout := can + Vector2(dir * 28.0, -8.0) * k
			ci.draw_line(can + Vector2(dir * 10.0, 4.0) * k, spout, INK, 4.0 * k, true)
			for i in 4:
				var age := fposmod(t * 1.4 + float(i) / 4.0, 1.0)
				ci.draw_circle(spout + Vector2(dir * (4.0 + age * 14.0), age * 50.0) * k, 3.0 * k, Color(0.5, 0.75, 1.0, 1.0 - age * 0.6), true, -1.0, true)
		"bucket":
			var b := hand + Vector2(dir * 6.0, -4.0 - absf(sin(t * 1.6)) * 8.0) * k
			ci.draw_arc(b + Vector2(0, -6) * k, 11.0 * k, PI, TAU, 10, INK, 2.5, true)
			_blob(ci, [b + Vector2(-12, -6) * k, b + Vector2(12, -6) * k, b + Vector2(9, 14) * k, b + Vector2(-9, 14) * k], WOOD.lightened(0.2))
			ci.draw_line(b + Vector2(-11, -5) * k, b + Vector2(11, -5) * k, Color(0.5, 0.75, 1.0), 3.0 * k, true)
			var age := fposmod(t * 1.1, 1.0)
			ci.draw_circle(b + Vector2(dir * 8.0, 16.0 + age * 30.0) * k, 3.0 * k, Color(0.5, 0.75, 1.0, 1.0 - age), true, -1.0, true)
		"spyglass":
			var eye := centre + Vector2(dir * 8.0, -s * 0.18)
			for side in [-1.0, 1.0]:
				ci.draw_circle(eye + Vector2(side * 9.0, 0.0) * k, 7.0 * k, INK, true, -1.0, true)
				ci.draw_circle(eye + Vector2(side * 9.0 + dir * 1.5, -1.0) * k, 3.5 * k, Color(0.62, 0.8, 1.0), true, -1.0, true)
		"lounge":
			var cup := hand + Vector2(dir * 2.0, -6.0) * k
			_blob(ci, [cup + Vector2(-8, -10) * k, cup + Vector2(8, -10) * k, cup + Vector2(5, 10) * k, cup + Vector2(-5, 10) * k], Color(1.0, 0.8, 0.4))
			ci.draw_line(cup + Vector2(2, -10) * k, cup + Vector2(-dir * 8.0 + 2.0, -24.0) * k, Color(1.0, 0.45, 0.55), 2.5 * k, true)
			ci.draw_circle(cup + Vector2(8, -10) * k, 4.0 * k, Color(0.5, 0.85, 0.5), true, -1.0, true)
		"munch":
			var bread := hand + Vector2(dir * 2.0, -8.0) * k
			ci.draw_rect(Rect2(bread + Vector2(-12, -5) * k, Vector2(24, 10) * k), Color(0.98, 0.86, 0.6))
			ci.draw_line(bread + Vector2(-12, 0) * k, bread + Vector2(12, 0) * k, Color(0.45, 0.75, 0.4), 3.0 * k, true)
			ci.draw_rect(Rect2(bread + Vector2(-12, -5) * k, Vector2(24, 10) * k), INK, false, 2.0)
			for i in 2:
				var age := fposmod(t * 0.9 + float(i) * 0.5, 1.0)
				ci.draw_circle(bread + Vector2(dir * (4.0 + age * 6.0), 8.0 + age * (feet.y - bread.y - 8.0)), 2.5 * k, Color(0.98, 0.86, 0.6, 1.0 - age), true, -1.0, true)
		"hang":
			var peg := centre + Vector2(dir * 10.0, -s * 0.7 - absf(sin(t * 1.5)) * 4.0)
			var flap := sin(t * 2.4) * 4.0 * k
			_blob(ci, [peg + Vector2(-8, 0) * k, peg + Vector2(8, 0) * k, peg + Vector2(8 + flap, 24) * k, peg + Vector2(16 + flap, 30) * k, peg + Vector2(-2 + flap, 34) * k, peg + Vector2(-8 + flap, 24) * k], Color(0.62, 0.8, 1.0))
			ci.draw_line(peg + Vector2(-8, 6) * k, peg + Vector2(8, 6) * k, Color(1, 1, 1, 0.9), 3.0 * k, true)
		"letter":
			var env := Rect2(hand + Vector2(-13, -16) * k, Vector2(26, 18) * k)
			ci.draw_rect(env, Color(1.0, 0.98, 0.94))
			ci.draw_rect(env, INK, false, 2.5)
			ci.draw_polyline(PackedVector2Array([env.position, env.get_center() + Vector2(0, 2) * k, Vector2(env.end.x, env.position.y)]), INK, 2.0, true)
			var age := fposmod(t * 0.5, 1.0)
			_text(ci, env.get_center() + Vector2(dir * 10.0, -16.0 - age * 40.0) * k, "♥", 20.0 * k, Color(1.0, 0.45, 0.55, 1.0 - age))
		"pinwheel":
			var top := hand + Vector2(dir * 4.0, -40.0) * k
			ci.draw_line(hand, top, WOOD, 3.5 * k, true)
			var cols := [Color(1.0, 0.62, 0.74), BUTTER, Color(0.62, 0.8, 1.0), Color(0.6, 0.86, 0.6)]
			for i in 4:
				var a := t * 5.0 + TAU * float(i) / 4.0
				_blob(ci, [top, top + Vector2(cos(a), sin(a)) * 16.0 * k, top + Vector2(cos(a + 0.9), sin(a + 0.9)) * 11.0 * k], cols[i], false)
			ci.draw_circle(top, 3.0 * k, INK, true, -1.0, true)
		"rod":
			var tip := hand + Vector2(dir * 60.0, -44.0) * k
			ci.draw_line(hand, tip, WOOD, 4.0 * k, true)
			var bob := Vector2(tip.x + dir * 12.0 * k, feet.y + 8.0 + sin(t * 2.4) * 3.0)
			ci.draw_line(tip, bob, Color(INK, 0.7), 2.0, true)
			ci.draw_circle(bob, 6.0 * k, Color(1.0, 0.45, 0.55), true, -1.0, true)
			ci.draw_arc(bob, 6.0 * k, 0.0, TAU, 12, INK, 2.0, true)
		"play", "cheer":
			if str(c["kind"]) == "cheer" or absf(sin(t * 2.2)) > 0.8:
				for i in 3:
					var a := t * 2.0 + TAU * float(i) / 3.0
					_sparkle(ci, centre + Vector2(cos(a) * 34.0, -s * 0.45 + sin(a) * 12.0) * k, 7.0, [Color(1.0, 0.62, 0.74), BUTTER, Color(0.62, 0.8, 1.0)][i])
		"climb":
			ci.draw_line(Vector2(feet.x + dir * 4.0, feet.y - 200.0 * k), Vector2(feet.x + dir * 4.0, feet.y), Color(0.86, 0.74, 0.52), 4.0 * k, true)
			ci.draw_line(Vector2(feet.x + dir * 4.0, feet.y - 200.0 * k), Vector2(feet.x + dir * 4.0, feet.y), Color(INK, 0.35), 1.5, true)
		"sell":
			for i in 2:
				var age := fposmod(t * 0.7 + float(i) * 0.5, 1.0)
				var p := hand + Vector2(dir * age * 30.0, -10.0 - sin(age * PI) * 44.0) * k
				ci.draw_circle(p, 7.0 * k, GOLD, true, -1.0, true)
				ci.draw_arc(p, 7.0 * k, 0.0, TAU, 12, INK, 2.0, true)
		"pot":
			var pot := hand + Vector2(dir * 4.0, -2.0) * k
			_blob(ci, [pot + Vector2(-11, -8) * k, pot + Vector2(11, -8) * k, pot + Vector2(8, 10) * k, pot + Vector2(-8, 10) * k], Color(0.86, 0.5, 0.36))
			var grow := clampf(fposmod(t * 0.15, 1.0) * 1.4, 0.15, 1.0)
			var stem := pot + Vector2(0.0, -8.0 - 26.0 * grow) * k
			ci.draw_line(pot + Vector2(0, -8) * k, stem, Color(0.36, 0.66, 0.4), 3.0 * k, true)
			_blob(ci, [stem.lerp(pot, 0.5), stem.lerp(pot, 0.5) + Vector2(10, -6) * k * grow, stem.lerp(pot, 0.5) + Vector2(4, 2) * k], Color(0.5, 0.8, 0.45), false)
			if grow >= 1.0:
				ci.draw_circle(stem, 6.0 * k, Color(1.0, 0.62, 0.74), true, -1.0, true)
				ci.draw_circle(stem, 2.5 * k, BUTTER, true, -1.0, true)
		"soak":
			var head := centre + Vector2(0.0, -s * 0.42)
			_blob(ci, [head + Vector2(-16, 2) * k, head + Vector2(16, 2) * k, head + Vector2(10, -10) * k, head + Vector2(-10, -10) * k], Color(1.0, 0.98, 0.94))
			_steam(ci, head + Vector2(-14.0, -10.0) * k, t, k)
			_steam(ci, head + Vector2(16.0, -6.0) * k, t + 1.3, k)
		"stargaze":
			for i in 4:
				var p := centre + Vector2(dir * (20.0 + 22.0 * float(i)), -s * 0.8 - 26.0 * float(i % 2) - 10.0 * float(i))
				_sparkle(ci, p, (5.0 + 3.0 * absf(sin(t * 2.0 + i * 1.7))) * k, BUTTER)
		"bake":
			var tray := hand + Vector2(dir * 8.0, -6.0) * k
			ci.draw_rect(Rect2(tray + Vector2(-20, 0) * k, Vector2(40, 5) * k), CHROME)
			ci.draw_rect(Rect2(tray + Vector2(-20, 0) * k, Vector2(40, 5) * k), INK, false, 2.0)
			for i in 3:
				var p := tray + Vector2(-12.0 + 12.0 * float(i), -4.0) * k
				ci.draw_circle(p, 5.5 * k, Color(0.86, 0.62, 0.4), true, -1.0, true)
				ci.draw_circle(p + Vector2(-1.5, -1.0) * k, 1.5 * k, INK, true, -1.0, true)
			_steam(ci, tray + Vector2(0.0, -12.0) * k, t, k)
		"polish":
			var a := t * 5.0
			var rag := hand + Vector2(dir * (16.0 + cos(a) * 6.0), -14.0 + sin(a) * 6.0) * k
			_blob(ci, [rag + Vector2(-8, -6) * k, rag + Vector2(8, -6) * k, rag + Vector2(9, 7) * k, rag + Vector2(-7, 6) * k], Color(0.62, 0.8, 1.0))
			if sin(t * 2.0) > 0.6:
				_sparkle(ci, rag + Vector2(dir * 20.0, -18.0) * k, 9.0 * k, Color(1.0, 1.0, 0.85))
		"skate":
			for i in 3:
				var age := fposmod(t * 1.2 + float(i) / 3.0, 1.0)
				var back := -1.0 if cos(t * 0.9) > 0.0 else 1.0
				ci.draw_circle(feet + Vector2(back * (14.0 + age * 40.0), 2.0) * k, 3.0 * k, Color(1, 1, 1, 0.8 * (1.0 - age)), true, -1.0, true)
		"stir":
			var bowl := hand + Vector2(dir * 22.0, 8.0) * k
			var a := t * 3.0
			ci.draw_line(hand + Vector2(0, -10) * k, bowl + Vector2(cos(a) * 8.0, sin(a) * 3.0) * k, WOOD, 4.0 * k, true)
			for i in 3:
				var age := fposmod(t * 0.6 + float(i) / 3.0, 1.0)
				ci.draw_arc(bowl + Vector2(sin(age * 6.0 + i) * 8.0, -age * 60.0) * k, (4.0 + age * 5.0) * k, 0.0, TAU, 12, Color(0.6, 0.86, 0.5, 1.0 - age), 2.5, true)
		"book":
			var book := centre + Vector2(dir * 4.0, 6.0) * k
			for side in [-1.0, 1.0]:
				_blob(ci, [book, book + Vector2(side * 18.0, -4.0) * k, book + Vector2(side * 18.0, 14.0) * k, book + Vector2(0.0, 18.0) * k], Color(1.0, 0.98, 0.94))
		"boogie":
			for i in 2:
				var age := fposmod(t * 0.5 + float(i) * 0.5, 1.0)
				_text(ci, centre + Vector2(-26.0 + i * 44.0, -40.0 - age * 50.0), "♪", 26.0, Color(INK, 1.0 - age))
		"sing":   # a mic held up, notes floating off
			var mic := centre + Vector2(dir * 14.0, -4.0) * k
			ci.draw_line(mic + Vector2(dir * 4.0, 14.0) * k, mic, INK, 6.0 * k, true)
			ci.draw_circle(mic, 7.5 * k, INK, true, -1.0, true)
			ci.draw_circle(mic, 5.0 * k, Color(0.86, 0.88, 0.96), true, -1.0, true)
			for i in 2:
				var age := fposmod(t * 0.6 + float(i) * 0.5, 1.0)
				_text(ci, centre + Vector2(dir * (30.0 + age * 30.0), -44.0 - age * 50.0), "♪", 26.0, Color(INK, 1.0 - age))
		"dj":   # headphones on, a note now and then
			var r := s * 0.36
			var head := centre + Vector2(0.0, -s * 0.06)
			ci.draw_arc(head, r, PI * 1.1, PI * 1.9, 16, INK, 5.0 * k, true)
			ci.draw_arc(head, r, PI * 1.1, PI * 1.9, 16, Color(0.36, 0.32, 0.5), 2.5 * k, true)
			for side in [-1.0, 1.0]:
				var cup := head + Vector2(side * r * 0.92, -r * 0.1)
				ci.draw_circle(cup, 7.5 * k, INK, true, -1.0, true)
				ci.draw_circle(cup, 5.0 * k, Color(1.0, 0.42, 0.62), true, -1.0, true)
			var age := fposmod(t * 0.4, 1.0)
			_text(ci, centre + Vector2(-30.0, -44.0 - age * 50.0), "♫", 26.0, Color(INK, 1.0 - age))


## Wisps rising from something hot.
func _steam(ci: CanvasItem, p: Vector2, t: float, k: float) -> void:
	for i in 2:
		var age := fposmod(t * 0.6 + float(i) * 0.5, 1.0)
		var pts := PackedVector2Array()
		for j in 5:
			var u := float(j) / 4.0
			pts.append(p + Vector2(sin(u * 5.0 + t * 2.0 + i) * 4.0 + float(i) * 8.0 - 4.0, -age * 30.0 - u * 16.0) * k)
		ci.draw_polyline(pts, Color(1, 1, 1, 0.75 * (1.0 - age)), 2.5 * k, true)


# -- drawing helpers -------------------------------------------------------------

func _half_circle(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 25:
		var a := PI + PI * float(k) / 24.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, outline := true) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * float(k) / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, fill)
	if outline:
		pts.append(pts[0])
		ci.draw_polyline(pts, INK, 3.0, true)


func _sparkle(ci: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	if r < 0.5:
		return   # a spark burnt down to nothing: too small to draw, and it can't be triangulated
	var pts := PackedVector2Array()
	for k in 8:
		var a := TAU * float(k) / 8.0
		pts.append(p + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.35))
	ci.draw_colored_polygon(pts, color)


func _text(ci: CanvasItem, p: Vector2, text: String, size_px: float, color: Color) -> void:
	ci.draw_string(TSToon.hand_font(), p, TSLang.t(text), HORIZONTAL_ALIGNMENT_CENTER, -1, int(size_px), color)


# A filled shape with an ink outline.
func _blob(ci: CanvasItem, pts: Array, fill: Color, outline := true) -> void:
	var packed := PackedVector2Array(pts)
	ci.draw_colored_polygon(packed, fill)
	if outline:
		packed.append(packed[0])
		ci.draw_polyline(packed, INK, 4.0, true)


## A little inked heart centred at `c`, `r` across.
func _heart(ci: CanvasItem, c: Vector2, r: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for n in 28:
		var t := TAU * float(n) / 28.0
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * (r / 16.0))
	ci.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	ci.draw_polyline(pts, INK, 2.0, true)


# -- antics ----------------------------------------------------------------------

## Every ANTIC_GAP seconds, one ground critter in view (not busy with an antic
## or a tap's hop) starts a random antic. Ends the ones that are done.
func _pick_antic() -> void:
	for c in _crew:
		if c.has("antic") and _t - float(c["antic_at"]) >= _antic_seconds(str(c["antic"])):
			c.erase("antic")
	if _t < _next_antic or _launch_start >= 0.0:
		return
	_next_antic = _t + _antic_rng.randf_range(ANTIC_GAP.x, ANTIC_GAP.y)
	var seen := _visible_world().grow(-40.0)
	var pool: Array = []
	for c in _crew:
		var job: String = c["job"]
		if ON_SHIP.has(job) or job == "crater" or job == "stage" or c.has("antic") or c.has("hop"):
			continue
		if seen.has_point(c["centre"]):
			pool.append(c)
	if pool.is_empty():
		return
	var who: Dictionary = pool[_antic_rng.randi_range(0, pool.size() - 1)]
	var names := TSSeasons.antic_names(theme_name())
	if names.is_empty():
		names = ANTICS.keys()
	who["antic"] = names[_antic_rng.randi_range(0, names.size() - 1)]
	who["antic_at"] = _t
	_awake_until = maxf(_awake_until, _t + _antic_seconds(str(who["antic"])))   # smooth while it plays


func _antic_seconds(name: String) -> float:
	if ANTICS.has(name):
		return float(ANTICS[name])
	return TSSeasonAntics.seconds(name)


## A critter's pose during its antic, on top of its job's: returns where its
## middle goes, and sets the icon's turn and squash.
func _antic_pose(c: Dictionary, icon: TSIcon, centre: Vector2, s: float) -> Vector2:
	var since := _t - float(c["antic_at"])
	if not ANTICS.has(str(c["antic"])):
		return TSSeasonAntics.pose(str(c["antic"]), icon, centre, s, since)
	var u := clampf(since / float(ANTICS[c["antic"]]), 0.0, 1.0)
	var facing := signf(icon.scale.x) if icon.scale.x != 0.0 else 1.0
	match c["antic"]:
		"flip":   # a backflip
			centre.y -= sin(u * PI) * 90.0
			icon.rotation = -facing * u * TAU
		"sneeze":   # winds up, then ACHOO! jolts back
			if since < 0.6:
				icon.scale = Vector2(facing * (1.0 - 0.08 * since / 0.6), 1.0 + 0.15 * since / 0.6)
				icon.rotation = -facing * 0.18 * since / 0.6
			elif since < 0.85:
				centre.x -= facing * 22.0
				icon.scale = Vector2(facing * 1.22, 0.8)
				icon.rotation = facing * 0.15
			else:
				centre.x -= facing * 22.0 * (1.0 - (since - 0.85) / 0.75)
		"spin":   # spins like a top, slowing, then wobbles dizzy
			icon.rotation = since * 16.0 * maxf(1.0 - since / 1.4, 0.0)
			if since > 1.4:
				icon.rotation = sin(since * 9.0) * 0.18
		"trip":   # falls flat, lies there, hops back up
			var down := clampf(since / 0.2, 0.0, 1.0) * clampf((2.4 - since) / 0.35, 0.0, 1.0)
			icon.rotation = facing * PI * 0.5 * down
			centre.y += s * 0.22 * down
		"wave":   # bounces about, saying hi
			centre.y -= absf(sin(since * 10.0)) * 9.0
			icon.rotation = sin(since * 10.0) * 0.12
		"doze":   # nods off standing up, swaying
			icon.rotation = sin(since * 1.4) * 0.22 * minf(since, 1.0)
			icon.scale = Vector2(facing, 1.0 + sin(since * 2.4) * 0.04)
		"jelly":   # a wobbly squish
			var w := sin(since * 20.0) * 0.26 * (1.0 - u)
			icon.scale = Vector2(facing * (1.0 + w), 1.0 - w)
		"hiccup":   # little jumps, one each half second
			centre.y -= sin(fposmod(since, 0.5) / 0.5 * PI) * 22.0 * (1.0 if fposmod(since, 0.5) < 0.25 else 0.6)
		"moonwalk":   # glides backwards and back again
			centre.x -= facing * sin(u * PI) * 80.0
			centre.y -= absf(sin(since * 12.0)) * 3.0
			icon.rotation = -facing * 0.08
		"puff":   # swells up, holding its breath, then lets it go
			var big := sin(minf(u / 0.75, 1.0) * PI * 0.5) * 0.45 if u < 0.75 else 0.45 * (1.0 - (u - 0.75) / 0.25)
			icon.scale = Vector2(facing * (1.0 + big), 1.0 + big)
			icon.rotation = sin(since * 30.0) * 0.03 * big
	return centre


## What the antics say and show over the critters: a bubble (ACHOO!, hi!, hic!,
## z z z), dizzy stars, a sneeze's spray.
func _draw_antics(ci: CanvasItem) -> void:
	for c in _crew:
		if not c.has("antic"):
			continue
		var since := _t - float(c["antic_at"])
		var s: float = c["size"]
		var head: Vector2 = c["centre"] + Vector2(0.0, -s * 0.62)
		var feet: Vector2 = c["centre"] + Vector2(0.0, s * 0.45)
		var facing := signf((c["icon"] as TSIcon).scale.x)
		if not ANTICS.has(str(c["antic"])):
			TSSeasonAntics.draw(self, ci, str(c["antic"]), c["centre"], head, since)
			continue
		var u := since / float(ANTICS[c["antic"]])
		match c["antic"]:
			"flip":
				if u > 0.85:   # lands in a little cloud, with a twinkle
					_dust(ci, feet, (u - 0.85) / 0.15, s)
				if u > 0.4 and u < 0.7:
					_sparkle(ci, head + Vector2(-facing * 30.0, -10.0), 8.0, BUTTER)
			"sneeze":
				if since > 0.45 and since < 0.6:   # the wind-up: a sniffle
					_text(ci, head + Vector2(facing * 26.0, -4.0), "a-a-", 20.0, INK)
				if since > 0.6:
					_say(ci, head + Vector2(facing * 38.0, -16.0), "ACHOO!", 26, since - 0.6)
					for k in 6:
						var a := float(k) * 0.3 - 0.75
						var d := (since - 0.6) * 170.0
						ci.draw_circle(c["centre"] + Vector2(facing * (s * 0.4 + d), d * a * 0.45), maxf(7.0 - (since - 0.6) * 5.0, 1.0), Color(0.85, 0.95, 1.0, 0.9 - (since - 0.6) * 0.5), true, -1.0, true)
			"spin":
				if since > 1.2:
					for k in 3:
						var a := since * 4.0 + float(k) * TAU / 3.0
						_sparkle(ci, head + Vector2(cos(a) * 28.0, sin(a) * 9.0 - 6.0), 9.0 + sin(a) * 2.0, BUTTER)
				elif since > 0.2:   # whoosh lines while it spins
					for k in 2:
						var y: float = c["centre"].y - s * 0.1 + float(k) * s * 0.25
						ci.draw_arc(Vector2(c["centre"].x, y), s * 0.55, -0.5 + since * 9.0 + float(k), 0.4 + since * 9.0 + float(k), 8, Color(INK, 0.5), 3.0, true)
			"trip":
				if since > 0.12 and since < 0.7:
					_dust(ci, feet + Vector2(facing * s * 0.25, 0.0), (since - 0.12) / 0.58, s)
				if since > 0.3 and since < 2.0:
					_say(ci, head + Vector2(0.0, s * 0.2), "oof!", 22, since - 0.3)
					for k in 3:   # little stars where it bonked
						var a := since * 5.0 + float(k) * TAU / 3.0
						_sparkle(ci, c["centre"] + Vector2(facing * s * 0.45 + cos(a) * 14.0, -s * 0.05 + sin(a) * 6.0), 6.0, BUTTER)
			"wave":
				_say(ci, head + Vector2(0.0, -6.0), "hi!", 26, since)
				if fposmod(since, 0.8) < 0.5:
					_heart(ci, head + Vector2(facing * 34.0, -20.0 - fposmod(since, 0.8) * 40.0), 7.0, Color(Color(1.0, 0.55, 0.7), 1.0 - fposmod(since, 0.8) * 2.0))
			"doze":
				for k in 3:
					var age := fposmod(since * 0.7 + float(k) / 3.0, 1.0)
					_text(ci, head + Vector2(18.0 + age * 26.0 + sin(age * 7.0) * 5.0, -age * 50.0), "z", 18.0 + age * 14.0, Color(INK, 1.0 - age))
				# a snot bubble swelling and shrinking
				var bub := 5.0 + (sin(since * 2.4) * 0.5 + 0.5) * 7.0
				var nose: Vector2 = c["centre"] + Vector2(facing * s * 0.16, -s * 0.02)
				ci.draw_circle(nose + Vector2(facing * bub, 0.0), bub, Color(0.8, 0.92, 1.0, 0.65), true, -1.0, true)
				ci.draw_arc(nose + Vector2(facing * bub, 0.0), bub, 0.0, TAU, 16, Color(INK, 0.5), 1.5, true)
			"jelly":
				if since < 0.5:
					_sparkle(ci, head + Vector2(facing * 24.0, 0.0), 7.0 * (1.0 - since * 2.0) + 2.0, Color(1.0, 0.55, 0.7))
			"hiccup":
				var beat := fposmod(since, 0.5)
				if beat < 0.3:
					_say(ci, head + Vector2(facing * 28.0, -8.0), "hic!", 22, beat)
				if beat < 0.2:
					ci.draw_circle(head + Vector2(-facing * 14.0, -2.0 - beat * 60.0), 4.0, Color(0.85, 0.95, 1.0, 0.8), true, -1.0, true)
			"moonwalk":
				for k in 2:   # notes floating up behind it
					var age := fposmod(since * 0.8 + float(k) * 0.5, 1.0)
					_note(ci, head + Vector2(-facing * (20.0 + age * 18.0), 6.0 - age * 46.0), Color(INK, 1.0 - age))
				if fposmod(since, 0.4) < 0.25:
					_dust(ci, feet, fposmod(since, 0.4) / 0.25, s * 0.7)
			"puff":
				if u > 0.3 and u < 0.75:   # rosy, about to burst
					for side in [-1.0, 1.0]:
						ci.draw_circle(c["centre"] + Vector2(side * s * 0.24, s * 0.05), s * 0.07, Color(1.0, 0.5, 0.55, 0.45), true, -1.0, true)
				if u > 0.75:
					_say(ci, head + Vector2(0.0, -s * 0.2), "pfff", 22, since - float(ANTICS["puff"]) * 0.75)
					for k in 4:   # the air rushing out
						var d := (u - 0.75) / 0.25
						ci.draw_line(c["centre"] + Vector2(facing * (s * 0.35 + d * 30.0), -10.0 + float(k) * 7.0), c["centre"] + Vector2(facing * (s * 0.35 + d * 30.0 + 16.0), -10.0 + float(k) * 7.0), Color(INK, 0.6 * (1.0 - d)), 2.5, true)


## A puff of dust kicked up at `at`, `age` 0..1 through it.
func _dust(ci: CanvasItem, at: Vector2, age: float, s: float) -> void:
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := at + Vector2(side * (s * 0.12 + age * s * (0.25 + 0.1 * float(k))), -age * s * (0.08 + 0.05 * float(k)))
		ci.draw_circle(p, s * (0.06 + 0.05 * age) , Color(0.96, 0.92, 0.86, 0.85 * (1.0 - age)), true, -1.0, true)


func _note(ci: CanvasItem, at: Vector2, colour: Color) -> void:
	ci.draw_set_transform(at, -0.3, Vector2(1.0, 0.75))
	ci.draw_circle(Vector2.ZERO, 6.0, colour, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_line(at + Vector2(5.0, -1.0), at + Vector2(5.0, -22.0), colour, 2.5, true)
	ci.draw_line(at + Vector2(5.0, -22.0), at + Vector2(13.0, -16.0), colour, 2.5, true)


## A little speech bubble with `text`, its middle at `at`. It pops in over
## its first moments (`age` seconds since it showed), wobbling a little.
func _say(ci: CanvasItem, at: Vector2, text: String, size_px: int, age := 1.0) -> void:
	var pop := 1.0
	if age < 0.18:
		pop = 0.3 + 0.9 * sin(age / 0.18 * PI * 0.5) + 0.0
	elif age < 0.3:
		pop = 1.2 - 0.2 * (age - 0.18) / 0.12
	ci.draw_set_transform(at, sin(_t * 6.0) * 0.04, Vector2.ONE * pop)
	text = TSLang.t(text)
	var font := TSToon.hand_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var box := Rect2(-Vector2(w * 0.5 + 11.0, size_px * 0.6 + 7.0), Vector2(w + 22.0, size_px + 12.0))
	var tail := PackedVector2Array([Vector2(-7.0, box.end.y - 2.0), Vector2(7.0, box.end.y - 2.0), Vector2(0.0, box.end.y + 10.0)])
	ci.draw_colored_polygon(tail, Color(1.0, 0.99, 0.95))
	ci.draw_polyline(PackedVector2Array([tail[0], tail[2], tail[1]]), INK, 2.5, true)
	_round_rect(ci, box, 13.0, Color(1.0, 0.99, 0.95), INK)
	ci.draw_rect(Rect2(Vector2(-6.0, box.end.y - 4.0), Vector2(12.0, 4.0)), Color(1.0, 0.99, 0.95))   # the tail joins the bubble
	ci.draw_string(font, Vector2(-w * 0.5, box.end.y - 10.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, INK)
	ci.draw_set_transform(Vector2.ZERO)


## The fuel line: a pipe along the ground from the fuel tank to the ship's
## tail, clamped down here and there, a valve wheel by the tank, and fuel
## pulsing along it once there's some in the tank. Not on the launch pad,
## which has its own hose (_draw_pad).
func _draw_fuel_line(ci: Control) -> void:
	if not _tank_up() or _stage == 2:
		return
	var k := _depth_scale(FUEL_TANK.y)
	var a := FUEL_TANK + Vector2(44.0, -6.0) * k
	var b := _ship_at + Vector2(-172.0, -28.0)
	var mid := a.lerp(b, 0.5) + Vector2(-20.0, 18.0)
	var pts := PackedVector2Array()
	for n in 25:
		var u := float(n) / 24.0
		pts.append(a.lerp(mid, u).lerp(mid.lerp(b, u), u))
	ci.draw_polyline(pts, SHADOW, 16.0 * k, true)
	ci.draw_polyline(pts, INK, 13.0 * k, true)
	ci.draw_polyline(pts, Color(0.8, 0.8, 0.88), 8.0 * k, true)
	var shine := PackedVector2Array()
	for p in pts:
		shine.append(p + Vector2(0.0, -2.0) * k)
	ci.draw_polyline(shine, Color(1, 1, 1, 0.7), 2.5 * k, true)
	# clamps holding it down
	for n in [6, 12, 18]:
		var p: Vector2 = pts[n]
		var along: Vector2 = (pts[n + 1] - pts[n - 1]).normalized()
		var across := along.orthogonal() * 9.0 * k
		ci.draw_line(p - across, p + across, INK, 7.0 * k, true)
		ci.draw_line(p - across * 0.8, p + across * 0.8, Color(0.62, 0.6, 0.72), 3.5 * k, true)
	# fuel pulsing along to the ship
	if TSExpeditions.fuel_fraction() > 0.0:
		for i in 4:
			var u := fposmod(_t * 0.25 + i * 0.25, 1.0)
			var at := pts[int(u * 23.0)].lerp(pts[int(u * 23.0) + 1], fposmod(u * 23.0, 1.0))
			ci.draw_circle(at, 3.2 * k, FUEL, true, -1.0, true)
	# where it goes into the ship: a socket
	ci.draw_circle(b, 10.0 * k, INK, true, -1.0, true)
	ci.draw_circle(b, 6.5 * k, Color(0.7, 0.7, 0.8), true, -1.0, true)
	# the valve wheel by the tank
	var v := pts[2] + Vector2(0.0, -12.0) * k
	ci.draw_line(pts[2], v, INK, 5.0 * k, true)
	ci.draw_arc(v, 9.0 * k, 0.0, TAU, 16, INK, 6.0 * k, true)
	ci.draw_arc(v, 9.0 * k, 0.0, TAU, 16, Color(1.0, 0.45, 0.5), 3.0 * k, true)
	for s in 2:
		var d := Vector2.RIGHT.rotated(s * PI * 0.5) * 9.0 * k
		ci.draw_line(v - d, v + d, INK, 2.5 * k, true)
