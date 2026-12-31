# Season packs

A season is one JSON file in `res://seasons/`. The pass, the season number and
the theme all come from those files (`TSSeasons`). Home, the camp drawings and
the voyage still look the theme up themselves (`ship_scene.gd`, `sites_*.gd`,
`voyage.gd`); the pack only records what they use today, so a later change can
read it from here.

Seasons 1 to 4 are the seasons already in the game. Their files match the old
hard-coded calendar and reward rows, so nothing a player sees changes:

| Season | Start (UTC) | Ends | Theme | Planet |
|---|---|---|---|---|
| 1 | 2026-10-16 | 2026-12-01 | autumn | Autumn |
| 2 | 2026-12-01 | 2026-12-29 | christmas | Snowy |
| 3 | 2026-12-29 | 2027-01-26 | newyear | Starry |
| 4 | 2027-01-26 | 2027-02-23 | valentine | Sweetheart |

There is no end date on a pack. A season ends when the next one starts. Season
1 is the long one (16 Oct to 1 Dec) because season 2's start says so. Seasons
5 to 16 are the 2027 packs (Lucky Clover through Midnight Masquerade). Season
13 ends when season 14 starts on 2 Nov 2027, which is the same 28-day step as
the rest of the grid. After season 16, `default.json`'s `after_last` is
`generic`: the next seasons are "New Horizons", with no premium critters, so
the 2026 pass critters are not offered again.

`default.json` is not a season. Any field a pack leaves out is filled from it.

## Adding a season

Copy `seasons/4.json` to the next number, set `id` and `start`, and fill in
the fields below. Drop the file in `res://seasons/`. The export presets already
include `seasons/*.json`. The loader lists that folder; it also opens
`1.json`–`4.json` by name, so those four load even when a build cannot list
the folder. If a release build ever misses a new file, add its filename next
to `FALLBACK_FILES` in `scripts/meta/seasons.gd`.

Starts must be in order, one per season, at UTC midnight (`YYYY-MM-DD`). To
end a season on a day that is not 28 days later, set the *next* pack's start
to that day. Season 13 (Halloween) ending on 2 Nov 2027 is a pack whose `start`
is `"2027-11-02"`: season 13 then runs until that morning, whatever day it
began.

A returning holiday reuses that holiday's 2026 camp by setting `sites` to the
old key (`"christmas"`, `"newyear"`, `"valentine"`) even when `theme`, `planet`
and `background` are new. `"autumn"` means the original camp (`PARTS` in
`profile.gd`), which has no `sites_*.gd` drawings.

Critters and ship parts are named, never numbered. `TSSeasons` turns the names
back into the indexes the pass already stores, so a saved game is unchanged.
`name` is the line under "Season N" on the pass banner (Harvest Feast, Winter
Wonderland, Midnight Sparkle, Love in Bloom). Leave it out and the banner
shows the season number alone.

## The file

```json
{
  "id": 4,
  "theme": "valentine",
  "name": "Love in Bloom",
  "start": "2027-01-26",
  "planet": "Sweetheart",
  "background": {
    "ground": [1.0, 0.8, 0.86],
    "tint": 0.6,
    "leaves": [[1.0, 0.72, 0.82], [1.0, 0.86, 0.9], [0.98, 0.56, 0.7], [1.0, 0.95, 0.96]],
    "fall": "leaf",
    "scatter": ["crater", "pebble", "heart", "leaves", "heart", "pebble"]
  },
  "rewards": {
    "free_critters": {"15": "Rosie", "30": "Smooch"},
    "paid_critters": {"1": "Cupid", "30": "Princess"},
    "paid_parts": {"25": "Portholes"},
    "banner": "res://icons/battle_pass_banner_valentine.png"
  },
  "sites": "valentine",
  "antics": ["flip", "sneeze", "spin", "trip", "wave", "doze", "jelly", "hiccup", "moonwalk", "puff"],
  "hazard": {
    "kind": "heart",
    "name": "a giant candy heart",
    "hit": "BOINK! A candy heart hit the ship!",
    "tail": [[1.0, 0.72, 0.82], [1.0, 0.86, 0.9], [0.98, 0.56, 0.7]],
    "burst": [[1.0, 0.5, 0.66], [1.0, 0.86, 0.9], [1, 1, 1]]
  },
  "arrival": ["trees", "leaves"],
  "music": "default",
  "teams": {}
}
```

Stickers are only on seasons that have them (Christmas, today). Leave the two
sticker maps out otherwise.

| Field | Meaning | If you leave it out |
|---|---|---|
| `id` | Season number, from 1, in start order | The file is ignored |
| `theme` | The key Home, the camp and the voyage already switch on: `autumn`, `christmas`, `newyear`, `valentine` | `autumn` |
| `start` | First day, UTC midnight. The season ends at the next pack's `start` | The file is ignored |
| `planet` | The name in the voyage caption ("Welcome to the Snowy Planet!") | `New` |
| `background` | The camp's palette and layers, the same fields as `TSShipScene.THEMES`: `ground` and `leaves` are RGB colours, `tint` is how far the ground moves toward that colour, `fall` is `leaf` or `snow`, `scatter` is the clutter on the ground | The autumn palette |
| `rewards.free_critters` | Free-track critters, tier to name (`TSProfile.critter_name`) | No critters on those tiers |
| `rewards.paid_critters` | Premium-track critters, tier to name. These are pass-only until the season ends | No premium critters |
| `rewards.paid_parts` | Premium-track ship parts, tier to part name (`Cockpit`, `Engine`, `Fins`, `Portholes`, …) | No part reward |
| `rewards.free_stickers`, `rewards.paid_stickers` | Sticker ids (`TSStickers`), tier to id | No stickers |
| `rewards.banner` | Banner image. A file that is not there shows `res://icons/battle_pass_banner.png`, which is what autumn, New Year and Valentine's show today. Only Christmas has its own file | That generic banner |
| `sites` | Which camp's 20 buildings to draw. `autumn` is the original camp. `christmas`, `newyear` and `valentine` are the 2026 sets (`sites_christmas.gd` and the others). A later season can point at one of those and still have its own theme | `autumn` |
| `antics` | Which silly beats a ground critter can break into, in `TSShipScene.ANTICS` | The full list the camp uses now |
| `hazard` | What hits the finished ship on the voyage: `kind` (`acorn`, `snowball`, `firework`, `heart`, or the fallback `asteroid`), the caption `name` and `hit`, and `tail` / `burst` colours | An asteroid |
| `arrival` | Props on the ground when the ship lands: `trees`, and `leaves` or `snow`, plus `fireworks` at New Year | Trees and leaves |
| `music` | `default` is the ordinary menu and level songs. `christmas` is the seasonal jingle (`TSSfx.SEASON_MUSIC`) | `default` |
| `games` | The season's own mini-games: `daily` (`TSDailyGame.GAMES`: `dance_off`, `cupids_arrow`, `hat_trick`, `egg_stack`, `frog_hop`) and `bonus` (`TSBonusGame.GAMES`: `fireworks`, `candy_catch`, `four_leaf`, `basket_rush`, `butterfly_loop`) | No daily or bonus game that season |
| `teams` | Leaderboard team id to display name. Christmas's Snowball Fight is `red` / `green`, Team Gingerbread and Team Snowman; New Year's Confetti Clash (the same event, `TSSnowball.LOOKS`) is Team Firework and Team Party. `{}` means the season has no team event | No teams |

Coins, materials, bombs and Pass Tickets are not in the pack. Every season pays
those the same way (`battle_pass_free_reward` / `battle_pass_paid_reward`).

## What the loader does

`TSSeasons.number_at` takes a UTC unix time and returns the season number.

- Before the first start, the answer is season 1, as it was before the calendar.
- Otherwise it is the pack with the latest `start` that has already arrived.
- The last pack lasts 28 days (`TSProfile.BATTLE_PASS_DAYS`) when no pack follows
  it. Each further 28 days is the next season number.

`TSSeasons.pack` returns that season with every field filled in. Critter and
part rewards are indexes. `TSSeasons.rewards_for` is the row `TSProfile.season_rewards`
returns: `theme`, `free_critters`, `paid_critters`, `paid_parts`, and the sticker
maps when the season has them.

Past the last authored pack, `after_last: "generic"` (the default) starts a
horizon season with empty critter rewards. `"cycle"` is the old wrap, only if
that key is removed. A pack inserted in a test (`TSSeasons.add_pack`) counts
for its own season and can stretch the season before it. `TSSeasons.reload`
drops it.

A theme id that is not autumn, christmas, newyear or valentine drives Home's
palette, fall, scatter and landmark, the voyage's planet name and hazard, the
banner, and whether the sleigh or the fireworks fly (`sky`). `sites` still
names the camp drawings, so a returning holiday can point at a 2026 camp.

```
Godot.exe --headless --path . res://tests/seasons_test.tscn
```
