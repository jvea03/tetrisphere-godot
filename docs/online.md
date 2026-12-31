# Online leaderboards and stickers

The leaderboards (Daily, Weekly, Season) and stickers run on the game's
Firebase project, `egg-escape-196b6`, the same one Analytics uses. The game
talks to it over Firebase's REST APIs (`scripts/meta/online.gd`), so Android
and iOS work the same way, with no plugin.

## How it works

- **Sign-in is anonymous.** Each install gets a random Firebase user id the
  first time it goes online. Nothing to type, no Google account. The id and its
  refresh token live in `user://online_auth.json`; reinstalling makes a new one.
- **Boards:** `boards/{board}/entries/{uid}` with `name`, `avatar` (a critter),
  `stars`, `t`. Board ids: `daily_2026-11-14`, `weekly_W2915`, `season_S2`
  (the UTC date and week, so every player is on the same board and it resets at UTC midnight for everyone; the week starts Monday, the season with the Battle Pass). The phone writes its own row
  after each win, name change or new avatar, and reads the top 50. A row that can't
  be sent for want of a connection is tried again every 20 seconds until it goes
  up (`Online.catch_up`), and Home sends any still owed when the game is opened. `stars` has
  to fit the board's age; see "Who can write a score" below.
- **Snowball Fight Top Throwers:** one board per team per Monday-to-Friday
  fight, `snowball_M2970_red` / `snowball_M2970_green` (the week index;
  red is Team Gingerbread, green Team Snowman; in New Year's Confetti Clash, Team Firework and Team Party), `stars` holding the snowballs
  thrown. The phone writes its row at most once a minute while it pops pieces,
  at once after a Giant Snowball and when the event screen opens. When the
  fight ends the board is placed like the others (`pending_board_results`,
  period `snowball`): each team's top 3 get 5,000 / 3,000 / 2,000 coins
  (`TSSnowball.TOP_COINS`), on a board of at least 10 players, collected on Home.
  The rules allow only these `snowball_M` boards, from Sunday 10:00 UTC through
  Saturday 13:00 UTC. A `snowball_W` row from the old weekend fights is rejected.
- **Prizes:** when a board ends, the phone asks how many rows beat it (a count
  query) and pays the top-3 coins as before. If it's offline, it asks next time.
- **Stickers:** `stickers/{to}/got/{from}`. One waiting per sender per receiver;
  a new one replaces it, so nobody can be flooded. The receiver's game shows them
  when the player opens Ranks (never anywhere else) and deletes them. Only the sticker ids in `firestore.rules`
  can be sent, so there is no free text.
- **Invite a friend** (in the Inbox): each player gets a 6-character friend
  code, registered as `invite_codes/{code}` = `{uid}` the first time they open
  Invite Friends. A new player -- before level 10 and in their first week
  (`TSProfile.first_play_date`; the rules also check the account signed up
  within 7 days, from its sign-in token's `auth_time`) -- can enter a friend's
  code once, one per phone: one commit writes `invited/{their uid}` =
  `{inviter, code, device}` and `invite_devices/{device}` = `{uid}` (both
  create-only, so a player counts for one inviter and a phone for one code;
  `device` is a SHA-256 of the phone's id -- ANDROID_ID / identifierForVendor
  -- never the id itself; the rules check the code is the inviter's), and they get a welcome gift (1,000 coins + 1 bomb). As they win levels their
  game writes `invites/{inviter}/friends/{uid}` = `{name, avatar, level}` (level
  up to 10, only upwards). The inviter's game reads that list; each friend at
  level 10 counts, and five reward tiers (1-5 friends,
  `TSProfile.INVITE_TIERS`) arrive in the inviter's Inbox. Copy Invite puts the
  code and this platform's store link on the clipboard. Tiers and gifts:
  `TSProfile.INVITE_TIERS` / `INVITE_WELCOME`.
- **Sending, as in Duckdoku:** tap a rival's row and a speech bubble opens
  over it with the stickers you own; the one you tap arcs onto their row and
  slaps down. One sticker per player every 10 minutes (`STICKER_COOLDOWN` in
  `scripts/screens/leaderboard.gd`, kept on the phone); a failed send lifts it.
  Received stickers pop up when Ranks opens, slapping on one by one.
- **Block** hides a player's rows and stickers on that phone. **Report Name**
  adds a document to `reports` (player id, name, who reported). Both sit at
  the foot of the sticker bubble.
- **Stickers owned:** the basic three (Grr!, Aww..., Congrats!) for everyone.
  The Christmas Battle Pass adds Brrr! and Cozy! (free, tiers 10 and 20) and
  Ho Ho Ho! and For You! (premium, tiers 5 and 15). They're in
  `TSProfile.BATTLE_PASS_SEASON_REWARDS` (`free_stickers`, `paid_stickers`) and
  drawn by `TSIcon` (`sticker`). A new sticker needs its id added to
  `TSStickers.ALL`, its drawing, and `firestore.rules`.

## Who can write a score

Anyone with the app can sign in anonymously — the API key ships in the client —
and write their own row. The rules are what stop that write being a joke score.
They require `stars` to be a total someone could actually have reached on that
board by now. Publishing `firestore.rules` is the whole change. The live 1.3.6
apps already send `name`, `avatar`, `stars` and `t`, and an honest total still
lands. No new build.

A write must be all of the following:

- The signed-in player's own row, and only those four fields (as before).
- `stars` never goes down. A new name or avatar rewrites the same total; a win
  only adds. The phone syncs one total per write, including after playing
  offline, so the rules cannot ask for one small step at a time.
- `stars` grow at 8 a minute on a UTC weekday and 16 a minute on a UTC
  Saturday or Sunday, plus a 40-star burst and a one-hour grace. A win pays at
  most 5 before the weekend multiplier (3 hearts left + 2 for a first try), and
  Saturday and Sunday local time count those twice (`weekend_star_multiplier`
  is 2), so 16 a minute is that doubled win every 37.5 seconds. The hard caps
  are **12,000 on a weekday daily board**, **24,000 on a Saturday or Sunday
  daily board**, **19,286 weekly** and **38,572 season**. The weekly and season
  caps are the old 15,000 and 30,000 scaled by 9/7 (five single days and two
  double days) and rounded up. A weekday daily board is otherwise unchanged:
  520 at UTC midnight, 12,000 in the last few minutes of the day. The weekly
  board still opens at 520 on Monday.
- The board id is one the game uses (`daily_YYYY-MM-DD`, `weekly_W<n>`,
  `season_S<n>`, `snowball_M<n>_red` or `_green`). Anything else is rejected,
  including a `snowball_W` board from the weekend fights in 1.3.6. `check_*`,
  which `tools/online_check` uses and the game never reads, is capped at 100.
- The server's clock is inside that board's open window, with an hour of slack
  so a write just either side of UTC midnight still lands. A daily board closes
  an hour after the next UTC midnight. Writing a huge score onto yesterday's
  board the next morning — the move that was sniping prizes after a board
  ended — is rejected.
- Snowball Fight uses its own rate, because a row's `stars` there are pieces
  popped, not wins: 180 a minute, a 2,000 burst, and the phone's own 100,000
  clamp. The window runs from Sunday 10:00 UTC (Monday 00:00 in UTC+14) through
  Saturday 13:00 UTC (Friday midnight in UTC-12, plus an hour of slack). The
  100,000 clamp is reached about 8 hours after the window opens, so a Monday
  total can still be faked up to 100,000. Outside the window, and on a
  `snowball_W` board, the write is rejected.

`t` is the phone's own clock and is **not** checked against the server. A phone
with a wrong clock still posts. Which board it writes comes from the
network-corrected clock (`TSClock`) once that sync has landed. Until it has,
a fight isn't settled, a new season doesn't start and no board prize is paid;
a board or fight that a clock set ahead moved on comes back once the time is
confirmed (tests/clock_test.gd).

### What this blocks

- Setting `stars` to 100,000 (or any total over the ceiling) in one request.
- Posting a season-sized score onto a daily board, or onto a season board in
  its first two days.
- Writing a board id the game does not show, or a daily/weekly/season board
  that has not opened yet or closed more than an hour ago.
- Lowering a score, or editing a row that is already over its cap (a rename
  included). Delete the row in the console instead.
- Snowball writes outside Monday–Friday (in any timezone from UTC+14 to UTC-12), and any `snowball_W` row.

### What a cheater can still do

- Set `stars` to the current ceiling in one request. Offline play syncs as one
  write, so the first write of a board has to be allowed to be the whole total.
  The top of a board can still be someone sitting on that ceiling, and a new
  anonymous account is free, so it can be posted more than once.
- Reach the snowball cap of 100,000 about 8 hours after Sunday 10:00 UTC.
  Piece pops are too fast for a tighter rate without rejecting a real chain.
- Post a Saturday or Sunday daily score up to 24,000, twice the weekday cap,
  because those days count stars double.
- Keep a score that was stored before this change. Rules only affect new writes.
  Delete the impossible rows by hand (a season score of 100,000, a daily score
  over today's ceiling): Firebase console → Firestore → `boards` → the board →
  `entries`.
- Grant themselves the prize coins. Those are still added on the phone from the
  rank it asks for. The rules protect the public ranking, not the local wallet.

App Check, or a Cloud Function that saw the moves, would close the ceiling.
Both need a new build. Today's apps talk to the Firestore and Auth REST APIs
with the API key, send no App Check token, and send no replay. Enforcing either
would turn live leaderboards off. Not part of this change. Leave the API key
as the live apps have it: they call Firestore and Auth with it.

### Deploy

No store build. From a machine that is already logged in (`firebase login`):

```
firebase deploy --only firestore:rules --project egg-escape-196b6
```

`firebase.json` and `.firebaserc` in this repo point that at `firestore.rules`
and `egg-escape-196b6`. The same result, which is how the rules were first
published on 2026-11-14: Firebase console → Firestore → Rules, paste
`firestore.rules`, Publish.

Nothing else is deployed. There is no Cloud Function in this change.

### Tuning

The numbers are the one-line functions at the top of `firestore.rules`
(`starsPerMin`, `dailyCap`, and the rest). Change one and publish again; the
apps do not know the values. `tests/board_limits_test.tscn` checks the formula
against those values and against the season dates in `TSProfile`. If a real
player's update starts failing, their total is over the cap — raise that cap
and publish. The phone keeps showing them their own row either way; other
players see the higher total only after a write succeeds.

## One-time setup in the Firebase console

Done on 2026-11-14: Anonymous sign-in on (auto clean-up off, so players keep
their id), Firestore created (Standard edition, nam5, production mode, no
backups on the free plan), rules published. The Android key works for the REST
calls as it is (checked: Firestore, Identity Toolkit and Token Service accept
it), so no key change was needed.

1. **Authentication → Sign-in method:** enable **Anonymous**.
2. **Firestore Database → Create database:** production mode, a location near
   most players (e.g. `nam5`, US). This can't be changed later.
3. **Firestore → Rules:** paste `firestore.rules` from this repo and Publish.
   Do this again whenever the file changes.
4. **API key:** the game uses the key in `scripts/meta/analytics.gd`. If Google
   Cloud console restricts it to Android apps, REST calls from the game are
   refused. Either allow "None" for application restrictions and limit it to the
   Identity Toolkit, Token Service and Cloud Firestore APIs (plus the Firebase
   ones already listed), or make a separate key for the game's REST calls.

Free tier is plenty at this size: Firestore allows 50,000 reads and 20,000
writes a day.

## Moderation

- Reported names: Firestore → `reports`. To remove a player from the boards,
  delete their rows under `boards/*/entries/{uid}` in the console.
- Names are already filtered on the phone (`TSFilter`).

## Before a build with this ships

- Publish the updated `store/privacy.html` (leaderboards and stickers section)
  as `egg-escape.html` in the `duckdoku-privacy` repo.
- Play Console → Data safety: add "Name" (user-generated, shared: shown to other
  players) and "User IDs" (the anonymous id), collected for app functionality.
- iOS App Privacy: the same, and update the review notes, which say no server.

## Testing in the editor: the fake leaderboard

Run the game from the Godot editor (with your normal save) and the boards fill
with 20 made-up players; nothing is read from or written to Firebase. Tap one
to send a sticker: it "arrives", and about half the time they send one back a
few seconds later. A sticker from one of them also arrives once per run as you
open Ranks, to try the received card. Only the three basic stickers are there,
unless you earn more. Release builds, the test suite (throwaway profiles) and
`tools/online_check` never use it. Screenshots: `menu_capture -- leaderboard fake`.

## Bots (27 Nov 2026)

A Daily, Weekly or Season board with fewer than 20 real players is topped up with
computer players (`scripts/meta/bots.gd`, `TSBots`).

- **Count:** `bots_fill_to` (20) minus the real players on the board, so each real
  player takes one bot's place. The remote setting `bots_fill_to: 0` turns them off.
- **Nothing is stored online.** Each phone works the bots out from the board id, so
  everyone sees the same names, critters and scores. Offline (board not fetched), none.
- **Scores** grow as the day, week or season passes and end at up to 30 (daily),
  140 (weekly) and 14 per season day, so an active player can beat them. A bot with
  no star yet isn't shown.
- **Prizes:** bots stand in the finished board. A player's place counts the bots with
  more stars, and bots count toward the 10 players a prize needs
  (`TSProfile.resolve_board_results`). More players win coins than before bots.
- **Stickers** to a bot show as sent and go nowhere (no reply); Report Name on one
  sends nothing; Block hides it like anyone.
- **Not on** the Snowball Fight boards or Clubs.
- Builds before this one don't show bots and still need 10 real players for a prize.
- The store description and the in-game text no longer say every rival is a real player.

## Naming (27 Nov 2026)

- **Everyone on the leaderboards needs a name of their own.** Any player at level 7 or
  later who is still "Hatchling" gets `TSNameCard`: new unlocks and players from
  before alike. It opens on Home after the ship story and before the chest and Battle
  Pass walkthrough, and on Ranks if they get there first (`TSProfile.must_name`).
- **Rules for a name** (`TSProfile.choose_name`): 2 to 18 characters, not "Hatchling",
  past `TSFilter`, not a bot's name, and not another player's. Capitals and spaces
  don't count ("Egg Bert" is "eggbert").
- **Unique, on the server:** `names/{sha256 of the name}` holds `uid`, `name`, `t`.
  The first to create it holds the name; changing names releases the old one.
  `firestore.rules` with this was published 27 Nov 2026, 8:48 PM.
- **Offline** a name can't be checked: the card then offers **Not now** (until the next
  run), so nobody is locked out of playing.
- **Names from before** are claimed the next time the game goes online; if somebody
  else claimed it first (or it is a bot's), the card asks for another.
- **No rows without a name:** this build writes no leaderboard row under "Hatchling"
  or a name somebody else holds. Builds before it still can.
- Reinstalling makes a new player id, so the old name stays held by the old one.
- Saving the profile with the name box empty keeps the current name.
- **Ruling a name out (moderation):** add it to `"blocked_names"` in
  `store/inbox.json` and push. Games with naming (this build on) ask anyone under it
  for another name the next time they read the file, and nobody can pick it. Capitals
  and spaces don't count; it matches the whole name only ("captain" doesn't block
  "Captain Crumble"). Older builds can't be asked. `captain` added 27 Nov 2026.
