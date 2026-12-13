import Foundation
import Security

func tr(_ key: String) -> String { key }

@main enum GuardEntry {
  static func validParent(_ pid: pid_t) -> Bool {
    var code: SecCode?
    var binary: SecStaticCode?
    var url: CFURL?
    var requirement: SecRequirement?
    let attributes = [kSecGuestAttributePid as String: pid] as CFDictionary
    guard let own = Bundle.main.executableURL else { return false }
    let expected = own.deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
        "MacOS/Noctra")
    guard pid > 1, SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess,
      let code,
      SecRequirementCreateWithString(
        "identifier \"local.noctra.preview\"" as CFString, [], &requirement) == errSecSuccess,
      SecCodeCheckValidity(code, [], requirement) == errSecSuccess,
      SecCodeCopyStaticCode(code, [], &binary) == errSecSuccess, let binary,
      SecStaticCodeCheckValidity(binary, SecCSFlags(rawValue: kSecCSStrictValidate), requirement)
        == errSecSuccess,
      SecCodeCopyPath(binary, [], &url) == errSecSuccess, let url
    else { return false }
    let path = (url as URL).standardizedFileURL.path
    return path == expected.path
      || path
        == expected.deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().path
  }
  static func main() {
    if geteuid() == 0 {
      guard CommandLine.arguments.dropFirst().first == "--sleep-service" else { exit(1) }
      runService()
    }
    let parent = getppid()
    guard CommandLine.arguments.dropFirst().first == "--client", validParent(parent),
      let client = GuardClient()
    else { exit(2) }
    Task.detached {
      var checked = false
      while let request = readLine(), getppid() == parent {
        let ok: Bool
        if request == "probe" {
          ok = true
        } else if request == "ready" {
          ok = await client.ready()
          checked = ok
        } else if request == "end" {
          ok = await client.end()
          checked = false
        } else {
          let values = request.split(separator: " ", omittingEmptySubsequences: false)
          guard checked, values.count == 2, let minutes = Int(values[0]),
            let limit = Int(values[1]),
            LidGuard.durations.contains(minutes),
            locked(), Power.read()?.permitsLease(limit: limit) == true
          else { break }
          ok = await client.pulse(minutes: minutes, limit: limit)
        }
        print(ok ? "1" : "0")
        fflush(stdout)
        if !ok { break }
      }
      client.close()
      exit(0)
    }
    dispatchMain()
  }
}
