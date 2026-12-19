class_name TSSitesRainforest
extends RefCounted

## Rainforest camp: stilt lodges, vines and ferns. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "canopy",
	"wall": Color(0.620, 0.460, 0.300),
	"roof": Color(0.160, 0.480, 0.280),
	"accent": Color(0.350, 0.720, 0.320),
	"trim": Color(0.980, 0.860, 0.350),
	"dark": Color(0.160, 0.280, 0.180),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Jungle Hearth", ["Cold Ashes", "Little Fire", "Stone Ring", "Leaf Pot", "Firefly Fire"]],
	TSProfile.CAMP_TENT: ["Fern Tent", ["Torn Leaf", "Pitched", "Vine Flag", "Lanterns", "Canopy Tent"]],
	TSProfile.CAMP_BENCH: ["Orchid Bench", ["Loose Planks", "Bench", "Tool Rack", "Moss Lamp", "Leaf Awning"]],
	TSProfile.CAMP_GARDEN: ["Vine Garden", ["Bare Dirt", "Sprouts", "Ferns", "Orchids", "Hanging Vines"]],
	TSProfile.CAMP_WELL: ["Jungle Pool", ["Mud", "Stone Pool", "Lily Pads", "Mist", "Vine Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Canopy Lookout", ["Pile of Logs", "Platform", "Ladder", "Leaf Roof", "Parrot Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Vine Hammock", ["Tangled Vine", "Hammock", "Leaf Pillow", "Shade", "Firefly Lights"]],
	TSProfile.CAMP_PICNIC: ["Banana Leaf Table", ["Fallen Log", "Log Seat", "Leaf Table", "Fern Cloth", "Fruit Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Vine Line", ["Loose Vine", "Line", "Leaves", "Flowers", "Orchid Garland"]],
	TSProfile.CAMP_MAILBOX: ["Parrot Post", ["Hollow Log", "Mailbox", "Leaf Paint", "Flag Up", "Seed Parcels"]],
	TSProfile.CAMP_WINDMILL: ["Fern Mill", ["Broken Blades", "Spinning", "Leaf Sails", "Little Door", "Orchid Boxes"]],
	TSProfile.CAMP_DOCK: ["Rope Bridge", ["Driftwood", "Plank Bridge", "Rope Rails", "Lantern", "Vine Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Vine Swings", ["Rope and Plank", "Swing", "Twin Swings", "Vine Slide", "Log Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Canopy Lodge", ["Bare Trunk", "Platform", "Tree House", "Rope Ladder", "Tire Swing"]],
	TSProfile.CAMP_STALL: ["Fruit Stand", ["Crates", "Stand", "Leaf Awning", "Fruit Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Orchid House", ["Glass Shards", "Frame", "Glass Panes", "Orchid Pots", "Vine Bloom"]],
	TSProfile.CAMP_SPRING: ["Mist Spring", ["Puddle", "Stone Pool", "Mist", "Lily Duck", "Bamboo Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Firefly Dome", ["Rubble", "Round Base", "Dome", "Scope", "Leaf Banner"]],
	TSProfile.CAMP_OVEN: ["Banana Oven", ["Clay Lump", "Clay Oven", "Chimney", "Banana Bread", "Leaf Pies"]],
	TSProfile.CAMP_STATUE: ["Toucan Totem", ["Big Rock", "Rough Carving", "Toucan", "Pedestal", "Gold Toucan"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

