import Foundation
import IOKit

struct Readings: Sendable {
  var cpu: Int?
  var gpu: Int?
  var battery: Int?
  var fans: [Int] = []
  static func read() -> Readings {
    var values = Readings()
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
    guard service != 0 else { return values }
    defer { IOObjectRelease(service) }
    var port: io_connect_t = 0
    guard IOServiceOpen(service, mach_task_self_, 0, &port) == KERN_SUCCESS else { return values }
    defer { IOServiceClose(port) }
    // SMCKeyData: read key info (9) then read bytes (5); no write operations.
    func request(_ key: String, info: Bool, length: UInt8 = 0) -> [UInt8]? {
      var input = [UInt8](repeating: 0, count: 80)
      input.replaceSubrange(0..<4, with: key.utf8.reversed())
      input[28] = length
      input[42] = info ? 9 : 5
      var output = [UInt8](repeating: 0, count: 80)
      var size = 80
      let code = input.withUnsafeBytes { raw in
        output.withUnsafeMutableBytes { out in
          IOConnectCallStructMethod(port, 2, raw.baseAddress, raw.count, out.baseAddress, &size)
        }
      }
      return code == 0 && size == 80 && output[40] == 0 ? output : nil
    }
    func sample(_ key: String) -> Double? {
      guard let meta = request(key, info: true), [2, 4].contains(meta[28]),
        let packet = request(key, info: false, length: meta[28])
      else { return nil }
      let kind = String(decoding: meta[32..<36].reversed(), as: UTF8.self)
      let b = packet[48...51]
      switch kind {
      case "flt ":
        return Double(Float(bitPattern: b.reversed().reduce(UInt32(0)) { $0 << 8 | UInt32($1) }))
      case "sp78": return Double(Int16(bitPattern: UInt16(b[48]) << 8 | UInt16(b[49]))) / 256
      case "fpe2": return Double(Int(b[48]) * 256 + Int(b[49])) / 4
      default: return nil
      }
    }
    func hottest(_ keys: [String]) -> Int? {
      keys.compactMap(sample).filter { (1...125).contains($0) }.max().map { Int($0.rounded()) }
    }
    values.cpu = hottest([
      "Tp04", "Tp05", "Tp06", "Tp0C", "Tp0D", "Tp0E", "Tp0K", "Tp0L", "Tp0M", "Tp0a", "Tp0b",
      "Tp0c", "Te04", "Te05", "Te06", "Te0G", "Te0H", "Te0I",
    ])
    values.gpu = hottest(["Tg04", "Tg05", "Tg0C", "Tg0D", "Tg0K", "Tg0L"])
    values.battery = hottest(["TB0T", "TB1T", "TB2T"])
    values.fans = ["F0Ac", "F1Ac"].compactMap(sample).filter { (0...15000).contains($0) }.map {
      Int($0.rounded())
    }
    return values
  }
}
enum LockScreen {
  static let function: (@convention(c) () -> Int32)? = {
    guard
      let library = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
      let pointer = dlsym(library, "SACLockScreenImmediate")
    else { return nil }
    return unsafeBitCast(pointer, to: (@convention(c) () -> Int32).self)
  }()
}
