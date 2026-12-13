import XCTest

@testable import Noctra

final class FirstRun: XCTestCase {
  func testBatteryGuidance() async {
    await MainActor.run {
      let s = Session()
      s.power = Power(ac: false, percent: 70, thermal: .nominal)
      XCTAssertTrue(s.blocker?.contains("зарядку") == true)
      s.power?.percent = 100
      XCTAssertNotNil(s.blocker)
      s.power?.ac = true
      XCTAssertNil(s.blocker)
      s.power?.thermal = .serious
      XCTAssertNotNil(s.blocker)
    }
  }
  func testNoFalseSuccess() async {
    await MainActor.run {
      XCTAssertTrue(Session.summary(0, interrupted: false).contains("не зафиксировала"))
      XCTAssertTrue(Session.summary(7, interrupted: true).contains("прервалось"))
      XCTAssertTrue(Session.summary(20, interrupted: false).contains("20"))
    }
  }
}
