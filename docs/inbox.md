# Sending messages and gifts

Players get messages from `store/inbox.json`. Edit it, commit and push to `main`,
and phones pick it up the next time Home opens (allow a few minutes for GitHub's
cache). No app update is needed once a version with the inbox is live.

```json
{
  "messages": [
    {
      "id": "thanks-2026-11",
      "title": "Thank you!",
      "body": "Thanks for playing Egg Escape. Here's a little something.",
      "rewards": {"coins": 5000, "bomb": 2},
      "min_level": 5,
      "from": "2026-11-20",
      "until": "2026-11-30"
    }
  ]
}
```

| Field | Needed | Meaning |
|---|---|---|
| `id` | yes | Unique, and never reused: a phone that collected this id never sees it again |
| `title` | yes | The heading |
| `body` | no | The text, up to 200 characters (anything longer is cut off) |
| `rewards` | no | Any of `coins`, `materials`, `bomb`, `swap` (the Any Piece), `rocks`, `skips` (time skips), `tier_skips` (Battle Pass Tier Skips), `pass_tickets` (10 unlock that season's premium pass). With none, the button says OK |
| `min_level`, `max_level` | no | Only players on these levels |
| `min_streak` | no | Only players on this login streak or longer |
| `from`, `until` | no | Dates, `YYYY-MM-DD`, in the player's local time, both included |

Things to know:

- **The file is public**, because the repo is. Don't put anything private in it.
- **Check the JSON before pushing.** A broken file is ignored, so phones keep the last good one; a message missing `id` or `title` is skipped.
- **A reward can be collected again after a reinstall**, because what's been collected is saved on the phone. Reinstalling also resets progress, so it's rarely worth doing. Use `until` on every gift so old ones stop going to new players.
- **This file can't pick out one player**: the game has no accounts, so its rules are all a phone can check about itself. For one player, see "A gift for one player" below.
- Editing a message that's already out changes it for anyone who hasn't collected it. Changing its `id` sends it again to everyone.
- The inbox button sits under Settings on Home, always. A red count shows on it while messages wait; opened with none, it says so.
- The same file can also change ad frequency and other numbers: see [remote-settings.md](remote-settings.md).

## A gift for one player

From 1.4.3, you can send a gift to one player, privately, from the Firebase
console. It isn't in the public file: only that player's phone can read it.

1. **Find the player's id.** Firebase console → project `egg-escape-196b6` →
   Firestore Database → `boards` → a board they're on (say `weekly_W2915`) →
   `entries`. Use **Filter** on `name` == their leaderboard name. The
   document's id (about 28 letters and numbers) is their player id.
   With their friend code from Invite Friends, `invite_codes` → that code
   has it as `uid`.
2. **Add the gift.** Open the `gifts` collection (the first time:
   **Start collection**, id `gifts`) → **Add document** → **Auto-ID**, and add
   these fields:

   | Field | Type | Example |
   |---|---|---|
   | `to` | string | the player id |
   | `title` | string | `Sorry about that!` (needed) |
   | `body` | string | `Here are your coins back.` (up to 200 characters) |
   | `coins`, `materials`, `bomb`, `swap`, `rocks`, `skips`, `tier_skips`, `pass_tickets` | number | `5000` (any you want) |
   | `until` | string | `2026-12-31`, optional: after it, it isn't shown |

3. **Save.** It shows in their Inbox the next time they open Home (a fresh
   start of the game). When they collect it, their phone deletes the document,
   so a gift still in `gifts` hasn't been collected yet.

Things to know:

- Only phones on 1.4.3 or later look for these gifts.
- The id belongs to the install. A player who reinstalled has a new one, so
  look them up again.
- Typing the id wrong sends it to nobody. Nothing else can go wrong: no phone
  can write or change a gift, and only the player it's for can read it.
- The rules for this are in `firestore.rules` (`match /gifts/{gift}`) and must
  be published once; see [online.md](online.md#deploy).
