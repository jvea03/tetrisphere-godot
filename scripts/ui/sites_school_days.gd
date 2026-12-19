class_name TSSitesSchool
extends RefCounted

## School Days camp: desks, flags and paper. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "school",
	"wall": Color(0.960, 0.930, 0.840),
	"roof": Color(0.780, 0.220, 0.240),
	"accent": Color(0.280, 0.480, 0.820),
	"trim": Color(0.980, 0.820, 0.280),
	"dark": Color(0.320, 0.260, 0.240),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Campfire Class", ["Cold Ashes", "Little Fire", "Stone Ring", "Cocoa Pot", "Story Fire"]],
	TSProfile.CAMP_TENT: ["Clubhouse Tent", ["Torn Tarp", "Tent", "Pencil Flag", "Paper Lights", "Schoolhouse"]],
	TSProfile.CAMP_BENCH: ["Art Desk", ["Loose Planks", "Desk", "Crayon Rack", "Lamp", "Paper Awning"]],
	TSProfile.CAMP_GARDEN: ["Chalk Garden", ["Bare Dirt", "Sprouts", "Flowers", "Crayon Blooms", "Paper Planes"]],
	TSProfile.CAMP_WELL: ["Ink Well", ["Pile of Stones", "Stone Well", "Roof", "Ink Sparkle", "Pencil Boxes"]],
	TSProfile.CAMP_LOOKOUT: ["Flagpole", ["Pile of Poles", "Platform", "Ladder", "Roof", "School Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Reading Hammock", ["Tangled Rope", "Hammock", "Book Pillow", "Shade", "Star Lights"]],
	TSProfile.CAMP_PICNIC: ["Lunch Table", ["Fallen Log", "Log Seat", "Lunch Table", "Checked Cloth", "Lunch Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Artwork Line", ["Loose Line", "Line", "Drawings", "Stars", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Homework Box", ["Dented Can", "Mailbox", "Red Paint", "Flag Up", "Graded Papers"]],
	TSProfile.CAMP_WINDMILL: ["Pencil Mill", ["Broken Blades", "Spinning", "Paper Sails", "Little Door", "Star Boxes"]],
	TSProfile.CAMP_DOCK: ["Paper Dock", ["Driftwood", "Little Dock", "Paper Boat", "Lantern", "Duck Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Monkey Bars", ["Rope and Plank", "Bar", "Monkey Bars", "Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Book Tree", ["Bare Tree", "Platform", "Book House", "Rope Ladder", "Swing"]],
	TSProfile.CAMP_STALL: ["Lunch Cart", ["Crates", "Cart", "Stripe Awning", "Lunch Trays", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Science Lab", ["Glass Shards", "Frame", "Glass Panes", "Sprout Jars", "Star Bloom"]],
	TSProfile.CAMP_SPRING: ["Fountain Pen", ["Puddle", "Stone Pool", "Ink Steam", "Rubber Duck", "Ruler Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Science Dome", ["Rubble", "Round Base", "Dome", "Telescope", "Star Banner"]],
	TSProfile.CAMP_OVEN: ["Bake Sale Oven", ["Clay Lump", "Oven", "Chimney", "Cookies", "Pie Shelf"]],
	TSProfile.CAMP_STATUE: ["Trophy Case", ["Big Rock", "Rough Cup", "Trophy", "Pedestal", "Gold Trophy"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

