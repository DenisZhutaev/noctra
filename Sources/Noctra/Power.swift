import AppKit
import IOKit.ps

struct Power {
  var ac: Bool
  var percent: Int
  var thermal: ProcessInfo.ThermalState
  static func read() -> Power? {
    guard let data = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let sources = IOPSCopyPowerSourcesList(data)?.takeRetainedValue() as? [CFTypeRef]
    else { return nil }
    for source in sources {
      guard
        let item = IOPSGetPowerSourceDescription(data, source)?.takeUnretainedValue()
          as? [String: Any],
        item["Type"] as? String == "InternalBattery",
        let state = item["Power Source State"] as? String,
        ["AC Power", "Battery Power"].contains(state),
        let value = item["Current Capacity"] as? Int,
        let max = item["Max Capacity"] as? Int, max > 0
      else { continue }
      return Power(
        ac: state == "AC Power", percent: 100 * value / max,
        thermal: ProcessInfo.processInfo.thermalState)
    }
    return nil
  }
  func permitsLease(limit: Int) -> Bool {
    [10, 20, 30, 40, 50, 100].contains(limit) && (0...100).contains(percent)
      && thermal.rawValue < ProcessInfo.ThermalState.serious.rawValue
      && (ac || percent > limit)
  }
  var stopReason: String? {
    if thermal.rawValue >= ProcessInfo.ThermalState.serious.rawValue { return tr("Сильный нагрев") }
    return ac ? nil : tr("Нужно питание от сети")
  }
}
func closed() -> Bool? {
  let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
  guard service != 0 else { return nil }
  defer { IOObjectRelease(service) }
  return IORegistryEntryCreateCFProperty(service, "AppleClamshellState" as CFString, nil, 0)?
    .takeRetainedValue() as? Bool
}
func locked() -> Bool {
  (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true
}
