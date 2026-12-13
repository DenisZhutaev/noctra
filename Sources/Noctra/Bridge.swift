import Foundation
import Security

// Only the unprivileged peer speaks over this private, inherited socket.
// The daemon still checks its exact code directory hash on XPC.
final class SleepClient: @unchecked Sendable {
  private let child = Process()
  private let queue = DispatchQueue(label: "local.noctra.bridge")
  private var closed = false
  private var fd: Int32 = -1
  init?() {
    guard Bundle.main.bundleIdentifier == "local.noctra.preview" else { return nil }
    child.executableURL = Bundle.main.bundleURL.appendingPathComponent(
      "Contents/Library/LaunchServices/NoctraGuard")
    child.arguments = ["--client"]
  }
  private func connect() -> Bool {
    guard !closed else { return false }
    if fd >= 0 { return true }
    guard child.processIdentifier == 0 else { return false }
    var pair = [Int32](repeating: 0, count: 2)
    guard socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0 else { return false }
    var yes: Int32 = 1
    let channel = FileHandle(fileDescriptor: pair[1], closeOnDealloc: true)
    defer { try? channel.close() }
    child.standardInput = channel
    child.standardOutput = channel
    guard
      setsockopt(pair[0], SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size)) == 0,
      (try? child.run()) != nil
    else {
      Darwin.close(pair[0])
      return false
    }
    _ = fcntl(pair[0], F_SETFD, FD_CLOEXEC)
    fd = pair[0]
    return true
  }
  private func request(_ text: String) async -> Bool {
    await withCheckedContinuation { reply in
      queue.async {
        let bytes = Array((text + "\n").utf8)
        var result = [UInt8](repeating: 0, count: 2)
        guard self.connect(), Darwin.write(self.fd, bytes, bytes.count) == bytes.count else {
          reply.resume(returning: false)
          return
        }
        var event = pollfd(fd: self.fd, events: Int16(POLLIN), revents: 0)
        let ok =
          poll(&event, 1, 5000) > 0 && Darwin.read(self.fd, &result, 2) == 2 && result == [49, 10]
        // Never interpret a late response as the next command's acknowledgement.
        if !ok { self.disconnect() }
        reply.resume(returning: ok)
      }
    }
  }
  func probe() async -> Bool { await request("probe") }
  func ready() async -> Bool { await request("ready") }
  func pulse(minutes: Int, limit: Int) async -> Bool { await request("\(minutes) \(limit)") }
  func end() async -> Bool { await request("end") }
  private func disconnect() {
    closed = true
    if fd >= 0 {
      Darwin.close(fd)
      fd = -1
    }
    let process = child
    queue.asyncAfter(deadline: .now() + 1) {
      if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }
  }
  func close() { queue.async { if !self.closed { self.disconnect() } } }
  deinit { if fd >= 0 { Darwin.close(fd) } }
}
