# iOS build

What is done in the repo and what still needs an account or a console.
Egg Escape follows Duckdoku Blast's iOS setup (`duckdokublast/docs/ios.md`);
the same Mac, Xcode, Godot 4.7.2 and App Store Connect API key are used.

## Done in the repo

- **Export preset "iOS"** (`export_presets.cfg`, preset.2): bundle id
  `com.jvea.eggescape` (same as Android), iPhone + iPad, portrait, min iOS 15,
  version 1.0 build 1 (must match the App Store version), Team ID `75DDPXBG45`, exports an Xcode project to
  `build/ios/EggEscape.xcodeproj`. Icon `icons/icon_ios_1024.png` (the app
  icon, 1024, no alpha). Launch screen = the studio logo on the studio-splash
  blue, so it flows into the game's own splash. The ATT prompt text and
  `UIRequiresFullScreen` are in `additional_plist_content`.
- **Verified 7 Oct 2026**: `./tools/ios-setup.sh` exports, and an unsigned
  `xcodebuild` of the project succeeds.
- **Godot must be 4.7.2** (not 4.7.1): the AdMob addon's iOS binary
  (`addons/admob/downloads/ios/ios-template-v4.7.2.zip`) is per patch version.
- **AdMob**: `addons/admob/ios/bin` and `downloads/` (12 MB, git-ignored) were
  copied from Duckdoku's checkout; if missing, the addon re-fetches them, or
  copy them from `~/Desktop/duckdokublast/addons/admob/`. The iOS app id
  (`admob/general/ios/app_id`) is not set in `project.godot`, so the addon
  uses Google's **test** id, and
  `Ads.AD_UNITS_LIVE["ios"]` is empty: iOS shows Google's test ads until the
  real ids go in (below).
- **Billing**: `scripts/meta/billing.gd` has the StoreKit path; it switches on
  when the `InAppStore` singleton exists (`ios/plugins/`, copied from
  Duckdoku, `plugins/InAppStore=true`). The Output says
  `[Billing] simulated backend` if it is missing: do not ship that.
- **Screenshots**: `tools/ios-screenshots.sh` renders the six App Store shots at
  the three Apple sizes into `build/store/ios/` (resumable: delete a file to redo it).
- **Tools**: `tools/ios-setup.sh [check|release]` (export), `tools/ios-upload.sh`
  (release export, archive, upload), `tools/asc.py` (App Store Connect helper).

## iPhone Duo (foldable)

- Closed 1398x2034 px, open 2670x1878 px (either way up: the open display ignores the
  portrait lock). The camera and status bar run down one **side**, so the safe area is
  uneven: use `TSUI.safe_left/top/right/bottom()`, each on its own. Screens re-read them
  when the phone folds or turns (`TSScreen._fit_safe`, `game.gd` `_fit_insets`), and menu
  columns stop at `TSScreen.MAX_COLUMN` wide. `tests/foldable_test` covers it.
- **Build with Xcode 27.1 or later.** The iOS 27.1 SDK fills both displays; 27.0 stops short
  of the status bar; Xcode 26 shows the game in a small window in the middle of the open
  display. An app built with the iOS 27 SDK must use UIScene or it dies at launch: Godot 4.7
  has it, but the plugins (AdMob, Meta, Firebase, EggNotify, EggReview) must be checked on it.
- **Check in the Duo simulator (Device Hub)**: close, open, turn and half-fold it on Home and
  mid-level. `UIRequiresFullScreen` (kept: without it an iPad app must support every
  orientation) is deprecated from iOS 26; make sure it does not stop the game resizing.
- Preview here: `tools/store_shot.tscn -- --size=1398x2034 --insets=0,0,110,20` (left, top,
  right, bottom; the 110 is a guess at the camera strip).
- Store: Duo screenshots are 1398x2034 (`tools/ios-screenshots.sh` makes them); they earn the
  "made for iPhone Duo" badge, and are required from April 2027 for iOS 27.1 SDK builds.

## Privacy manifest

The iOS preset keeps `privacy/tracking_enabled=false` (NSPrivacyTracking) and an empty
`tracking_domains`. **Do not set tracking true without listing tracking domains**: build 4
(tracking true, no domains) was marked *Invalid* by App Store Connect ("invalid tracking
information") and bounced the whole review submission, while builds 1-3 (false) passed.
If it is ever turned on, list the ad domains too, knowing iOS then blocks them until the
player allows tracking, which stops most ad requests. Google's own manifest lists none,
and Duckdoku ships with false. The App Privacy answers in App Store Connect are separate
and do declare tracking. The ATT alert itself comes from the AdMob **IDFA explainer** message (published 2 Nov 2026, after App Review could not find the alert): without it UMP never shows ATT outside Europe. See docs/app-review-reply.md.

## Still to do, in order

1. **AdMob**: **done 7 Oct 2026**: iOS app "Egg Escape: Puzzle Break"
   (`ca-app-pub-6257234803503517~5835361087`) with units `egg_escape_rewarded`
   (`.../8642232686`) and `egg_escape_interstitial` (`.../8915810831`), in
   `project.godot` and `Ads.AD_UNITS_LIVE["ios"]`. The app is on the published
   consent (GDPR) message "Egg Escape European regulations message" (iOS and
   Android, 7 Oct 2026; it can take an hour to appear). After launch, link it to the App Store listing (Apps > Add store). New units can
   take up to an hour to serve, and nothing fills until the app is approved.
   `tetrisphere/test_ads` (on, for Android's closed test) applies to Android
   only, so iOS release builds show live ads (build 2 onward).
2. **Apple Developer**: register the bundle id `com.jvea.eggescape`, then
   create the App Store Connect app (name "Egg Escape: Puzzle Break", SKU
   `egg-escape`). Create an **App Store provisioning profile** named
   `Egg Escape App Store` for it (the Apple Distribution certificate from
   Duckdoku is reused); `tools/ios-upload.sh` expects that name.
3. **In-app purchases**: **done 7 Oct 2026** (app 6819941762): all 19 ids in
   `Billing.PRODUCTS`, `READY_TO_SUBMIT`, with USD prices, en-US text, all
   territories and review screenshots (`tools/asc_iaps.py`, re-runnable).
   Every id has an `egg_` prefix because **Apple product ids are unique across
   the whole developer account** and Duckdoku already used `coins_5000`,
   `no_ads_pass` and others. Use the same ids in Play Console. They are
   submitted with the first version ("Add for Review", tick them all).
   `egg_popup_hatch_day_2026` must be live before that sale (26 Nov).
   `egg_popup_christmas_2026` (added 28 Nov 2026) must be approved before the
   Christmas Feast (21-27 Dec): re-run `tools/asc_iaps.py` and submit it.
   Created and submitted with 1.3.9 (build 17) on 28 Nov 2026.
4. **Listing**: filled in 7 Oct 2026 by `tools/asc_listing.py` (re-runnable):
   description, keywords, subtitle, promo text, categories (Games > Puzzle,
   Casual), age rating 4+ (ads are the only "yes"), copyright, manual release,
   privacy URL, price Free, and the three screenshot sets. **Still by hand:**
   - (Support URL is set: `store/support.html` is published at
     https://jvea03.github.io/duckdoku-privacy/egg-escape-support/)
   - **App Privacy** (the API can't): as Duckdoku: ad data used for tracking,
     purchase history for app functionality
   - **App Review contact** (name, phone, email) and notes ("No account needed")
   - **Content rights**: whether the app uses third-party content
     (the music in particular)
   - **Availability**: all territories except the 27 EU countries
5. **Screenshots**: uploaded 7 Oct 2026 (all three sets, processed). Rendered (`./tools/ios-screenshots.sh`, 7 Oct 2026) in
   `build/store/ios/<size>/`: Home, the egg part dug, the win card, Shop,
   Collection, Battle Pass. Upload 1290x2796 (6.7"), 1284x2778 (6.5") and
   2048x2732 (iPad 12.9") to the version.
6. **Privacy policy**: `store/privacy.html` now describes AdMob, the ATT prompt
   and the store purchases. Publish it as `egg-escape.html` in the
   `duckdoku-privacy` repo **before** the build goes to review.
7. **Test**: `./tools/ios-setup.sh`, open `build/ios/EggEscape.xcodeproj`, sign
   in with the Team, run on the phone: ATT prompt, consent form, a test ad,
   real store prices, a sandbox purchase, Restore Purchases, notch insets.
8. **Upload**: builds 1-8 of 1.0 uploaded 7-17 Oct 2026 (3 adds the QA fixes, leaderboard/Clubs "Coming soon", live iOS ads; 4 was rejected as invalid by the tracking change below; 5 is 3 plus a new build number; 6 adds the sliding-lesson fix; 7 adds the Collection-lesson fix; 8 adds the Shop scroll fix and 36 later commits: rewarded ads, new blockers, Battle Pass seasons, Home zoom). For the next,  bump `application/version` in the preset, `./tools/ios-upload.sh`,
   attach the build, set release to **Manual**, then Add for Review.
9. **Countries**: Pricing and Availability: every territory **except the 27 EU
   countries** (same as Duckdoku). It is a by-hand edit (the API key cannot
   change availability), and it must be done **before** pressing Release.
10. After approval: link the AdMob iOS app to the store listing, switch
    `tetrisphere/test_ads` off for the public Android release (iOS is already live), press Release.

**AdMob verification (16 Nov 2026):** the iOS AdMob app is linked to the App Store
listing (6819941762) and awaiting AdMob's review. Marketing URL set to
`https://jvea03.github.io` on version 1.3.4 (saved while Waiting for Review), so
AdMob can find app-ads.txt there. Once 1.3.4 is live, press Verify app in
AdMob (Apps > Egg Escape: Puzzle Break > App settings).
**Verified 18 Nov 2026** (1.3.4 live 17 Nov; Apple's sellerUrl is https://jvea03.github.io):
AdMob's review is in progress, with limited ad serving until it is approved (2-3 days).

## Firebase Analytics (18 Nov 2026)

iOS now sends Firebase first_open and the game's events, like Android, so Google Ads
can run an iOS install campaign. See docs/analytics.md, "Firebase on iOS". On the Mac:
`./tools/ios-setup.sh` (step 3b builds `ios/plugins/egganalytics.*`; the export adds
the Firebase Swift package `egg_spm/`), then `tools/ios-upload.sh` as usual. On the
first run on a phone the Xcode console should show Firebase starting, and no
`[EggAnalytics] Firebase is not linked` line. App Privacy in App Store Connect
already declares analytics (Product Interaction, Device ID); add **Coarse
Location** (Firebase derives it from the IP) if it is not there.

## Meta SDK on iOS (built 25 Nov 2026: 1.3.8 build 14, uploaded; not run on a phone yet)

For Meta app-install ads on iPhone. Written on Windows, first built on the Mac for 1.3.8 (14):
the archive embeds FBSDKCoreKit, FBSDKCoreKit_Basics and FBAEMKit and the app links them.
Fixed on that first build: the local package's target path (`EggAnalyticsDeps`, not
`egg_spm`), a duplicate `SKAdNetworkItems` key (AdMob's list already has Meta's ids), and
`tools/ios-upload.sh` now fetches Meta's GitHub-hosted zips itself (`tools/spm_binaries.py`)
into SwiftPM's download cache, since xcodebuild's own download sat on a keychain prompt for
github.com (Deny is fine: the repo is public).

- **Meta app** (1108143348953147): iOS platform added 25 Nov 2026 with bundle id
  `com.jvea.eggescape` and App Store id 6819941762 (iPhone and iPad). No shared secret.
- **SDK**: `addons/EggAnalytics/export_plugin.gd` adds `facebook-ios-sdk` **17.4.0**
  (product `FacebookCore`) to the local `egg_spm` package beside Firebase, only when
  `tetrisphere/meta_app_id` and `meta_client_token` are set. 17.4.0 on purpose: 18.1.0 to
  19.0.1 ship an arm64e slice that can fail to launch on iOS 17/18 (changelog "Unreleased").
- **Info.plist** (same plugin): FacebookAppID, FacebookClientToken, display name,
  `fb1108143348953147` URL scheme (Meta's two SKAdNetwork ids are already in AdMob's list, so no second key), and auto-logging and
  advertiser-ID collection both **false**. Check the exported plist has no duplicate keys.
- **Plugin**: `ios_plugins/egganalytics` gained `setMeta(on)` and `attAuthorized()`. Every
  Meta class and selector is looked up by name and guarded, so a mismatch means "Meta
  does nothing" (the Output says `Meta SDK is not linked` / `has no initializeSDK`).
  `setMeta(true)` turns auto-logging on, collects the advertising ID only if the tracking
  prompt was answered yes, calls `initializeSDK` and `activateApp`. `setMeta(false)` stops
  logging and ID collection (the SDK cannot be un-started). Rebuild it with `tools/ios-setup.sh`.
- **Consent**: `TSAnalytics.sync_meta()` now covers iOS with the same rule as Firebase
  (yes on the card in the UK/EEA/Switzerland, Settings > Share usage data everywhere).
- **Unchanged on purpose**: `privacy/tracking_enabled=false`, no tracking domains (build 4 was
  rejected for tracking true without domains; see Privacy manifest above).

Before it ships: build on the Mac and check the Xcode console; confirm in Events Manager
that nothing arrives before Allow in a UK locale and that the Settings switch stops it;
App Privacy in App Store Connect: done 25 Nov 2026 (Coarse Location, Device ID, Product Interaction and
Advertising Data were already Third-Party Advertising, linked and tracking for AdMob; Purchase History
gained Analytics, Third-Party Advertising and tracking, since Meta auto-logs in-app purchases)
and `store/privacy.html` (done and published 26 Nov 2026: Meta on iPhone and iPad "from version 1.3.8";
true of 1.3.7 as well, so it went live straight away); then the Meta campaign.

**App Privacy, 3 Dec 2026 (for 1.4.0's Invite Friends; also covers the leaderboards):** added
**Gameplay Content** (App Functionality, linked, not tracking: the leaderboard name, critter,
stars and stickers, and an invited friend's name, critter and level shown to their inviter),
and **App Functionality** on **Device ID** (the one-way hash of identifierForVendor that lets a
phone enter one friend code). User ID (App Functionality, linked) was already there. Apple's
product-page preview now lists Device ID under both "Linked" and "Not Linked", as it already did
Purchases after the 25 Nov edit: a purpose added to an existing type seems to be stored unlinked.
Re-saving with "linked" flipped is refused (Publish stays greyed), so it was left as is.

## Reminders (local notifications, written 11 Dec 2026 on Windows; not yet built)

The same reminders Android has (`scripts/meta/notify.gd`: chest, build, expedition back,
Daily Egg / streak / welcome-back gift, three-day nudge; none between 9 pm and 9 am).
They live in our own plugin, `ios_plugins/egganalytics`, as `notifyCancelAll`,
`notifySchedule(id, title, body, seconds)`, `notifyHasPermission` and
`notifyRequestPermission` (UNUserNotificationCenter; `UserNotifications.framework`
added to the .gdip). `notify.gd` uses them when the `EggAnalytics` singleton has
`notifySchedule`, so an older build simply has no reminders.

- **Build:** nothing extra. `tools/ios-setup.sh` step 3b rebuilds the plugin because its
  sources are newer than `ios/plugins/egganalytics.gdip`. If the compile fails, the
  error will be in `egganalytics.mm`'s "Reminders" block.
- **No push entitlement or APNs key is needed:** these are local notifications.
- **Rating prompt (same plugin):** `requestReview()` shows Apple's rating sheet
  (SKStoreReviewController, `StoreKit.framework` added to the .gdip). Home asks after a
  win at the same levels as Android (`TSProfile.review_due`: level 12, then every 25,
  3 asks at most). It never shows in TestFlight; a development build
  shows it every time (submitting there does nothing).
- **Check on a phone:** after the "Stay in the loop?" pop-up on Home (Yes), iOS asks
  for permission once. Then start a chest, go to the home screen and wait; or set a
  short expedition. Settings > Reminders in the game turns them off. Returning to the
  game clears pending and delivered reminders.

## Deep link eggescape:// (added 11 Dec 2026; next build)

`addons/EggAnalytics/export_plugin.gd` writes one `CFBundleURLTypes` entry with the
schemes `eggescape` and (with the Meta SDK) `fb<meta app id>`. Any `eggescape://...`
link opens the game at its home screen; the path is not read yet.

App Store In-App Events need an "Event Deep Link". The Christmas 2026 events
(submitted 11 Dec, before this build) use `fb1108143348953147://event/<name>`.
Use `eggescape://event/<name>` for events created after this build is live.

Phone check: after installing, type `eggescape://` in Safari's address bar. It
should offer to open Egg Escape.
