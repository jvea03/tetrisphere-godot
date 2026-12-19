class_name TSSitesPirate
extends RefCounted

## Pirate Cove camp: crooked timber, sails and a chest. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "pirate",
	"wall": Color(0.620, 0.420, 0.260),
	"roof": Color(0.720, 0.160, 0.180),
	"accent": Color(0.850, 0.720, 0.320),
	"trim": Color(0.950, 0.900, 0.800),
	"dark": Color(0.220, 0.140, 0.120),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Cannon Fire", ["Cold Ashes", "Little Fire", "Stone Ring", "Cannon", "Broadside"]],
	TSProfile.CAMP_TENT: ["Captain's Cabin", ["Torn Sail", "Cabin", "Jolly Flag", "Lanterns", "Galleon Cabin"]],
	TSProfile.CAMP_BENCH: ["Chart Bench", ["Loose Planks", "Bench", "Map Rack", "Lamp", "Sail Awning"]],
	TSProfile.CAMP_GARDEN: ["Island Garden", ["Bare Sand", "Shoots", "Palms", "Doubloons", "Treasure Blooms"]],
	TSProfile.CAMP_WELL: ["Treasure Pit", ["Sand Pit", "Timber Well", "Rope and Bucket", "Coin Sparkle", "Chest Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Crow's Nest", ["Pile of Spars", "Platform", "Ladder", "Nest", "Jolly Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Ship Hammock", ["Tangled Rope", "Hammock", "Pillow", "Sail Shade", "Lanterns"]],
	TSProfile.CAMP_PICNIC: ["Galley Table", ["Fallen Log", "Log Seat", "Galley Table", "Stripe Cloth", "Feast"]],
	TSProfile.CAMP_CLOTHESLINE: ["Signal Line", ["Loose Line", "Line", "Flags", "Bandanas", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Message Bottle", ["Dented Can", "Mailbox", "Sea Paint", "Flag Up", "Bottled Maps"]],
	TSProfile.CAMP_WINDMILL: ["Sail Mill", ["Torn Sails", "Spinning", "Stripe Sails", "Little Door", "Coin Boxes"]],
	TSProfile.CAMP_DOCK: ["Pirate Pier", ["Driftwood", "Pier", "Rowboat", "Lantern", "Duck Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Plank Swing", ["Rope and Plank", "Swing", "Twin Swings", "Slide", "Barrel Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Crow's Tree", ["Bare Trunk", "Platform", "Nest House", "Rope Ladder", "Swing"]],
	TSProfile.CAMP_STALL: ["Treasure Stand", ["Crates", "Stand", "Sail Awning", "Coin Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Map House", ["Glass Shards", "Frame", "Glass Panes", "Map Plants", "Gold Bloom"]],
	TSProfile.CAMP_SPRING: ["Lagoon Spring", ["Puddle", "Stone Pool", "Sea Steam", "Rubber Duck", "Rope Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Spyglass Dome", ["Rubble", "Round Base", "Dome", "Spyglass", "Jolly Banner"]],
	TSProfile.CAMP_OVEN: ["Galley Oven", ["Clay Lump", "Brick Oven", "Chimney", "Hardtack", "Pie Shelf"]],
	TSProfile.CAMP_STATUE: ["Treasure Chest", ["Big Rock", "Rough Chest", "Chest", "Pedestal", "Open Gold"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

