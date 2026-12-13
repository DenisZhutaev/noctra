import XCTest

@testable import Noctra

final class Plans: XCTestCase {
  func testMidnight() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = Date(timeIntervalSince1970: 23 * 3600)
    let end = try XCTUnwrap(Daily.time(420, after: now, calendar: cal))
    XCTAssertEqual(end.timeIntervalSince(now), 8 * 3600)
    XCTAssertNil(Daily.time(1440, after: now))
  }
  func testCommandClasses() {
    for (exe, args) in [
      ("codex", "codex exec"), ("claude", "claude -p"), ("agent", "agent --print"),
      ("node", "node /cli/playwright/cli.js test"), ("python3", "python3 -m pytest"),
      ("xcodebuild", "xcodebuild build"), ("java", "java org.gradle.wrapper.GradleWrapperMain"),
    ] {
      XCTAssertNotNil(Job.classify(exe, args))
    }
    for name in ["Cursor", "Xcode", "claude", "codex", "java"] {
      XCTAssertNil(Job.classify(name, name))
    }
  }
  func testCommandExit() throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/sleep")
    p.arguments = ["15"]
    try p.run()
    defer { if p.isRunning { p.terminate() } }
    let stamp = try XCTUnwrap(Job.identity(p.processIdentifier))
    let job = Job(id: p.processIdentifier, birth: stamp, name: "sleep")
    XCTAssertTrue(job.alive)
    XCTAssertFalse(Job(id: job.id, birth: stamp + 1, name: "sleep").alive)
    p.terminate()
    p.waitUntilExit()
    XCTAssertFalse(job.alive)
  }
  func testTemperature() {
    var r = Report()
    r.sample(nil)
    XCTAssertNil(r.average)
    for _ in 0..<10000 {
      r.sample(50)
      r.sample(90)
    }
    XCTAssertEqual(r.average, 70)
    XCTAssertEqual(r.low, 50)
    XCTAssertEqual(r.high, 90)
    XCTAssertLessThanOrEqual(r.points.count, 360)
  }
  func testArchive() async {
    await MainActor.run {
      let name = UUID().uuidString
      let d = UserDefaults(suiteName: name)!
      defer { d.removePersistentDomain(forName: name) }
      let s = Session(store: d)
      for i in 0..<51 {
        s.current = Report()
        s.elapsed = i
        s.finishReport("done")
      }
      let other = Session(store: d)
      XCTAssertEqual(other.reports.count, 50)
      XCTAssertEqual(other.reports.first?.duration, 50)
      other.clearHistory()
      XCTAssertTrue(Session(store: d).reports.isEmpty)
    }
  }
  func testNoScheduleByDefault() async {
    await MainActor.run {
      let name = UUID().uuidString
      let d = UserDefaults(suiteName: name)!
      defer { d.removePersistentDomain(forName: name) }
      let s = Session(store: d)
      XCTAssertFalse(s.scheduled)
      s.startedScheduleAllowed = true
      s.scheduled = true
      let now = Date()
      s.fromMinute = Daily.minute(now)
      s.toMinute = (s.fromMinute + 10) % 1440
      s.checkSchedule(now)
      s.checkSchedule(now)
      XCTAssertFalse(s.busy)
      XCTAssertEqual(s.log.count, 1)
    }
  }
}
