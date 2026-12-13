import Foundation

enum LidGuard { static let durations = [30, 60, 120, 480, 0] }
func sleepFlag() async -> String {
  await Task.detached(priority: .userInitiated) { readFlag() }.value
}
func readFlag() -> String {
  let task = Process()
  let pipe = Pipe()
  task.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
  task.arguments = ["-g"]
  task.standardOutput = pipe
  do { try task.run() } catch { return "?" }
  let timeout = DispatchWorkItem { if task.isRunning { kill(task.processIdentifier, SIGKILL) } }
  DispatchQueue.global().asyncAfter(deadline: .now() + 3, execute: timeout)
  defer { timeout.cancel() }
  let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
  task.waitUntilExit()
  guard task.terminationStatus == 0 else { return "?" }
  for line in output.split(separator: "\n") {
    let parts = line.split(whereSeparator: { $0.isWhitespace })
    if parts.count == 2 && parts[0] == "SleepDisabled" { return String(parts[1]) }
  }
  return "?"
}
