# Publishing Ammy

Every push to `main` that can change the app is a release. `publish-source.yml` builds the app and publishes the build as a GitHub Release on this repository. Then it adds the build to Kayden's Source, the AltStore and SideStore source at `apps.kaydenpmd.net`.

The source and its site have been in the private kaydenpmd/apps repository since Dec 6, 2026. Its `PUBLISHING.md` has the Cloudflare Pages settings, what people installing an app sign up for, and what to check when the live source looks wrong. This file has Ammy's side.

---

## Ammy's pieces

```
.github/workflows/publish-source.yml   builds, releases, and adds the build to the source
.github/workflows/build-ipa.yml        builds the .ipa, for publish-source.yml or by hand
source.config.json                     Ammy's listing in the source
```

`publish-source.yml` calls `build-ipa.yml`, which has a `workflow_call:` trigger and three job outputs for it. On Sept 18, 2026, the push trigger moved from `build-ipa.yml` to `publish-source.yml`, so a push to `main` makes one build and one release instead of two builds. `build-ipa.yml` uploads the `.ipa` a second time for the publish job, and Troubleshooting says why. `workflow_dispatch` still runs `build-ipa.yml` by hand, for a build that isn't released. The publish workflow calls it instead of copying it, so the `xcodebuild` flags are in one place.

---

## One-time setup

### 1. The deploy key

The publish job pushes to kaydenpmd/apps with a deploy key there, "Ammy CI: publish to source.json", which can push to that repository and nothing else. Its private half is this repository's `SOURCE_DEPLOY_KEY` secret. Both were made on Dec 6, 2026. Without them the "Add to the source" step fails, after the build and its Release have gone out.

### 2. Fill in `source.config.json`

Its `app` block is Ammy's listing. The subtitle is the block's `"subtitle"`, the owner's words of Nov 25, 2026. The description is one plain sentence on what Ammy does, with no list of features, as the owner asked on Dec 7, 2026 (CLAUDE.md, "What Ammy is, in anything a user reads"). The app's `iconURL` is `https://apps.kaydenpmd.net/ammy-icon.png?v=3`. kaydenpmd/apps' `public/ammy-icon.png` is the light icon as a flat picture, which `scripts/make_icon.py` draws. Draw it again whenever the icon's drawing changes, and bump the `?v=`, because SideStore can keep showing a cached icon for as long as its address stays the same. It did after the icon changed on Oct 28, 2026.

`screenshots` is an empty list. AltStore shows screenshots on the app's page. iPad ones can be taken from the simulator build that `build-ipa.yml` makes, without an iPad.

---

## Cutting a release

Every push to `main` that can change the app is a release, with no separate step. `publish-source.yml` publishes each build as a GitHub Release tagged `v<version>-<commit>`, such as `v2026.12.17-dev-5f3f61d` or `v2026.12.17.1-dev-a1b2c3d`. Then it adds the build to kaydenpmd/apps' `public/source.json` with that repository's `scripts/build_source.py` and commits there as `source: publish Ammy <version> (<commit>)`. Cloudflare Pages deploys that commit.

A push that touches only `**.md`, `scripts/**` or `source.config.json` doesn't release, because none of those change the app. The workflow's `paths-ignore` lists them. To publish anyway, such as after an edit to `source.config.json`, run **Publish to AltStore source** from the Actions tab. That publishes a new build, which subscribers are offered as an update. Its What's New is the message of the commit at the tip of `main`.

The message of the newest commit in the push, `HEAD`, becomes the Release notes and the source's What's New, so it is what a subscriber reads. Its `Co-Authored-By:`, `Claude-Session:` and `Signed-off-by:` trailers are taken out first, in any capitalization. Earlier commits in the same push don't appear. A message that is empty without its trailers becomes "Version <version>", such as "Version 2026.12.17-dev".

No human sets a version. Since Dec 17, 2026, `build-ipa.yml` makes it from the built commit's date and the label after the hyphen in `project.yml`'s `MARKETING_VERSION`, `0.0.0-dev`, which is the only part a person sets. Every release has a version of its own. A day's later releases add their number after the date, such as 2026.12.17.1-dev for the second, which `.github/day-number.sh` works out from the release tags of that date and label, and a release made again from the same commit keeps its number. AltStore offers any version that differs from the installed one as an update. So does SideStore wherever one of the two versions isn't a semantic version, as 2026.12.17.1-dev, with four numbers, isn't, so both offer every release.

`version` in the source comes from the same build job output that `xcodebuild` receives as `MARKETING_VERSION`, so the source and the app's Info.plist always match, as AltStore's source format asks. Its `version` is `CFBundleShortVersionString`, exactly as in the Info.plist. Since Dec 17, 2026, the source has no `buildVersion`, which AltStore's format leaves optional, because Ammy has no build number. The bundle's `CFBundleVersion` is the date and the day's number, such as `2026.12.17` or `2026.12.17.1`.

---

## What publishing doesn't change

**The bundle identifier stays `com.local.ammy`.** `source.config.json` declares it, and it must keep matching `project.yml`. Publishing to a source is no reason to change it. Nothing on the listing shows a bundle ID, so it doesn't matter that it looks like a placeholder, and CLAUDE.md says the same. The rename of Sept 8, 2026, meant pairing the phone again, and a second rename would make every subscriber pair again.

**Instructions name AltStore and SideStore both.** The owner said so on Dec 7, 2026: "don't name just sidestore. altstore and other sideloading methods exist too. in fact most people are probably using altstore currently". Both read the AltSource format, and the source's site has a button for each. Any other way to sideload can install the `.ipa` from the GitHub Release.

**Ammy needs iOS 26.** The floor is deliberate, and the comment beside `deploymentTarget` in `project.yml` says why. `minOSVersion` in `source.config.json` is `26.0`, so the sideloader shows the requirement instead of letting an install fail. On iOS 18 or earlier, Ammy is listed and grayed out.

---

## The other apps in the source

Kayden's Source lists Albums too, from github.com/kaydenpmd/Albums, with the bundle ID `com.local.albums`. Each app's CI pushes its own entry to kaydenpmd/apps with a deploy key of its own, and `build_source.py` changes only the app it is given, so Ammy's entry and Albums' never overwrite each other. kaydenpmd/apps' `CLAUDE.md` lists the apps and their keys.

---

## Troubleshooting

**A push didn't release.** If the Actions tab shows no run for it, the push touched only paths that `publish-source.yml` ignores, which Cutting a release lists. Run the workflow by hand to release anyway. If a run exists and failed, read its log.

**The Release is out, but the source still offers the build before it.** The log of the publish job's "Add to the source" step says why. If git refused the key, the deploy key under One-time setup is gone or can't write. If the step pushed, kaydenpmd/apps' `PUBLISHING.md` says what to check on the live site.

**The .ipa is uploaded twice, on purpose.** This was found on Sept 18, 2026, after two failed releases. `build-ipa.yml` uploads the plain artifact with `archive: false`, so a browser downloads the `.ipa` itself instead of a zip around it. Keep that, because it's the copy a person downloads. But `archive: false` uploads the bare file, and `download-artifact` treats it as an archive and unpacks it. An `.ipa` is a zip, so what arrives is `Payload/Ammy.app/...` and no `.ipa`. No job had downloaded that artifact before, so the flag had never been tested that way.

The `-release` copy is archived the default way. The upload puts it in a zip, the download takes it out again, and the `.ipa` arrives as it was. It is uploaded on every build, and `publish-source.yml` downloads that one. Don't merge the two uploads back into one.

The same problem had two earlier symptoms, which may come back. The artifact that `archive: false` makes is named after the file, extension included, not after the `name:` given to it. And the `download-artifact` version must match `build-ipa.yml`'s `upload-artifact@v7`.

**Release notes come from the newest commit message in the push, without its trailers.** When releases were cut from tags, the notes came from the tag's annotation, and the first release that got all the way through went out with generated notes, for two reasons together. `actions/checkout` leaves a tag as a lightweight ref, so `%(contents:body)` returned the commit's message instead of the tag's, which for a one-line commit is a bare newline. That lasted until the step fetched the tag object again, the annotated-tag fix under It has run. And `[ -s file ]` passes for a file that contains only a newline, so neither of the two fallbacks caught it.

---

## It has run

**The first release was on Sept 18, 2026.** It was tag `v1.0-beta`, published as a GitHub prerelease, with build 65, `Ammy-1.0-b65-76eea06.ipa`. The listing is live at `https://apps.kaydenpmd.net/source.json`, and a real sideloader accepted the listing built from `source.config.json`.

It took five runs of `publish-source.yml`, and the artifact hand-off failed, as this section had predicted. Run 1 failed at "Download the .ipa built above", and runs 2 and 3 at "Locate the .ipa". All three were the `archive: false` problem under Troubleshooting. Run 4 succeeded and published build 63. The tag was then moved to pick up the annotated-tag fix, and run 5 published build 65, which subscribers were offered. So Ammy's `git log` has two successful publishes, which is not a bug.

Nothing has yet tested a mismatch between the source's `size` or `sha256` and the `.ipa`, because nobody has edited either by hand. Updates have been seen. From Sept 18 to Dec 17, 2026, every push that can change the app published another build of 1.0, and on Sept 24, 2026, SideStore offered build 111 over 109, the same version with a higher `buildVersion`.
