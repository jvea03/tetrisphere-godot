class_name TSSitesSpooky
extends RefCounted

## Spooky Hollow camp: crooked cottages, pumpkins and a cauldron. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "spooky",
	"wall": Color(0.450, 0.360, 0.550),
	"roof": Color(0.280, 0.160, 0.380),
	"accent": Color(0.950, 0.550, 0.180),
	"trim": Color(0.720, 0.850, 0.450),
	"dark": Color(0.160, 0.100, 0.200),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Witch Fire", ["Cold Ashes", "Green Fire", "Stone Ring", "Cauldron", "Spell Fire"]],
	TSProfile.CAMP_TENT: ["Haunted Cottage", ["Torn Shroud", "Cottage", "Crooked Chimney", "Candle", "Moon Cottage"]],
	TSProfile.CAMP_BENCH: ["Spell Bench", ["Loose Planks", "Bench", "Jar Rack", "Candle", "Web Awning"]],
	TSProfile.CAMP_GARDEN: ["Pumpkin Patch", ["Bare Dirt", "Vines", "Pumpkins", "Jack-o-Lanterns", "Moon Blooms"]],
	TSProfile.CAMP_WELL: ["Witch's Cauldron", ["Pile of Stones", "Cauldron", "Green Brew", "Bubbles", "Bat Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Bat Tower", ["Pile of Stones", "Base", "Crooked Tower", "Belfry", "Bat Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Coffin Hammock", ["Tangled Web", "Hammock", "Pillow", "Shade", "Candle Lights"]],
	TSProfile.CAMP_PICNIC: ["Midnight Table", ["Fallen Log", "Log Seat", "Table", "Purple Cloth", "Candy Feast"]],
	TSProfile.CAMP_CLOTHESLINE: ["Ghost Line", ["Loose Line", "Line", "Sheets", "Bats", "Web Garland"]],
	TSProfile.CAMP_MAILBOX: ["Tombstone Box", ["Dented Can", "Mailbox", "Purple Paint", "Flag Up", "Candy Mail"]],
	TSProfile.CAMP_WINDMILL: ["Bat Mill", ["Broken Blades", "Spinning", "Purple Sails", "Little Door", "Pumpkin Boxes"]],
	TSProfile.CAMP_DOCK: ["Fog Dock", ["Driftwood", "Little Dock", "Ghost Boat", "Lantern", "Bat Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Pumpkin Swing", ["Rope and Plank", "Swing", "Twin Swings", "Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Crooked Tree", ["Bare Tree", "Platform", "Crooked House", "Rope Ladder", "Tire Swing"]],
	TSProfile.CAMP_STALL: ["Candy Stand", ["Crates", "Stand", "Purple Awning", "Candy Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Potion House", ["Glass Shards", "Frame", "Glass Panes", "Potion Jars", "Moon Bloom"]],
	TSProfile.CAMP_SPRING: ["Fog Pool", ["Puddle", "Stone Pool", "Fog", "Ghost Duck", "Iron Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Moon Dome", ["Rubble", "Round Base", "Dome", "Telescope", "Bat Banner"]],
	TSProfile.CAMP_OVEN: ["Candy Cauldron", ["Clay Lump", "Cauldron Oven", "Chimney", "Candy", "Pie Shelf"]],
	TSProfile.CAMP_STATUE: ["Gargoyle", ["Big Rock", "Rough Beast", "Gargoyle", "Pedestal", "Moon Gargoyle"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

