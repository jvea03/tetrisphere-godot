# Remote settings

Some of the game's numbers (ad frequency, rewarded-ad caps, prices) can be
changed without a new build. They live in the same file as the inbox,
`store/inbox.json`, under `"settings"`. Edit it, commit and push to `main`.
Phones pick it up the next time Home opens (allow a few minutes for GitHub's
cache), and remember it offline. Needs a build with this feature (1.3.3 on).

```json
{
  "messages": [],
  "settings_name": "ads-l10",
  "settings": {
    "interstitial_from_level": 10,
    "interstitial_every_n_wins": 3
  }
}
```

- Leave a number out to use the shipped value. Take `"settings"` out (or
  empty it) to undo everything.
- `settings_name` is a label for the setup. It's sent to Analytics as the
  `remote_settings` user property (`default` when there's no name), so you can
  compare players on each setup. Change it whenever you change the numbers.
- `"messages"` must be there, even if it's empty, or the whole file is ignored.
- A broken file is ignored and phones keep the last good one. A wrong value
  (negative, a fraction, text, a misspelled key) is skipped and that number
  stays at its shipped value. Numbers are capped at 1,000,000.
- Changes apply from the next win or screen that reads the number, with no
  restart. A phone that hasn't opened Home online since uses the last file it read.

## The numbers

| Key | Shipped | What it does |
|---|---|---|
| `analytics_enabled` | true | Kill switch: false sends no analytics (GameAnalytics, and Firebase on Android) and hides Settings' Share usage data and the consent card (docs/analytics.md) |
| `interstitial_from_level` | 25 | Players who haven't bought anything see an ad between levels from this level |
| `interstitial_every_n_wins` | 3 | ...on every Nth win. (Up to 1.4.2 the level is 30, and payers use this number too) |
| `interstitial_payer_from_level` | 60 | Payers without No Ads see an ad between levels from this level. After 1.4.2 |
| `interstitial_payer_every_n_wins` | 5 | ...on every Nth win. After 1.4.2 |
| `interstitial_every_win_from_level` | 60 | Only read up to 1.4.2: from this level non-payers see an ad after every win, and payers' first start here |
| `ad_win_coins_per_day` | 1000000 | Double Coins ads a day (win card, level 5 on). No limit from 1.3.5 (it was 5); the file sets 1000000 so older builds have none either |
| `ad_chest_per_day` | 3 | "30 min off" ads a day for chests |
| `ad_build_per_day` | 3 | "30 min off" ads a day for camp/ship builds |
| `coins_per_star` | 100 | Coins per star on a win |
| `materials_earned_percent` | 120 | Materials earned in play (wins, Daily Eggs, chests, the mine, Battle Pass tiers and its Bonus Chest), in percent of the base amounts: 120 is 20% more, 100 the base. Not purchases or inbox gifts. Version 1.3.5 and later |
| `skips_earned_percent` | 200 | Time skips earned in play (chests, login and Daily Egg streaks, Battle Pass tiers), in percent of the base amounts: 200 is twice the base, 100 the base. Not purchases or inbox gifts. Version 1.3.5 and later |
| `build_skip_coins_per_minute` | 40 | Coins to finish a camp or ship build early, for each minute left (at least one minute's). It was a fixed 20 up to 1.4.1, which ignores this. 0 makes it free |
| `no_ads_coin_bonus_percent` | 5 | Extra coins for No Ads owners |
| `bomb_buy_count`, `swap_buy_count`, `rocks_buy_count` | 3, 3, 2 | Boosters per mid-game coin buy |
| `bomb_pack_cost`, `swap_pack_cost`, `rocks_pack_cost` | 4000, 3000, 6000 | Shop x5 prices (mid-game buys are pro rata) |
| `piece_budget_extra` | 0 | Pieces added to every level's counter |
| `weekend_star_multiplier` | 2 | How many times a star counts toward the leaderboards and Battle Pass on Saturday and Sunday (local time), up to 5; 1 turns it off. A quest's stars count as on the day it was finished. Builds made after 28 Nov 2026 |
| `social_enabled` | false | `true`/`false`. Leaderboards and Clubs are simulated on the phone; leave this off |

## Trying a change safely

1. Change one thing at a time, with a new `settings_name`.
2. Watch a week of GA4: level starts and wins (Early funnel), DAU, and AdMob
   earnings. Split by the `remote_settings` user property once it's registered
   as a custom dimension in GA4.
3. If retention drops, remove the setting. Phones go back on their next Home visit.

## Requiring an update

Add `"min_version_android": "1.3.4"` (Android) and/or `"min_version_ios": "1.3.5"`
(iOS) at the top level of `store/inbox.json` (next to `"messages"`, not inside
`"settings"`). Any build on that platform older than its version shows an
Update Required card on Home that can't be closed, with a button to the Play
Store or the App Store. Android builds before 1.3.4 can't read it, nor iOS
builds up to 1.3.4, so they're not held. Set each platform on its own, and only
once the new version is live in that store, or players will be sent to a store
page with nothing newer. Take a line out (or empty it) to lift it.
