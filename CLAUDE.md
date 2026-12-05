# Context for Claude Code

**This file holds the current state and the rules. The story of how they came about is in `HISTORY.md`**: every measurement, lab, correction and rejected approach up to 15 Nov 2026, under the section names used here. Read the matching section there before redoing anything this file calls settled, and before reopening a decision.

**Keeping it that way.** When something changes, edit this file to say what is true now, in as few lines as it takes, and write the story (what was tried, measured, seen or rejected, with dates and evidence) at the end of `HISTORY.md` under a dated heading. Rules and current facts here; narrative there. Code comments that cite "CLAUDE.md" and a section name mean `HISTORY.md` when the section is only a pointer here.

**Check `git log` and `/version`, not this file, for what has shipped.** This file isn't updated with every release.

## What it is

Ammy and Issun show what Apple Music plays on an iPhone as Discord Rich Presence on a Windows desktop.

```
iPhone ──https──▶ <machine>.<tailnet>.ts.net (Tailscale Funnel) ──▶ Issun, 127.0.0.1:8787 ──IPC──▶ Discord desktop
```

Everything is called **Ammy**: Home Screen name, Xcode target, scheme, source folder, bundle ID `com.local.ammy` (renamed from AMPresence on 8 Sept 2026).
**Don't change the bundle ID again**: iOS treats it as a new app, every user re-pairs, and nothing displays it.

The receiver is **Issun** (github.com/kaydenpmd/Issun, cloned at `C:\Users\links\Repos\Issun`), and it is the only one. Don't redesign it. Its CLAUDE.md is the reference for its code, settings, logs and the Discord-side lessons (playhead anchor, rejected payloads, IPC).

Retired on 25 Sept 2026, by the owner: relay.py ("kill relay.py it's obsolete"; last copy `git show 3b7875c:bridge/relay.py`, no fallback) and kaydenpmd.net as an endpoint ("stop using kaydenpmd.net across this entire thing in favor of tailscale"). The endpoint is Tailscale Funnel only. The AltStore source stays on `apps.kaydenpmd.net` ("altstore can stay using my site").

**Leftovers on the PC, the owner's to remove:** the old relay in `C:\Users\links\Python Scripts` and the disabled `Ammy Relay` logon task (never enable it; it would fight Issun for port 8787), and the `cloudflared` Windows service, still running on 4 Nov 2026 (remove from an elevated shell; its token is in the service's registry `ImagePath`). Never offer the old tunnel as a way to reach the receiver.

## Why it's built this way

Discord has **no Rich Presence SDK on iOS**. The sanctioned path is a local IPC socket (`\\.\pipe\discord-ipc-0`) that only the desktop client exposes. Setting presence from the phone would mean a Gateway WebSocket with a user token, which is self-botting, against ToS, and gets accounts terminated. So the phone never talks to Discord; it POSTs JSON to the receiver, which uses IPC. **Any change that moves Discord communication onto the phone is wrong.** The accepted cost is that presence needs the PC awake with Discord open.

## What Ammy is, in anything a user reads

**Ammy is a sender**: it reads Apple Music's now-playing state and POSTs it to an HTTPS endpoint the user chooses. It's built to pair with Issun and works with anything that accepts the POST.

- The site (`public/`), `NSAppleMusicUsageDescription` in `project.yml` and the app's UI stay **receiver-agnostic** and never name Discord. The UI says **Endpoint**, not Relay.
- The listing's subtitle and description, the README and the site's prose are the owner's to write (3 Nov 2026). The subtitle is written: "Send your music somewhere" (the owner, 25 Nov 2026), `subtitle` in `source.config.json`'s `app` block. Still unwritten: `localizedDescription` is empty, the README is the name only, the site has its buttons and facts from `source.json`. Don't fill them in.
- Since 26 Nov 2026 interface text is Claude's to write by the platform's rules, and the owner OKs it before it ships (global CLAUDE.md, a trial since 26 Nov 2026).
- Check what isn't prose too: the listing's accent colour is system blue `#007AFF`; it was once Discord's blurple, from the old framing.
- This file documents the Discord receiver, accurately. The rule is about what Ammy is, not about removing Discord facts.

## The icon

An album cover being sent: Albums' black tile with two waves leaving it in Albums' greys, black on white, plus white-on-black dark and tinted versions, drawn by `scripts/make_icon.py`. No music note, no receiver named: "ammy's just represents music, and issun's just represents chat". Issun's icon is the other half (the waves arriving at a speech bubble), white on Discord blurple since 14 Nov 2026.

`public/ammy-icon.png` is a copy of `AppIcon.png`, listed as `ammy-icon.png?v=2`. **Bump `?v=` whenever the icon changes**: SideStore caches by address.

## Layout

```
project.yml                          XcodeGen spec; no .xcodeproj is committed
.github/workflows/publish-source.yml On push to main: build, GitHub Release, source.json
.github/workflows/build-ipa.yml      Called by the above; unsigned IPA + simulator build
scripts/build_source.py              Regenerates public/source.json
scripts/make_icon.py                 Draws the app icon, like Albums' script of the same name
scripts/measure_marquee.py           Times a scrolling line in a screen recording
scripts/continuous_corner.py         Writes the icon clip paths in public/store.css
source.config.json                   AltStore listing metadata (user-facing copy)
public/                              Cloudflare Pages site (The site, below) and source.json
PUBLISHING.md                        One-time setup for the AltStore source
HISTORY.md                           How everything got this way
local/                               Private notes and data, never committed (.git/info/exclude)
Ammy/
  AmmyApp.swift                      SwiftUI entry point + settings screen
  PresenceController.swift           Wires playback changes to pushes; failure announcing
  NowPlayingMonitor.swift            MediaPlayer observation; store ID + cover art
  PresenceRelay.swift                HTTPS client for the endpoint; PushOutcome
  KeepAlive.swift                    Silent audio to survive backgrounding
  KeepAliveJournal.swift             The keepalive's on-disk log; its tail rides the next run's pushes
  Diagnostics.swift                  The phone's self-report, sent with every push
  SilenceWatchdog.swift              Notification for when the app isn't running
  EventLog.swift                     Link history: failures, interruptions, recoveries
  LinkHistoryView.swift              The History screen
  CodeScanner.swift                  VisionKit QR scanner for the endpoint and key
  ReceiverKey.swift                  The Key field's value, kept in the Keychain
```

## Telling builds apart

- **Receiver**: `GET /version` answers `issun <version> (<build>)`, and every response has it in `X-Ammy-Relay`. Never write the current version here; ask `/version`.
- **iOS app**: the **Version** row, such as `1.0 (7)`. The build number is `git rev-list --count HEAD` of the built commit; the IPA is `Ammy-1.0-b7-a1b2c3d.ipa`. `MARKETING_VERSION` in `project.yml` is the only number a human sets.

Receiver routes: `POST /now-playing` (the phone writes; 204 on success, 401 key, 404 path, 400 bad JSON), `GET /now-playing` (a projection, never the raw push, never triggers a lookup), `/health` (exactly `ok`; Shortcuts test for it), `/status` (`alive`/`stale`), `/diag` (the phone's last self-report, authenticated), `/art/<hash>.jpg` (open, because Discord's CDN can't send the key).

## The push

What every push includes that a receiver relies on:

- `seq`, milliseconds since epoch (not a counter, which resets on relaunch). The receiver drops a push whose `seq` isn't newer, and logs it.
- `app_uptime_s`, `app_version` and `diag` (Diagnostics, below). A push whose uptime fell further than its `seq` did comes from a new process and supersedes the old session (Issun's `PhoneState`).
- `"activity_name": "Apple Music"`, fixed in `PresenceRelay.push()` and changeable nowhere in the UI, by the owner's choice (14 Nov 2026). Issun sends it as the activity's name: "Listening to Apple Music". It names the player Ammy reads, not a receiver.
- `store_id` (`playbackStoreID`), `artwork_b64` once per track, `explicit: true` (only ever true), `live: true` with `duration: 0` for stations.
- `playing: false` pushes are check-ins too: a paused app keeps checking in.
- Key header `X-Relay-Key` (`X-Relay-Secret` still accepted).

## Rules from bugs already paid for

Each has its full story in `HISTORY.md` under "Gotchas already paid for" or the named section.

**The bottom bar.**
- The bar is a `safeAreaBar` on the **`NavigationStack`, not the Form**. On the Form it makes the large title jump on collapse (a SwiftUI defect; lab on `jitter-lab`, Feedback report drafted there, waiting to be filed from the owner's account). Seen fixed on the owner's SE, build 150.
- Because a stack doesn't pass its bar's inset to lists (FB23732628), the page gets the bar's room as **UIKit** safe area: `BarRoom`, a view controller inside the page, sets `additionalSafeAreaInsets.bottom` on the view controller the navigation controller holds for the page, from the window's own inset up to the bar's top edge, the keyboard included while it's up (`barRoom`). Since build 208; builds 158 to 201 used `.safeAreaPadding(.bottom, barHeight)`, the same room for the Form but inside SwiftUI only. Not `contentMargins`, which replaces the list's own 20 pt instead of adding to it.
- The page shows a copy of the bar while sliding to and from History (`PageTransitions`, `viewWillDisappear` to `viewDidAppear`); the stack's bar steps aside without animating. The copy lays out inside the page's safe area, which ends at the bar's top, so it's offset down by `barHeight`. **Don't fade the stack's bar**: tried in builds 150 to 154, looked worse.
- `bottomSafeArea` is read from a `Color.clear` background with `.ignoresSafeArea(.keyboard)`, so it stays 0 or 34 while the keyboard is up. The bar pads `edgeGap` (38 pt) above the screen edge, or `keyboardGap` (10 pt) above the keyboard when it's up. Reading it without ignoring the keyboard hid the bar behind it from build 77 to 172. iOS leaves the keyboard out of screenshots while the secure Key field is focused; trust frames.
- **The buttons sit where iOS puts its own wide bottom button**, the owner's choice (19 Nov 2026, build 212): "bottom button no keyboard: match the higher more narrow standard you found / bottom button with keyboard: same width but 10 points above the keyboard / same for split buttons". `sideGap` and `edgeGap` are 38 pt, the Continue on iOS's Welcome and What's New sheets; `keyboardGap` is 10 pt, the bottom search bar's distance above the keyboard, since the wide button has no place there (on Apple's sign-in page the keyboard covers it). With the keyboard up the sides go back to `keyboardSideGap`, 21 pt, the bar's width until build 208 (the owner, after the first pictures: "let's make em the previous wider width when the keyboard is up"); the width changes with the keyboard's own animation. They're measured numbers, as the system exposes none (design library `apple/ios-bottom-bar-widths/`). The height stays the system's large control, 50.5 pt; Apple's button is 52, which no control size gives. On an SE, with no keyboard, the page's rows show around the narrower buttons, which the owner saw before choosing. Until build 208 the bar sat at the floating tab bar's 21 pt, sides, bottom and keyboard alike. `.padding(.horizontal)` with no argument is 16 pt, which is wrong.
- **Don't draw a background behind the bar.** `safeAreaBar` applies the system's scroll edge effect, which iOS 27 changed and Ammy picked up with no change of its own.
- Rejected, not worth retrying: `safeAreaInset`, `contentMargins` with an overlay, `UIScrollEdgeElementContainerInteraction`, a `.bottomBar` toolbar.
- **Picture in Picture rests above the bar** (build 208). iOS rests PiP 10 pt above the bottom safe area the app reports to SpringBoard (`primaryWindowOverlayInsets`; 24 pt on iPad), and only UIKit's safe area counts: tab bars, bottom toolbars and `additionalSafeAreaInsets`, never `safeAreaBar` or `.safeAreaPadding`. `BarRoom` is what reports the bar, so whatever reserves the bar's room has to stay in UIKit's safe area. With the keyboard up the room includes the keyboard, so PiP rests above Stop and Restart too; over History, which has no bar, it drops to the bottom (HISTORY.md, 18 Nov 2026; design library `apple/ios-pip-placement/`).

**The main screen.**
- No section headers under the large title (the owner chose "Option 1", 2 Nov 2026, build 158; HISTORY.md "No section headers on the main screen").
- VoiceOver reads the song card as "Now Playing, <title>, <artist>": `accessibilityLabel(content:)` straight after `.accessibilityElement(children: .combine)` (build 164).
- Glass button styles are already interactive; don't add `.glassEffect(.regular.interactive())`. Stop (`.glass`) and Start/Restart (`.glassProminent`) sit in a `GlassEffectContainer` and morph through `glassEffectID`. **When a question is about how something feels, build it and touch it.**

**Playback.**
- `currentPlaybackTime` reports the previous song's position for a second or two after a change. `PresenceController` re-reads it at send time and sends a correction 2.5 s after every change. Don't remove either.
- Live stations have a NaN position. Send `duration: 0` and `live: true`; never the real length with position 0 (the bar snaps back every heartbeat). `PresenceRelay` checks `isValidJSONObject` first, because `JSONSerialization` raises an Objective-C exception on NaN that `try?` can't catch.

**The keepalive.**
- **Never conclude the keepalive is off.** `running` means "we want silence"; a failure leaves it true and a 10 s timer retries. Handled stops: an interruption, a media services reset, a configuration change, a failed `resume()`.
- **Never rely on `.ended`**: iOS often doesn't deliver it (`int=12/4` once). The retry loop, the 10 s `engine.isRunning` check and `keepAlive.verify()` on every push all stay.
- A refused `engine.start` makes the next try build a fresh engine (build 167). Since build 181 `.began` itself tries a restart at once and at +1 and +3 s (`KeepAlive.restartAfterBegan`).
- No background-task hold (parked 11 Nov 2026; the lab found ways it gets the app killed outright). Revisit only with journal evidence, and then with the guards in HISTORY.md, "The keepalive hold, parked".

**Notifications.**
- `requestAuthorization` must be called, because `add()` on an unauthorized center succeeds and delivers nothing. `PresenceController.start()` does it.
- `SilenceWatchdog` is inverted on purpose: a notification 15 minutes out, re-scheduled on every successful push, so it fires only if Ammy stops. It survives force quit and power-off. Don't replace it with death detection.

**Failures.**
- **Every failure path logs.** Silent failure is this project's recurring bug.
- Every terminal failure is a `FailureNotice` through `fail()`: status row to Disconnected, recorded in `EventLog`, announced as a popup when the app is active and a notification otherwise (`ammy://notify` asks for the notification). The status row shows state only, never a reason.
- A notice has a `summary` (History's label) and an `explanation` (likely cause and what to check). When adding a case, write both, about "the receiver" and "the address", never a product.
- `secureConnectionFailed` usually means Funnel couldn't reach the PC, not a certificate fault.

**Build config.**
- No `.xcodeproj`; CI generates it with XcodeGen. `SWIFT_VERSION` is a language mode: 4.0, 4.2, 5.0 or 6.0.
- Don't transcribe config from screenshots. Paste values; print `.Length` to check a secret.

## Diagnostics

Issun's log is `%LOCALAPPDATA%\Issun\issun.log`, its check-in history `%LOCALAPPDATA%\Issun\uptime.log`, and its window's Diagnostics section shows the summary. **Read them from PowerShell, not the Bash tool**, which shows a stale sandboxed copy.

The app can't report its own death, so every push includes a `diag` snapshot, and the receiver prints the last one onto the "phone stopped checking in" line:

```
phone stopped checking in  last seen 00:39:33  last state: engine=yes want=yes
route=BluetoothA2DPOutput resumes=1 fails=0 heals=0 cfg=0 routechg=1 int=0/0
mem=19MB state=background lpm=no thermal=fair appup=3554s devup=31067s
```

- `engine` (`AVAudioEngine.isRunning`) and `want` (what `KeepAlive` believes) disagree only when the keepalive is dead.
- `int=began/ended`: began ahead of ended is a missed `.ended`.
- `appup` is wall time since launch, so on a death line it's that process's lifetime. `devup` stops while the phone sleeps, so `appup` > `devup` is normal.
- `mem` is `phys_footprint` (what jetsam measures). Memory, Low Power Mode and thermal state have each been ruled out as causes.

**The phone's journal** (`KeepAliveJournal`, since build 167): every keepalive event goes to `keepalive.log` in Application Support (400 lines), and every 10 s tick stamps `keepalive.alive`. The next launch sends the previous run's last 25 lines (`prev_tail`) and stamp (`prev_alive`) until a push succeeds, and Issun (build 48 on) prints them once as `[keepalive] previous run ...` and `[keepalive] journal: ...` lines. Other fields: `fail_stage`, `fail_code`, `fail_run`, `fail_run_max`, `down_s`, `secs_since_fail`, `int_on_resume`, `int_reason`, `secs_since_began`, `secs_since_ended`; `last_error` ends with the code and its four characters (such as `[2003329396 'what']`).

**Killed or unreachable?** Both are silence to the receiver. Two fields decide it on the gap line: `app_uptime_s` (same process if it advanced by about the gap) and `pushfail=consecutive/total` with `offline=Ns` (the app knew it was failing). Verdicts read "the path failed, not the app", "suspended, no pushes failed", "stopped on the phone", "it died", or, in Issun's code since 15 and 16 Nov 2026, "updated, <old> -> <new>" when a new build ended the gap and "the phone restarted, devup <old>s -> <new>s" when a new boot did. A death line always shows `pushfail=0`; that's expected.

- **A gap isn't proof iOS killed the app.** Rule out the phone being off and the app not reopened after a reboot first. **If the new process reports a smaller `devup` than the death line (on its next line, or in `/diag`), the phone restarted**: `systemUptime` goes back only on a reboot. Issun builds before 16 Nov 2026 don't check this and write "it died"; 23 of the 75 up to that date were restarts. `local/reboot_census.ps1` sorts every line.
- Discount too the three wrong lines, where the next process had started before the gap (14 Sept 2026 14:59, logged twice; 16 Oct 2026 21:56:52; 8 Nov 2026 16:11:50), and any "it died" whose stamp names a newer app build than the line before it: an install ended that process or that gap (19 of the 75; HISTORY.md, 15 Nov 2026).
- **Don't split the log per version.** Lines are stamped `[issun <version> / app <build>]`; group them later.

## Artwork

1. **Catalog ID** (`store_id`): exact lookup. The normal path.
2. **JPEG from the phone** (`artwork_b64`), for tracks with no catalog ID: cached under a hash, served at `/art/<hash>.jpg`. Never yet run for real.
3. **Fuzzy iTunes Search**: best effort, floor 0.35 (`ArtMinScore`, locked by the owner). An `[art] weak match` line means the phone sent no store ID.

The phone sends the JPEG once per track, and Issun reuses the file on disk. When `MPMediaItemArtwork.image(at:)` returns nil for a streamed song, `NowPlayingMonitor` tries the artwork's `bounds` size, then iTunes Lookup by store ID (device region, once per track, 60 s back-off, dropped if the song changed). That lookup is the only request Ammy makes to anything but the endpoint.

## The explicit badge

The title's `Text` ends with a space and `e.square.fill` at `.imageScale(.small)`, in the title's own colour, nothing more (the owner's choice). The push says `explicit: true` only: `isExplicitItem`'s false can mean unrated. `explicit` is compared beside `Track.key`, so switching between clean and explicit editions pushes at once and restarts the marquee.

## The Now Playing row

Matched to the Lock Screen's player; the measurements and sources are in HISTORY.md under "The Now Playing row's proportions" and Open work item 10.

- **Artwork 57 pt**, a constant because the Lock Screen's is a literal (re-measure after major iOS releases). Covers are downsampled with ImageIO to the drawn pixels, and fitted, not cropped. Nothing playing: a plain `tertiarySystemFill` square.
- **14 pt** from the artwork to the card's side, top and bottom, and 12 pt to the text, on every iPhone. The row pads by the difference from the list's measured insets, read once they've been still for 150 ms. Not `listRowInsets`: a zero vertical one had no effect.
- **Corner**: 26 pt (the section's measured radius) less the average of the measured side and top gaps, never below 6. 12 pt with 14 and 14.
- Title Headline, artist Body, 17 pt each, one line each.
- **Scrolling** (`MarqueeLine`), Music's own: hold 3 s, scroll at 30 pt/s until the repeat takes the text's place, the whole loop through ease-in-ease-out; 32 pt gap; 20 pt fades, the leading one only over the copy that's leaving. Title and artist share one loop, sized by the longer travel. Stopped in the background, off under Reduce Motion. `scripts/measure_marquee.py` measures a recording.

## Clickable presence

| Field | Opens from | Source |
|---|---|---|
| `details_url` | the title line | `trackViewUrl` |
| `state_url` | the artist line | `artistViewUrl` |
| `large_url` | the cover art | `collectionViewUrl`, with `?i=` stripped |

Filled **only from the exact store-ID lookup, never fuzzy matching**. One link per artist isn't possible over RPC (tested 14 Nov 2026; design library, `discord/rich-presence-card/`). The album line (`large_text`) stays off, the owner's choice.

## Build and deploy

Push to `main` runs `.github/workflows/publish-source.yml`, unless the push touches only `**.md`, `public/**`, `scripts/**` or `source.config.json`. It calls `build-ipa.yml` on `macos-26`, which builds unsigned (SideStore re-signs) with build number `git rev-list --count HEAD`, then cuts a GitHub Release `v<version>-b<build>`, regenerates `public/source.json` and commits it back; Cloudflare Pages deploys it to `apps.kaydenpmd.net`. `build-ipa.yml` by hand builds without releasing.

**Pushing to main is releasing.** The newest commit's message, minus trailers, becomes the release notes and SideStore's What's New. `build_source.py` joins a paragraph's lines into one for SideStore (`reflow()`, 18 Nov 2026).

Albums is in this source too: its CI pushes `public/source.json` here, so `main` can change while you work (`PUBLISHING.md`). The repo is public because macOS minutes bill at 10× on private repos.

Install path is **SideStore** (needs only iTunes); AltStore works for those who have it, but nobody is sent to get it. Free accounts expire in 7 days; a paid account makes it 365 for that account only.

## The site

`apps.kaydenpmd.net` is the source's page, not Ammy's (the owner, 20 Nov 2026: "make it more of a general page"). `index.html` lists every app in `source.json` under the source's name and buttons; each app has a page at `/app/<slug>`, the last part of its bundle ID, served by `app.html` through `_redirects`. Both copy Apple's App Store website, measured in the design library (`apple/app-store-web/`), except an app's page on a phone, which copies the App Store app (below), and where the owner chose otherwise on 20 Nov 2026: the .ipa button first in the app page's header, before Add to SideStore and Add to AltStore, in Apple's blue. Where Apple's lockups have a View button, the site's have an .ipa button that downloads the app (the owner, 26 Nov 2026: "remove the view button ... actually give it an ipa button"); the lockup's name links to the app's page and is stretched over the rest of the lockup. Every .ipa button, in lockups and at the top of an app's page, has Pretendard's circled down arrow before the text (`ipaLabel` in `store.js`).

- **Every page on a desktop or tablet is in Apple's website frame** (28 Nov 2026), which `frame()` in `store.js` builds round `<main>`: from 484 px a sidebar, a third of the window up to 260 px, in view from 1000 px; under 484 px a 44 px top bar whose menu opens the same list; and a footer band. It contains only what the site has: the source's name from `source.json` in the place of Apple's wordmark, the site's pages as the sidebar's items (the source's page, then each app with its icon, the page on screen selected), and the source's address in the footer, where the line under the buttons on the front page went. Phones don't get the frame.
- **Pages show nothing until they're drawn** (`html.drawing`), as Apple's arrive drawn; `Store.start` draws every page, the 404 included, and always ends in the frame, an error included. A page with nothing to show is Apple's: one line in the middle of the page, Apple's own "The page you're looking for can't be found." or "An Error Occurred", and on a phone in the App Store app's colours.
- The website layout also has, from the audit of 27 Nov 2026 (design library, `audits/kaydens-source-site-2026-11-27/`): icons clipped to Apple's continuous corner at every size (`scripts/continuous_corner.py` writes every path in `store.css`) with no stroke, as Apple's website draws none, and no border or shadow on the header's icon, the ribbon under the band with Size its only badge, Apple's focus ring, dates as "Nov 20" or "11/20/2026", and the installed SF Pro loaded through `local()` so Edge on Windows applies its optical size. In a window under 484 px the header's three capsules run across the band under the icon. The owner hasn't seen that arrangement.
- **On a phone, an app's page is the App Store app's product page** (built 25 Nov 2026; the owner's yes was for app pages on phones only), because Apple hands every iPhone to the app and none sees the website's phone layout. It is the phone block of `store.css`, applied by touch and size (`(hover: none) and (pointer: coarse)`, under 600 px wide or, turned sideways, tall), never the user agent, to `html.product`; the markup is shared, and a page with nothing to show swaps the class for `missing`. Tablets and desktops keep the website: the iPad spec is estimates.
- **Live since 26 Nov 2026** (`8c0692d`; the owner, after the pictures: "Push it"). The pictures, the table of spec against page and the measuring scripts are in `local/phone-layout/`.
- **Checked on the owner's iPhone** (26 Nov 2026, dark, beside Netflix Game Controller's product page): the rounded numbers, hairlines and colours are right, and the text at 11, 15, 16 and 22 px sat half a point off, because Safari on iOS rounds a font's ascent and descent up where the WebKit the page was built with rounds to the nearest. `ff64b81` sets the margins for iOS, live since 26 Nov 2026 (the owner: "Push it").
- **The header's three buttons run across the page under the icon**, .ipa first, with nothing where the app's one Get goes: the owner's choice of three arrangements shown (25 Nov 2026: "c").
- Its numbers are the spec's (`apple/app-store-ios/NOTES.md`; section 12 there says how a page gets them): exact in dark; in light every colour is the system's named one, because no exact light picture of the app exists. Provisional beyond that: Information (iOS 26's form), the description, the distances between sections below What's New, and the version line's distance under its heading (32.5, the owner's phone; other phones' differ).
- The ribbon has one cell, Size. The app's Category and Developer cells show an Apple glyph as their value, which the site can't show, and its other cells are things `source.json` doesn't say. Not copied either: the back and share buttons, screenshots (the source has none), the "more" link, the compact bar.
- What's New's date is the release's age, "4h ago" or "1d ago", up to six days; the app's forms under an hour and for a week or more aren't captured, so those show the full date.
- **Check a phone layout in Playwright's WebKit, not Edge, and predict iOS from it** (the scripts are in `local/phone-layout/scripts/`). Edge's phone emulation lays out at 1x and draws hairlines a whole pixel thick. WebKit on Windows rounds a font's ascent and descent to the nearest CSS px, Safari on iOS rounds them up, so `shoot.py` adds the difference for each text size (+0.5 px at 11, 15 and 16, −0.5 at 22, none at 13 and 17). A screenshot from the owner's phone is the real check.
- The app is researched in the design library, `apple/app-store-ios/` and `apple/app-store-ipados/` (23 Nov 2026), each with its spec in `NOTES.md` and its pictures listed in `IMAGES.md`. Exact, in dark, from the owner's iPhone SE: the top of the product page, the ribbon, What's New and the lockups. Estimates: everything in light and the whole iPad, from Apple's WWDC26 video frames and renders. The owner's captures of 26 Nov 2026 added the developer page, exact in dark, in spec section 7.0. Found nowhere for iOS 27: most of the sections below What's New. Section 10 of the iPhone spec lists what a capture pass on the owner's phone would settle; the simulator has no App Store.
- **On a phone, the front page is the App Store app's developer page, cut down to the owner's three pieces** (26 Nov 2026: "kayden's apps / buttons / pile of apps"; "the actual app store has a lot of details that i don't want"): the large title, the source's three buttons one under another across the page (the owner: side by side for two, "3 or more then vertical"), then every app as a shelf row with its .ipa capsule, in one untitled list. No back button, Latest Release, shelf headings, tab bar or address line (Copy still copies it). Its part of the phone block of `store.css`, on `html.home`, is from spec section 7.0 (measured from the owner's captures of 26 Nov 2026); the buttons' tops sit 30 under the title's baseline, as the Apps tab's capsules do, and the list 33.91 under them as on the app page. Scrolled, the title goes inline in a 44 px bar of the page's colour, which only a longer list would show; its size, weight and the bar's material aren't measured.
- **The front page's title is "Kayden's Apps"** (the owner's words, `TEXT.title` in `store.js`), on every layout and in its tab. The listing's name in `source.json`, which SideStore and AltStore show, and the app pages' tab titles still say "Kayden's Source".
- Lockup text stops 10 short of its capsule, on both pages: Apple's truncated lines run to x 267 (IMG_4076), and Ammy's tagline needs 174.5 of the 179 that leaves on an SE.
- **On a phone, moving between the site's pages is iOS's push and pop** (26 Nov 2026, the owner: "can you add in ios' animations"): cross-document view transitions in `store.css`, with the springs measured from the owner's recordings (design library, `apple/ios-pages-for-artifacts/NOTES.md`, Motion). A page reached by a link on the site pushes in; any other arrival, as by Back, pops (`store.js`, by a flag the click leaves in session storage). Pages draw themselves at once from the session's copy of `source.json`, so a page that slides in has its content. Both pages load `store.js` in the head and block rendering with `<link rel="expect" href="#drawn" blocking="render">` until the parser inserts `#drawn`, after the drawing script. Without them Chromium starts the slide before either script has run (27 Nov 2026). Not measured, so not added: tap highlights, dimming, shadows. Safari's own swipe back keeps Safari's motion.
- **No SF Symbols on the site.** Apple licenses them for apps on its own platforms, and the font download for mock-ups only; the owner agreed, 26 Nov 2026: "i'm not special". Pretendard, which the site already serves under the OFL, has symbols of its own among its alternates (circled and boxed arrows, chevrons, checks); the .ipa button's arrow is its character U+E139, set in Pretendard: a second `@font-face` for that one character makes a phone that has SF Pro fetch the font for it (285 KB, once) and hold the arrow back until it loads. Not a drawn copy of the glyph: the owner didn't want one (26 Nov 2026).
- Labels marked `sample` in `public/store.js` are Apple's words, as are the Not found and error lines. The capsule under them back to the source's page is the owner's, live "for now" since 20 Nov 2026 as `[text]`; under the trial its words are Claude's, "View Kayden's Apps" since 28 Nov 2026, OK'd by the owner that day with the menu button's "Menu" and Apple's Not found and error lines ("OK all"). The desktop sidebar as built is the owner's choice too ("Keep it", 28 Nov 2026).


## The receiver on the PC

Issun, at `%LOCALAPPDATA%\Programs\Issun\Issun.exe`, started in the tray from the HKCU Run key, settings in `%APPDATA%\Issun\settings.json`. Since 12 Nov 2026 it has been replaced often by local publishes of Issun's `main` (`tools/install-local.ps1` there); each earlier build is kept beside it as `Issun.exe.b<build>.bak`. **Updating stops the receiver for a few seconds, so get a yes first**; the procedure is Issun's CLAUDE.md, "Updating the installed copy".

- **The key** comes from Issun (first run or **New key**) and must match the app's **Key** field. Ammy keeps it in the Keychain, readable on that phone only (`ReceiverKey.swift`). It can't be read from a backup, and a new phone needs it scanned or typed again.
- Issun builds in one Discord application ID (the owner's, named Issun), so nobody makes their own. Its name shows only when a source sends no `activity_name`.
- **Public read** (`PublicRead`, off by default) serves `GET /now-playing` with no key and with CORS.
- Listens on **127.0.0.1 only**; Funnel is the only way in. Issun's address is Tailscale's: its Public address override was removed (build 127).
- Gap logging exists to answer whether iOS kills the app; it separates phone-silent from receiver-down so a PC reboot isn't counted as a death.

## When Ammy can't connect

1. Check Issun answers locally (`127.0.0.1:8787/health`).
2. Look up the ts.net name with DNS-over-HTTPS (Google, Cloudflare). **On NXDOMAIN, toggle Funnel**; the record comes back in seconds:
   ```
   tailscale funnel --https=443 off
   tailscale funnel --bg --https=443 localhost:8787
   ```
   Resolvers can cache the NXDOMAIN for five minutes; on the phone, Airplane Mode on and off clears it.
3. If the name resolves but check-host.net still gets "Broken pipe" after a minute or two, it's the 24 Sept failure (Funnel stops serving while saying "Funnel on"); a reboot fixed it.

**Test from outside, never from the PC**, whose lookups of its own name are answered with the tailnet address. check-host.net agrees with the phone; Claude's web fetcher has got through when nothing else could, so don't trust it alone. Funnel setup needs `--bg` (or it dies with the shell), MagicDNS, HTTPS certificates and the `funnel` attribute. Turn off "Auto-generate from OS hostname" so renaming the PC doesn't move the address.

## Where things stand

As of 16 Nov 2026. Ammy 184 is on the owner's phone (installed 14 Nov 2026); Issun is a local build of its `main` (ask `/version`).

**Deaths.** Since 1 Nov 2026: seven on the same boot, the last three on the night of 13 to 14 Nov (build 177), and eight phone restarts, which end the app too and leave it closed until it's opened. The phone's journal (14 Nov 2026) showed most deaths follow an interruption that freezes the app before it can restart the silence. Build 181's restart at `.began` answers that, and on 15 Nov 2026 the journal showed it working on the phone: `engine stopped, trying`, `playing again after 0 failed tries, down 0s`, then `still playing` at +1 s and +3 s.
184 hasn't died: its first process ran 42.6 hours, through 31 interruptions, until the phone restarted at about 22:36 on 15 Nov 2026.

**Next: keep reading Issun's log on 184.** On a death line, check `devup` first. A death's `[keepalive] journal:` lines show how far it got. If deaths end between `.began` and a restart's outcome, that's the evidence for a short hold, built with the lab's guards. Still unknown: what the owner was doing on the phone at 23:58, 01:19 and 01:47 on 13 to 14 Nov 2026, which would name the interrupter.

**Not yet seen on a device**, as of the notes. Each of these was checked only in the simulator or not at all:
- the bar above the keyboard (fixed 12 Nov 2026), and iPad's floating and hardware keyboards
- Picture in Picture resting above the bar (build 208); the iPhone simulators only show PiP on device types given the iPad's PiP flags
- the buttons at the wide button's placement, and wider and 10 pt above the keyboard while typing (build 212)
- History's 36 pt of room at the foot of the page (build 158)
- the copy of the bar sliding with the page to History (build 156)
- VoiceOver's "Now Playing" (build 164), not yet heard
- the explicit E at small scale, and whether `isExplicitItem` is set for streamed catalog tracks
- the shared title and artist marquee (build 148): record a long title in Ammy's row and run `scripts/measure_marquee.py`
- QR scanning, and scanning Issun's code
- the new icon in SideStore
- the bar's distance from the edge by touch, on a Face ID phone and the SE
- the uploaded-JPEG artwork path
- the site's phone layout of an app's page in light, with its colours taken from the system by name (dark was checked on the owner's iPhone, 26 Nov 2026), and the text as retuned for iOS's rounding (`ff64b81`, predicted right by the WebKit check, not yet photographed)
- the site's front page as the developer page, the .ipa buttons with Pretendard's arrow, and the push and pop between pages, all live since 26 Nov 2026 and checked only in Playwright's WebKit and Edge, and whether Safari's own swipe back still keeps Safari's motion
- the site's fixes of 28 Nov 2026 on a phone (live since that day): a phone turned sideways, Not found and error pages in the app's colours, the release's age in What's New
- the review fixes of 27 Nov 2026 in build 274 (HISTORY.md, 27 and 28 Nov), such as the key's move to the Keychain and the question before Clear

## Scanning a receiver's QR code

The **Scan QR Code** row under URL and Key opens VisionKit's scanner (`CodeScanner.swift`). A code holding `{"endpoint": "...", "key": "..."}` fills whichever fields it holds and closes the sheet. A code with neither, or a non-https endpoint, is ignored and logged. Plain JSON, not a link, so neither app names the other. Hidden where VisionKit can't scan. `NSCameraUsageDescription` is the owner's wording and must match `source.config.json`'s `appPermissions`.

## Open work

1. **Shippable to others.** A stranger needs three accounts (Discord, Tailscale, Apple) and about eight steps; autostart is Windows-only. Issun is the self-provisioning receiver.
2. **Shortcuts relaunch automations**: rebuild only if the app still dies. Recipe in HISTORY.md, Open work item 2: `Get Current App` first, `GET /status` with the key, if `stale` and not locked, `Open App [Ammy]` then `Open App [Current App]`. Triggers are per-device and can't be shared. `ammy://notify` opens the app like `Open App`, but a connection failure arrives as a notification.
3. **`Is Running` is unverified.** Test it against a real death, not a force quit.
4. **Distribution, decided 10 Sept 2026 and still standing; the facts were checked again on 25 Nov 2026** (HISTORY.md, that date). An unsigned IPA from CI, installed however people like. Floor iOS 26 (`safeAreaBar`).
   - **The keepalive is what keeps Ammy off the App Store.** Silence under the `audio` background mode breaks guideline 2.5.4 (unchanged through the 16 Oct 2026 update), and guideline 2.5.19 (16 Oct 2026) makes hiding a feature from review grounds for ending the developer account. Nothing else sanctioned follows Music from the background, with one candidate: iOS 26's continued processing task (`BGContinuedProcessingTask`), which the system shows as a Live Activity the user can stop. An Apple engineer (Aug 2026, Developer Forums thread 840384) described a Start button keeping an app awake with it as a use App Review minds less than the audio mode, with progress reported about every 30 s, and said a phone in normal use will often end the task. A lab build tries it: branch `continued-task-lab`, build 241, which reports its version as "1.0 (241) lab" (HISTORY.md, 27 Nov 2026). The owner set installing it aside on 4 Dec 2026. Its IPA predates build 274's move of the key to the Keychain, so rebuild the branch on main before it goes on a phone (HISTORY.md, 4 Dec 2026). Its Live Activity says "Sending to Endpoint", which the owner has seen and not yet OK'd. Not taken through review. Scrobblers on the store advertise live background detection all the same (Scrobblie, FastScrobbler), by means they don't publish; untested here.
   - **Any upload to Apple, TestFlight included,** needs a privacy manifest and `device_uptime_s` out of the push: boot time may not leave the device. Apple's Media Player page also says not to gather what the user plays for anything but playback in the app.
   - **Ending the seven-day signing costs the US$99 a year membership whichever way:** the paid ID in SideStore (365 days, no three-app limit), TestFlight internal testing (not reviewed, builds last 90 days, testers need an App Store Connect role, 50 invited at most on an individual account), or ad hoc builds signed in CI (100 phones a year; installing one over the air is untested on iOS 27). The owner said "not now" to TestFlight on 25 Nov 2026.
   - AltStore PAL is the wrong audience (EU, Japan, Brazil), and its notarization applies 2.5.4 too.
   - A different sender through Apple Music's API is weaker than it looked: no now-playing endpoint and no position, plays are reported missing, and Apple's engineers say the user's token isn't to be shared across devices.
5. **tvOS**: the reading side ports (tvOS 14+); whether the keepalive survives is unknown. Test with a stub target.
6. **Last.fm, an idea (1 Dec 2026).** The owner wants to integrate Last.fm with Ammy or Issun "somehow". Nothing is designed yet. Possible shapes: scrobble what Ammy sees playing (Last.fm's now-playing update, then a scrobble once a track has played long enough), and/or show Last.fm stats or now-playing in Issun's Discord card. Open questions: where it lives (Ammy, Issun, or both; Issun already receives every play over the push, so it could scrobble from the PC without changing the phone), and auth (a Last.fm API key and the user's session key from Last.fm's sign-in flow, kept in the Keychain or in Issun's settings). For any App Store upload, see item 4: Apple's Media Player page limits using what the user plays for anything but playback.
7. **A look audit of the app's own screens, chosen and not started.** On 28 Nov 2026 the owner chose a CI simulator run to capture Ammy's and Albums' screens, which are then measured against Apple's apps, as the site was on 27 Nov 2026. The branch `wide-bar-check` has a workflow and UI tests to start from. The plan is in `C:\Users\links\Repos\Kayden's PC\HISTORY.md`, 2 Dec 2026.

## Working with the owner

Limited coding experience: comfortable running commands and reading output, not writing code. Concise, concrete instructions. Give **one command at a time** and wait for output.

The repo is at `C:\Users\links\Repos\Ammy`. Edit files in place, and **run git yourself** (status, commit, push) and report what it printed; `.github/workflows/` is an ordinary file here.

**Pushing uses the GitHub CLI's sign-in**: `~/.gitconfig` hands github.com to `gh` (`gh auth setup-git`, run by the owner on 15 Nov 2026), so a plain `git push` works. If one ever fails with "could not read Username", check `gh auth status` first.

Under Cowork only (not Claude Code): its shell can't run git safely on this folder and can't touch `.github/workflows/`, so edit with file tools and hand over the git lines.

**Verify, don't assert.** Read the file, the log, the API. When the owner says something works, believe them and go look. GitHub's tree and contents API have served stale listings here; fetch `raw.githubusercontent.com` instead.
