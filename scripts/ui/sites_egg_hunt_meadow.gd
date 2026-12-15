class_name TSSitesEggHunt
extends RefCounted

## Egg Hunt camp: burrows, tulips and painted eggs. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "meadow",
	"wall": Color(0.990, 0.950, 0.900),
	"roof": Color(0.980, 0.620, 0.740),
	"accent": Color(0.550, 0.820, 0.450),
	"trim": Color(0.990, 0.860, 0.450),
	"dark": Color(0.450, 0.320, 0.280),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Bonfire Nest", ["Cold Ashes", "Little Fire", "Stone Ring", "Egg Pot", "Pastel Fire"]],
	TSProfile.CAMP_TENT: ["Burrow House", ["Dirt Mound", "Burrow", "Round Door", "Flower Crown", "Cozy Burrow"]],
	TSProfile.CAMP_BENCH: ["Egg Bench", ["Loose Planks", "Bench", "Paint Pots", "Drying Rack", "Ribbon Awning"]],
	TSProfile.CAMP_GARDEN: ["Tulip Field", ["Bare Dirt", "Sprouts", "Tulips", "Painted Eggs", "Flower Crown"]],
	TSProfile.CAMP_WELL: ["Dew Well", ["Pile of Stones", "Stone Well", "Roof and Bucket", "Petal Sparkles", "Tulip Boxes"]],
	TSProfile.CAMP_LOOKOUT: ["Bunny Lookout", ["Pile of Logs", "Platform", "Ladder and Rail", "Ear Flag", "Ribbon Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Egg Hammock", ["Tangled Rope", "Hammock", "Pillow", "Egg Shade", "Ribbon Lights"]],
	TSProfile.CAMP_PICNIC: ["Picnic Basket Table", ["Fallen Log", "Log Seat", "Picnic Table", "Checked Cloth", "Egg Feast"]],
	TSProfile.CAMP_CLOTHESLINE: ["Ribbon Line", ["Loose Line", "Line", "Ribbons", "Bows", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Egg Mailbox", ["Dented Can", "Mailbox", "Pastel Paint", "Flag Up", "Egg Parcels"]],
	TSProfile.CAMP_WINDMILL: ["Tulip Mill", ["Broken Blades", "Spinning", "Petal Sails", "Little Door", "Flower Boxes"]],
	TSProfile.CAMP_DOCK: ["Lily Rowboat", ["Driftwood", "Little Dock", "Rowboat", "Lantern Post", "Duck Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Egg Roll Run", ["Rope and Plank", "Swing", "Twin Swings", "Egg Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Blossom Tree", ["Bare Tree", "Platform", "Little House", "Rope Ladder", "Flower Swing"]],
	TSProfile.CAMP_STALL: ["Candy Basket Stand", ["Crates", "Stand", "Pastel Awning", "Candy Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Egg Painting Studio", ["Glass Shards", "Frame", "Glass Panes", "Painted Eggs", "Ribbon Bloom"]],
	TSProfile.CAMP_SPRING: ["Jelly Pool", ["Puddle", "Stone Pool", "Pastel Steam", "Jelly Duck", "Tulip Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Basket Dome", ["Rubble", "Round Base", "Dome", "Basket", "Ribbon Banner"]],
	TSProfile.CAMP_OVEN: ["Hot Cross Bakery", ["Clay Lump", "Clay Oven", "Chimney", "Hot Cross Buns", "Egg Pies"]],
	TSProfile.CAMP_STATUE: ["Giant Golden Egg", ["Big Rock", "Rough Egg", "Golden Egg", "Pedestal", "Ribbon Egg"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

