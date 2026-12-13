import XCTest

@testable import Noctra

private final class FakePower: PowerSwitch {
  var marked = false
  var flag = "0"
  var fail = false
  var writes = [Bool]()
  func mark() -> Bool {
    marked = true
    return true
  }
  func clear() { marked = false }
  func state() -> String { flag }
  func set(_ disabled: Bool) {
    writes.append(disabled)
    if !fail { flag = disabled ? "1" : "0" }
  }
}
final class Service: XCTestCase {
  func testLostMarkerAndClockRollback() {
    for lost in [false, true] {
      let p = FakePower()
      let s = Lease(p)
      let id = UUID()
      XCTAssertTrue(s.pulse(id, minutes: 0, now: 10))
      p.marked = !lost
      XCTAssertFalse(s.pulse(id, minutes: 0, now: lost ? 11 : 9))
      XCTAssertEqual(p.flag, "0")
      XCTAssertFalse(s.pulse(id, minutes: 0, now: 12))
    }
  }
  func testTimeoutAndSecondSession() {
    let p = FakePower()
    let id = UUID()
    let other = UUID()
    let s = Lease(p)
    XCTAssertTrue(s.pulse(id, minutes: 0, now: 0))
    XCTAssertFalse(s.pulse(other, minutes: 60, now: 2))
    XCTAssertFalse(s.end(other))
    XCTAssertTrue(s.pulse(id, minutes: 0, now: 3))
    s.watch(8)
    XCTAssertFalse(s.pulse(id, minutes: 0, now: 9))
    let next = UUID()
    XCTAssertTrue(s.pulse(next, minutes: 60, now: 10))
    XCTAssertTrue(s.end(next))
    XCTAssertEqual(p.writes, [true, false, true, false])
  }
  func testNoLimitAndTimers() {
    for m in LidGuard.durations {
      let p = FakePower()
      let s = Lease(p)
      let id = UUID()
      for i in stride(from: 0, to: m == 0 ? 36000 : m * 60, by: 4) {
        XCTAssertTrue(s.pulse(id, minutes: m, now: Double(i)))
      }
      if m == 0 { XCTAssertTrue(s.end(id)) } else { s.watch(Double(m * 60)) }
      XCTAssertEqual(p.writes, [true, false])
    }
  }
  func testNoChangesToOtherSettings() {
    let p = FakePower()
    let s = Lease(p)
    p.flag = "1"
    XCTAssertFalse(s.pulse(UUID(), minutes: 30, now: 0))
    s.watch(10)
    p.flag = "?"
    XCTAssertFalse(s.pulse(UUID(), minutes: 60, now: 11))
    p.flag = "0"
    XCTAssertFalse(s.pulse(UUID(), minutes: 999, now: 12))
    XCTAssertTrue(p.writes.isEmpty)
  }
  func testRestartAndRetry() {
    let p = FakePower()
    XCTAssertTrue(Lease(p).pulse(UUID(), minutes: 30, now: 1))
    let s = Lease(p)
    p.fail = true
    s.watch(3)
    XCTAssertTrue(p.marked)
    p.fail = false
    s.watch(4)
    XCTAssertFalse(p.marked)
    XCTAssertEqual(p.flag, "0")
  }
  func testStopBeforeLockDoesNotWrite() {
    let p = FakePower()
    let s = Lease(p)
    let id = UUID()
    XCTAssertTrue(s.end(id))
    XCTAssertFalse(s.pulse(id, minutes: 0, now: 10))
    XCTAssertTrue(p.writes.isEmpty)
  }

  // Stop real child processes, but keep the power switch isolated from the host.
  func testStoppedAndKilledClient() throws {
    for suspend in [true, false] {
      let child = Process()
      child.executableURL = URL(fileURLWithPath: "/bin/sleep")
      child.arguments = ["30"]
      try child.run()
      defer {
        if child.isRunning { kill(child.processIdentifier, SIGKILL) }
        child.waitUntilExit()
      }
      let power = FakePower()
      let session = Lease(power)
      let id = UUID()
      XCTAssertTrue(session.pulse(id, minutes: 0, now: 0))
      if suspend {
        XCTAssertTrue(child.suspend())
        session.watch(4)
        XCTAssertEqual(power.flag, "1")
        session.watch(5)
      } else {
        XCTAssertEqual(kill(child.processIdentifier, SIGKILL), 0)
        child.waitUntilExit()
        XCTAssertTrue(session.end(id))
      }
      XCTAssertEqual(power.flag, "0")
      XCTAssertFalse(power.marked)
      XCTAssertFalse(session.pulse(id, minutes: 0, now: 6))
    }
  }
  func testCancellationDuringCountdown() async {
    await MainActor.run {
      let name = "NoctraTests." + UUID().uuidString
      let store = UserDefaults(suiteName: name)!
      defer { store.removePersistentDomain(forName: name) }
      let s = Session(store: store)
      XCTAssertFalse(s.quick)
      XCTAssertTrue(s.compactMenu)
      s.quick = true
      s.economy = true
      s.busy = true
      s.countdown = 2
      s.stop("Cancel")
      XCTAssertEqual(s.countdown, 0)
      XCTAssertFalse(s.busy)
      XCTAssertFalse(s.connected)
      XCTAssertFalse(s.needsRecovery)
      let restored = Session(store: store)
      XCTAssertTrue(restored.quick && restored.economy)
    }
  }
}
