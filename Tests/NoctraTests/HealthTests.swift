import XCTest
import ServiceManagement

@testable import Noctra

final class HealthTests: XCTestCase {
  func testRegistrationDoesNotRetryWhileWaitingForUser() {
    XCTAssertFalse(Health.mayRegister(.requiresApproval))
    XCTAssertFalse(Health.mayRegister(.enabled))
    XCTAssertTrue(Health.mayRegister(.notRegistered))
    XCTAssertTrue(Health.mayRegister(.notFound))
  }
  func testSeparateConflictFromOffline() {
    XCTAssertEqual(Health.classify("0", ready: true), .ready)
    XCTAssertEqual(Health.classify("0", ready: false), .offline)
    XCTAssertEqual(Health.classify("1", ready: false), .disabled)
    XCTAssertEqual(Health.classify("?", ready: false), .unreadable)
    XCTAssertTrue(Health.classify("unexpected", ready: true).blocked)
  }
  func testGuardLimits() {
    var p = Power(ac: false, percent: 50, thermal: .nominal)
    XCTAssertTrue(p.permitsLease(limit: 40))
    for invalid in [0, 1, 25, 50, 100, Int.max] { XCTAssertFalse(p.permitsLease(limit: invalid)) }
    p.ac = true
    XCTAssertTrue(p.permitsLease(limit: 100))
    p.thermal = .serious
    XCTAssertFalse(p.permitsLease(limit: 10))
    p.thermal = .critical
    XCTAssertFalse(p.permitsLease(limit: 100))
  }
  func testExportUsesOnlyTypedStates() async {
    await MainActor.run {
      let name = "NoctraTests." + UUID().uuidString
      let store = UserDefaults(suiteName: name)!
      defer { store.removePersistentDomain(forName: name) }
      let s = Session(store: store)
      s.applyHealth(.offline)
      XCTAssertTrue(s.connectionFailed)
      s.applyHealth(.disabled)
      XCTAssertFalse(s.connectionFailed)
      s.applyHealth(.ready)
      let sample = "/Users/synthetic/person@example.invalid PID 123456"
      s.record(sample)
      s.serviceError = sample
      s.result = sample
      let text = s.diagnosticText
      XCTAssertFalse(text.contains("synthetic"))
      XCTAssertFalse(text.contains("123456"))
      XCTAssertTrue(text.contains("check ready"))
      XCTAssertEqual(text.split(separator: "\n").count, 11)
      s.busy = true
      XCTAssertFalse(s.diagnosticText.contains("check ready"))
    }
  }
  func testOversizedHistoryIsBounded() {
    let name = "NoctraTests." + UUID().uuidString
    let store = UserDefaults(suiteName: name)!
    defer { store.removePersistentDomain(forName: name) }
    store.set(Array(repeating: String(repeating: "x", count: 800), count: 120), forKey: "history")
    let events = Preferences(store: store).events
    XCTAssertEqual(events.count, 100)
    XCTAssertEqual(events.first?.count, 420)
  }
}
