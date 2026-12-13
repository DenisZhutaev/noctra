import AppKit

enum Mode: Int { case timer, until, task, schedule }

struct Daily {
  static func time(_ minute: Int, after now: Date, calendar: Calendar = .current) -> Date? {
    guard (0..<1440).contains(minute) else { return nil }
    return calendar.nextDate(
      after: now, matching: DateComponents(hour: minute / 60, minute: minute % 60, second: 0),
      matchingPolicy: .nextTime)
  }
  static func minute(_ d: Date) -> Int {
    Calendar.current.component(.hour, from: d) * 60 + Calendar.current.component(.minute, from: d)
  }
  static func label(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
}
struct Job: Hashable, Identifiable, Sendable {
  let id: Int32
  let birth: UInt64
  let name: String
  static func identity(_ pid: Int32) -> UInt64? {
    var i = proc_bsdinfo()
    let size = Int32(MemoryLayout.size(ofValue: i))
    guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &i, size) == size, i.pbi_uid == getuid(),
      i.pbi_status != 5
    else { return nil }
    return i.pbi_start_tvsec * 1_000_000 + i.pbi_start_tvusec
  }
  var alive: Bool { Self.identity(id) == birth }
  static func classify(_ exe: String, _ args: String) -> String? {
    let words = args.lowercased().split(separator: " ").prefix(12).map {
      String($0.split(separator: "/").last ?? "")
    }
    switch exe.lowercased() {
    case "codex", "codex-aarch64-apple-darwin", "codex-x86_64-apple-darwin":
      return words.contains("exec") ? "Codex exec" : nil
    case "claude", "agent", "cursor-agent":
      return words.contains("-p") || words.contains("--print") ? exe : nil
    case "gradle", "gradlew", "xcodebuild", "pytest", "playwright": return exe
    case "java":
      return words.contains(where: {
        $0.hasSuffix("gradlewrappermain") || $0.hasSuffix("gradlemain")
      }) ? "Gradle" : nil
    case "node", "npm", "npx":
      if words.contains("playwright") || args.contains("/playwright/cli.js") { return "Playwright" }
      if words.contains("codex") && words.contains("exec") { return "Codex exec" }
      return nil
    default:
      return exe.lowercased().hasPrefix("python") && words.contains("pytest") ? "pytest" : nil
    }
  }
  static func list() -> [Job] {
    func rows(_ args: [String]) -> [Substring] {
      let p = Process()
      let pipe = Pipe()
      p.executableURL = URL(fileURLWithPath: "/bin/ps")
      p.arguments = args
      p.standardOutput = pipe
      guard (try? p.run()) != nil else { return [] }
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      return String(decoding: data, as: UTF8.self).split(separator: "\n")
    }
    var candidates = [Int32: (String, UInt64)]()
    var jobs = [Job]()
    for row in rows(["-U", String(getuid()), "-o", "pid=,ucomm="]) {
      let parts = row.split(separator: " ", maxSplits: 1)
      guard parts.count == 2, let pid = Int32(parts[0]), let stamp = identity(pid) else { continue }
      let exe = String(parts[1])
      let name = exe.lowercased()
      if let title = classify(exe, "") {
        jobs.append(Job(id: pid, birth: stamp, name: title))
      } else if [
        "codex", "codex-aarch64-apple-darwin", "codex-x86_64-apple-darwin", "claude", "agent",
        "cursor-agent", "node", "npm", "npx", "java",
      ].contains(name) || name.hasPrefix("python") {
        candidates[pid] = (exe, stamp)
      }
    }
    guard !candidates.isEmpty else { return jobs.sorted { $0.id > $1.id } }
    let ids = candidates.keys.map(String.init).joined(separator: ",")
    return
      (jobs
      + rows(["-p", ids, "-o", "pid=,args="]).compactMap { row -> Job? in
        let parts = row.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, let pid = Int32(parts[0]), let (exe, stamp) = candidates[pid],
          identity(pid) == stamp,
          let title = classify(exe, String(parts[1].prefix(1024)))
        else { return nil }
        return Job(id: pid, birth: stamp, name: title)
      }).sorted { $0.id > $1.id }
  }
}
struct Report: Codable, Identifiable {
  var id = UUID()
  var start = Date()
  var duration = 0, closedSeconds = 0, gaps = 0
  var initial: Int?, final: Int?
  var reason = ""
  var total = 0, count = 0, low: Int?, high: Int?
  var points = [Int]()
  var stride = 1
  var average: Int? { count == 0 ? nil : total / count }
  mutating func sample(_ value: Int?) {
    guard let value else { return }
    low = min(low ?? value, value)
    high = max(high ?? value, value)
    total += value
    count += 1
    if (count - 1) % stride == 0 { points.append(value) }
    if points.count > 360 {
      points = points.enumerated().compactMap { $0.offset % 2 == 0 ? $0.element : nil }
      stride *= 2
    }
  }
  static func clock(_ n: Int) -> String {
    String(format: "%02d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
  }
}
@MainActor extension Session {
  func saveReports() {
    if let data = try? JSONEncoder().encode(reports) { store.set(data, forKey: "reports") }
  }
  func finishReport(_ why: String) {
    guard var r = current else { return }
    current = nil
    r.duration = elapsed
    r.final = power?.percent
    r.reason = why
    reports = Array(([r] + reports).prefix(50))
    saveReports()
    store.removeObject(forKey: "draft")
  }
  func checkService() {
    guard !busy, !configuring else { return }
    configuring = true
    Task {
      let client = SleepClient()
      let ok = await client?.ready() == true
      client?.close()
      connectionFailed = !ok
      serviceError =
        ok ? tr("Служба отвечает. Сон разрешён.") : tr("Нет ответа или сон уже отключён.")
      configuring = false
    }
  }
  func checkSchedule(_ now: Date) {
    guard startedScheduleAllowed, scheduled, Daily.minute(now) == fromMinute, fromMinute != toMinute
    else { return }
    let day = Calendar.current.startOfDay(for: now)
    guard (store.object(forKey: "lastDay") as? Date) != day else { return }
    store.set(day, forKey: "lastDay")
    guard !busy, lockEnabled, serviceReady, !needsRecovery, !configuring, blocker == nil, !locked(),
      closed() == false
    else {
      record(tr("Запуск по расписанию пропущен"))
      return
    }
    mode = .schedule
    startSelected()
    if !busy { mode = .timer }
  }
  func watchHeat() {
    guard let cpu = readings.cpu, warning > 0 else { return }
    if cpu < warning - 3 { warned = false }
    if cpu >= warning && !warned {
      warned = true
      let msg = "CPU ≥ " + String(warning) + " °C"
      record(msg)
      alert(msg)
    }
  }
  func exportLog() {
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Noctra.txt"
    panel.begin { [weak self] response in
      guard let self, response == .OK, let url = panel.url else { return }
      let text =
        [
          "Noctra 0.6.0", ProcessInfo.processInfo.operatingSystemVersionString,
          "Service \(self.serviceState.rawValue)", "Displays \(self.externalCount)",
        ] + self.log
      do {
        try text.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
      } catch { self.exportError = error.localizedDescription }
    }
  }
}
