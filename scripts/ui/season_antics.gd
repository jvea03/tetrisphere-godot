class_name TSSeasonAntics
extends RefCounted

## Per-season antics named by a pack. The ten global ones stay in
## TSShipScene.ANTICS. A pack lists names; anything here is played instead of
## that global list. Pose is one of a few beats (hop, spin, wobble, toss,
## glide, puff). The bubble and the little prop are what make it the season's.


const SPECS := {
	"clover_toss": {"s": 1.6, "pose": "toss", "say": "lucky!", "prop": "clover"},
	"rainbow_slide": {"s": 1.8, "pose": "glide", "say": "whee!", "prop": "rainbow"},
	"jig": {"s": 1.6, "pose": "hop", "say": "jig!", "prop": "clover"},
	"egg_roll": {"s": 1.8, "pose": "glide", "say": "roll!", "prop": "egg"},
	"bunny_hop": {"s": 1.4, "pose": "hop", "say": "hop!", "prop": "egg"},
	"paint_egg": {"s": 2.0, "pose": "wobble", "say": "paint!", "prop": "egg"},
	"vine_swing": {"s": 1.8, "pose": "glide", "say": "whee!", "prop": "leaf"},
	"sprinkle": {"s": 1.6, "pose": "toss", "say": "splash", "prop": "drop"},
	"bird_whistle": {"s": 1.6, "pose": "hop", "say": "tweet!", "prop": "note"},
	"cannonball": {"s": 1.5, "pose": "hop", "say": "splash!", "prop": "drop"},
	"sandcastle": {"s": 2.0, "pose": "wobble", "say": "stomp!", "prop": "castle"},
	"surf": {"s": 1.8, "pose": "glide", "say": "surf!", "prop": "board"},
	"juggle": {"s": 2.0, "pose": "toss", "say": "ta-da!", "prop": "ball"},
	"ring_toss": {"s": 1.6, "pose": "toss", "say": "ring!", "prop": "ring"},
	"cotton_puff": {"s": 1.6, "pose": "puff", "say": "puff!", "prop": "puff"},
	"bone_dig": {"s": 1.8, "pose": "wobble", "say": "dig!", "prop": "bone"},
	"roar": {"s": 1.4, "pose": "hop", "say": "roar!", "prop": "bone"},
	"fossil_brush": {"s": 1.8, "pose": "wobble", "say": "brush", "prop": "bone"},
	"raise_hand": {"s": 1.4, "pose": "hop", "say": "ooh!", "prop": "star"},
	"plane_throw": {"s": 1.6, "pose": "toss", "say": "fly!", "prop": "plane"},
	"pencil_twirl": {"s": 1.6, "pose": "spin", "say": "twirl", "prop": "pencil"},
	"treasure_dig": {"s": 1.8, "pose": "wobble", "say": "gold!", "prop": "coin"},
	"parrot_salute": {"s": 1.5, "pose": "hop", "say": "ahoy!", "prop": "note"},
	"plank_wobble": {"s": 1.8, "pose": "wobble", "say": "whoa!", "prop": "board"},
	"boo": {"s": 1.4, "pose": "hop", "say": "boo!", "prop": "ghost"},
	"pumpkin_carry": {"s": 1.8, "pose": "glide", "say": "heavy", "prop": "pumpkin"},
	"ghost_wobble": {"s": 1.6, "pose": "wobble", "say": "oooo", "prop": "ghost"},
	"pie_sniff": {"s": 1.6, "pose": "wobble", "say": "mmm!", "prop": "pie"},
	"turkey_waddle": {"s": 1.8, "pose": "glide", "say": "gobble", "prop": "pie"},
	"cheers_toast": {"s": 1.5, "pose": "hop", "say": "cheers!", "prop": "glass"},
	"snow_angel": {"s": 2.0, "pose": "wobble", "say": "angel", "prop": "snow"},
	"gift_wrap": {"s": 1.8, "pose": "spin", "say": "wrap!", "prop": "gift"},
	"cane_twirl": {"s": 1.6, "pose": "spin", "say": "twirl", "prop": "cane"},
	"confetti_pop": {"s": 1.4, "pose": "puff", "say": "pop!", "prop": "confetti"},
	"countdown": {"s": 1.6, "pose": "hop", "say": "ten!", "prop": "star"},
	"glass_clink": {"s": 1.4, "pose": "hop", "say": "clink!", "prop": "glass"},
}


static func has(name: String) -> bool:
	return SPECS.has(name)


static func seconds(name: String) -> float:
	return float((SPECS.get(name, {}) as Dictionary).get("s", 1.6))


## Moves the critter and turns its icon. Returns the centre to draw it at.
static func pose(name: String, icon: TSIcon, centre: Vector2, s: float, since: float) -> Vector2:
	var spec: Dictionary = SPECS.get(name, {})
	var dur := float(spec.get("s", 1.6))
	var u := clampf(since / dur, 0.0, 1.0)
	var facing := signf(icon.scale.x) if icon.scale.x != 0.0 else 1.0
	match str(spec.get("pose", "hop")):
		"spin":
			icon.rotation = since * 8.0
			centre.y -= sin(u * PI) * 10.0
		"wobble":
			icon.rotation = sin(since * 8.0) * 0.25
			icon.scale = Vector2(facing * (1.0 + sin(since * 10.0) * 0.08), 1.0 - sin(since * 10.0) * 0.06)
		"toss":
			centre.y -= sin(fposmod(since, 0.5) / 0.5 * PI) * 28.0
			icon.rotation = facing * sin(since * 8.0) * 0.15
		"glide":
			centre.x += facing * sin(u * PI) * 50.0
			centre.y -= sin(u * PI) * 16.0
			icon.rotation = facing * 0.12
		"puff":
			var big := sin(clampf(u / 0.7, 0.0, 1.0) * PI) * 0.35
			icon.scale = Vector2(facing * (1.0 + big), 1.0 + big)
		_:
			centre.y -= absf(sin(since * 10.0)) * (18.0 + s * 0.05)
			icon.rotation = sin(since * 10.0) * 0.12
	return centre


static func draw(s: TSShipScene, ci: CanvasItem, name: String, centre: Vector2, head: Vector2, since: float) -> void:
	var spec: Dictionary = SPECS.get(name, {})
	var say := str(spec.get("say", ""))
	if say != "":
		s._say(ci, head + Vector2(0, -8), say, 22, since)
	var prop := str(spec.get("prop", ""))
	var at := head + Vector2(sin(since * 6.0) * 26.0, -18.0 - absf(sin(since * 4.0)) * 16.0)
	var col := Color(0.95, 0.78, 0.35)
	match prop:
		"clover":
			TSSeasonFx.draw_fall(ci, at, 14.0, since, Color(0.2, 0.65, 0.35), "clover")
		"rainbow":
			ci.draw_arc(at, 22.0, PI, TAU, 12, Color(0.95, 0.4, 0.4), 3.0, true)
			ci.draw_arc(at + Vector2(0, 4), 16.0, PI, TAU, 10, Color(0.95, 0.8, 0.3), 3.0, true)
		"egg":
			s._ellipse(ci, at, 10.0, 14.0, Color(0.98, 0.75, 0.82))
		"leaf":
			TSSeasonFx.draw_fall(ci, at, 12.0, since, Color(0.25, 0.6, 0.3), "leaf")
		"drop":
			ci.draw_circle(at, 6.0, Color(0.55, 0.8, 0.95), true, -1.0, true)
		"note":
			s._note(ci, at, TSSites.INK)
		"castle":
			s._box(ci, Rect2(at + Vector2(-12, -8), Vector2(24, 14)), Color(0.92, 0.8, 0.5))
		"board":
			s._blob(ci, [at + Vector2(-16, 4), at + Vector2(16, 0), at + Vector2(12, -8), at + Vector2(-12, -4)], Color(0.95, 0.55, 0.35))
		"ball":
			ci.draw_circle(at, 8.0, Color(0.9, 0.3, 0.35), true, -1.0, true)
		"ring":
			ci.draw_arc(at, 8.0, 0.0, TAU, 12, col, 3.0, true)
		"puff":
			ci.draw_circle(at, 10.0 + sin(since * 8.0) * 3.0, Color(0.98, 0.75, 0.85, 0.85), true, -1.0, true)
		"bone":
			s._ellipse(ci, at, 14.0, 5.0, Color(0.95, 0.92, 0.84))
		"star":
			TSSites.star(ci, at, 8.0, col)
		"plane":
			TSSeasonFx.draw_fall(ci, at, 14.0, since, Color(0.95, 0.95, 0.9), "plane")
		"pencil":
			s._box(ci, Rect2(at + Vector2(-3, -14), Vector2(6, 22)), col)
		"coin":
			ci.draw_circle(at, 8.0, col, true, -1.0, true)
		"ghost":
			s._blob(ci, [at + Vector2(-10, 8), at + Vector2(10, 8), at + Vector2(10, -4), at + Vector2(0, -14), at + Vector2(-10, -4)], Color(0.95, 0.95, 1.0))
		"pumpkin":
			s._ellipse(ci, at, 12.0, 10.0, Color(0.95, 0.5, 0.15))
		"pie":
			s._ellipse(ci, at, 12.0, 6.0, Color(0.85, 0.5, 0.25))
		"glass":
			s._blob(ci, [at + Vector2(-5, -8), at + Vector2(5, -8), at + Vector2(3, 6), at + Vector2(-3, 6)], Color(0.95, 0.85, 0.4, 0.85), false)
		"snow":
			ci.draw_circle(at, 7.0, Color(1, 1, 1), true, -1.0, true)
		"gift":
			s._box(ci, Rect2(at + Vector2(-8, -6), Vector2(16, 12)), Color(0.85, 0.25, 0.3))
		"cane":
			ci.draw_line(at + Vector2(0, 8), at + Vector2(0, -10), Color(1, 1, 1), 4.0, true)
			ci.draw_arc(at + Vector2(4, -10), 6.0, PI, TAU, 8, Color(0.9, 0.25, 0.3), 4.0, true)
		"confetti":
			TSSeasonFx.draw_fall(ci, at, 10.0, since, Color(0.95, 0.45, 0.6), "confetti")
			TSSeasonFx.draw_fall(ci, at + Vector2(10, 6), 8.0, since + 1.0, col, "confetti")
