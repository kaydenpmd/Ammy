# Ammy

Ammy sends what Apple Music is playing on an iPhone to an HTTPS endpoint you choose. Each push is JSON with the song's title, artist and album, its length and position, and whether it's playing. Ammy keeps sending while it's in the background.

It's made for [Issun](https://github.com/kaydenpmd/Issun), which receives the pushes on a Windows PC, and it works with any endpoint that accepts them.

Ammy needs iOS 26 or later. To install it with AltStore or SideStore, open [Ammy's page](https://apps.kaydenpmd.net/ammy) on the iPhone, tap Add to AltStore or Add to SideStore, and install Ammy from Kayden's Source. For any other way to sideload, each build is in [Releases](https://github.com/kaydenpmd/Ammy/releases) as an unsigned `.ipa`.

## App Analytics

Ammy asks once, on a screen of its own, whether it can share app activity and errors with Kayden, its developer, who uses them to find and fix problems. What it sends says what Ammy did, when, and what went wrong, with the versions of Ammy and of iOS, the model of your iPhone or iPad, the offset from UTC, and a random number that stands for your copy of Ammy. Ammy takes out names, songs, addresses, links, and file locations before it sends anything. To change your answer, use **Share App Analytics** on Ammy's page in the Settings app.
