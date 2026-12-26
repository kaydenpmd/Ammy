import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Tests for LogMessage.swift and LogSharing.swift, the files Ammy, Albums and
// Nuzzle share, the first with Issun's Mac app too, on Linux, against
// receiver.py. log-sharing-tests.yml builds
// and runs them. Each check prints ok or FAIL, and any FAIL fails the run.

nonisolated(unsafe) var failures = 0

func check(_ condition: Bool, _ what: String, line: UInt = #line) {
    if condition {
        print("ok   \(what)")
    } else {
        failures += 1
        print("FAIL \(what) (main.swift:\(line))")
    }
}

func equal<T: Equatable>(_ found: T, _ expected: T, _ what: String, line: UInt = #line) {
    check(found == expected, "\(what): \(found)" + (found == expected ? "" : ", expected \(expected)"), line: line)
}

/// Waits up to `timeout` seconds for `condition`, for work on LogSharing's queue.
func eventually(_ what: String, timeout: Double = 5, line: UInt = #line, _ condition: () -> Bool) {
    let end = Date().addingTimeInterval(timeout)
    while Date() < end {
        if condition() {
            check(true, what, line: line)
            return
        }
        usleep(20_000)
    }
    check(false, what, line: line)
}

func read(_ url: URL) -> String? {
    try? String(contentsOf: url, encoding: .utf8)
}

func lines(_ url: URL) -> [String] {
    read(url).map { $0.split(separator: "\n").map(String.init) } ?? []
}

let environment = ProcessInfo.processInfo.environment
let port = environment["LOG_TEST_PORT"] ?? "8099"
let received = URL(fileURLWithPath: environment["LOG_TEST_RECEIVED"] ?? "received")
func receivedCount() -> Int {
    ((try? FileManager.default.contentsOfDirectory(atPath: received.path)) ?? []).filter { !$0.contains("headers") }.count
}

// MARK: LogMessage

print("LogMessage")
do {
    let literal: LogMessage = "[app] started"
    equal(literal.full, "[app] started", "a literal's full line")
    equal(literal.shared, "[app] started", "a literal's shared line")

    let name = "Kayden’s iPhone"
    let text: LogMessage = "[app] device \(name)"
    equal(text.full, "[app] device Kayden’s iPhone", "text in the full line")
    equal(text.shared, "[app] device <private>", "text is private")

    let state = "playing"
    let marked: LogMessage = "[music] \(state, privacy: .public)"
    equal(marked.shared, "[music] playing", "text marked public")

    let substring = "abc def".split(separator: " ")[0]
    let sub: LogMessage = "\(substring)"
    equal(sub.shared, "<private>", "a substring is private")

    let count = 42
    let numbers: LogMessage = "\(count) pushes, \(Int64(-7)) s, \(UInt8(3))"
    equal(numbers.shared, "42 pushes, -7 s, 3", "whole numbers are public")

    let id = 6812477308
    let hiddenNumber: LogMessage = "store ID \(id, privacy: .private)"
    equal(hiddenNumber.full, "store ID 6812477308", "a private number in the full line")
    equal(hiddenNumber.shared, "store ID <private>", "a number marked private")

    let fraction: LogMessage = "\(0.25) and \(Float(1.5))"
    equal(fraction.shared, "0.25 and 1.5", "fractions are public")

    let flag: LogMessage = "engine \(true)"
    equal(flag.shared, "engine true", "true and false are public")

    let date: LogMessage = "at \(Date(timeIntervalSince1970: 0))"
    equal(date.shared, "at 1970-01-01 00:00:00 +0000", "dates are public")

    enum Phase { case active, background }
    let phase: LogMessage = "[app] \(Phase.background)"
    equal(phase.shared, "[app] background", "an enum's case is public")

    enum Link { case connecting(String), ready }
    let link: LogMessage = "[toy] \(Link.connecting("LVS-Edge")) then \(Link.ready)"
    equal(link.full, "[toy] connecting(\"LVS-Edge\") then ready", "an enum's value in the full line")
    equal(link.shared, "[toy] connecting then ready", "an enum's case without its value")

    enum Described: CustomStringConvertible {
        case one
        var description: String { "the first" }
    }
    let described: LogMessage = "\(Described.one)"
    equal(described.shared, "the first", "an enum's own description")

    let urlError: LogMessage = "[push] failed: \(URLError(.notConnectedToInternet))"
    equal(urlError.shared, "[push] failed: NSURLErrorDomain -1009", "an error's type and number")
    check(urlError.full.hasSuffix("(NSURLErrorDomain -1009)"), "an error's message and number in the full line: \(urlError.full)")

    enum Failure: Error { case refused, gone }
    let swiftError: LogMessage = "\(Failure.gone)"
    check(!swiftError.shared.contains("<private>") && swiftError.shared.hasSuffix(" 1"), "a Swift error's type and number: \(swiftError.shared)")
    check(swiftError.full.hasPrefix("gone ("), "a Swift error's case in the full line: \(swiftError.full)")
    struct Unreadable: Error { let key: String }
    let decoding: LogMessage = "\(Unreadable(key: "results"))"
    check(decoding.full.contains("results") && !decoding.shared.contains("results"), "a Swift error's values in the full line only: \(decoding.full) / \(decoding.shared)")

    let title = "Don’t Chart"
    let part: LogMessage = "song \(title)"
    let nested: LogMessage = "[music] \(part) at \(3) s"
    equal(nested.shared, "[music] song <private> at 3 s", "a message inside a message keeps its private values")
    equal(nested.full, "[music] song Don’t Chart at 3 s", "a message inside a message, in full")

    let joined: LogMessage = "[push] \(title) " + "in \(5) ms"
    equal(joined.shared, "[push] <private> in 5 ms", "two parts joined keep their own values")

    let existential: any Error = URLError(.timedOut)
    let boxed: LogMessage = "\(existential)"
    equal(boxed.shared, "NSURLErrorDomain -1001", "an error given as any Error")

    // Not a constant, so the compiler can't tell which words are chosen.
    let up = !CommandLine.arguments.isEmpty
    let words: LogMessage = "\(up ? "up" : "down")"
    equal(words.shared, "<private>", "words chosen in the code are text, private unless marked")
    let markedWords: LogMessage = "\(up ? "up" : "down", privacy: .public)"
    equal(markedWords.shared, "up", "words chosen in the code, marked public")

    let optional: Int? = 5
    let maybe: LogMessage = "\(optional as Any)"
    equal(maybe.shared, "<private>", "an optional is private")

    let url = URL(string: "https://example.ts.net/now-playing")!
    let address: LogMessage = "[push] to \(url)"
    equal(address.shared, "[push] to <private>", "a link is private")

    struct Route { let port = "BluetoothA2DPOutput" }
    let route: LogMessage = "\(Route())"
    equal(route.shared, "<private>", "any other value is private")
    let publicRoute: LogMessage = "\(Route(), privacy: .public)"
    check(publicRoute.shared.contains("BluetoothA2DPOutput"), "any other value marked public: \(publicRoute.shared)")

    equal("\(nested)", nested.full, "description is the full line")

    let empty = ""
    let unset: LogMessage = "[app] name \(empty), next"
    equal(unset.shared, "[app] name , next", "an empty value stays empty")
    let emptyMarked: LogMessage = "\(empty, privacy: .private)"
    equal(emptyMarked.shared, "", "an empty value marked private stays empty")

    let types: LogMessage = "[items] of type \(typeIdentifiers: ["public.url", "com.apple.notes.richtext", "com.example.notes.item"])"
    equal(types.full, "[items] of type public.url, com.apple.notes.richtext, com.example.notes.item", "type identifiers in full")
    equal(types.shared, "[items] of type public.url, com.apple.notes.richtext, <private>", "the system's type identifiers go, and others are private")
    let oneType: LogMessage = "\(typeIdentifier: "dyn.ah62d4rv4ge80")"
    equal(oneType.shared, "<private>", "a type identifier that isn't the system's is private")
    let noTypes: LogMessage = "of type \(typeIdentifiers: [])"
    equal(noTypes.shared, "of type ", "no type identifiers leave nothing")
}

// MARK: LogSharing

print("LogSharing")
let outbox = LogSharing.outbox
let waiting = LogSharing.waiting
let manager = FileManager.default
try? manager.createDirectory(at: LogSharing.app.folder(), withIntermediateDirectories: true)
UserDefaults.standard.removeObject(forKey: LogSharing.settingKey)
UserDefaults.standard.removeObject(forKey: "LogSharingLastTry")
UserDefaults.standard.removeObject(forKey: "LogSharingLastSent")

equal(LogSharing.app.question, "Help Kayden improve Ammy by choosing to share app activity and errors with him. You can change your decision later in Settings.", "the page's text")
var promising = LogSharing.app
promising.promise = "What your toy was doing is never shared."
equal(promising.question, "Help Kayden improve Ammy by choosing to share app activity and errors with him. What your toy was doing is never shared. You can change your decision later in Settings.", "the page's text with a promise")
equal(LogSharing.answer, nil, "no answer at first")
check(!LogSharing.isWriting, "nothing goes to the outbox before the answer")
check(!LogSharing.takeTry(), "no try before the answer")
LogSharing.apply()
LogSharing.add("2026-12-23 00:59:00.000  [app] line before the answer")
usleep(300_000)
check(!manager.fileExists(atPath: outbox.path), "no outbox before the answer")

var wentOn = false
let held = Task { @MainActor in
    await LogSharing.answered()
    wentOn = true
}
try? await Task.sleep(nanoseconds: 100_000_000)
check(!wentOn, "iOS's own questions wait for the answer")
LogSharing.setAnswer(true)
await held.value
check(wentOn, "iOS's own questions go on after the answer")
await LogSharing.answered()
equal(LogSharing.answer, true, "the answer is saved")
check(LogSharing.isWriting, "lines go to the outbox after a yes")
eventually("a yes makes an outbox with the run's line") { lines(outbox).count == 1 }
check(!LogSharing.takeTry(now: Date().addingTimeInterval(60), sinceLastSent: LogSharing.backgroundInterval), "a try from the background waits 6 hours from the yes")
let first = lines(outbox).first ?? ""
// fetch.py's RUN, with Python's \w as ASCII.
let run = try! NSRegularExpression(pattern: "^==== [A-Za-z0-9_]+ ([A-Za-z0-9_.+-]{1,60})(?:, copy ([0-9a-f]{16}))?")
let match = run.firstMatch(in: first, range: NSRange(first.startIndex..., in: first))
check(match != nil, "the first line is the run's, as fetch.py reads it: \(first)")
if let match, let copy = Range(match.range(at: 2), in: first) {
    equal(String(first[copy]), LogSharing.number ?? "", "the first line has the copy's number")
}
check(first.contains(", UTC+") || first.contains(", UTC-"), "the first line has the offset from UTC")
equal(LogSharing.number?.count, 16, "the copy's number has 16 digits")
check(LogSharing.number.map { $0.allSatisfy(\.isHexDigit) } ?? false, "the copy's number is hex")

let stamp = "2026-12-23 01:00:00.000  "
for n in 1...3 {
    LogSharing.add(stamp + "[app] line A\(n)")
}
eventually("three lines in the outbox") { lines(outbox).count == 4 }
equal(lines(outbox).filter { $0.hasPrefix("==== ") }.count, 1, "the run's line once")

let now = Date()
check(LogSharing.takeTry(now: now), "a try is due once the answer is yes")
check(!LogSharing.takeTry(now: now.addingTimeInterval(10)), "no second try within the hour")
check(LogSharing.takeTry(now: now.addingTimeInterval(3601)), "a try an hour later")

// A receiver that answers 503 first, as at Cloudflare past the free plan's limit.
LogSharing.receiver = "http://127.0.0.1:\(port)"
let beforeFirst = read(outbox) ?? ""
await LogSharing.send()
equal(receivedCount(), 1, "the first try reached the receiver")
equal(read(received.appendingPathComponent("1.txt")), beforeFirst, "the first try sent the outbox as it was")
equal(read(waiting), beforeFirst, "after 503 the log waits")
equal(lines(outbox).count, 1, "a new outbox with the run's line alone")
check(LogFile.written.last?.contains("answered 503") ?? false, "the try wrote one line: \(LogFile.written.last ?? "")")

for n in 1...2 {
    LogSharing.add(stamp + "[app] line B\(n)")
}
eventually("two more lines in the new outbox") { lines(outbox).count == 3 }
let expected = beforeFirst + (read(outbox) ?? "")
await LogSharing.send()
equal(receivedCount(), 2, "the second try reached the receiver")
equal(read(received.appendingPathComponent("2.txt")), expected, "the second try sent what waited, then the outbox")
check(!manager.fileExists(atPath: waiting.path), "after 204 nothing waits")
check(LogFile.written.last?.contains("sent") ?? false, "the try wrote one line: \(LogFile.written.last ?? "")")
let headers = read(received.appendingPathComponent("2.headers.txt")) ?? ""
check(headers.contains("path /ammy/ios"), "sent to the app's address")
check(headers.lowercased().contains("content-type: text/plain; charset=utf-8"), "sent as plain text")
check(headers.lowercased().contains("content-length:"), "sent with its length, which the receiver needs")

// Ammy's try from the background, after a push goes through, waits 6 hours
// from the last log that got through, which was the one just sent.
check(!LogSharing.takeTry(now: now.addingTimeInterval(3601 + 3610), sinceLastSent: LogSharing.backgroundInterval), "a try from the background waits 6 hours after the last log that got through")
check(LogSharing.takeTry(now: Date().addingTimeInterval(LogSharing.backgroundInterval + 60), sinceLastSent: LogSharing.backgroundInterval), "a try from the background 6 hours after the last log that got through")

await LogSharing.send()
equal(receivedCount(), 2, "nothing sent when only the run's line waits")
check(LogFile.written.last?.contains("nothing to send") ?? false, "the try wrote one line: \(LogFile.written.last ?? "")")

// No receiver at all.
LogSharing.receiver = "http://127.0.0.1:9"
LogSharing.add(stamp + "[app] line C1")
eventually("a line for the try without an answer") { lines(outbox).count == 2 }
await LogSharing.send()
check(manager.fileExists(atPath: waiting.path), "with no answer the log waits")
check(LogFile.written.last?.contains("no answer") ?? false, "the try wrote one line: \(LogFile.written.last ?? "")")

// Past the limit the oldest half goes, and the run's line stays first.
let filler = String(repeating: "x", count: 100)
for n in 1...12_000 {
    LogSharing.add(stamp + "[app] filler \(n) " + filler)
}
eventually("the outbox stays under the limit", timeout: 60) {
    (read(outbox)?.contains("filler 12000 ") ?? false)
}
let outboxSize = (try? manager.attributesOfItem(atPath: outbox.path)[.size] as? NSNumber)?.intValue ?? 0
check(outboxSize <= LogSharing.limit, "the outbox is \(outboxSize) bytes, under the limit")
check(lines(outbox).first?.hasPrefix("==== ") ?? false, "a trimmed outbox starts with the run's line")
check(!(read(outbox)?.contains("filler 1 ") ?? true), "the oldest lines went")
LogSharing.receiver = "http://127.0.0.1:\(port)"
await LogSharing.send()
equal(receivedCount(), 3, "the third try reached the receiver")
let third = read(received.appendingPathComponent("3.txt")) ?? ""
check(third.utf8.count <= LogSharing.limit, "the third try sent \(third.utf8.count) bytes, under the limit")
check(third.hasPrefix("==== "), "what was sent starts with the run's line")
check(third.contains("filler 12000 "), "what was sent ends with the newest line")
check(!manager.fileExists(atPath: waiting.path), "after 204 nothing waits")

// Turning sharing off deletes everything at once, and lines go nowhere.
LogSharing.add(stamp + "[app] line D1")
LogSharing.receiver = "http://127.0.0.1:9"
await LogSharing.send()
check(manager.fileExists(atPath: waiting.path), "a log waits before sharing is turned off")
LogSharing.setAnswer(false)
eventually("turning sharing off deletes the outbox and what waits") {
    !manager.fileExists(atPath: outbox.path) && !manager.fileExists(atPath: waiting.path)
}
check(!LogSharing.takeTry(now: now.addingTimeInterval(7200)), "no try while sharing is off")
LogSharing.add(stamp + "[app] line E1")
usleep(300_000)
check(!manager.fileExists(atPath: outbox.path), "a line with sharing off goes nowhere")

// The switch is in the Settings app, which changes the setting alone. The app
// takes it in with its next `apply`.
UserDefaults.standard.set(true, forKey: LogSharing.settingKey)
LogSharing.apply()
eventually("turning sharing on starts a new outbox") { lines(outbox).count == 1 }
UserDefaults.standard.set(false, forKey: LogSharing.settingKey)
LogSharing.apply()
eventually("the switch in Settings deletes the outbox too") { !manager.fileExists(atPath: outbox.path) }
LogSharing.setAnswer(true)
eventually("turning sharing on again starts a new outbox") { lines(outbox).count == 1 }
check(lines(outbox).first?.hasPrefix("==== ") ?? false, "the new outbox starts with the run's line")

// The run's line and two lines that pass the limit together keep the run's
// line and the newer line. A line that can't fit with the run's line takes
// the outbox with it, and a new outbox starts. A trim that never ends fails
// both checks after their 10 s.
let long = String(repeating: "a", count: 600_000)
LogSharing.add(stamp + "[app] older " + long)
LogSharing.add(stamp + "[app] newer " + long)
eventually("two long lines past the limit keep the run's line and the newer", timeout: 10) {
    let kept = lines(outbox)
    return kept.count == 2 && kept[0].hasPrefix("==== ") && kept[1].contains("[app] newer ")
}
LogSharing.add(stamp + "[app] too long " + String(repeating: "b", count: LogSharing.limit))
eventually("a line too long to fit takes the outbox with it, and a new one starts", timeout: 10) {
    let kept = lines(outbox)
    return kept.count == 1 && kept[0].hasPrefix("==== ")
}
LogSharing.add(stamp + "[app] after the long line")
eventually("a line after the long one goes in the new outbox") { lines(outbox).last?.contains("after the long line") ?? false }

// A redirect isn't followed, so only the receiver's own answer counts, as in
// Nuzzle's apps for Android and Windows. The receiver answers a log sent to
// /moved with 307, and its Location is the address without /moved, which
// takes logs.
LogSharing.add(stamp + "[app] line R1")
eventually("a line for the try that meets a redirect") { lines(outbox).last?.contains("line R1") ?? false }
LogSharing.receiver = "http://127.0.0.1:\(port)/moved"
let beforeMoved = receivedCount()
await LogSharing.send()
check(LogFile.written.last?.contains("answered 307") ?? false, "the redirect's answer is the try's: \(LogFile.written.last ?? "")")
equal(receivedCount(), beforeMoved, "nothing followed the redirect")
check(lines(waiting).contains { $0.contains("line R1") }, "the log waits for the next try")

// A no stops a try that is under way, as on Android. The receiver keeps a
// log sent to /slow for 10 s before it answers. The try runs detached,
// because the checks here hold the main thread while they wait.
LogSharing.add(stamp + "[app] line F1")
eventually("a line for the try that a no stops") { lines(outbox).last?.contains("line F1") ?? false }
LogSharing.receiver = "http://127.0.0.1:\(port)/slow"
let beforeSlow = receivedCount()
let slowStarted = Date()
let slowTry = Task.detached { await LogSharing.send() }
eventually("the try reached the receiver, which waits 10 s to answer") { receivedCount() == beforeSlow + 1 }
LogSharing.setAnswer(false)
await slowTry.value
let slowSeconds = Date().timeIntervalSince(slowStarted)
check(slowSeconds < 8, "a no stopped the try after \(Int(slowSeconds * 1000)) ms, before the receiver answered")
check(LogFile.written.last?.contains("stopped the try") ?? false, "the try wrote that it stopped: \(LogFile.written.last ?? "")")
check(!manager.fileExists(atPath: outbox.path) && !manager.fileExists(atPath: waiting.path), "nothing is kept after the no")

print(failures == 0 ? "all passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
