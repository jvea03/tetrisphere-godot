# iOS store listing

Done 16 Nov 2026 on 1.3.4 (build 11; pulled from review, updated, resubmitted the
same day): the description, keywords and an 8-shot set below. The description,
keywords and screenshots belong to a version and go to review with it; promotional
text is not versioned and can change any time, with no review.

1.3.9 (created 28 Nov 2026): the leaderboards line of the description now reads
"Climb the daily, weekly and season leaderboards" (was "Race real players on…"),
and What's New is the 1.3.9 Christmas notes from store/aso.md.

Live today (1.0 and 1.3.4): name "Egg Escape: Puzzle Break" (24/30), subtitle
"Spin the egg, free critters" (27/30). Both are fine and stay.

Set on 1.4.1 (8 Dec 2026, goes live with it): the name "Egg Escape: Block Puzzle
Match" (30/30), as on Play. "Block" and "match" then come from the name, the
strongest field, which frees keyword room (see Keywords). The subtitle stays.

1.4.2 (build 20, set up and submitted 15 Dec 2026): What's New is the App Store notes for build 20
from store/aso.md without the reminders line (iOS reminders not yet checked on a real
iPhone); review notes heading says 1.4.2 and Clubs "coming soon"; the search fields
below set with tools/asc_aso.py, adding es-MX and fr-CA (English text and screenshots).

1.4.4 (build 22, submitted 31 Dec 2026): What's New is the 1.4.4 English notes in
store/aso.md; description, keywords and New Year screenshots carried over from 1.4.3;
review notes say 1.4.4 and name Confetti Clash (from 4 January) in place of the
Snowball Fight. The New Year promotional text went up on 31 Dec (late: due the 29th).

## 1.4.3 (build 21): what to set (21 Dec 2026)

Done 21 Dec 2026 (submitted, release after approval): What's New, the description below
(also on es-MX and fr-CA), subtitle and keywords via asc_aso.py, the New Year
screenshots in all three sets (raw screens re-rendered with TZ=America/New_York), and
the review notes' heading and ad timing (every 3rd win from level 25 for non-buyers,
every 5th from 60 for buyers without No Ads). The promotional text is still to change
on 29 December.

- **What's New:** the 1.4.3 English notes in store/aso.md.
- **Description:** the one below (cozy opening line, Big Bad Woof, the animals people
  search for, the three languages).
- **Keywords and subtitle:** `tools/asc_aso.py 6819941762` (`--check` first). The
  subtitle and the en-US keywords stay. In es-MX and fr-CA, `hatch,crack` replace
  `satisfying,iq`: the game ranks 5th to 9th for "egg" plus another word and nowhere
  for "satisfying puzzle", and both words combine with "egg" in the name.
- **es-MX and fr-CA stay in English for now.** The game opens in English until a player
  picks a language, and the new keywords have been live only four days. Look again
  after 1 January.
- **Screenshots:** the New Year set (below). They go live with the version, so a few
  days before the 29th is fine.
- **Promotional text on 29 December** (no review needed), 160/170:

      Happy New Year! Light up the sky in Fireworks Shows, send critters on expeditions, build a dance floor and karaoke stage, and collect Firework, Goldie and more.

US ranks on 21 Dec: "egg block puzzle" 5th, "egg escape" 6th, "egg puzzle" 6th, "egg
match" 9th, "block puzzle match" 25th (70th on the 18th), "animal rescue puzzle" 158th.
Not in the results for cat, bunny, hamster, penguin, sphere, spin, critters, zen,
satisfying or kawaii + puzzle.

## Search fields (written 11 Dec 2026, set on 1.4.2 on 15 Dec 2026)

On 1.4.1 the game is 6th for its own name ("egg escape", behind five "Steal Egg"
games with 500-4,000 ratings), 8th for "egg puzzle", and outside the top 200 for
"block puzzle", "cute puzzle", "cozy puzzle", "critter" and "animal rescue puzzle"
(iTunes Search API, US). With 2 ratings, huge terms like "block puzzle" can't be won;
the subtitle now goes after smaller ones the Collect ads already sell.

- **Subtitle** (28/30): `Cozy Cute Animal Rescue Game` (was "Spin the egg, free critters").
- **Keywords, en-US** (97/100), nothing from the name or subtitle:
  `pet,kawaii,kitty,puppy,relax,chill,brain,teaser,logic,casual,3d,rotate,daily,collect,offline,boss`
- **Keywords, es-MX and fr-CA** (97/100 each): the US store also reads es-MX keywords
  and Canada reads fr-CA, so these add search terms without changing what players see
  (those locales copy the English name, subtitle and description):
  `cat,dog,bunny,kitten,hamster,penguin,sphere,spin,critters,blast,tile,stack,zen,calm,satisfying,iq`

Set them with `tools/asc_aso.py 6819941762` on the Mac once the next version exists in
App Store Connect (`--check` first). They go to review with that version. Recheck the
ranks about two weeks after it is live.

## Next version: search update (written 18 Dec 2026)

US ranks on 18 Dec 2026 (iTunes Search API, 1.4.2 a few days live): "egg escape" 5th
(was 6th), "egg puzzle" 8th, "block puzzle match" 70th; still outside the top 150 for
"cozy puzzle", "cute puzzle", "kawaii puzzle", "cute animal rescue" and "animal rescue
game". Too soon to judge the new subtitle; recheck about 1 January.

**Promotional text, New Year:** see "1.4.3 (build 21)" above.

**Description, en-US:** the same two lines as on Play (store/aso.md, "Search update"):
the opening line gets "cozy, relaxing", and the first critter bullet names kitties,
puppies, bunnies and pandas. Goes to review with the next version.

**Spanish and French, with the build that has the translated game text.** Today es-MX
and fr-CA copy the English listing and only add keywords. Once the game speaks Spanish
and French, give them their own text, and add **fr-FR** (France reads it):

| Field | es-MX | fr-CA and fr-FR |
|---|---|---|
| Name | `Egg Escape: Puzzle de Bloques` (29/30) | `Egg Escape : Puzzle de Blocs` (28/30) |
| Subtitle | `Rescate de animales tiernos` (27/30) | `Sauve des animaux trop mignons` (30/30) |
| Keywords | `rompecabezas,mascotas,gatitos,perritos,conejo,kawaii,relajante,mente,lógica,3d,girar,diario,cerebro` (99/100) | `casse-tête,chaton,chiot,lapin,kawaii,zen,détente,logique,cerveau,3d,tourner,hors ligne,collection` (97/100) |
| Description | the es-419 one in store/aso.md, without the emoji | the French one in store/aso.md, without the emoji |

The trade-off: the US store reads es-MX keywords too, so the extra English words there
today (cat, dog, bunny, hamster, penguin, sphere, spin, tile, stack, zen, calm,
satisfying, iq...) leave US search. Mexico and Latin America gain a Spanish listing
and Spanish searches. Check the US ranks for those English words first. If they bring
nothing yet, switch; otherwise keep them in es-MX, give it the Spanish name, subtitle
and description only, and do the full Spanish keywords later.

## Promotional text (170 max)

Set on 16 Nov 2026 (1.0 and 1.3.4), while 1.0 is what players have:

    Coming soon: online leaderboards, stickers to send other players, and a snowy Christmas planet! Spin the egg, match blocks and rescue over 80 cute critters.

Once 1.3.4 is released (and until 1 Dec, when the Christmas planet arrives):

    NEW: race real players on daily, weekly and season leaderboards, and send them stickers! Christmas lands on the critters' planet on 1 December.

Since 1.3.9 boards with few players are topped up with computer players
(docs/online.md), so no listing text says "real players" any more.

Set on 28 Nov 2026 on 1.3.8 (live), until 1.3.9 is released:

    Christmas lands on the critters' planet on 1 December! Climb the daily, weekly and season leaderboards and send rivals fun stickers.

On 1.3.9 (set 28 Nov 2026; shows once 1.3.9 is released):

    Christmas has landed on the critters' planet! Snowball Fights, double-star weekends and 12 Days of Christmas gifts, Dec 14–25.

On 1.4.0 (set on the live 1.4.0 and on 1.4.1, 8 Dec 2026; promotional text needs no review). No
"double-star weekends": they are off some weekends (store/inbox.json):

    NEW: Boss battles! Beat the Shell Keeper to free its critter. Christmas is here too: Snowball Fights and 12 Days of Christmas gifts, Dec 14–25.

## Keywords (100 max)

Live (94 chars) repeats "critters" and "spin", which the subtitle already gives
Apple, and leaves 6 characters unused:

    match,3d,casual,critters,blocks,brain,relax,cute,spin,rotate,pastel,logic,daily,collect,sphere

Proposed (99 chars): no word from the name or subtitle; adds block, animal,
rescue, pet, cozy:

    block,match,3d,cute,animal,rescue,pet,relax,brain,logic,casual,cozy,rotate,daily,collect,sphere,fun

With the proposed name ("Block Puzzle Match" in it), 96 chars, no word from the name
or subtitle; adds teaser, offline, boss (sphere dropped for room):

    cute,animal,rescue,pet,relax,brain,teaser,logic,casual,cozy,3d,rotate,daily,collect,offline,boss

Apple matches singular and plural, and combines keywords with the name and subtitle
("block puzzle", "puzzle game", "cute animal rescue"), so single words go further.

## Description (4000 max)

The Play Store's (store/aso.md), adapted: no Wi-Fi/Play wording, the ads and
purchases line kept from the live iOS text. About 2,000 characters.

    Crack eggs, match blocks and rescue the cutest critters in this cozy, relaxing block puzzle game!

    Your ship crash-landed on a strange planet, and the critters are stuck inside giant eggs. Spin each egg all the way around, aim your falling block and match three or more to dig a path through the shell. Open an escape hole and catch your critter as it pops out!

    A FRESH TWIST ON BLOCK PUZZLES
    • Spin the 3D egg in any direction – every turn shows a new puzzle
    • Match 3 or more blocks, slide pieces into place and set off chain reactions
    • Easy to learn, with a gentle start and short levels you can finish in minutes
    • Hundreds of levels that grow into a real brain teaser

    BOSS BATTLES
    • Beat the Big Bad Woof: match beside its weak spots to crack the egg and free the critter inside
    • Chain-reaction levels where one match sets off a cascade of blasts

    CLEVER BLOCKERS
    • Fog, creeping vines, geodes, prisms, armoured stones, tie-downs, locks and keys
    • Each new blocker arrives with a quick, hands-on lesson

    HANDY BOOSTERS
    • Bombs, Any Piece and Rocks for when you're stuck
    • No timers on regular levels – think as long as you like

    COLLECT CUTE CRITTERS
    • Rescue kitties, puppies, bunnies, pandas and 100+ more adorable hand-drawn critters
    • Complete themed Collection Sets for bonus coins
    • Open chests full of coins, materials and rewards

    REBUILD YOUR CAMP
    • Build a cozy camp and fix your crashed spaceship
    • Every season, fly to a new themed planet: autumn, Christmas, New Year and Valentine's

    CLIMB THE LEADERBOARDS
    • Climb the daily, weekly and season leaderboards
    • Cheer on rivals (or tease them!) with fun stickers
    • Finish in the top 3 to win coins
    • Invite friends with your friend code and earn rewards

    SOMETHING NEW EVERY DAY
    • A new Daily Egg puzzle every day
    • Daily streaks, quests and a seasonal Battle Pass

    RELAX AND UNWIND
    • Soft pastel art and calm music
    • Play offline, any time (leaderboards and stickers need a connection)
    • Play in English, Spanish or French: pick yours in Settings

    If you love block puzzles, match 3 games, logic puzzles and cozy brain teasers, Egg Escape is made for you. Can you save every critter?

    Egg Escape is free to play, with optional in-app purchases and ads. Remove the ads with the No Ads Pass.

Updated 4 Dec 2026 for 1.4.0 (boss battles, chain-reaction levels, the catch,
Invite Friends, 100+ critters: 104 in the Collection). Set on 1.4.1 (build 19,
8 Dec 2026) with the proposed keywords, and the last line's "Egg Escape: Puzzle
Break is free to play" shortened to "Egg Escape is free to play" for the new name.

## Screenshots

Live: 6 per device (iPhone 6.5", 6.7", iPad 13"), made 6 Oct 2026 for 1.0: none show
the leaderboards, stickers, the Battle Pass or a seasonal planet. Apple allows 10;
the first two are what most people see in search, so they carry the pitch.

On 1.3.4, in this order. iPhone (6.7" and 6.5"): captioned like the Play set, by
tools/make_ios_screens.tscn from raw 1080 x 1920 screens in store/screenshots_src/
(git-ignored; tools/store_shot `--size=1080x1920`: `game --level=14 --drops=3
--wait=5`, `win --level=8 --wait=4`, `leaderboard --fake --release --wait=4`,
`collection --collected=40`, `home --built --release`, `battle_pass --release`,
`game --level=50 --drops=2`, `game --level=37 --drops=2`). iPad 13": the same screens
rendered at 2048 x 2732 with no caption and **no phone frame** (an iPhone frame on an
iPad screenshot is a 2.3.3 rejection). Upload: `tools/asc.py screenshots`.

| # | Caption | Screen (store_shot) |
|---|---|---|
| 1 | Spin the egg, set critters free! | `game` part dug, a bright level |
| 2 | Match 3 to crack the shell | `game` mid-chain, more dug |
| 3 | Rescue over 80 cute critters | `win` card with a rare critter |
| 4 | Climb the ranks & send stickers (was "Race real players" until 1.3.9) | `leaderboard` (the editor's fake board: made-up names, a sticker card) |
| 5 | Collect them all | `collection` `--collected=40` |
| 6 | Build your camp, fix the ship | `home` `--built` (`--planet=christmas` from 1 Dec) |
| 7 | A new Battle Pass every season | `battle_pass` (Christmas from 1 Dec) |
| 8 | A new Daily Egg every day | `streak` or the Daily Egg |

Christmas shots (6, 7) are worth making for an update shipped in late November or
December; swap them back after the season.

## Preview video (optional)

None today. 15-30 s, portrait, recorded from the game: an egg spinning, a block
dropped, a chain, the shell cracking, the critter popping out, then a quick pan
of Home and the leaderboard. App Store previews autoplay muted, so no voice-over;
the first 3 seconds should show the egg spinning.

## Christmas screenshots (1–29 December)

The Play set's Christmas dress (store/aso.md, "Christmas listing") at Apple's
sizes: `tools/make_ios_christmas_screens.tscn` renders the eight captioned
shots into `build/store/ios_christmas/<size>/01.png`–`08.png` (iPhone 6.7"
1290x2796, 6.5" 1284x2778, iPad 13" 2048x2732) from the raw screens in
store/screenshots_christmas_src/ (the store_shot commands are in store/aso.md).
Made 28 Nov 2026; uploaded on 1.4.0 (build 18, submitted 3 Dec 2026). Uploaded
with (`tools/asc.py screenshots <loc-id>
build/store/ios_christmas/<size> <APP_IPHONE_67|APP_IPHONE_65|APP_IPAD_PRO_3GEN_129>`
for each set). Re-rendered 4 Dec 2026 with the Play set's new order (02 the
catch, 03 the Shell Keeper, 07 "Collect 100+"; "Clever blockers" dropped), to
upload with the next iOS version: uploaded on 1.4.1 (build 19, 8 Dec 2026). After 29 December, put the all-year set
(`build/store/ios_captioned/`) back with the version after that.

## New Year screenshots (29 December to 25 January)

The Play set's New Year dress (store/aso.md, "New Year listing") at Apple's sizes:
`tools/make_ios_newyear_screens.tscn` renders the eight captioned shots into
`build/store/ios_newyear/<size>/01.png`–`08.png` (iPhone 6.7" 1290x2796, 6.5"
1284x2778, iPad 13" 2048x2732) from the raw screens in store/screenshots_newyear_src/,
in the same layout the Christmas set went through review with. Made 18 Dec 2026.
Screenshots go to review with a version, so they need an iOS version submitted around
the 29th; upload with `tools/asc.py screenshots <loc-id> build/store/ios_newyear/<size>
<APP_IPHONE_67|APP_IPHONE_65|APP_IPAD_PRO_3GEN_129>` for each set. Without a new version
then, the Christmas shots stay up until one is.
