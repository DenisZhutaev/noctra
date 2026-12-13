import XCTest

@testable import Noctra

final class Navigation: XCTestCase {
  func testSelection() async {
    await MainActor.run {
      let s = Session()
      s.select(120)
      s.select(-1)
      XCTAssertEqual(s.minutes, 120)
      XCTAssertFalse(s.busy)
      s.busy = true
      s.select(30)
      XCTAssertEqual(s.minutes, 120)
      s.busy = false
      s.needsRecovery = true
      s.select(30)
      XCTAssertEqual(s.minutes, 120)
    }
  }
  func testAnchor() async {
    await MainActor.run {
      let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
      for x in [0, 750, 1410] {
        let a = CGRect(x: x, y: 876, width: 30, height: 24)
        let frame = CGRect(origin: Tray.origin(anchor: a, screen: screen), size: Tray.size)
        XCTAssertTrue(screen.contains(frame))
        XCTAssertEqual(frame.maxY, 872)
        if x == 750 { XCTAssertEqual(frame.midX, a.midX) }
      }
    }
  }
  func testBlockOnBattery() async {
    await MainActor.run {
      let s = Session()
      s.power = Power(ac: false, percent: 100, thermal: .nominal)
      s.startSelected()
      XCTAssertFalse(s.busy)
    }
  }
}
