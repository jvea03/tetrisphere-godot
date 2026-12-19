class_name TSSitesLuckyClover
extends RefCounted

## Lucky Clover camp: mushroom roofs, clover scatter and a pot of gold. Colours live in SPEC so a later art pass can restyle the kit drawings.

const SPEC := {
	"style": "clover",
	"wall": Color(0.960, 0.940, 0.860),
	"roof": Color(0.840, 0.220, 0.280),
	"accent": Color(0.180, 0.620, 0.360),
	"trim": Color(0.980, 0.820, 0.280),
	"dark": Color(0.340, 0.260, 0.200),
}

const ROWS := {
	TSProfile.CAMP_FIRE: ["Lucky Hearth", ["Cold Ashes", "Little Fire", "Stone Ring", "Clover Pot", "Rainbow Fire"]],
	TSProfile.CAMP_TENT: ["Mushroom Cottage", ["Torn Cap", "Sprout", "Red Cap", "Round Door", "Fairy Ring"]],
	TSProfile.CAMP_BENCH: ["Coin Bench", ["Loose Planks", "Bench", "Coin Rack", "Counting Lamp", "Gold Awning"]],
	TSProfile.CAMP_GARDEN: ["Clover Patch", ["Bare Dirt", "Sprouts", "Clover", "Four-Leaf", "Rainbow Blooms"]],
	TSProfile.CAMP_WELL: ["Wishing Pond", ["Muddy Stones", "Stone Rim", "Still Water", "Coin Sparkles", "Rainbow Rim"]],
	TSProfile.CAMP_LOOKOUT: ["Rainbow Tower", ["Pile of Logs", "Platform", "Ladder", "Arch", "Rainbow Flag"]],
	TSProfile.CAMP_HAMMOCK: ["Nap Toadstool", ["Tangled Rope", "Toadstool Seat", "Moss Pillow", "Shade Cap", "Fairy Lights"]],
	TSProfile.CAMP_PICNIC: ["Clover Table", ["Fallen Log", "Log Seat", "Clover Table", "Green Cloth", "Gold Spread"]],
	TSProfile.CAMP_CLOTHESLINE: ["Charm Line", ["Loose Line", "Line", "Charms", "Ribbons", "Bunting"]],
	TSProfile.CAMP_MAILBOX: ["Wish Mailbox", ["Dented Can", "Mailbox", "Green Paint", "Flag Up", "Gold Letters"]],
	TSProfile.CAMP_WINDMILL: ["Clover Mill", ["Broken Blades", "Spinning", "Green Sails", "Little Door", "Gold Vane"]],
	TSProfile.CAMP_DOCK: ["Lily Dock", ["Driftwood", "Little Dock", "Lily Pad", "Lantern", "Gold Duck"]],
	TSProfile.CAMP_PLAYGROUND: ["Rainbow Slide", ["Rope and Plank", "Swing", "Twin Swings", "Rainbow Slide", "Seesaw"]],
	TSProfile.CAMP_TREEHOUSE: ["Toadstool House", ["Bare Stump", "Platform", "Mushroom House", "Rope Ladder", "Swing"]],
	TSProfile.CAMP_STALL: ["Gold Coin Stand", ["Crates", "Stand", "Striped Awning", "Coin Baskets", "Bell and Sign"]],
	TSProfile.CAMP_GREENHOUSE: ["Shamrock House", ["Glass Shards", "Frame", "Glass Panes", "Clover Pots", "Gold Bloom"]],
	TSProfile.CAMP_SPRING: ["Coin Spring", ["Puddle", "Stone Pool", "Sparkle Steam", "Gold Duck", "Clover Fence"]],
	TSProfile.CAMP_OBSERVATORY: ["Rainbow Arch", ["Rubble", "Round Base", "Arch", "Prism", "Star Banner"]],
	TSProfile.CAMP_OVEN: ["Gold Oven", ["Clay Lump", "Clay Oven", "Chimney", "Soda Bread", "Gold Pies"]],
	TSProfile.CAMP_STATUE: ["Pot of Gold", ["Big Rock", "Rough Pot", "Gold Pot", "Pedestal", "Rainbow Pot"]],
}


static func draw(s: TSShipScene, ci: CanvasItem, part: int, lv: int) -> void:
	TSSitesKit.draw(s, ci, part, lv, SPEC)


static func icon(ic: TSIcon, part: int, broken: bool) -> void:
	TSSitesKit.icon(ic, part, broken, SPEC)

