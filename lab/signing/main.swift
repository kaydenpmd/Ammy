import Foundation

// Runs SigningExpiry against profiles signed as Apple signs them, a CMS
// SignedData with the property list inside, made by the workflow with
// openssl. The first argument is the folder with them. The second says
// whether this binary's own folder, its Bundle.main, has a profile as an
// app's bundle does: "bundled" beside the lab's profile, "alone" without.
// Run with TZ=UTC.

var failures = 0

func check<T: Equatable>(_ got: T, _ want: T, _ what: String) {
    if got == want {
        print("ok    \(what)")
    } else {
        print("FAIL  \(what)\n      got  \(got)\n      want \(want)")
        failures += 1
    }
}

func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let name = "iOS Team Provisioning Profile: com.local.ammy"
let made = date("2026-12-23T01:53:12Z")
let expires = date("2026-12-30T01:53:12Z")
let now = date("2026-12-23T02:23:12Z")

check(SigningExpiry.read(folder.appendingPathComponent("embedded.mobileprovision")),
      .profile(name: name, created: made, expires: expires),
      "a signed profile gives its name and dates")
check(SigningExpiry.read(folder.appendingPathComponent("no-expiry.mobileprovision")),
      .unreadable("embedded.mobileprovision has no ExpirationDate"),
      "a signed profile without ExpirationDate says so")
check(SigningExpiry.parse(Data((0..<64).map { UInt8($0) })),
      .unreadable("embedded.mobileprovision has no property list in its 64 bytes"),
      "bytes with no property list say so")
let unfinished = Data("<?xml version=\"1.0\"?><plist><dict><key>Name</key>".utf8)
check(SigningExpiry.parse(unfinished),
      .unreadable("embedded.mobileprovision has no property list in its \(unfinished.count) bytes"),
      "a list with no end says so")
check(SigningExpiry.read(nil), .missing, "no file is missing")

if case .unreadable(let why) = SigningExpiry.read(folder.appendingPathComponent("absent.mobileprovision")) {
    print("      \(why)")
    check(why.hasPrefix("embedded.mobileprovision couldn't be read: "), true, "a file that can't be read says why")
} else {
    print("FAIL  a file that can't be read says why")
    failures += 1
}

let bundled = CommandLine.arguments[2] == "bundled"
if bundled {
    check(SigningExpiry.reading, .profile(name: name, created: made, expires: expires), "Bundle.main's profile is read")
    check(SigningExpiry.date, expires, "and gives its date")
} else {
    check(SigningExpiry.reading, .missing, "a bundle with no profile is missing")
    check(SigningExpiry.date, nil, "and has no date")
}

check(SigningExpiry.describe(.profile(name: name, created: made, expires: expires), at: now),
      "profile \"\(name)\", made 2026-12-23 01:53:12, expires 2026-12-30 01:53:12, 6 days 23 hours from now",
      "the log line for a profile")
check(SigningExpiry.describe(.profile(name: nil, created: nil, expires: expires), at: expires.addingTimeInterval(7200)),
      "profile \"with no name\", expires 2026-12-30 01:53:12, 2 hours ago",
      "the log line for a profile with no name or creation date, after it expired")
check(SigningExpiry.describe(.missing, at: now),
      "no embedded.mobileprovision, as in the simulator and in an App Store build",
      "the log line with no profile")

check(SigningExpiry.distance(from: now, to: now.addingTimeInterval(1800)), "0 hours from now", "half an hour")
check(SigningExpiry.distance(from: now, to: now.addingTimeInterval(3600)), "1 hour from now", "an hour")
check(SigningExpiry.distance(from: now, to: now.addingTimeInterval(86_400)), "1 day 0 hours from now", "a day")
check(SigningExpiry.distance(from: now, to: now.addingTimeInterval(365 * 86_400)), "365 days 0 hours from now", "a paid account's year")
check(SigningExpiry.distance(from: now, to: now.addingTimeInterval(-90_000)), "1 day 1 hour ago", "a day and an hour ago")

SigningExpiry.log(at: now)
check(LogFile.lines, [bundled
    ? "[signing] profile \"\(name)\", made 2026-12-23 01:53:12, expires 2026-12-30 01:53:12, 6 days 23 hours from now"
    : "[signing] no embedded.mobileprovision, as in the simulator and in an App Store build"], "log() writes one line")

print(failures == 0 ? "all passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
