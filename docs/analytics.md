# Analytics

Two things, both following the same rules (below):

- **GameAnalytics** (`scripts/meta/game_analytics.gd`, the `GA` autoload): anonymous
  gameplay analytics over GameAnalytics' REST API, ported from Duckdoku. No native
  plugin, so Android and iOS behave the same. Runs only on a phone: the editor,
  desktop builds and the test suite's throwaway profiles report nothing.
- **Firebase Analytics, Android and iOS** (`scripts/meta/analytics.gd`, `TSAnalytics`,
  the EggAnalytics plugin): first_open plus the events Google Ads imports as
  conversions. `TSAnalytics.event()` also forwards every event to GameAnalytics,
  so game code reports through `TSAnalytics` only.

## Firebase on iOS

Added 18 Nov 2026, so Google Ads can count iOS installs (an iOS App campaign needs a
download conversion action, and Ads can only take one from Firebase or an attribution
partner; GameAnalytics is neither).

- **Firebase app**: "Egg Escape iOS" in project egg-escape-196b6 (bundle
  `com.jvea.eggescape`, App Store id 6819941762). Its ids are `IOS_APP_ID` /
  `IOS_API_KEY` in `analytics.gd` (the key: Cloud console -> Credentials -> "iOS key
  (auto created by Firebase)"). No GoogleService-Info.plist: the plugin configures
  Firebase with these, as on Android.
- **The plugin**: `ios_plugins/egganalytics/` (Objective-C++), the same `EggAnalytics`
  singleton and methods as the Android AAR. It calls Firebase through the Objective-C
  runtime, so it builds against Godot's headers alone; `tools/ios-setup.sh` step 3b
  builds it into `ios/plugins/egganalytics.*` with godot-ios-plugins' scons setup
  (like InAppStore), and the iOS preset ticks it (`plugins/EggAnalytics=true`). If
  Firebase is missing from a build, the Output says `[EggAnalytics] Firebase is not
  linked into this build` and nothing is sent.
- **Firebase itself**: a Swift package, `firebase-ios-sdk` 11.15.0, product
  `FirebaseAnalytics` (no advertising-ID support: no IDFA, so ATT is unaffected). The
  EggAnalytics export plugin (`addons/EggAnalytics/export_plugin.gd`) writes it as a
  local package `build/ios/egg_spm/` and patches `project.pbxproj`, beside the AdMob
  addon's `admob_spm/`. `tools/ios-upload.sh` already fetches every package's binary
  targets (GoogleAppMeasurement's included).
- **Then, once a build with it is live**: GA Admin -> Events should show iOS first_open
  (the stream is "Egg Escape iOS"); import it into Google Ads (Goals -> New conversion
  -> App -> Firebase -> egg-escape-196b6 -> the iOS first_open, and tutorial_complete)
  and the iOS campaign can be made.

## Turn GameAnalytics on for real

Done 16 Nov 2026. A GameAnalytics game is one platform with one key pair, so Egg
Escape is two games under the studio The Little Guy Games, both Collection API:

| Platform | Game | Constants |
|---|---|---|
| iOS | "Egg Escape: Puzzle Break", 361868, App Store | `GAME_KEY_IOS` / `SECRET_KEY_IOS` |
| Android | "Egg Escape (Android)", 361869, Google Play | `GAME_KEY_ANDROID` / `SECRET_KEY_ANDROID` |

Empty a pair and that platform reports to GameAnalytics' public **sandbox**, which
throws events away. A new game shows "Waiting for first event" until a phone running
a build with its keys plays (iOS 1.3.4 build 11 on; Android 1.3.4 build 12 does not
have them). The recipe, for another platform:

1. gameanalytics.com: New -> Game, the platform, SDK "Collection API", the store.
2. Each game's Settings -> General: copy the Game Key and Secret Key into
   `GAME_KEY_IOS` / `SECRET_KEY_IOS` and `GAME_KEY_ANDROID` / `SECRET_KEY_ANDROID`
   in `game_analytics.gd`. (The secret ships in the app; every GameAnalytics SDK
   does the same.)
3. Bump and export, play a level on a phone, and check the dashboard's Real-time page.

## What it reports

| Where | Event | |
|---|---|---|
| Session | `user`, `Session:Start`, session end | Retention, session length |
| Levels | `Start/Complete/Fail : Level / Daily / Challenge : Level_012` (attempt number; hearts left as score) | Win rate and attempts by level |
| Levels | `Level:Seconds:<kind>`, `Level:Drops:<kind>` | Time and pieces a level takes |
| Wins | `Win:PiecesLeft:<kind>:Level_NNN` | Pieces left on the counter at a win (levels with a counter only); Firebase's `level_end` carries it as `pieces_left` |
| First run | `FirstRun:Open` (GameAnalytics only, once per new install), `FirstRun:Intro:Start`, `FirstRun:Intro:Skip/Tap/Auto` (seconds), `FirstRun:Cutscene:Start/Skip/Complete`, `FirstRun:Level1Loaded` (seconds), `FirstRun:SessionEnd`, `Tutorial:Level1:Done` | Players lost before level 1. Firebase `first_open` is the SDK's own event and is not sent again (the name is reserved). `tutorial_complete` is still the Level 1 win Google Ads imports. `level_complete` is an extra event on a win of levels 1–10, beside `level_end`. `tutorial_step_N` (1-based) is sent beside `tutorial_step`. `cutscene_start` / `cutscene_skip` / `cutscene_complete` are sent beside `intro_start` / `intro_end`. `first_session_end` fires once, the first time a new install is backgrounded or closed. |
| Lessons | `tutorial_step` (`step`, `name`, `level`) → `Tutorial:L<level>:<Name>` (value: the step index); `tutorial_skip` the same with `Tutorial:Skip:L<level>:<Name>` | Where a walkthrough step is left. `tutorial_complete` is still the level-1 win |
| Ads | `Ad:Rewarded:Earned/Skipped`, `Ad:Interstitial:Shown/Closed/NoFill:<Level/Home>`, `Ad:Interstitial:Due/Owed/BoughtOff/SkipPass/Abandoned`, `...:OwedDropped:NoAds`, `...:OwedDeferred:Busy` | The ad funnel (same names as Duckdoku). Unchanged. |
| Ads | category `ads` (below) | GameAnalytics' own ad charts |
| Money | `business` `IAP:<product>` in USD cents (`price_cents`, from `PRICE_CENTS`), plus the purchase design events below | Revenue, best sellers, and how many ads came first |
| Errors | `error` events: the game's own script errors (`TSErrorReporter`), once each per run, at most 25 | Bugs seen only on some phones |
| Anything else sent with `TSAnalytics.event()` | `Event:<name>` | |

Up to 1.4.4 (22), events that had waited on disk (the app closed before they were sent) came
back from JSON as decimals and the server refused them, so the last moments of many
sessions are missing, most of all on iOS, where a closed app is stopped at once. Read
`Level:Quit:...:Background` and session lengths from those builds as too low. Compared with
Firebase, 19 Dec 2026 - 1 Jan 2027, GameAnalytics had about three quarters of the iOS daily players.

Every event carries `custom_01` = `free` / `payer` / `noads`, to split any chart by
who sees ads. Keep `PRICE_CENTS` in step with the store prices. The No Ads pass
stays 499 in that table: `price_cents()` reads `TSProfile.no_ads_price_cents()`
instead ($4.99 until 6 Dec 2026 00:00 UTC, then $7.99). The consoles hold the
real price; this number is only what the purchase event reports. Both stores
were only raised on 30 Dec 2026, so No Ads revenue in GameAnalytics is too high
from 6 to 30 Dec.

## Native ad events

Category `ads`, the shape the official SDK posts to the REST API v2 (so a batch is not refused). The design events above are still sent, with the same ids.

| Field | Value |
|---|---|
| `category` | `ads` |
| `ad_sdk_name` | `admob` (the editor's simulated ad too: it is the same funnel) |
| `ad_type` | `rewarded_video` or `interstitial` |
| `ad_action` | `show`, `reward_received`, or `failed_show` |
| `ad_placement` | a short name, below. Empty becomes `unknown`. Same characters as a design-event part, cut at 64. |
| `ad_fail_show_reason` | only on `failed_show`: `no_fill` (nothing loaded, including a rewarded wait that ran out), `internal_error` (a loaded rewarded ad would not show), or `unknown` if a reason is not one of the six the server accepts (`unknown`, `offline`, `no_fill`, `internal_error`, `invalid_request`, `unable_to_precache`) |

`clicked`, `request` and `loaded` are not sent. A click is not part of this funnel, and request/loaded fire on the background preload, before any placement exists. The wire values are `reward_received` and `failed_show` (with the underscore), which is what the SDK writes; `rewarded_video` likewise.

| When | `ad_action` | `ad_type` | Placement |
|---|---|---|---|
| Rewarded ad is on screen | `show` | `rewarded_video` | the call site's name |
| Reward earned | `reward_received` | `rewarded_video` | the same name |
| Rewarded ad never appears (no load, timed out, or would not show) | `failed_show` | `rewarded_video` | the same name |
| Closed early, after it was on screen | (no ads event; the design event is still `Ad:Rewarded:Skipped`) | | |
| Interstitial on screen (`interstitial_started`) | `show` | `interstitial` | the existing source, `Level` or `Home` |
| Interstitial with nothing loaded | `failed_show` (`no_fill`) | `interstitial` | that source |

Placements, from each `show_rewarded` call site:

| Placement | Where |
|---|---|
| `win_double` | double the coins on a win |
| `extra_heart` | the lose card's extra heart |
| `booster_bomb`, `booster_swap`, `booster_rocks` | an empty booster button |
| `chest_speedup` | half an hour off a chest |
| `camp_speedup` | half an hour off a camp build |
| `login_double` | double the login coins |
| `mine_double` | double the mine's haul |
| `shop_coins`, `shop_materials` | the Shop's daily pack, after the free claim |
| `Level`, `Home` | interstitials (the source they already had) |

A simulated ad (editor, desktop, tests) emits the same signals as a real one, so these events fire for it too, exactly as `Ad:Rewarded:Earned` and `Ad:Interstitial:Shown` already do. Consent, Settings -> Share usage data, the `analytics_enabled` kill switch and the test-device rule are the same gate as every other event: nothing is queued unless analytics is allowed.

## Purchases and the ads that came before

`TSProfile.rewarded_earned_count` (rewarded ads earned) and `TSProfile.interstitials_shown_count` (interstitials that went on screen) are lifetime counts in the save. An old save has neither key and loads as 0. They count whether or not analytics is on, so a purchase after a yes still sees the ads from before it. A no-fill does not count. `TSProfile.purchase_count` is the same kind of field (also 0 on an old save): `record_purchase()` adds one, and if the save already said `is_payer` with a count of 0, that next buy is not treated as the first.

A business event has no free-form field. `custom_01`, `custom_02` and `custom_03` are allowed on one, but the dashboard only keeps values configured there. `custom_01` is already `free` / `payer` / `noads` on every event, including purchases. `custom_02` and `custom_03` are not configured, and a count is not a fixed list, so the counts are not put on the business event. At the same moment as `IAP:<product>`, four design events go out:

| Event | value | |
|---|---|---|
| `Purchase:AdsBefore:<product_id>` | rewarded earned + interstitials shown | the total, per product |
| `Purchase:RewardedBefore:<band>` | the exact rewarded-earned count | the band is `0`, `1`, `2-4`, `5-9`, `10-24`, `25-49`, `50up` |
| `Purchase:InterBefore:<band>` | the exact interstitials-shown count | the same bands |
| `Purchase:First:Yes` or `Purchase:First:No` | | whether this is the player's first purchase |

Each part stays inside GameAnalytics' five-part id and the 32 characters this client already cuts a part to. A failed purchase sends none of these.

## The economy (resource events)

Added 19 Nov 2026, via `TSAnalytics.spent()` / `earned()` (GameAnalytics only).
GameAnalytics -> Resources shows coins and materials (currencies `Coins`, `Materials`)
flowing in (Source) and out (Sink), by type and item:

| Sink (spent on) | Source (earned from) |
|---|---|
| `Camp:<part>` (a build or upgrade: coins and materials), `Camp:Speedup` | `Level:Win` (coins and materials), `Challenge:Bonus`, `Ad:DoubleWin` |
| `Critter:Unlock`, `Critter:LevelUp` | `Chest:<rarity>`, `BattlePass:Free/Premium/BonusChest/SeasonEnd` |
| `Chest:Speedup`, `BattlePass:Tier`, `Club:Create` | `Daily:Login/LoginDouble/Reward`, `Mine:Collect/Double`, `Voyage:Return`, `Present:Open` |
| `Booster:<kind>` (shop or in-level), `Level:Continue`, `Level:ChallengeTime` | `Collection:Gift/Set`, `Leaderboard:Prize`, `Inbox:Gift`, `Event:<name>`, `Shop:Purchase/DailyFree/NoAdsPass` |

Design events alongside: `Camp:Build:<part>` (value: the level it is going to),
`Camp:Built:<part>` (value: the level reached), `Camp:Speedup:Coins|TimeSkips|Ad:<part>`,
`Chest:Speedup:Ad`, `Critter:Unlock:<rarity>` (value: price), `Critter:LevelUp:<rarity>`
(value: the new level). Pass and present amounts are before coin boosts; the rest as paid.

## What it never sends
The advertising ID, the leaderboard name, anything typed, location, contacts,
payment details. The random user id lives in `user://analytics_state.cfg`.

## The UK, the EEA and Switzerland: consent first
The game is not sold in the EU, but the UK, Norway, Iceland, Liechtenstein and
Switzerland have it. There (`TSPrivacyRegion`: the phone's country, or a UTC+0 to
UTC+3 time zone) nothing is sent and nothing is written, to GameAnalytics or to
Firebase, until the player taps **Allow** on the card Home shows (after any
walkthrough, sale or results card). *No thanks* and *Allow* look the same on purpose.
A no stands wherever the player goes.

## Player control and kill switch
Settings -> **Share usage data** shows whether analytics is really running. Off stops
it and deletes the random ID and anything queued; on counts as a yes. Remote kill
switch: the Tunables key `analytics_enabled` = `false` (also hides the Settings row
and the consent card). Firebase starts only when allowed; switched off
mid-run it stops logging the game's events, and from the next launch it does not
start at all (the plugin has no way to stop Firebase's own automatic events in the
same run).

## Google's test devices
Google runs each new version on its own machines (Play's pre-launch report and
review). Unfiltered they count as new players: in the 30 days to 29 Nov 2026,
"OnePlus8Pro" was 19 of 170 GameAnalytics users, and the only source of the
shader link errors. From Android code 17, the EggAnalytics plugin's
`testDevice` names them (the `firebase.test.lab` setting, the model
"OnePlus8Pro", or an `sdk_gphone...` emulator): Firebase collection is switched
off as the app opens, and the game sends nothing to Firebase, Meta or
GameAnalytics (`TSAnalytics.is_test_device`). Firebase may still catch an event
from the first moments of a new device's first run. To test analytics itself,
use a real phone. Older builds still report from these devices: filter the
model out when reading them.

## Store forms
- **App Store Connect -> App Privacy:** Usage Data -> Product Interaction, and
  Diagnostics -> Other Diagnostic Data (the error events), for Analytics, not linked
  to the user, not used for tracking. Identifiers -> Device ID is the random install
  ID, also not linked.
- **Play Console -> Data safety:** App activity (in-app interactions), Device or other
  IDs, App info and performance (crash logs / diagnostics); purpose Analytics; shared
  with GameAnalytics; optional (the Settings switch).
- The privacy policy (`store/privacy.html`) has the GameAnalytics section: publish it
  to the `duckdoku-privacy` repo as `egg-escape.html`.

## How it behaves
- Events queue and go out every 20 seconds, when the app is backgrounded, or when 50
  wait. Offline they wait (up to 400, a day at most) and are saved on exit.
- A new session starts after 30 seconds in the background; a session the app was
  killed in is closed at the next launch.
- A refused key (401) turns it off for the run; a refused batch (400) is dropped.
- Watch events on the desktop: run with `-- analytics-test analytics-log` (forces it
  on as Android, reporting to the sandbox, and prints each event).
- Tests: `tests/ga_test.tscn`, `tests/ga_ads_test.tscn`.
