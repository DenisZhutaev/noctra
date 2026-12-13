import XCTest

@testable import Noctra

final class Cancel: XCTestCase {
  func testWithoutApprovalCannotLock() async {
    await MainActor.run {
      let s = Session()
      s.power = Power(ac: true, percent: 100, thermal: .nominal)
      s.startSelected()
      XCTAssertFalse(s.busy)
      s.serviceState = .requiresApproval
      s.startSelected()
      XCTAssertFalse(s.busy)
    }
  }
  func testCanSelectUnlimited() async {
    await MainActor.run {
      let s = Session()
      s.select(0)
      XCTAssertEqual(s.minutes, 0)
    }
  }
}
