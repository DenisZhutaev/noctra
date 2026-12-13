import XCTest

@testable import Noctra

final class Checks: XCTestCase {
  func testPowerRequired() {
    for percent in [5, 20, 90, 100] {
      XCTAssertNotNil(Power(ac: false, percent: percent, thermal: .nominal).stopReason)
    }
  }
  func testHeat() {
    XCTAssertNil(Power(ac: true, percent: 9, thermal: .fair).stopReason)
    XCTAssertNotNil(Power(ac: true, percent: 99, thermal: .serious).stopReason)
  }
}
