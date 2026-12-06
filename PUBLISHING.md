# Publishing Ammy

Every push to `main` that can change the app is a release. `publish-source.yml` builds the app and publishes the build as a GitHub Release on this repository. Then it adds the build to Kayden's Source, the AltStore and SideStore source at `apps.kaydenpmd.net`.

The source and its site have been in the private kaydenpmd/apps repository since 6 Dec 2026. Its `PUBLISHING.md` has the Cloudflare Pages settings, what people installing an app sign up for, and what to check when the live source looks wrong. This file has Ammy's side.

---

## Ammy's pieces

```
.github/workflows/publish-source.yml   builds, releases, and adds the build to the source
.github/workflows/build-ipa.yml        builds the .ipa, for publish-source.yml or by hand
source.config.json                     Ammy's listing in the source
```

`build-ipa.yml` gained a `workflow_call:` trigger and three job outputs, and on 18 Sept 2026 handed its push trigger to `publish-source.yml`, so a push to `main` makes one build and one release rather than two builds. Its build number became a commit count and it uploads the `.ipa` a second time for the publish job (both under Troubleshooting); `workflow_dispatch` still runs it by hand for a build that isn't released. The publish workflow *calls* it rather than copying it, so there stays exactly one place the `xcodebuild` flags live.

---

## One-time setup

### 1. The deploy key

The publish job pushes to kaydenpmd/apps with a deploy key there, "Ammy CI: publish to source.json", which can push to that repository and nothing else. Its private half is this repository's `SOURCE_DEPLOY_KEY` secret. Both were made on 6 Dec 2026. Without them the "Add to the source" step fails, after the build and its Release have gone out.

### 2. Fill in `source.config.json`

Its `app` block is Ammy's listing. The subtitle is the block's `"subtitle"`, written on 25 Nov 2026, and the description is empty. The app's `iconURL` is `https://apps.kaydenpmd.net/ammy-icon.png?v=2`. kaydenpmd/apps' `public/ammy-icon.png` is a copy of the app icon's `AppIcon.png`, which `scripts/make_icon.py` draws, so copy it again whenever the icon is redrawn, and bump the `?v=`: SideStore can keep showing a cached icon for as long as its address stays the same, which it did after the 28 Oct 2026 icon change.

Screenshots are an empty list. AltStore shows them on the app page, and the simulator build `build-ipa.yml` already produces is an easy way to capture iPad ones on hardware you don't own.

---

## Cutting a release

Every push to `main` that can change the app is a release, with no separate step. `publish-source.yml` publishes each build as a GitHub Release tagged `v<version>-b<build>`. Then it adds the build to kaydenpmd/apps' `public/source.json` with that repository's `scripts/build_source.py` and commits there as `source: publish Ammy <version> (build N)`. Cloudflare Pages deploys that commit.

A push that touches only `**.md`, `scripts/**` or `source.config.json` doesn't release (the workflow's `paths-ignore`), since none of those change the app. To publish anyway, as after an edit to `source.config.json`, run **Publish to AltStore source** from the Actions tab. That publishes a new build, which subscribers are offered as an update, with the message of whatever commit is at the tip of `main` as its What's New.

The message of the newest commit in the push (`HEAD`), minus `Co-Authored-By:`, `Claude-Session:` and `Signed-off-by:` trailers in any capitalisation, becomes the Release notes and the AltStore changelog, so it is what a subscriber reads under What's New. Earlier commits in the same push don't appear. A message with nothing left once the trailers are gone becomes "Version <MARKETING_VERSION> (build N)", e.g. "Version 1.0 (build 117)".

`MARKETING_VERSION` in `project.yml` is still the only version number a human sets. Bump it and push, and that push publishes under the new number; leave it alone and each push publishes another build of the same version. The source keeps one entry per version, so it only ever offers the newest build of each.

`version` and `buildVersion` in the source come from the same build job outputs that `xcodebuild` receives as `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`, so the source and the app's Info.plist can't disagree. AltStore's source format asks for exactly that: `version` is `CFBundleShortVersionString`, `buildVersion` is `CFBundleVersion`, each matching the Info.plist exactly. The build number is the count of commits reachable from the built commit, not the run number; see Troubleshooting.

---

## What publishing doesn't change

**The bundle identifier stays `com.local.ammy`.** `source.config.json` declares it and must keep matching `project.yml`. Publishing to a source is not a reason to revisit it — nothing on the listing displays a bundle ID, so the cosmetic argument that this looks like a placeholder is exactly the non-reason CLAUDE.md already rules out. The 8 Sept rename cost a full re-pairing; a second one would cost every subscriber theirs.

**The install path stays SideStore.** The landing page leads with SideStore and offers AltStore second, because AltSource is the file format both read — the format is named after AltStore, the recommendation isn't. Anyone already using AltStore can add the source; nobody is told to go get it.

**Ammy requires iOS 26.** Deliberate, documented beside `deploymentTarget`, and `minOSVersion` in `source.config.json` is set to `26.0` so the sideloader states the requirement instead of letting people fail at install time. Anyone on 18 or earlier sees it listed and greyed out rather than broken.

---

## The other apps in the source

Kayden's Source lists Albums too, from github.com/kaydenpmd/Albums, with the bundle ID `com.local.albums`. Each app's CI pushes its own entry to kaydenpmd/apps with a deploy key of its own, and `build_source.py` changes only the app it is given, so Ammy's entry and Albums' never overwrite each other. kaydenpmd/apps' `CLAUDE.md` lists the apps and their keys.

---

## Troubleshooting

**A push didn't release** — if the Actions tab shows no run for it, it touched only paths `publish-source.yml` ignores; see Cutting a release, and run the workflow by hand to release anyway. A run that exists but failed is a different problem; read its log.

**The Release is out, but the source still offers the build before it.** The log of the publish job's "Add to the source" step says why. If git refused the key, the deploy key is gone or can't write (One-time setup). If the step pushed, kaydenpmd/apps' `PUBLISHING.md` says what to check on the live site.

**The .ipa is uploaded twice, on purpose.** Paid for on 18 Sept 2026 across two failed releases. `build-ipa.yml` uploads the plain artifact with `archive: false`, which is what makes a browser download the `.ipa` itself instead of a zip around it — worth keeping, that's the one a human grabs. But `archive: false` uploads a bare file, so `download-artifact` treats the artifact as an archive and unpacks it. An `.ipa` *is* a zip, so what arrives is `Payload/Ammy.app/…` and no `.ipa` anywhere. Nothing had ever downloaded that artifact from another job before, so the flag had never been tested in that direction.

The `-release` copy uses default archiving — upload wraps, download unwraps, the file arrives intact — and is uploaded on every build. `publish-source.yml` downloads that one. Don't "deduplicate" these back into a single upload.

Two earlier symptoms from the same tangle, in case they resurface: the artifact produced by `archive: false` is named after the *file*, extension included, not after the `name:` given to it; and the download version must match the `upload-artifact@v7` over in `build-ipa.yml`.

**Release notes come from the commit message** — the newest one in the push, minus its trailers. Under the tag flow they came from the tag's annotation, and the first release to get all the way through shipped with generated notes, for two reasons together. `actions/checkout` leaves a tag as a *lightweight* ref, so `%(contents:body)` returned the **commit** message instead of the tag's (for a one-line commit, a bare newline) until the step re-fetched the tag object (the annotated-tag fix under It has run). And `[ -s file ]` passes for a file holding only a newline, so neither of the two fallbacks caught it.

**The build number is a commit count, not `github.run_number`** — also 18 Sept 2026. In a reusable workflow the `github` context belongs to the caller, so `run_number` inside `build-ipa.yml` became publish-source.yml's counter and the first tag release built as `b1`. `git rev-list --count HEAD` doesn't care which workflow is running. It needs `fetch-depth: 0`; against the default shallow checkout it returns 1.

---

## It has run

**First release: 18 Sept 2026.** Tag `v1.0-beta`, published as a GitHub *prerelease*, offering build 65 — `Ammy-1.0-b65-76eea06.ipa`. The listing is live at `https://apps.kaydenpmd.net/source.json` and `source.config.json` survived contact with a real sideloader.

It took five runs of `publish-source.yml`, and the prediction this section used to make was right: the artifact hand-off was the spot. Run 1 failed at *Download the .ipa built above*, runs 2 and 3 at *Locate the .ipa* — all three the `archive: false` tangle now written up under Troubleshooting. Run 4 succeeded and published build 63; the tag was then moved to pick up the annotated-tag fix and run 5 published build 65, which is what subscribers are offered. Two successful publishes therefore exist in `git log`, which is not a bug.

What has still never run: the `size`/`sha256` mismatch path (nothing has been hand-edited). Updates have: since 18 Sept every qualifying push publishes another build of 1.0, and on 24 Sept 2026 SideStore offered build 111 over 109, the same version with a higher `buildVersion`.
