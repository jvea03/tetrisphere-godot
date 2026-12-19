class_name TSSitesDino
extends RefCounted

## Dino Dig camp: stone, ferns and a skeleton going up in stages. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "dino",
	"wall": Color(0.720, 0.500, 0.320),
	"roof": Color(0.550, 0.280, 0.180),
	"accent": Color(0.400, 0.620, 0.280),
	"trim": Color(0.920, 0.620, 0.220),
	"dark": Color(0.320, 0.200, 0.140),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Lava Hearth", ["Cold Ashes", "Embers", "Stone Ring", "Bone Pot", "Lava Fire"]],
	TSProfile.CAMP_TENT: ["Cave Dwelling", ["Rock Pile", "Cave Mouth", "Hide Door", "Fern Flag", "Painted Cave"]],
	TSProfile.CAMP_BENCH: ["Fossil Bench", ["Loose Planks", "Bench", "Bone Rack", "Lantern", "Hide Awning"]],
	TSProfile.CAMP_GARDEN: ["Fern Grove", ["Bare Dust", "Shoots", "Ferns", "Cycads", "Amber Blooms"]],
	TSProfile.CAMP_WELL: ["Mud Bath", ["Dry Mud", "Stone Pool", "Warm Mud", "Bubbles", "Bone Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Volcano Watch", ["Pile of Rocks", "Platform", "Ladder", "Roof", "Smoke Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Hide Hammock", ["Tangled Hide", "Hammock", "Fern Pillow", "Shade", "Amber Lights"]],
	TSProfile.CAMP_PICNIC: ["Bone Table", ["Fallen Log", "Log Seat", "Stone Table", "Fern Cloth", "Fruit Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Fossil Line", ["Loose Line", "Line", "Bones", "Ferns", "Amber Garland"]],
	TSProfile.CAMP_MAILBOX: ["Dig Mailbox", ["Dented Can", "Mailbox", "Dust Paint", "Flag Up", "Fossil Crates"]],
	TSProfile.CAMP_WINDMILL: ["Fern Mill", ["Broken Blades", "Spinning", "Fern Sails", "Little Door", "Bone Boxes"]],
	TSProfile.CAMP_DOCK: ["Tar Dock", ["Driftwood", "Little Dock", "Log Boat", "Lantern", "Amber Float"]],
	TSProfile.CAMP_PLAYGROUND: ["Bone Slide", ["Rope and Plank", "Swing", "Twin Swings", "Bone Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Nest Tree", ["Bare Trunk", "Platform", "Nest House", "Vine Ladder", "Swing"]],
	TSProfile.CAMP_STALL: ["Dig Stand", ["Crates", "Stand", "Hide Awning", "Fossil Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Fern House", ["Glass Shards", "Frame", "Glass Panes", "Fern Pots", "Amber Bloom"]],
	TSProfile.CAMP_SPRING: ["Geyser", ["Puddle", "Stone Pool", "Steam", "Mud Duck", "Bone Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Amber Dome", ["Rubble", "Round Base", "Dome", "Scope", "Bone Banner"]],
	TSProfile.CAMP_OVEN: ["Lava Oven", ["Clay Lump", "Stone Oven", "Chimney", "Roast Ferns", "Pie Shelf"]],
	TSProfile.CAMP_STATUE: ["T-Rex Skeleton", ["Big Rock", "Loose Bones", "Ribcage", "Pedestal", "Standing Rex"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

