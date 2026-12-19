class_name TSSitesSunny
extends RefCounted

## Sunny Shores camp: cabanas, palms and shells. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "beach",
	"wall": Color(0.980, 0.900, 0.700),
	"roof": Color(0.200, 0.620, 0.720),
	"accent": Color(0.950, 0.550, 0.350),
	"trim": Color(0.980, 0.950, 0.850),
	"dark": Color(0.550, 0.400, 0.280),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Beach Bonfire", ["Cold Ashes", "Little Fire", "Stone Ring", "Shell Pot", "Driftwood Fire"]],
	TSProfile.CAMP_TENT: ["Beach Cabana", ["Torn Sail", "Cabana", "Shell Flag", "String Lights", "Palm Cabana"]],
	TSProfile.CAMP_BENCH: ["Surf Bench", ["Loose Planks", "Bench", "Board Rack", "Lantern", "Stripe Awning"]],
	TSProfile.CAMP_GARDEN: ["Dune Garden", ["Bare Sand", "Shoots", "Beach Grass", "Shells", "Hibiscus"]],
	TSProfile.CAMP_WELL: ["Tide Pool", ["Wet Stones", "Rock Pool", "Clear Water", "Starfish", "Shell Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Lighthouse", ["Pile of Stones", "Base", "Tower", "Lamp Room", "Beacon"]],
	TSProfile.CAMP_HAMMOCK: ["Palm Hammock", ["Tangled Rope", "Hammock", "Pillow", "Palm Shade", "Shell Lights"]],
	TSProfile.CAMP_PICNIC: ["Beach Picnic", ["Drift Log", "Log Seat", "Picnic Table", "Stripe Cloth", "Fruit Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Towel Line", ["Loose Line", "Line", "Towels", "Swimsuits", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Bottle Mailbox", ["Dented Can", "Mailbox", "Sea Paint", "Flag Up", "Bottled Notes"]],
	TSProfile.CAMP_WINDMILL: ["Sail Mill", ["Broken Sails", "Spinning", "Stripe Sails", "Little Door", "Shell Boxes"]],
	TSProfile.CAMP_DOCK: ["Surf Shack", ["Driftwood", "Little Dock", "Surfboards", "Lantern Post", "Buoy"]],
	TSProfile.CAMP_PLAYGROUND: ["Beach Volleyball", ["Rope and Plank", "Net", "Twin Nets", "Sand Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Palm House", ["Bare Palm", "Platform", "Little House", "Rope Ladder", "Swing"]],
	TSProfile.CAMP_STALL: ["Smoothie Stand", ["Crates", "Stand", "Stripe Awning", "Smoothies", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Shell House", ["Glass Shards", "Frame", "Glass Panes", "Succulents", "Shell Bloom"]],
	TSProfile.CAMP_SPRING: ["Lagoon", ["Puddle", "Rock Pool", "Bubbles", "Rubber Duck", "Drift Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Star Deck", ["Rubble", "Round Base", "Deck", "Telescope", "Sail Banner"]],
	TSProfile.CAMP_OVEN: ["Beach Oven", ["Sand Lump", "Clay Oven", "Chimney", "Shell Bread", "Pie Shelf"]],
	TSProfile.CAMP_STATUE: ["Sandcastle", ["Sand Heap", "Rough Castle", "Towers", "Shell Gate", "Flag Castle"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

