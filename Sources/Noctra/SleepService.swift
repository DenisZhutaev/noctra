import Foundation
import Security
import ServiceManagement

let serviceName = "local.noctra.guard"
@objc(NoctraSleepControl) protocol SleepControl {
  func ready(_ reply: @escaping (Bool) -> Void)
  func renew(_ minutes: Int, limit: Int, reply: @escaping (Bool) -> Void)
  func end(_ reply: @escaping (Bool) -> Void)
}

// Both peers run the same signed executable from the same architecture slice.
// Never derive the expected identity from an XPC message or a user-writable path.
func ownRequirement() -> String? {
  var code: SecCode?
  var binary: SecStaticCode?
  var info: CFDictionary?
  guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
    SecCodeCopyStaticCode(code, [], &binary) == errSecSuccess, let binary,
    SecCodeCopySigningInformation(binary, SecCSFlags(rawValue: kSecCSSigningInformation), &info)
      == errSecSuccess,
    let data = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data, data.count == 20
  else { return nil }
  return "cdhash H\"" + data.map { String(format: "%02x", $0) }.joined() + "\""
}

protocol PowerSwitch {
  func state() -> String
  func mark() -> Bool
  var marked: Bool { get }
  func clear()
  func set(_ disabled: Bool)
}
struct MacSwitch: PowerSwitch {
  private let marker = "/var/db/local.noctra.sleep.active"
  var marked: Bool { FileManager.default.fileExists(atPath: marker) }
  func mark() -> Bool {
    let fd = open(marker, O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW, 0o600)
    guard fd >= 0 else { return false }
    close(fd)
    return true
  }
  func clear() { unlink(marker) }
  func state() -> String { readFlag() }
  func set(_ disabled: Bool) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    p.arguments = ["-a", "disablesleep", disabled ? "1" : "0"]
    do { try p.run() } catch { return }
    let timeout = DispatchWorkItem { if p.isRunning { kill(p.processIdentifier, SIGKILL) } }
    DispatchQueue.global().asyncAfter(deadline: .now() + 3, execute: timeout)
    p.waitUntilExit()
    timeout.cancel()
  }
}

// All operations are serialized. A stale connection cannot release another lease.
final class Lease {
  let power: PowerSwitch
  var owner: UUID?
  var expired = Set<UUID>()
  private var deadline: TimeInterval?
  private var last: TimeInterval = 0
  init(_ power: PowerSwitch) { self.power = power }
  @discardableResult func restore() -> Bool {
    let held = owner != nil
    if let owner { expired.insert(owner) }
    owner = nil
    guard held || power.marked else { return true }
    if power.state() != "0" { power.set(false) }
    guard power.state() == "0" else { return false }
    power.clear()
    return !power.marked
  }
  func pulse(_ id: UUID, minutes: Int, now: TimeInterval) -> Bool {
    guard LidGuard.durations.contains(minutes), !expired.contains(id) else { return false }
    if let owner {
      guard owner == id else { return false }
      guard power.marked, valid(now) else {
        restore()
        return false
      }
    } else {
      guard !power.marked, power.state() == "0", power.mark() else { return false }
      owner = id
      deadline = minutes == 0 ? nil : now + Double(minutes * 60)
      power.set(true)
      guard power.state() == "1" else {
        restore()
        return false
      }
    }
    last = now
    return true
  }
  private func valid(_ now: TimeInterval) -> Bool {
    now >= last && now - last < 5 && (deadline.map { now < $0 } ?? true)
  }
  func watch(_ now: TimeInterval) {
    if owner != nil { if !valid(now) { restore() } } else if power.marked { restore() }
  }
  func end(_ id: UUID) -> Bool {
    expired.insert(id)
    return owner == id ? restore() : owner == nil && !power.marked
  }
}

#if NOCTRA_GUARD
  private let queue = DispatchQueue(label: "local.noctra.power")
  private let lease = Lease(MacSwitch())
  private let watchdog = DispatchSource.makeTimerSource(queue: queue)
  private func scheduleWatch() {
    if lease.owner != nil || lease.power.marked {
      watchdog.schedule(deadline: .now() + 1, repeating: 1)
    } else {
      watchdog.schedule(deadline: .distantFuture)
    }
  }
  private func consoleUser(_ uid: uid_t) -> Bool {
    var metadata = stat()
    return uid != 0 && stat("/dev/console", &metadata) == 0 && metadata.st_uid == uid
  }
  private final class Peer: NSObject, SleepControl {
    let id = UUID()
    let uid: uid_t
    init(_ uid: uid_t) { self.uid = uid }
    func ready(_ reply: @escaping (Bool) -> Void) {
      queue.async {
        reply(
          consoleUser(self.uid) && lease.owner == nil && !lease.power.marked
            && lease.power.state() == "0")
      }
    }
    func renew(_ minutes: Int, limit: Int, reply: @escaping (Bool) -> Void) {
      queue.async {
        guard consoleUser(self.uid),
          Power.read()?.permitsLease(limit: limit) == true
        else {
          _ = lease.end(self.id)
          reply(false)
          return
        }
        let ok = lease.pulse(self.id, minutes: minutes, now: ProcessInfo.processInfo.systemUptime)
        scheduleWatch()
        reply(ok)
      }
    }
    func end(_ reply: @escaping (Bool) -> Void) { queue.async { reply(lease.end(self.id)) } }
  }
  private final class Server: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
      guard consoleUser(c.effectiveUserIdentifier) else { return false }
      let peer = Peer(c.effectiveUserIdentifier)
      c.exportedInterface = NSXPCInterface(with: SleepControl.self)
      c.exportedObject = peer
      c.interruptionHandler = { queue.async { _ = lease.end(peer.id) } }
      c.invalidationHandler = {
        queue.async {
          _ = lease.end(peer.id)
          lease.expired.remove(peer.id)
        }
      }
      c.resume()
      return true
    }
  }
  func runService() -> Never {
    guard geteuid() == 0, let requirement = ownRequirement() else { exit(1) }
    let listener = NSXPCListener(machServiceName: serviceName)
    listener.setConnectionCodeSigningRequirement(requirement)
    let delegate = Server()
    listener.delegate = delegate
    // If even the serial watchdog queue stops responding, launchd restarts
    // this service. The marker is retained for restoration on next launch.
    let stall = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
    stall.setEventHandler { _exit(70) }
    stall.schedule(deadline: .now() + 30)
    stall.resume()
    let heartbeat = DispatchSource.makeTimerSource(queue: queue)
    heartbeat.setEventHandler { stall.schedule(deadline: .now() + 30) }
    heartbeat.schedule(deadline: .now() + 10, repeating: 10, leeway: .seconds(1))
    heartbeat.resume()
    let timer = watchdog
    timer.setEventHandler {
      lease.watch(ProcessInfo.processInfo.systemUptime)
      if lease.owner == nil { scheduleWatch() }
    }
    queue.sync {
      lease.watch(ProcessInfo.processInfo.systemUptime)
      scheduleWatch()
    }
    timer.resume()
    signal(SIGTERM, SIG_IGN)
    let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: queue)
    termination.setEventHandler { exit(lease.restore() ? 0 : 1) }
    termination.resume()
    listener.resume()
    withExtendedLifetime((listener, delegate, timer, termination, stall, heartbeat)) {
      dispatchMain()
    }
  }
  private final class Reply: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Bool, Never>?
    init(_ callback: CheckedContinuation<Bool, Never>) { continuation = callback }
    func finish(_ value: Bool) {
      lock.lock()
      let c = continuation
      continuation = nil
      lock.unlock()
      c?.resume(returning: value)
    }
  }
  final class GuardClient {
    private let connection: NSXPCConnection
    init?() {
      guard let requirement = ownRequirement() else { return nil }
      connection = NSXPCConnection(machServiceName: serviceName, options: .privileged)
      connection.setCodeSigningRequirement(requirement)
      connection.remoteObjectInterface = NSXPCInterface(with: SleepControl.self)
      connection.resume()
    }
    func close() { connection.invalidate() }
    deinit { close() }
    func request(_ run: (SleepControl, @escaping (Bool) -> Void) -> Void) async -> Bool {
      await withCheckedContinuation { continuation in
        let reply = Reply(continuation)
        DispatchQueue.global().asyncAfter(deadline: .now() + 4) { reply.finish(false) }
        guard
          let peer = connection.remoteObjectProxyWithErrorHandler({ _ in reply.finish(false) })
            as? SleepControl
        else {
          reply.finish(false)
          return
        }
        run(peer, reply.finish)
      }
    }
    func ready() async -> Bool { await request { $0.ready($1) } }
    func pulse(minutes: Int, limit: Int) async -> Bool {
      await request { $0.renew(minutes, limit: limit, reply: $1) }
    }
    func end() async -> Bool { await request { $0.end($1) } }
  }

#endif
