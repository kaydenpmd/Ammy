# Context for Claude Code

This file is the current state and the rules. When something changes, edit it to say what is true now, in as few lines as it takes, and write the story at the end of `HISTORY.md` under a dated heading: what was tried, measured, seen or rejected, with dates and evidence. `HISTORY.md` up to Nov 15, 2026, is this file as it was then, under the section names used here. Read the matching section there before redoing anything this file calls settled, and before reopening a decision. Code comments that cite "CLAUDE.md" and a section or Open work item this file doesn't have mean the one in `HISTORY.md`.

**Check `git log` and `/version`, not this file, for what has been released.** This file isn't updated with every release.

## What it is

Ammy and Issun show what Apple Music plays on an iPhone as Discord Rich Presence on a Windows desktop.

```
iPhone ──https──▶ <machine>.<tailnet>.ts.net (Tailscale Funnel) ──▶ Issun, 127.0.0.1:8787 ──IPC──▶ Discord desktop
```

Everything is called **Ammy**: the Home Screen name, the Xcode target, the scheme, the source folder and the bundle ID, `com.local.ammy`, renamed from AMPresence on Sept 8, 2026. **Don't change the bundle ID again.** iOS treats a new one as a new app, every user pairs again, and nothing displays it.

The receiver is **Issun** (github.com/kaydenpmd/Issun, cloned at `C:\Users\links\Repos\Issun`), and it is the only one. Don't redesign it. Its CLAUDE.md is the reference for its code, settings, logs and the Discord-side lessons (playhead anchor, rejected payloads, IPC).

The endpoint is Tailscale Funnel only, with no fallback, since the owner retired relay.py and kaydenpmd.net as an endpoint on Sept 25, 2026. The last relay.py is `git show 3b7875c:bridge/relay.py`. The AltStore source stays on `apps.kaydenpmd.net`.

**Leftovers on the PC, the owner's to remove.** On Dec 6, 2026, the old relay was still in `C:\Users\links\Python Scripts`, the `Ammy Relay` logon task was still there, disabled, and the `cloudflared` service was still running. Never enable the task, because the old relay would then try to take port 8787 from Issun. The service is removed from an elevated shell, and its token is in its registry `ImagePath`. Never offer the old tunnel as an address for the receiver.

## Why it's built this way

Discord has **no Rich Presence SDK on iOS**. The sanctioned path is a local IPC socket (`\\.\pipe\discord-ipc-0`) that only the desktop client exposes. Setting presence from the phone would mean a Gateway WebSocket with a user token. That is self-botting, which is against Discord's terms, and Discord may close the account. So the phone never talks to Discord. It POSTs JSON to the receiver, which uses IPC. **Any change that moves Discord communication onto the phone is wrong.** Presence needs the PC awake with Discord open, and that cost is accepted.

## What Ammy is, in anything a user reads

**Ammy is a sender**, which reads Apple Music's now-playing state and POSTs it to an HTTPS endpoint the user chooses. It's built to pair with Issun and works with anything that accepts the POST.

- Ammy's listing, `NSAppleMusicUsageDescription` in `project.yml` and the app's UI are **receiver-agnostic** and never name Discord. The UI never says Relay. The address's field is Address, URL until Dec 30, 2026, when the owner asked for it: "change url to address in both ammy and issun, if there's not a precedent for url". The messages say address too. The Not Running notification says "The endpoint isn’t getting updates."
- The README, the listing's text and the interface text are Claude's to write, and go out without the owner checking the wording (global CLAUDE.md, "Public-facing text" and "Interface text"). Interface text follows Apple's rules. The listing's subtitle is the owner's own, "Send your music somewhere", and stays unless they ask.
- Since Dec 29, 2026, Ammy is under GPL-3.0, as the owner asked for all their public repositories: "i want gpl-3.0 i think for everything. use kaydenpmd, and then my government name where necessary". `LICENSE` is the license's own text, so nothing is added to it. README.md names the license with "Copyright (C) 2026 kaydenpmd".
- The listing's description is one plain sentence, "Ammy sends what's playing in Apple Music to any HTTPS endpoint you choose." It says what Ammy does and where it can send, and doesn't list other features, as the owner asked on Dec 7, 2026: "the only things i want to really advertise the app on are its versatility in where to send music. and don't even try to make that sound cooler than it is."
- Check what isn't prose too. The listing's accent color is iOS 26's system blue, `#0088FF`, as Albums' and the source's are. It was once Discord's blurple.
- This file documents the Discord receiver accurately. The rule is about what users read about Ammy.

## The icon

The icon is an album cover being sent. It's Albums' black tile with two waves leaving it in Albums' grays, black on white, and white on black in dark mode. `Ammy/AppIcon.icon` is an Icon Composer document, with the cover and each wave as a shape of its own, so iOS draws the shapes as Liquid Glass and gives them their edges and shadows. `scripts/make_icon.py` writes it. The document's translucency is off, so the shapes keep their own colors (design library, `apple/ios-app-icons/NOTES.md`). It has no music note and names no receiver: "ammy's just represents music, and issun's just represents chat". Issun's icon is the other half, the waves arriving at a speech bubble, white on Discord blurple.

kaydenpmd/apps' `public/ammy-icon.png` is the light icon as a flat picture, which the same script draws, listed as `ammy-icon.png?v=3`. Draw it there again whenever the icon's drawing changes, and **bump `?v=`** in `source.config.json`, because SideStore caches the icon by its address.

## Layout

```
project.yml                          XcodeGen spec; no .xcodeproj is committed
.github/workflows/publish-source.yml On push to main: build, GitHub Release, Kayden's Source
.github/workflows/build-ipa.yml      Called by the above; unsigned IPA and simulator build
.github/select-xcode.sh              Picks the runner's newest Xcode release, for both workflows; Albums, Issun and Nuzzle have copies
.github/day-number.sh                The number of a day's later releases, from the release tags; Albums, Issun and Nuzzle have copies
.github/workflows/listing-pictures.yml The listing's pictures, one for each App Store screenshot class
pictures/                            Their UI test, receiver, certificates, status bar and clock
.github/workflows/log-sharing-tests.yml The log sharing tests, run on Linux when the files they test change
tests/log-sharing/                   Those tests and their receiver
scripts/make_icon.py                 Draws the app icon, run by hand; needs Pillow
scripts/app_icon.py                  What the icon scripts share; Albums and Nuzzle have the same file
scripts/measure_marquee.py           Times a scrolling line in a screen recording
source.config.json                   Ammy's listing in Kayden's Source (user-facing copy)
README.md                            What Ammy is and where to install it
PUBLISHING.md                        How a push becomes a release
HISTORY.md                           How everything got this way
local/                               Private notes and data, never committed (.git/info/exclude)
Ammy/
  AmmyApp.swift                      SwiftUI entry point and settings screen
  PresenceController.swift           Turns playback changes into pushes; announces failures
  StartSendingIntent.swift           Start Sending, the Shortcuts action that starts a session without opening Ammy
  NowPlayingMonitor.swift            MediaPlayer observation; store ID and cover art
  PresenceRelay.swift                HTTPS client for the endpoint; PushOutcome
  KeepAlive.swift                    Silent audio that keeps the app running in the background
  KeepAliveJournal.swift             The keepalive's log on disk; the next run sends its tail with its pushes
  LogFile.swift                      Everything the app does, in ammy.log in Documents
  LogMessage.swift                   Each log line in two forms, in full and as log sharing sends it; Albums and Nuzzle have copies
  LogSharing.swift                   Log sharing's setting, outbox and tries; Albums and Nuzzle have copies
  AppAnalyticsPage.swift             The page that asks about log sharing the first time Ammy opens; Albums and Nuzzle have copies
  Settings.bundle/                   Ammy's page in the Settings app, with the switch Share App Analytics
  Diagnostics.swift                  The phone's self-report, sent with every push
  SilenceWatchdog.swift              Notification for when the app isn't running
  EventLog.swift                     Link history: failures, interruptions, recoveries
  LinkHistoryView.swift              The History screen
  CodeScanner.swift                  VisionKit QR scanner for the endpoint and key
  DemoSong.swift                     A song from Apple's catalog in place of Music's, for the pictures
  ReceiverKey.swift                  The Key field's value, kept in the Keychain
  SigningExpiry.swift                When iOS stops opening this copy, from its provisioning profile; Albums and Nuzzle have copies
```

## Telling builds apart

- **Receiver**: `GET /version` answers `issun <version> (<commit>)`, and every response has it in `X-Ammy-Relay`. Never write the current version here. Ask `/version`.
- **iOS app**: the **Version** row shows the version alone, the date of the built commit with the dev label, such as `2026.12.17-dev` (global CLAUDE.md, "Versions are dates"). A day's later releases add their number after the date, such as `2026.12.17.1-dev`, as the owner asked the same day: "i want 2026.12.17.1-dev". CI makes it, so nobody sets one. `.github/day-number.sh` counts the release tags of that date and label on origin, and a release made again from the same commit keeps its number. The label is set in one place, after the hyphen in `project.yml`'s `MARKETING_VERSION`, `0.0.0-dev`, which `build-ipa.yml` reads. There's no build number, as the owner asked on Dec 17, 2026: "take the build number OUT". The short commit ties a build to its commit. It's in the release's tag, the IPA's name, `Ammy-2026.12.17.1-dev-a1b2c3d.ipa`, the log's header, the journal's header and every push's `app_commit`, never in the Version row. The bundle version is the date with the day's number, `2026.12.17` or `2026.12.17.1`. Builds before Dec 17, 2026, read `1.0 (<build number>)`.

| Receiver route | What it does |
|---|---|
| `POST /now-playing` | The phone writes. 204 on success, 401 for the key, 404 for the path, 400 for bad JSON |
| `GET /now-playing` | A projection, never the raw push, and only with the key. It never starts a lookup |
| `/health` | Exactly `ok`, which Shortcuts tests for |
| `/status` | `alive` or `stale` |
| `/diag` | The phone's last self-report, authenticated |
| `/art/<hash>.jpg` | Open, because Discord's CDN can't send the key |

## The push

A receiver relies on these fields of every push:

- `seq`, milliseconds since epoch. It isn't a counter, which would reset on relaunch. The receiver drops a push whose `seq` isn't newer, and logs it.
- `app_uptime_s`, `app_version`, `app_commit` and `diag` (Diagnostics, below). Since Dec 17, 2026, `app_version` is the version alone, such as `2026.12.17-dev`, and `app_commit` the short commit, such as `5f3f61d`. Issun's logs show them together, `2026.12.17-dev (8291f46)`, and read a change in either as an update. `app_uptime_s` counts from the launch, which `AmmyApp`'s init marks with `DeviceDiagnostics.start()`. A push whose uptime fell further than its `seq` did comes from a new process and supersedes the old session (Issun's `PhoneState`).
- `"activity_name": "Apple Music"`, fixed in `PresenceRelay.push()` and changeable nowhere in the UI, by the owner's choice (Nov 14, 2026). Issun sends it as the activity's name, so Discord shows "Listening to Apple Music". It names the player Ammy reads, not a receiver.
- `device_name`, from `UIDevice.current.name`, as the owner asked on Dec 30, 2026: "make both issun and ammy start reporting the device's name too. don't let this be customized, just match it to the device name in its system settings. do not make this have any effect on frontend yet". So no setting changes it and no log line has it. Issun shows it in its list under Status, which the owner asked for on Jan 1, 2027. Since iOS 16 an app gets only "iPhone" or "iPad" there. The name from the Settings app takes the entitlement `com.apple.developer.device-information.user-assigned-device-name`, which Apple gives to one bundle identifier on request, and a free Apple ID can't sign an app that has it. With it, the same line would send the real name. `PresenceController` reads the name and passes it to `push`, because UIDevice belongs to the main actor. A wait for it inside `push` would let another push in before this one has its `seq`. In return, Issun's answers have its computer's name in `X-Relay-Device-Name`, which Ammy doesn't read yet.
- `store_id` (`playbackStoreID`), `artwork_b64` once per track, `explicit: true` (only ever true), and `live: true` with `duration: 0` for stations.
- `playing: false` pushes are check-ins too, so a paused app keeps checking in.
- The key header is `X-Relay-Key`, and `X-Relay-Secret` is still accepted.

## Rules from past bugs

`HISTORY.md` has the story of each, under "Gotchas already paid for" or the section named. The code's comments say where each number was measured.

**The bottom bar.**
- The bar is a `safeAreaBar` on the **`NavigationStack`, not the Form**, where it makes a large title jump on collapse, a SwiftUI defect. The main screen has had no title since Dec 30, 2026, so the bar could go back on the Form. It stays, because on the stack the buttons don't move while History slides in, and Nuzzle has the same bar. A Feedback report is drafted on the `jitter-lab` branch, to be filed from the owner's account.
- A stack doesn't pass its bar's inset to lists (FB23732628), so `BarRoom` gives the page the bar's room as **UIKit** safe area, up to the bar's top edge and with the keyboard while it's up. `.safeAreaPadding` gives the same room inside SwiftUI only, which Picture in Picture doesn't count, and `contentMargins` replaces the list's own 20 pt instead of adding to it.
- The page shows a copy of the bar while sliding to and from History (`PageTransitions`), and the stack's bar is hidden, with no animation. **Don't fade the stack's bar instead**, which looked worse in builds 150 to 154.
- `bottomSafeArea` is read with `.ignoresSafeArea(.keyboard)`, so it stays 0 or 34 while the keyboard is up. Read without it, it put the bar behind the keyboard. iOS leaves the keyboard out of screenshots while the secure Key field is focused, so trust frames.
- **The buttons are where iOS puts its own wide bottom button**, the owner's choice of Nov 19, 2026: `edgeGap` and `sideGap` are 38 pt, and with the keyboard up `keyboardGap` is 10 pt and `keyboardSideGap` 21 pt. They're measured, because the system exposes none. The height stays the system's large control, 50.5 pt, because no control size gives Apple's 52. On an SE the rows show around the narrower buttons, which the owner saw before choosing. `.padding(.horizontal)` with no argument is 16 pt, which is wrong.
- **On an iPad and on an iPhone's side, the buttons are at most 326 pt wide and centered** (`widest`), as iOS's own wide Continue is there, on the iPad since 2026.12.22-dev (HISTORY.md, Dec 22 and 30, 2026). An upright iPhone and a narrow iPad window keep the width the gaps give. A cap that ignored the size classes would narrow the iPhone 17 Pro Max's buttons, where Apple's are 364 pt.
- **On an iPhone's side the keyboard covers the buttons** (`keyboardCoversBar`), as it covers the wide button on iOS's own sign-in page. An SE has 169 pt over the keyboard there, and the bar would take 92 of them. So `blurRoom` is 0 there, and the list doesn't scroll when the bar grows. Upright the buttons are on the keyboard's top edge. An iPhone's side is the only window with the compact height (`onItsSide`). The width can't tell, because a Pro Max has the regular width there, as an iPad does.
- **On an iPhone's side the bar starts at its buttons**, with no room over them, as in Nuzzle. iOS 26 doesn't give the list a touch from the bar's top down, and with iOS's own 16 pt there, Nuzzle's first slider didn't move on an SE's side (HISTORY.md, Dec 30, 2026). For the same reason a drag that starts beside the buttons doesn't scroll Nuzzle's page on iOS 26. On iOS 27 it does.
- **VoiceOver reads a clear copy of the buttons**, behind the glass ones, which are hidden from it (`accessibleButtons`), since Dec 23, 2026. Inside the `GlassEffectContainer` the accessibility tree kept Stop at the width it had alone once Restart appeared beside it, so VoiceOver's focus on Stop took in both buttons. The copy's frames are the drawn halves', measured in iOS 27.2 simulators on the SE and the iPad, and it takes no touches (HISTORY.md, Dec 23, 2026). A button added to the bar goes into the copy too. The copy's labels are clear colors with an accessibility label, never `Text`, because iOS counts the text in the bar when it places the blur, clear text too.
- **Rows blur as they pass behind the buttons**, as text does behind the wide button of iOS's own welcome pages. The owner asked for that blur on Dec 25, 2026. It's the system's soft scroll edge effect, and the Form asks for it by name, `.scrollEdgeEffectStyle(.soft, for: .bottom)`, since 2026.12.25-dev. Don't leave the style to iOS, and don't draw a background behind the bar. Under the automatic style iOS 27.2 decides by what is in the bar. It drew nothing behind the glass buttons alone. Once VoiceOver's copy of the buttons was there, in 2026.12.23-dev, it drew a strip with a line along its top (HISTORY.md, Dec 25, 2026).
- **The blur starts above the buttons**, since 2026.12.25.1-dev, because the owner found that it didn't: "blur doesn't start above the button like apple's examples". On iOS's own pages it starts 24 pt above Continue, all at once. Here it comes in between 30 and 21 pt above the buttons. iOS places the soft effect by what is in the bar and has no setting for it. Over text it ends 60 pt above the text's foot, so `BlurStart` puts a word nobody sees behind the buttons, 20 pt below their top. Nuzzle has the same file. VoiceOver doesn't see that word. The bar's height and padding don't move the blur, and any other text in the bar would. iOS's pages draw theirs with a private interaction, which Ammy doesn't use, because an update of iOS could then crash it (HISTORY.md, Dec 25, 2026).
- **Larger text and more contrast change a few things.** Gray text in a row is `Color.secondary`, because `.foregroundStyle(.secondary)` in a list's row ignores Increase Contrast (iOS 27.2). With that setting on in dark mode, the words on Start and on the blue button of the App Analytics page are black, as on iOS's own blue buttons (`ProminentWords.swift`). At the accessibility text sizes half the bar is too narrow for the word Restart, so Restart is above Stop (`arranged`). Apple's guidelines put the default button at the top of a stack, and Stop then stays in its place when Restart comes up. On an iPhone's side they stay side by side and span the gaps, because a stack would take 248 of an SE's 375 pt. History's filter is two rows with a check mark there, because iOS doesn't grow a segmented control's words.
- **The now playing card's text stops growing at Extra Large**, since 2027.01.02-dev, as the Lock Screen's player does: 17 pt at the regular size and 19 pt at every bigger one, for the title and the artist (`.dynamicTypeSize(...DynamicTypeSize.xLarge)` on `NowPlayingRow`). The owner said yes on Jan 2, 2027, after asking on Jan 1 that the card match the real one: "i want to make sure that matches what that card does on the actual lock screen". Everything else in Ammy grows with the text size without a limit. Apple's criteria for the Larger Text label want main text to double, so Ammy's page on the site doesn't have that label since that day.
- **The field being edited ends above the blur**, since 2026.12.25.2-dev. iOS scrolls that field down to the bar's top edge, so with the keyboard up the bar has 32 pt above its buttons (`keyboardTopGap`) in place of SwiftUI's own 16. iOS 26's blur is taller, so there the list keeps another 28 pt free (`blurRoom`, the list's own `safeAreaPadding`). Don't put that room in the bar's gap or in `barRoom`. iOS 26 doesn't give the list a tap from below the page's safe area, and on an iPhone 17 Pro the Key field was there while the address was edited. At the accessibility text sizes the bar grows when Restart comes up over Stop, and the list then scrolls to the field being edited, which iOS does only when the keyboard comes up. Ammy tells that by the height of the buttons alone (`buttonsHeight`). The bar's own height also changes when the keyboard comes up, and a scroll at that moment could stop iOS's and leave the field behind the keyboard (HISTORY.md, Dec 31, 2026). In 2026.12.25.1-dev the lower half of the address was blurred on an SE while it was typed. After a change to the bar or the blur, look at pictures of an SE with the address being edited, on iOS 26 and on 27, at the largest text size too, and tap Key while the address is being edited.
- **After any change to the bar, compare the iPhone SE as Ammy opens, before and after the change.** A row is behind the buttons there. On an iPad, or with the page scrolled to its end, nothing is, and then iOS doesn't draw anything behind the bar that could be compared.
- Rejected, so don't try them again: `safeAreaInset` and `contentMargins` with an overlay (no edge effect), `UIScrollEdgeElementContainerInteraction` (no effect in the simulator), and a `.bottomBar` toolbar (it shrinks the button to a capsule).
- **Picture in Picture stays above the bar.** iOS puts it 10 pt above the bottom safe area the app reports to SpringBoard (24 pt on iPad), and only UIKit's safe area counts: tab bars, bottom toolbars and `additionalSafeAreaInsets`, never `safeAreaBar` or `.safeAreaPadding`. So whatever reserves the bar's room has to stay in UIKit's safe area. With the keyboard up PiP stays above the buttons too, and over History, which has no bar, it moves to the bottom (HISTORY.md, Nov 18, 2026).

**The main screen.**
- The main screen has no title. The section with the song is titled "Now Playing", and the one with Status, Address and Key "Endpoint". The owner asked for both on Dec 30, 2026: "remove the title. add section titles "now playing" and "endpoint."" Apple's Toolbars page says not to title a window with the app's name, and the owner would "rather follow their guidelines than their patterns" where Apple's own apps, such as Settings, do it another way.
- **A page without a title has `UntitledPageTop.swift`**, the main screen and App Analytics both. On iOS 26 it blurs the rows behind the status bar, which iOS 27 does by itself. In an iPad's window it keeps the first row below the window's close, minimize and full screen buttons, and rows that pass behind those are blurred. On iPadOS 27 that's a strip with a line under it, as in Settings. Albums and Nuzzle have the same file, and a fix to one goes to all three.
- The Endpoint section has no footer, the owner's choice of Dec 16, 2026: "also can we just remove this pls thx".
- Status is the first row of the Endpoint section, and Version has a section of its own, the last on the screen, the owner's choices of Dec 17, 2026. Status was called Endpoint until then.
- VoiceOver reads the song card as "<title>, <artist>", and the section title above it says "Now Playing".
- Glass button styles are already interactive, so don't add `.glassEffect(.regular.interactive())`. Stop and Start or Restart morph in a `GlassEffectContainer`. **When a question is about how something feels, build it and touch it.**
- Status says Connecting or Reconnecting in front of its spinner, which VoiceOver skips.
- **Status opens into a list of what Ammy is connected to** (`StatusRow.swift`), with a row for each endpoint, such as "Issun on GamingPC", or as much of that as the receiver says about itself. The owner asked for it on Jan 1, 2027: "a drop-down list of endpoints that's expanded by default. collapsible in case the list ever gets too long". Status says "Connected" with one endpoint and "Connected to 2 Devices" with two. An endpoint has a word of its own, such as Reconnecting, only while that differs from the row's. One that says nothing about itself isn't in the list, and while there's nothing to list the row doesn't open. The list starts open, and closed from four endpoints on, because a fourth row pushes Key under Stop on an iPhone SE. Once someone opens or closes it, it stays that way (`endpoint_list_is_open`). It's a `DisclosureGroup`. So a tap anywhere in the row opens or closes it, and iOS indents the names and draws the arrow in the app's accent color. Ammy sends to one endpoint today, so the list has one row.
- **Touch and hold copies through `copyMenu`**, a menu with the whole text. Don't use `.textSelection`. It takes only the word under the finger, it gave no Copy at all on a Label in Ammy's list, and it cuts the text off at the accessibility sizes (iOS 27.2).
- iOS's gray X is on for every field, through `UITextField.appearance().clearButtonMode`, because SwiftUI has no setting for it.
- `typedEndpoint`, in SceneStorage, brings back an address that was typed and not started. The key is never kept that way.
- The screen that iOS shows while Ammy opens has the color set `LaunchBackground`, which refers to the system's grouped background. Without it, light mode opens with a white flash.
- Start and Restart are Semibold, as iOS's own wide Continue and an alert's preferred button are, and Stop is Medium, as an alert's Cancel is (look audit, A1). Commit 9026fa5 made both Medium on Sept 11, 2026, with no reason given.
- `CGFloat.rowLineGap`, 4 pt, is the room between a row's two lines, as in Settings' two-line rows. Rows don't add padding of their own. The room above and below them is the list's, as in Settings.

**History.**
- Each row is a `Label`, and the list puts its symbol and text where Files' and Settings' rows have theirs. On the SE the text starts at x 76 and the symbol is centered at x 48. The date is Subheadline, `rowLineGap` under the summary (look audit, A3).
- With nothing in it, the page says "No History" under clock.fill, as Files' empty Recents says "No Recents" under the same symbol (look audit, A4).

**Playback.**
- `currentPlaybackTime` reports the previous song's position for a second or two after a change. `PresenceController` reads it again at send time and sends a correction 2.5 s after every change. Don't remove either.
- Live stations have a NaN position. Send `duration: 0` and `live: true`, never the real length with position 0, which makes the bar snap back every heartbeat. `PresenceRelay` checks `isValidJSONObject` first, because `JSONSerialization` raises an Objective-C exception on NaN that `try?` can't catch.

**The keepalive.**
- **Never conclude the keepalive is off.** `running` means "we want silence". A failure leaves it true, and a 10 s timer retries. It handles an interruption, a media services reset, a configuration change and a failed `resume()`.
- **Never rely on `.ended`.** iOS often doesn't deliver it (`int=12/4` once). The retry loop, the 10 s `engine.isRunning` check and `keepAlive.verify()` on every push all stay.
- A refused `engine.start` makes the next try build a fresh engine, and `.began` itself tries a restart at once and at +1 and +3 s (`KeepAlive.restartAfterBegan`).
- No background-task hold. Work on it stopped on Nov 11, 2026, because the lab found ways it gets the app killed. Revisit it only with journal evidence, and then with the guards in HISTORY.md, "The keepalive hold, parked".

**The Start Sending action.**
- It runs only in the background (`supportedModes`), so it never brings Ammy to the front. Saved shortcuts find it by the type's name, so `StartSendingIntent` keeps its name.
- **The silence comes first**, and the session only once the silence plays. Without the silence, iOS suspends Ammy seconds after the action ends.
- It never asks for anything. Where someone has to do something in Ammy first, it fails, and `StartSendingError` has the words.
- iOS builds the screen too when it launches Ammy for the action. The view's `.task` then returns before it starts anything or asks for access, and `cameToFront()` does both when Ammy next comes to the front.
- **A second `PresenceController.start()` waits for the one under way.** It used to return at once, and the lab's action took that for a start that failed (HISTORY.md, Dec 16 and 29, 2026).
- It starts sending after a Stop too, because an automation and a person run it the same way.
- A build from Ubuntu doesn't have the action. Try it with a build from GitHub (HISTORY.md, Dec 29, 2026).

**Notifications.**
- `requestAuthorization` must be called, because `add()` on an unauthorized center succeeds and delivers nothing. `PresenceController.start()` calls it.
- `SilenceWatchdog` is inverted on purpose. It schedules a notification 15 minutes out and again on every successful push, so the notification arrives only after 15 minutes with no push through. A force quit or a power-off doesn't cancel it. Don't replace it with death detection.

**Failures.**
- **Every failure path writes a line to `LogFile`.** Silent failure is this project's recurring bug.
- Every terminal failure is a `FailureNotice` through `fail()`. It sets the status row to Disconnected and goes into `EventLog`, and `announce()` decides where it shows. The status row shows state only, never a reason.
  - **The alert** is for a start that someone asked for, and for a session that ran out of its 20 minutes. It has Try Again and Cancel, or Open Settings and Cancel when iOS says there's no internet, which it also says when cellular data is off for Ammy alone. It has OK when the address or the key has to change first, and while Ammy is trying again by itself.
  - **A row at the top of the screen**, with Try Again, is for a start that Ammy made by itself (`failedStart`). It goes when a push gets through, or when someone starts or stops. Another start by itself leaves it there, or the page would jump each time Ammy came to the front.
  - **A notification** is for a failure that nobody can see, and for `ammy://notify`, with Ammy still in front too. It's also sent when Ammy leaves the screen within 3 seconds of the row coming up. The 3 seconds are a guess.
- **An address that can't be used isn't a failed connection.** `reject()` puts the reason in a line under Address until the address changes, and the page scrolls to it.
- The notification is the owner's design, kept on Dec 7, 2026 ("keep the notifications"), although Apple's rules put errors in alerts only. An alert shows only while Ammy is on screen.
- With previews hidden, iOS says Connection problem or Updates stopped for the two notifications (`UNNotificationCategory`). A notice has a `summary` (History's label) and an `explanation` (the likely cause and what to check). The hyphen in Wi-Fi is the non-breaking one there. When adding a case, write both, about "the receiver" and "the address", never a product.
- `secureConnectionFailed` usually means Funnel couldn't reach the PC, not a certificate fault.

**Build config.**
- No `.xcodeproj` is committed, because CI generates it with XcodeGen. `SWIFT_VERSION` is a language mode: 4.0, 4.2, 5.0 or 6.0.
- Don't transcribe config from screenshots. Paste values, and print `.Length` to check a secret.

## The log file

The app writes everything it does to `ammy.log` in its Documents folder (`LogFile.swift`), and past 5 MB moves it to `ammy.log.old`. Each run starts with a header line with the version, commit, time zone, iOS version and options. After it, a tag names the part that wrote each line, such as `[screen]` for what the person saw and pressed, `[push]` for each push with its answer and how long it took, `[keepalive]` for the journal's lines, `[intent]` for the Start Sending action, and `[signing]`, at launch and each time Ammy comes to the front, for when the provisioning profile it was signed with expires. **A new thing the app does gets a line.**

The Files app shows the file in an Ammy folder under On My iPhone, because Info.plist has `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, as Tuner's does. If the file is deleted or moved there while Ammy has it open, Ammy makes a new one.

`LogFile.swift` is a copy of Tuner's with Ammy's names, and Albums has another copy. A fix to one goes to all three.

## Log sharing

People know it as App Analytics. After a yes, Ammy sends the lines it may share to logs.kaydenpmd.net, where they wait until the owner's PC fetches them. The design is `logs/NOTES.md` in kaydenpmd/apps, which says when each app sends, what's private and what the page says. Ammy has it since 2026.12.26-dev. Albums and Nuzzle have it since 2026.12.29-dev. `LogSharing.swift` can leave out the time of day, which Nuzzle's log does and Ammy's doesn't.

- **A value in a log line is shared only when the code says so**, as in Apple's `Logger`. `LogFile.write` takes a `LogMessage`, which makes the line in two forms. The words in the code, numbers, dates, and true and false are shared. An enum gives its case's name and an error its type and number. Any other value, text above all, goes as "<private>" unless it says `privacy: .public`, which is only for a value from a list that the code or the system knows. `LogFile.writeUnshared` writes a line for Ammy's own log alone, such as log sharing's own lines and the signing line, because a provisioning profile's name can hold an email address or a person's name.
- **Nothing is kept for the receiver, and nothing is sent, before a yes.** A no deletes what wasn't sent at once and ends a try that is under way. Ammy asks on a page over the whole screen the first time it opens, as the owner asked on Dec 23, 2026: "for my ios apps i think i would want a whole screen for it on first open too". The page copies App Analytics from the iPhone's own setup, with the text the owner settled on Dec 26, 2026, and without Apple's link to more information: "i don't want the blue link with more info yet". It closes only with Share with Kayden or Don't Share. At the accessibility text sizes its buttons come after the text and scroll with it, as high as iOS's own are at those sizes (design library, `apple/ios-setup-analytics`). On a new install, iOS's question about access to Apple Music waits for the answer (`LogSharing.answered`), so that its alert doesn't come up over the page.
- **The switch is on Ammy's page in the Settings app**, from `Settings.bundle`, as the owner asked on Dec 26, 2026: "so i also want to move the switch ... to ammy's page in ios settings (apply to my other ios apps ofc)". It's Share App Analytics, with a gray line under it. Ammy takes in a change the next time it comes to the front, leaves the screen or gets a push through (`LogSharing.sendIfDue`).
- **Tries are due when Ammy comes to the screen or leaves it, at most once an hour.** Ammy works in the background for days, where it never comes to the screen. A push that goes through is a try too, once 6 hours have passed since the last log that got through or since the yes, because Cloudflare's free plan takes 1,000 logs a day. Tries don't follow redirects.
- **No lab, test or picture may send anything to logs.kaydenpmd.net.** The listing's pictures start Ammy with `-ShareLog NO`, which answers the page. The log sharing lab gave Ammy a receiver of its own on the runner (HISTORY.md, Dec 23, 2026), and `tests/log-sharing` points `LogSharing.receiver` at one of its own.
- `LogSharing.swift`, `LogMessage.swift`, `AppAnalyticsPage.swift`, `ProminentWords.swift` and `BlurStart.swift` are Albums' and Nuzzle's files, byte for byte, and `tests/log-sharing` tests the first two on Linux, so a fix to one goes to all three. The page's text is `question` in `LogSharing.swift`. Ammy's part is `LogSharing.app` in `LogFile.swift`, with the address `ammy/ios` and a number for its copy, 16 random hex digits made at its first start, which say nothing about the person or the phone.

## Diagnostics

Issun's log is `%LOCALAPPDATA%\Issun\issun.log`, its check-in history is `%LOCALAPPDATA%\Issun\uptime.log`, and its window's Diagnostics section has the summary. **Read them from PowerShell, not the Bash tool**, which shows a stale sandboxed copy.

The app can't report its own death, so every push includes a `diag` snapshot, and the receiver prints the last one onto the "phone stopped checking in" line:

```
phone stopped checking in  last seen 00:39:33  last state: engine=yes want=yes
route=BluetoothA2DPOutput resumes=1 fails=0 heals=0 cfg=0 routechg=1 int=0/0
mem=19MB state=background lpm=no thermal=fair appup=3554s devup=31067s
```

- `engine` (`AVAudioEngine.isRunning`) and `want` (what `KeepAlive` believes) disagree only when the keepalive is dead.
- In `int=began/ended`, began ahead of ended is a missed `.ended`.
- `appup` is wall time since launch, so on a death line it's that process's lifetime. `devup` stops while the phone sleeps, so `appup` > `devup` is normal.
- `mem` is `phys_footprint`, which jetsam measures. Memory, Low Power Mode and thermal state have each been ruled out as causes.

Since Dec 23, 2026, `diag` has `signing_expires`, the provisioning profile's ExpirationDate in UTC, after which iOS stops opening that copy (`SigningExpiry.swift`). Issun logs each new date. The simulator has no profile, so there the push leaves it out.

**The phone's journal**, `KeepAliveJournal`, writes every keepalive event to `keepalive.log` in Application Support, and every 10 s tick stamps `keepalive.alive`. The next launch sends the previous run's last 25 lines and stamp with its pushes until one succeeds, and Issun prints them once as `[keepalive] previous run ...` and `[keepalive] journal: ...` lines. `KeepAlive.dictionary` and `Diagnostics.swift` list the push's other fields.

**Killed or unreachable?** The receiver gets no pushes either way. On the gap line, `app_uptime_s` says whether it's the same process, which it is if it advanced by about the gap. `pushfail=consecutive/total` with `offline=Ns` says whether the app knew it was failing. Verdicts read "the path failed, not the app", "suspended, no pushes failed", "stopped on the phone", "it died", "updated, <old> -> <new>" when a new build ended the gap, or "the phone restarted, devup <old>s -> <new>s" when a new boot did. A death line always shows `pushfail=0`, and that's expected.

- **A gap isn't proof iOS killed the app.** Rule out the phone being off and the app not reopened after a reboot first. **If the new process reports a smaller `devup` than the death line, on its next line or in `/diag`, the phone restarted**, because `systemUptime` goes back only on a reboot. Issun builds before Nov 16, 2026, don't check this and write "it died". `local/reboot_census.ps1` sorts every line.
- **If Issun restarted during the silence**, as an install or a PC restart does, the phone's return gets no gap line in `uptime.log`, because the new process has no record of the phone. The first report's `[keepalive] previous run last ran` line in `issun.log` then says when the old process last ran (HISTORY.md, Dec 12, 2026).
- **The phone's Analytics Data tells a kill from a close.** A crash or a watchdog kill leaves a report named after Ammy, and a memory kill leaves a JetsamEvent, in Settings under Privacy & Security, then Analytics & Improvements, then Analytics Data. Searching it for the date and hour, such as `2026-12-11-23`, lists every report from that hour. A close from the app switcher leaves none (HISTORY.md, Dec 12, 2026).
- Also discount the three wrong lines where the next process had started before the gap: the line of Sept 14, 2026, at 14:59, which is logged twice, and those of Oct 16, 2026, at 21:56:52 and Nov 8, 2026, at 16:11:50 (HISTORY.md, Nov 16, 2026). Discount any "it died" whose stamp names a newer app build than the line before it, because an install ended that process or that gap (HISTORY.md, Nov 15, 2026).
- **Don't split the log per version.** Lines are stamped `[issun <version> (<commit>) / app <version> (<commit>)]`, so group them later.

## Artwork

1. **Catalog ID** (`store_id`), an exact lookup. It's the normal path.
2. **JPEG from the phone** (`artwork_b64`), for tracks with no catalog ID, and when the lookup by catalog ID fails. Issun caches it under a hash and serves it at `/art/<hash>.jpg`. It has run once, on Nov 15, 2026, when a lookup timed out (HISTORY.md, Dec 18, 2026).
3. **Fuzzy iTunes Search**, best effort, with a floor of 0.35 (`ArtMinScore`, locked by the owner). An `[art] weak match` line means the phone didn't send a store ID. The search's last line in any log is from late August 2026, in relay.py's.

The phone sends the JPEG once per track, and Issun reuses the file on disk. When `MPMediaItemArtwork.image(at:)` returns nil for a streamed song, `NowPlayingMonitor` tries the artwork's `bounds` size, then iTunes Lookup by store ID (device region, once per track, 60 s back-off, dropped if the song changed). A lookup that fails is tried again after the back-off, unless it answered 400, which ends the lookups for that song. That lookup and log sharing's tries, after a yes, are the only requests Ammy makes to anything but the endpoint.

## The explicit badge

The title's `Text` ends with a space and `e.square.fill` at `.imageScale(.small)`, in the title's own color, with no other styling, by the owner's choice. VoiceOver reads the title as "<title>, Explicit", from `MarqueeLine`'s `label`, because the symbol's own label didn't reach the song card: the trees saved with the listing's pictures of Dec 16, 2026, read "Now Playing, Don't Chart , Cardi B" (HISTORY.md, Dec 16 and 17, 2026). The push says `explicit: true` only, because `isExplicitItem`'s false can mean unrated. `Track.edition` is `Track.key` with `explicit`, so switching between clean and explicit editions pushes at once, slides the row and restarts the marquee.

## The Now Playing row

The row copies the Lock Screen's player, and `AmmyApp.swift` says where each number was measured. HISTORY.md has the measurements under "The Now Playing row's proportions" and Open work item 10.

- The artwork is **57 pt**, a constant because the Lock Screen's is a literal, to measure again after major iOS releases. Covers are scaled to fit inside it. With nothing playing it's a plain `tertiarySystemFill` square.
- It's **14 pt** from the card's side, top and bottom, and 12 pt from the text, on every iPhone. The row pads by the difference from the list's measured insets, because a zero vertical `listRowInsets` had no effect. The corner follows from the section's measured radius, 26 pt.
- The title is Headline and the artist is Body, 17 pt and one line each.
- **Scrolling** (`MarqueeLine`) is Music's own: a 3 s hold, then 30 pt/s, with the whole loop through ease-in-ease-out. Title and artist share one loop. It stops in the background and is off under Reduce Motion. `scripts/measure_marquee.py` measures a recording.
- **A new song slides in** as in Music's mini player, measured from the owner's two recordings of Dec 17, 2026 (design library, `apple/ios-music-mini-player-song-change/`). The cover changes at once, and the title and artist leave toward the leading edge as the new ones come in from the trailing edge, by the whole width of their column with the 12 pt gap inside it, on `.spring(duration: 0.141, bounce: 0.2)`. Going back a song slides the other way, as Music does. `NowPlayingMonitor.steppedBack` is true when the new song's place in Music's queue is one before the old one's. The column fades its text over 8 pt at each end (`FadedEdges`), as Music's does. With Reduce Motion on, the lines cross-fade in place on `easeInOut(duration: 0.235)`, as Music's do. Only a change from one song to another slides or fades. Starting, pausing and stopping change the lines in place, and so does every change in the background.
- **The lines draw `shown`, one update behind the song.** SwiftUI takes a leaving view's transition from the last update that drew it, so the update that brings a new song first redraws the old lines with that song's direction. Drawn straight from the monitor, the old lines would leave the way the song before went.

## Clickable presence

| Field | Opens from | Source |
|---|---|---|
| `details_url` | the title line | `trackViewUrl` |
| `state_url` | the artist line | `artistViewUrl` |
| `large_url` | the cover art | `collectionViewUrl`, with `?i=` stripped |

They are filled **only from the exact store-ID lookup, never from fuzzy matching**. One link per artist isn't possible over RPC (tested Nov 14, 2026, design library `discord/rich-presence-card/`). The album line (`large_text`) stays off, the owner's choice.

## Build and deploy

A push to `main` runs `.github/workflows/publish-source.yml`, unless the push touches only `**.md`, `scripts/**`, `source.config.json`, `pictures/**` or `.github/workflows/listing-pictures.yml`. It calls `build-ipa.yml` on the `xcode-27` runner, which builds the app with the runner's newest Xcode 27 release, unsigned, for the sideloading app to sign. Xcode 27 is the owner's choice of Dec 17, 2026 ("can we use xcode 27?"), so that iPhone Duo shows Ammy on its whole display. Then it cuts a GitHub Release, tagged `v<version>-<commit>` and named `Ammy <version>`, and adds the build to Kayden's Source in the private kaydenpmd/apps repository, which Cloudflare Pages deploys to `apps.kaydenpmd.net`. It pushes there with the deploy key in the `SOURCE_DEPLOY_KEY` secret, which can push to kaydenpmd/apps and nothing else. Running `build-ipa.yml` from the Actions tab builds without releasing.

**Pushing to main is releasing.** The newest commit's message, minus trailers, becomes the release notes and SideStore's What's New. kaydenpmd/apps' `build_source.py` joins a paragraph's lines into one for SideStore (`reflow()`).

The repository is public because GitHub counts each macOS minute as ten on a private one.

Since Dec 25, 2026, Ammy builds on the owner's PC too, in Ubuntu, in about 80 seconds. `ios-builds\NOTES.md` in Kayden's PC has the command. Use it before a push, because it finds the compiler's errors without waiting for a Mac. It fetches the commit from GitHub, so push the branch first. Releases stay with GitHub, because a build from the PC has no icon.

The owner installed with SideStore, which needs only iTunes on the PC (HISTORY.md, "Build and deploy"), until its sign-in hung on Dec 11, 2026, and then with iloader's Import IPA, which needs the Apple Devices app open for its USB connection (HISTORY.md, Dec 11, 2026). Since Dec 16, 2026, the owner installs through AppDrop with their own Apple ID (HISTORY.md, Dec 16, 2026, "Build 303 through AppDrop"):

- The site's link, https://appdrop.app/d/xvii77w8g5, has the newest release, and Ammy's page on apps.kaydenpmd.net links to it with Install with AppDrop. Since Dec 17, 2026, when the owner said yes to it, each release puts its build there, from the last step of `publish-source.yml`, which reads the link from the site's `public/site.json` and the link's key from the `APPDROP_MANAGE_KEY` secret, with version 0.12.0 of the command. Albums and Nuzzle have the same step. The step runs the command outside the checkout, because in a git repository the command labels the build with the branch, and AppDrop's page shows the label after the app's name, as "Ammy (main)". A link keeps its label when a build comes without one, and no version of the command up to 0.14.0 clears a label, so this link still reads "Ammy (main)". Since Dec 17, 2026, the owner's phone has its build from this link, so a release reaches the phone while the AppDrop VPN is on.
- Build 303 is at https://appdrop.app/d/9km6zcuj52. `npx appdrop <ipa> --update https://appdrop.app/d/9km6zcuj52` puts a new build there from this PC, which keeps the link's manage key in `~/.appdrop/drops.json`. The link belongs to no AppDrop account, and until `npx appdrop login` adds it to one, only that file can update it. Claude read version 0.12.0 of the command before running it, so read a newer one before using it. Run it outside a git repository, or it labels the build with the branch. The owner's two links have the labels Claude gave them with `--label`, "1.0 (303)" and "1.0 (304) lab", and AppDrop shows them after the app's name.
- The phone pairs with AppDrop in Settings and installs through the AppDrop VPN app. The VPN stays off except while installing, because pairing makes AppDrop's server a trusted computer for the phone. With Update automatically on, a new build on the link installs while the VPN is on, and keeps the old expiry.
- AppDrop doesn't renew. On a free Apple ID an install stops opening after 7 days, and Renew on the link's page signs it again, with the password and code if Apple refuses the sign-in the browser saved.
- AppDrop's copy has the bundle ID `com.local.ammy.orbit` and 8 hex digits, so iOS keeps it apart from any other copy, with its own settings, key, History and log. Issun's QR code fills in a new copy.
- A free Apple ID has one certificate. AppDrop's replaced iloader's, and iloader or SideStore would replace AppDrop's. Every app signed with a replaced certificate stops opening.

**Text that tells people how to install Ammy never names SideStore alone.** It names AltStore too, or says what any way to sideload needs, as the owner asked on Dec 7, 2026: "altstore and other sideloading methods exist too. in fact most people are probably using altstore currently". An app signed with a free account expires in 7 days, and a paid account makes it 365 for that account only.

## The site

Since Dec 6, 2026, the site at `apps.kaydenpmd.net` and its `source.json` are in the private kaydenpmd/apps repository, `C:\Users\links\Repos\apps`, whose `CLAUDE.md` has the site's rules. Ammy's part is its listing: the `app` block in `source.config.json` here, and `public/ammy-icon.png` and `public/screenshots/ammy/` there. The site's history up to the move stays in this repository's `HISTORY.md`.

## The listing's pictures

Since Dec 16, 2026, Ammy's page on the site shows pictures of the main screen, one for each App Store screenshot class that has a device running iOS 26 or iPadOS 26, nine in all, as the owner asked: "however many different screenshot sets the app store accepts that apply to ammy, do it, please." The global rule "App screenshots stay current" asks for new ones after anything Ammy shows changes.

- `listing-pictures.yml` takes them in simulators. It builds Ammy from the newest release's tag, so the Version row shows a version people can install, and takes the UI test and the receiver from main. The screen is as Ammy opens it, with no scrolling, as the owner asked on Dec 17, 2026: "for ammy's se screenshot don't scroll down at all please". On the iPhone SE, the Version row is then under the Stop button. The list under Status says "Issun on Kayden’s MacBook Neo", as the owner asked on Jan 1, 2027, and the address is https://issun.example-tailnet.ts.net/now-playing, the one in every picture of Issun's too (the owner, Jan 1, 2027: "use the same example address in screenshots across ALL platforms of ammy and issun"). A release that changes only the version doesn't need new pictures (global CLAUDE.md, "App screenshots stay current"), so the Version row in a picture may show an older version than the listing. kaydenpmd/apps' `CLAUDE.md`, "Updating an app's pictures", has the steps.
- They show "Don't Chart" by Cardi B, catalog ID 6812477308, one of the songs the owner offered for the pictures on Dec 16, 2026. The catalog marks it explicit, and the E shows after its title.
- Albums' `pictures/` and `listing-pictures.yml` are copies of these, and Nuzzle's have the same `status_bar.sh` and the same log and capture in the UI test. A fix to one goes to the others.
- `DemoSong.swift` puts the song there. Started with `-demoStoreID <catalog ID>`, Ammy shows that song as if Music were playing it, with its cover from `catalogCover`, as for a streamed song iOS has no cover for. Without the argument, none of it runs.
- On about one simulator in nine, iOS never asks about notifications, so `start()` waits and the session never starts. That job fails, and `gh run rerun <run> --failed` runs its class again on a fresh runner (HISTORY.md, Dec 16, 2026, "The listing's pictures").
- An iPad's status bar shows the date Apple stages in its own pictures, "Wed Apr 1", beside "9:41 AM". The date comes from the runner's clock, which `pictures/demo_clock.sh` moves to 9:41 AM on April 1, 2026, for the moment the picture is taken, at the test's request (`withDemoClock`). The receiver's certificate is valid both today and on that date (`pictures/receiver_certs.sh`). In March 2028 one certificate would be valid for longer than the 825 days Apple's platforms take, and the script stops with an error that says the two dates then need a certificate each. simctl's status bar override can't set the date: iOS 26.5 keeps the real one, and iOS 27.2 shows a weekday that doesn't match the year (HISTORY.md, Dec 17, 2026).

## The receiver on the PC

Issun is at `%LOCALAPPDATA%\Programs\Issun\Issun.exe`. It starts in the tray from the HKCU Run key, and its settings are in `%APPDATA%\Issun\settings.json`. An update follows Issun's CLAUDE.md, "Updating the installed copy" (`tools/install-local.ps1` there), which keeps the build it replaced beside it as `Issun.exe.<commit>.bak`. Updating stops the receiver for a few seconds, and since Dec 17, 2026, Claude updates it without asking first, as the owner asked (Issun's CLAUDE.md, "Updating the installed copy").

- **The key** comes from Issun (first run or **New key**) and must match the app's **Key** field. Ammy keeps it in the Keychain, readable on that phone only (`ReceiverKey.swift`). It can't be read from a backup, and a new phone needs it scanned or typed again.
- Issun has its Discord application IDs built in, all the owner's own, so nobody makes one. It connects as the one named Issun, and that name shows only when a source sends no `activity_name`.
- Issun listens on **127.0.0.1 only**, and Funnel is the only way in. Its address is Tailscale's.
- **Cloudflare WARP stays off.** Its tunnel loses packets over 1,300 bytes, Tailscale's full-size packets are 1,360, and with WARP on, Funnel's relays connect and every request times out. It has been off since Dec 11, 2026 (HISTORY.md, that date), and turning it on again stops Funnel.
- Gap logging exists to answer whether iOS kills the app. It separates phone-silent from receiver-down, so a PC reboot isn't counted as a death.

## When Ammy can't connect

1. Check that Issun answers locally (`127.0.0.1:8787/health`).
2. Look up the ts.net name with DNS-over-HTTPS (Google, Cloudflare). **On NXDOMAIN, toggle Funnel**, and the record comes back in seconds:
   ```
   tailscale funnel --https=443 off
   tailscale funnel --bg --https=443 localhost:8787
   ```
   Resolvers can cache the NXDOMAIN for five minutes. On the phone, Airplane Mode on and off clears it.
3. If the name resolves but check-host.net still gets "Broken pipe" after a minute or two, it's the failure of Sept 24, 2026, when Funnel stopped serving while saying "Funnel on". A reboot fixed it.
4. If check-host.net's TCP check reaches Funnel's relay and its HTTPS check times out, look for something that tunnels the PC's traffic with a smaller MTU, such as Cloudflare WARP (`warp-cli status`). `tailscale ping --size 1312` to one of Funnel's relays, a peer tagged `tag:ingress` in `tailscale status --json`, shows whether Tailscale's full-size packets arrive. Turning WARP off fixed it on Dec 11, 2026.

**Test from outside, never from the PC**, whose lookups of its own name are answered with the tailnet address. check-host.net agrees with the phone. Claude's web fetcher has got through when nothing else could, so don't trust it alone. Funnel needs `--bg`, or it stops when the shell closes, and it needs MagicDNS, HTTPS certificates and the `funnel` attribute. Turn off "Auto-generate from OS hostname", so renaming the PC doesn't move the address.

## Where things stand

**On the owner's phone.** 2026.12.31-dev has been on the phone since Dec 31, 2026, when Issun first heard from it at 16:09:32. The phone signed Ammy last on the morning of Dec 27, 2026, and that expires on Jan 3, 2027, at 05:49:21, as its pushes say in `signing_expires`. Ammy stops opening then unless the owner renews it from AppDrop before that. An update that AppDrop installs by itself keeps the old expiry. `issun.log` has both, as "phone reports Ammy" and "phone reports its signing expires".

**Since build 181** (Nov 14, 2026), which restarts the silence when an interruption begins, most of Ammy's ends have come with the phone turning off. Through Dec 15, 2026, build 296 stopped five times: once most likely closed from the app switcher, and four times when the phone turned off. Three of those came with the battery low, and at the fourth the phone's battery reading fell from 82% to 10% across the restart (HISTORY.md, Dec 15 and 16, 2026). From Dec 17 to Dec 22, 2026, while 2026.12.17.2-dev and 2026.12.17.4-dev were on the phone, Issun logged eight restarts of the phone and four other ends, whose causes aren't known (HISTORY.md, Dec 23, 2026). On Dec 18 at 17:43, Ammy ended 10 to 20 s after it opened. On Dec 18 at 18:05, it ended in the background with the silence playing. On Dec 20 at 23:06, the session ended, by Stop or by a failure, 20 minutes after Issun last heard from the phone. On Dec 21 at 15:35, Ammy ended within 10 s of the keepalive starting a stopped silence again. Nobody has checked them against the phone's Analytics Data or `ammy.log`. On a new death line, check `devup` first, then its `[keepalive] journal:` lines, then that hour of the battery chart in the phone's Settings, which keeps about a week, then that hour in Analytics Data. If deaths end between `.began` and a restart's outcome, that's the evidence for a short background-task hold, built with the lab's guards.

**Ammy uses about 3% of a full charge an hour.** While it runs, the phone never sleeps, and the phone's Battery Usage put Ammy second to X, at 37% of a full charge on Dec 14, 2026, and 46% on Dec 15. Apple rates the iPhone SE at 40 to 50 hours of audio playback, 2 to 2.5% an hour, so most of Ammy's use is the silence, and only stopping the silence would save it (HISTORY.md, Dec 16, 2026).

**Not yet seen on a device.** Each of these was checked only in the simulator or not at all:
- the bar above the keyboard (fixed Nov 12, 2026), and iPad's floating and hardware keyboards
- Ammy on an iPhone's side, and there the scanner's camera picture, which no simulator has. Apple's documentation doesn't say whether it turns with the phone (HISTORY.md, Dec 30, 2026)
- Picture in Picture above the bar (build 208). The iPhone simulators show PiP only on device types given the iPad's PiP flags
- the buttons at the wide button's placement, and wider and 10 pt above the keyboard while typing (build 212)
- History's 36 pt of room at the foot of the page (build 158)
- the copy of the bar sliding with the page to History (build 156)
- the explicit E at small scale, and whether `isExplicitItem` is set for streamed catalog tracks. In the iOS 27 simulator `.imageScale(.small)` reaches the E inside the title's `Text`: in the listing's SE picture of 2026.12.17.1-dev, the E spans the same 24 rows as the capitals (HISTORY.md, Dec 23, 2026)
- the shared title and artist marquee (build 148). Record a long title in Ammy's row and run `scripts/measure_marquee.py`
- the slide to the next song and back to the one before, the column's 8 pt fades and the cross-fade under Reduce Motion (2026.12.17.4-dev). Ammy's column is about 258 pt wide on an SE, against Music's 185 pt, so its text travels farther in the same 0.2 s. With shuffle on, whether the queue's index follows the shuffled order is unknown, and the "queue index" in `ammy.log` will show it. When someone skips forward, iOS gives the old song the index 0 for up to 1.6 s before the new song comes, and `steppedBack` still came out right (HISTORY.md, Dec 27, 2026). With repeat on and two songs in the queue, Ammy slides the wrap from the second song to the first as a step back
- the layered icon on a real Home Screen in Default, Dark, Clear and Tinted, and in AltStore or SideStore
- the rest of build 296 (HISTORY.md, Dec 7, 2026): the scanner's close button and its Open Settings, VoiceOver's "Explicit", the Not Running notification, and `ammy.log` in the Files app
- the bar's distance from the edge by touch, on a Face ID phone and the SE
- Discord's card with a cover from the phone. Issun used one once, on Nov 15, 2026, and nobody looked at the card
- the review fixes of Nov 27, 2026, in build 274 (HISTORY.md, Nov 27 and 28), such as the question before Clear. The key's move to the Keychain works on the phone, because build 296's pushes carry the key
- VoiceOver on the bar's buttons, read from the clear copy behind them, and the `[signing]` line with the push's `signing_expires` (Dec 23, 2026)
- App Analytics since 2026.12.26-dev: how the page looks at the first open, iOS's question about Apple Music after it, and the switch in Settings. Two logs got through on Dec 27, 2026, one of them from the background, and no song in them has its name (HISTORY.md, that date)
- the Start Sending action as it is since Dec 29, 2026: run by an automation, with the iPhone locked, after a force quit, and how Shortcuts shows its errors. A lab build of it started sending in the background on Dec 16, 2026, from the Shortcuts editor
- the guideline changes in 2026.12.27-dev: the scanner's line and its camera page, cellular data turned off for Ammy, iOS's question about the local network, a real Shortcut with `ammy://notify`, and the notifications with previews hidden
- the look audit's fixes in 2026.12.22-dev: Start and Restart in Semibold, the Allow Access row's room, History's rows and empty page, and the iPad's 326 pt buttons. A lab measured them in iOS 27.2 simulators (HISTORY.md, Dec 22, 2026)

## Scanning a receiver's QR code

The **Scan QR Code** row under Address and Key opens VisionKit's scanner (`CodeScanner.swift`). A code holding `{"endpoint": "...", "key": "..."}` fills whichever fields it holds and closes the sheet. A code with neither, or with an endpoint that isn't https, is logged, and a line at the foot of the camera says that it can't be used and which one to scan. Camera Not Available also comes up when the camera doesn't start and when someone turns down iOS's question, with Open Settings where access is off. The code is plain JSON, not a link, so neither app names the other. The row is hidden where VisionKit can't scan. `NSCameraUsageDescription` is the owner's wording, with "Ammy" put in front on Dec 7, 2026, so it's a sentence like the Apple Music one, and must match `source.config.json`'s `appPermissions`.

## Open work

1. **Shippable to others.** A stranger needs three accounts (Discord, Tailscale, Apple) and about eight steps, and autostart is Windows-only. Issun is the self-provisioning receiver.
2. **Shortcuts automations.** The owner asked for them again on Dec 29, 2026. A shortcut on iOS 27 can have several triggers, so one shortcut with the Start Sending action covers Music opening and a Bluetooth device connecting. HISTORY.md, Dec 29, 2026, has the steps and the log lines that show whether it worked. Triggers are per device and can't be shared. The older recipe opened Ammy in front and then went back to the app before it, and it's in HISTORY.md, Open work item 2. `ammy://notify` opens the app as `Open App` does, but a connection failure arrives as a notification.
3. **`Is Running` is unverified.** Test it against a real death, because a force quit doesn't count as one.
4. **Distribution**, decided on Sept 10, 2026, and checked again on Nov 25, 2026 (HISTORY.md, that date): an unsigned IPA from CI, installed however people like, with a floor of iOS 26 (`safeAreaBar`).
   - **The keepalive is what keeps Ammy off the App Store.** Silence under the `audio` background mode breaks guideline 2.5.4, and guideline 2.5.19 (Oct 16, 2026) makes hiding a feature from review grounds for ending the developer account. The one sanctioned candidate is iOS 26's continued processing task (`BGContinuedProcessingTask`), which the system shows as a Live Activity the user can stop. A lab build tries it, on branch `continued-task-lab`, build 241, which shows its version as "1.0 (241) lab" (HISTORY.md, Nov 27, 2026). The owner set installing it aside on Dec 4, 2026. Rebuild it on main before it goes on a phone, because its IPA predates the key's move to the Keychain (HISTORY.md, Dec 4, 2026). Its Live Activity says "Sending to Endpoint". Nobody has taken it through review.
   - **Any upload to Apple, TestFlight included,** needs a privacy manifest and `device_uptime_s` out of the push, because boot time may not leave the device. Apple's Media Player page also says not to gather what the user plays for anything but playback in the app.
   - **Ending the seven-day signing costs the US$99 a year membership whichever way:** the paid ID in SideStore, TestFlight internal testing, or ad hoc builds signed in CI. The owner said "not now" to TestFlight on Nov 25, 2026.
   - AltStore PAL is the wrong audience (the EU, Japan and Brazil), and its notarization applies 2.5.4 too.
   - **AppDrop** installs from a link for anyone (HISTORY.md, Dec 16, 2026). By default each person signs with their own Apple ID, and a paid membership changes nothing for them. Everyone who installs pairs their phone with AppDrop. With a paid team, a setting its docs don't describe, People you approve, installs without the person's Apple ID for up to a year, to 100 iPhones a membership year, and AppDrop's server keeps an App Store Connect key with the App Manager role.
   - A sender that uses Apple Music's API instead has no now-playing endpoint and no position, and Apple's engineers say the user's token isn't to be shared across devices.
5. **tvOS.** The reading side ports to tvOS 14 and later. Whether the keepalive keeps running there is unknown. Test it with a stub target.
6. **Last.fm, saved for later.** On Dec 1, 2026, the owner asked for Last.fm in Ammy or Issun "somehow". On Dec 17, 2026, they asked how easy it would be in Ammy, and after Claude's answer said "also save last.fm for later". Nothing is designed yet. HISTORY.md, Dec 1, 6 and 17, 2026, has the possible designs, Last.fm's rules and terms, and the open questions. Scrobbling needs no paid Last.fm account, but reading anything back from Last.fm, such as stats for Issun's card, needs Last.fm Pro. The terms cap requests at 50,000 a month across everything on the owner's key, and require Last.fm's "powered by AudioScrobbler and Last.fm" logo. Issun already receives every play over the push, so it could scrobble from the PC without changing the phone, but it would miss the plays made while the PC is off.
7. **The look audit, done for Ammy and Albums.** On Nov 28, 2026, the owner chose a CI simulator run to capture Ammy's and Albums' screens, which are then measured against Apple's apps. The plan is in `C:\Users\links\Repos\Kayden's PC\HISTORY.md`, Dec 2, 2026. Ammy's ran on Dec 16, 2026, on build 303's code, and its notes, pictures, captures and scripts are in the design library at `audits/ammy-2026-12-16/` (HISTORY.md, Dec 18, 2026). Its five differences are fixed in 2026.12.22-dev, after the owner's "do it all" of Dec 18, 2026, and a lab measured the fixes before the release (HISTORY.md, Dec 22, 2026). Albums' audit is done too. Its notes are in the design library at `audits/albums-2026-12-22/`, and its fixes are in Albums 2026.12.23-dev, released on Dec 23, 2026 (Albums' HISTORY.md, Dec 22 and 23, 2026).
   - Stop's frame in the accessibility tree, which took in Restart's half, is fixed since Dec 23, 2026, by the bar's clear copy of its buttons (Rules from past bugs, The bottom bar).
   - The branches `look-audit`, the audit's lab, and `look-fixes-lab`, the lab that measured the fixes, are never merged. Each builds Ammy as a release is built and photographs its screens in iOS 27 simulators. `look-audit` also photographs Apple's screens and has its own copy of `DemoSong`, called `LabSong`. `look-fixes-lab` uses main's.
8. **Sending only around music.** Music was 14.4 of Ammy's 90.2 hours from Dec 11 to 16, 2026 (HISTORY.md, Dec 16, 2026). On the iPhone, Shortcuts can't stop an app, and Music's only trigger runs when Music is opened or closed. The Start Sending action covers the start. The other half is Ammy stopping by itself after 30 minutes with nothing playing. It isn't built. The owner said yes to it on Dec 29, 2026, and it goes out only after the phone's log shows a start in the background from the automation. HISTORY.md, Dec 29, 2026, has where it goes in the code and what to decide first. The branch `start-action-lab` is the lab that came before the action, and is never merged.

## Working with the owner

The owner has limited coding experience, and is comfortable running commands and reading output but not writing code. Give concise, concrete instructions, **one command at a time**, and wait for the output.

The repository is at `C:\Users\links\Repos\Ammy`. Edit files in place, **run git yourself** (status, commit, push), and report what it printed. `.github/workflows/` is an ordinary folder here.

**Pushing uses the GitHub CLI's sign-in.** `~/.gitconfig` hands github.com to `gh` (`gh auth setup-git`), so a plain `git push` works. If one fails with "could not read Username", check `gh auth status` first.

Under Cowork only, not Claude Code, the shell can't run git safely on this folder and can't touch `.github/workflows/`. There, edit with file tools and hand over the git lines.

**Verify, don't assert.** Read the file, the log or the API. When the owner says something works, believe them and go and look. GitHub's tree and contents API have served stale listings here, so fetch `raw.githubusercontent.com` instead.

## Checked against

The global CLAUDE.md's "Rechecks against new rules" lists the rules. Each line gives the rule's version, the date Ammy was checked against it, and what was left, with the reason. HISTORY.md, "6 Dec 2026: the recheck against the current rules", says what each check found, and its entry of Dec 7, 2026, what the owner said yes to. Build 296 of Dec 7, 2026, has the recheck's changes and the ones the owner said yes to. HISTORY.md's entry of Dec 11, 2026, has the check against the three rules that changed after Dec 6, 2026: American dates, American spelling and Flags instead of values. Its entries of Dec 16, 2026, have the check against the rulebook of Dec 15, 2026, and, under "Build 303 through AppDrop", the checks against the two rules that changed that day, and under "The listing's pictures", the check against App screenshots stay current. Its entries of Dec 17, 2026, have the checks against the three rules that changed that day. The check against the rulebook of Dec 18, 2026, is in that day's entry. The checks against the four rules that changed on Dec 23, 2026, are in that day's entry, "Stop's frame for VoiceOver, and the date the signing expires".

- Writing rules for everything Claude writes, Nov 26, 2026: checked Dec 6, 2026, in the notes, the listing, the three latest release notes, the code comments and every log line. Left: HISTORY.md's entries, the commit messages and the published releases stay as written. So do Issun's verdicts quoted in Diagnostics, which are its log text, and KeepAliveJournal's lines, which the notes quote and Issun prints.
- One line per paragraph, Nov 18, 2026: checked Dec 6, 2026, in the notes, the listing and `project.yml`. `NSAppleMusicUsageDescription` has been one line since its rewrite of Dec 7, 2026.
- American dates, Dec 7, 2026: checked Dec 11, 2026. The dates in CLAUDE.md and PUBLISHING.md are American, changed with `convert_dates.py` from Kayden's PC. README.md and the listing have none, and no string in the app has a written date. Left: dates in code comments, `project.yml` and the workflows change with the next real change to the code beside them, as the global CLAUDE.md says. HISTORY.md's entries, the commit messages and the published releases keep theirs.
- American spelling, Dec 11, 2026: checked Dec 11, 2026. CLAUDE.md's "colour" and "greys" and PUBLISHING.md's "capitalisation" and "greyed" are American, and the app's strings, the listing and the README had none. Left: 33 British spellings in code comments, such as "centred" and "colour", change with the next real change to the code beside them, and names keep theirs, such as `PresenceRelay.normalised`.
- The `commit-msg` hook with vale-ai-tells, Nov 26, 2026: checked Dec 6, 2026. The hook in `.git/hooks` is the same file as Tuner's, and it stopped a test message with tells.
- Public-facing text is Claude's to write, Dec 23, 2026: checked Dec 6, 2026. README.md was written, and after the owner's yes of Dec 7, 2026, so were the listing's description and the GitHub About box. The subtitle is the owner's and stays. Checked again on Dec 23, 2026, against that day's change, under which public-facing text copies another app's words only when they're few or used by many apps. README.md, the listing and the GitHub About box are Ammy's own words.
- Interface text, and the rulebook it points to, Dec 31, 2026: checked Dec 6, 2026, in every string people see or hear in `Ammy/`, `project.yml` and the listing, and the owner said yes to the changes on Dec 7, 2026. Checked again on Dec 7, 2026, against "Ways to install", the rule the rulebook gained that day, which changed the README and PUBLISHING.md. Checked again on Dec 16, 2026. The rulebook's only change since Dec 7 is its section on Google's rules for Android apps, which doesn't apply to Ammy. Checked against the rulebook of Dec 16, 2026, the same day: its bullet on the owner's text brought to another platform doesn't apply to an app on iOS alone, and its mistake about the footer under URL and Key is fixed in build 303. Checked against the rulebook of Dec 18, 2026, on Dec 18, 2026. Its new sections on GNOME's and KDE's rules for Linux apps don't apply to an app on iOS alone. The look audit's "No History", which replaced "Nothing Yet" in 2026.12.22-dev, was checked against it. The look audit left the title "Ammy" for the owner to decide, and it's gone since Dec 30, 2026. Left: "No Internet" stays until the design library has Apple's own text for it. Checked again on Dec 23, 2026, against that day's change, under which a longer text that only one app or one screen has isn't copied, Apple's own included. Ammy's longer strings, such as the failure notices' explanations, the empty History's line and the scanner's camera messages, are its own words, and its short ones, such as Open Settings and No History, are standard. Checked again on Dec 27, 2026. That day's change is two of Microsoft's rules on errors, which don't apply to an app on iOS alone. On Dec 29, 2026, the Start Sending action's title, description and errors, all new, were checked against the rulebook's Apple section. Checked again on Dec 30, 2026, against that day's rule to say "address" and not "URL". The field that was called URL is Address, and no other text people see has the word. Checked again on Jan 1, 2027, against the rulebook of Dec 31, 2026, which adds nothing to a text the owner gave. App Analytics with its switch, the two section titles and the camera question have the owner's words alone. So has the list under Status, in the title case of Apple's values, "Connected to 2 Devices", and no page of Apple's guidelines is against that.
- Code gets a check too, Nov 26, 2026: checked Dec 6, 2026. /simplify's four angles went over the code changed since Nov 26, 2026, and the recheck's own changes. They went over each change of Dec 17, 2026, too, and HISTORY.md's entries of that day say what they found. They went over the Start Sending action on Dec 29, 2026, too.
- The review skills, Dec 17, 2026: checked Dec 6, 2026, with SwiftUI Pro and Swift Concurrency Pro over `Ammy/`. The low findings that the review of Nov 27, 2026, left open are fixed. Checked again on Dec 17, 2026: the rule's change that day adds Microsoft's analyzer for WinUI apps, which doesn't apply to Ammy. SwiftUI Pro went over that day's Swift, and Swift Concurrency Pro over the changes that touched concurrency. HISTORY.md's entries of that day say what they found. SwiftUI Pro went over the look audit's fixes of Dec 22, 2026, and found nothing to change (HISTORY.md, that date). Left: the look audit didn't cover the Failures filter's empty state, because the lab can't make an interruption without a failure. The findings that the Nov 27 review rejected stay rejected, for its reasons. Both went over the Start Sending action on Dec 29, 2026.
- Cloudflare's `workers-best-practices` skill, Dec 27, 2026: doesn't apply. Ammy has no Worker, and the receiver of its logs is in kaydenpmd/apps.
- A project's CLAUDE.md is the present; HISTORY.md is the past, Nov 15, 2026: checked Dec 6, 2026. CLAUDE.md's history moved to HISTORY.md.
- Log everything during development, Nov 15, 2026: checked Dec 6, 2026. Ammy writes everything it does to `ammy.log` through a copy of Tuner's `LogFile.swift`, and the Files app shows the file. Since Dec 29, 2026, each step of the Start Sending action is an `[intent]` line there.
- Keep every project level, on the screen too, Dec 23, 2026: checked Dec 6, 2026, against Tuner's iPhone app, Albums and Issun. Ammy took Tuner's log file, close button and Open Settings button, and Albums' lookup rules and cover sizing. Since Dec 26, 2026, History's entries, the version and the row about a failed connection can be copied, as Albums' errors can. Left: Albums stops its lookups when it's offline, and Ammy doesn't need to, because nothing waits on its lookup. Checked again on Dec 23, 2026, against that day's change, with the design library's `templates/app-parts/NOTES.md`, whose table names Ammy's file for most iPhone parts. Left, for the owner, because they change what people see or hear: Ammy's warning triangle in History is red and filled, where Nuzzle's is a gray outline and Albums' is yellow, gray or an outline, and Albums announces results and errors to VoiceOver, where Ammy announces only what comes up on the screen, such as the row about a failed connection, and not a change of status.
- Follow existing design standards, Dec 23, 2026: checked Dec 6, 2026, against the code and the design library. The cover's hairline, the empty square and the icon follow the rule. Checked again on Dec 16, 2026, against that day's paragraph on following the platform's framework as a language. Ammy is on iOS alone, and its screens use SwiftUI's own navigation and overlays, each modeled on an Apple app that its comments cite. The look audit of Dec 16, 2026, found the bottom bar where Apple puts its wide button on the iPhones, and its five differences are fixed in 2026.12.22-dev (Open work, item 7). Left: the audit didn't cover History's filter, because no Apple screen the lab reached has a segmented filter over a list. Checked again on Dec 23, 2026, against that day's change, under which each new or changing part is checked against about five big apps on its platform. That day's release changes nothing people see: the bar's copy of its buttons is for VoiceOver alone, and `[signing]` is a log line.
- Check each app against its platform's whole guidelines, Dec 26, 2026: checked Dec 26, 2026, against the 72 pages that can apply, which the design library's `apple/hig/NOTES.md` names. HISTORY.md, that date, has what changed. Ammy turns sideways on an iPhone since Dec 31, 2026, as most of Apple's iPhone apps do. Left: History has no words when Failures is chosen and there are none, and nobody has looked at Ammy on iPhone Duo's inner display. Since the Start Sending action, the App Shortcuts and Siri pages apply too. The action was checked against both on Dec 29, 2026, and its errors leave out Ammy's name where they can, as the Siri page asks. Left, for the owner: an App Shortcut, which would offer the action in Spotlight, Siri and the Action button without anyone making a shortcut first.
- Flags instead of values, Dec 7, 2026: checked Dec 11, 2026. Its version of Dec 7, 2026, adds hex colors for a web page, and Ammy has none. The bar's spring and its top gap have been SwiftUI's own since Dec 7, 2026. The look audit measured the guess of 4 between a field's label and its value, and Settings' two-line rows have the same 4 pt, which is `CGFloat.rowLineGap` since 2026.12.22-dev. That release took out the spacings of 2 and History's 18 pt symbol column. Left: the glass blend of 8 needs a recording of the buttons splitting, which the audit didn't make.
- Pull from ktiays's and moerat's code, Dec 25, 2026: checked Dec 25, 2026. Under that rule an app uses the system's own effect where there is one, so the blur behind the buttons is SwiftUI's, and so are the glass and the buttons' springs. Ammy copies three motions of Music's by hand: the slide between songs, the title's fade and its scrolling. Neither of the two has any of them.
- No pinch zoom on the user's web pages, Dec 25, 2026: doesn't apply. Ammy has no website of its own, and its page on apps.kaydenpmd.net is the apps repository's.
- Artifacts look like iOS pages, Dec 25, 2026: doesn't apply. Ammy has no artifacts.
- App screenshots stay current, Dec 17, 2026: checked Dec 16, 2026. Ammy's page on the site had no pictures until that day's nine, and the README and the listing in AltStore and SideStore show none. "The listing's pictures" says how to take them again. Checked again on Dec 17, 2026, against that day's change, under which a release that changes only the version doesn't need new pictures, and "The listing's pictures" says so. Since Jan 2, 2027, all nine of the site's pictures are of 2027.01.01.1-dev (run 53255589972), with the list under Status and the one address. The slide of 2026.12.17.2-dev and the fades and cross-fade of 2026.12.17.4-dev don't change what a still picture shows, because no text sits in a fade at rest. Checked again on Dec 17, 2026, against that day's second change, under which an app's page shows each platform the app runs on. Ammy runs on iPhone and iPad, and its page shows both.
- Versions are dates, Dec 17, 2026: checked Dec 17, 2026. `build-ipa.yml` makes the version from the commit's date and the label in `project.yml`, and the Version row and the release's name show the version alone. Ammy has no build number. A day's later releases add their number after the date, such as 2026.12.17.1-dev, and so does the bundle version, such as 2026.12.17.1. The short commit ties a build to its commit in the release's tag, the IPA's name, the log's header, the journal's header and every push's `app_commit`, which Issun reads beside the version. Left: nothing.
