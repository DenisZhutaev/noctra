import XCTest

@testable import Noctra

final class Update: XCTestCase {
  func testSettingsAndHistorySurviveRelaunch() async {
    await MainActor.run {
      let name = "NoctraTests." + UUID().uuidString
      let store = UserDefaults(suiteName: name)!
      defer { store.removePersistentDomain(forName: name) }
      let first = Session(store: store)
      XCTAssertFalse(first.onBattery)
      XCTAssertFalse(first.alerts)
      XCTAssertTrue(first.autoLock)
      first.select(0)
      first.limit = 30
      first.onBattery = true
      first.autoLock = false
      for i in 0...105 { first.record("Event " + String(i)) }
      let second = Session(store: store)
      XCTAssertEqual(second.minutes, 0)
      XCTAssertEqual(second.limit, 30)
      XCTAssertTrue(second.onBattery)
      XCTAssertFalse(second.autoLock)
      XCTAssertEqual(second.log.count, 100)
      XCTAssertTrue(second.log.first?.hasSuffix("105") == true)
      XCTAssertFalse(second.busy)
      second.clearHistory()
      XCTAssertTrue(Preferences(store: store).events.isEmpty)
    }
  }
  func testBatterySafety() {
    var p = Power(ac: false, percent: 21, thermal: .nominal)
    XCTAssertNil(p.stopReason(battery: true, limit: 20))
    p.percent = 20
    XCTAssertNotNil(p.stopReason(battery: true, limit: 20))
    p.ac = true
    XCTAssertNil(p.stopReason(battery: true, limit: 20))
    p.thermal = .serious
    XCTAssertNotNil(p.stopReason(battery: true, limit: 20))
  }
  func testOffScreenMenu() {
    let frame = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let anchor = CGRect(x: 0, y: -33, width: 46, height: 33)
    MainActor.assumeIsolated {
      let rect = CGRect(origin: Tray.origin(anchor: anchor, screen: frame), size: Tray.size)
      XCTAssertTrue(frame.contains(rect))
    }
  }
  func testConflictAndStaleSignal() async {
    await MainActor.run {
      let s = Session()
      s.power = Power(ac: true, percent: 100, thermal: .nominal)
      s.conflict = true
      s.startSelected()
      XCTAssertFalse(s.busy)
      XCTAssertFalse(s.canLock(UUID()))
      XCTAssertTrue(s.blocker?.contains("ClamDown") == true)
    }
  }
}
