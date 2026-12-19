class_name TSSitesFair
extends RefCounted

## Summer Fair camp: striped tents, a wheel and prize stands. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "fair",
	"wall": Color(0.980, 0.900, 0.550),
	"roof": Color(0.860, 0.180, 0.280),
	"accent": Color(0.200, 0.450, 0.820),
	"trim": Color(0.980, 0.820, 0.300),
	"dark": Color(0.360, 0.180, 0.280),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Grill Fire", ["Cold Ashes", "Little Fire", "Stone Ring", "Grill", "Carnival Fire"]],
	TSProfile.CAMP_TENT: ["Stripe Tent", ["Torn Canvas", "Tent", "Pennant", "Bulbs", "Big Top"]],
	TSProfile.CAMP_BENCH: ["Prize Bench", ["Loose Planks", "Bench", "Prize Rack", "Lamp", "Stripe Awning"]],
	TSProfile.CAMP_GARDEN: ["Bunting Garden", ["Bare Dirt", "Sprouts", "Flowers", "Tickets", "Lantern Blooms"]],
	TSProfile.CAMP_WELL: ["Lemonade Well", ["Pile of Stones", "Stone Well", "Striped Roof", "Lemon Sparkle", "Ticket Ribbons"]],
	TSProfile.CAMP_LOOKOUT: ["Flagpole", ["Pile of Poles", "Platform", "Ladder", "Roof", "Fair Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Rest Tent", ["Tangled Rope", "Cot", "Pillow", "Shade", "Bulb Lights"]],
	TSProfile.CAMP_PICNIC: ["Fair Table", ["Fallen Log", "Log Seat", "Table", "Checked Cloth", "Prize Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Bunting Line", ["Loose Line", "Line", "Tickets", "Flags", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Ticket Booth", ["Crate", "Booth", "Stripes", "Flag Up", "Ticket Stack"]],
	TSProfile.CAMP_WINDMILL: ["Pinwheel Mill", ["Broken Blades", "Spinning", "Stripe Sails", "Little Door", "Bulb Boxes"]],
	TSProfile.CAMP_DOCK: ["Carnival Pier", ["Planks", "Pier", "Rowboat", "Lantern", "Duck Prize"]],
	TSProfile.CAMP_PLAYGROUND: ["Bumper Cars", ["Rope and Plank", "Car", "Two Cars", "Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Midway House", ["Bare Pole", "Platform", "Little House", "Ladder", "Prize Swing"]],
	TSProfile.CAMP_STALL: ["Ice Cream Cart", ["Crates", "Cart", "Stripe Awning", "Cones", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Prize Greenhouse", ["Glass Shards", "Frame", "Glass Panes", "Potted Prizes", "Bulb Bloom"]],
	TSProfile.CAMP_SPRING: ["Dunk Tank", ["Puddle", "Tank", "Splash", "Rubber Duck", "Stripe Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Ferris Wheel", ["Rubble", "Round Base", "Wheel", "Gondolas", "Bulb Banner"]],
	TSProfile.CAMP_OVEN: ["Funnel-Cake Oven", ["Clay Lump", "Oven", "Chimney", "Funnel Cakes", "Prize Shelf"]],
	TSProfile.CAMP_STATUE: ["Prize Teddy", ["Big Rock", "Rough Bear", "Teddy", "Pedestal", "Gold Teddy"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

