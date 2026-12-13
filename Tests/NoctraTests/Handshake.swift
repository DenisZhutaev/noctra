import Foundation
import XCTest

@testable import Noctra

private final class FakeEndpoint: NSObject, SleepControl, NSXPCListenerDelegate {
  func listener(_ l: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
    c.exportedInterface = NSXPCInterface(with: SleepControl.self)
    c.exportedObject = self
    c.resume()
    return true
  }
  func ready(_ reply: @escaping (Bool) -> Void) { reply(true) }
  func renew(_ minutes: Int, limit: Int, reply: @escaping (Bool) -> Void) { reply(minutes == 60) }
  func end(_ reply: @escaping (Bool) -> Void) { reply(true) }
}
final class Handshake: XCTestCase {
  func testSignedPeer() throws {
    let requirement = try XCTUnwrap(ownRequirement())
    let endpoint = FakeEndpoint()
    let listener = NSXPCListener.anonymous()
    listener.setConnectionCodeSigningRequirement(requirement)
    listener.delegate = endpoint
    listener.resume()
    let client = NSXPCConnection(listenerEndpoint: listener.endpoint)
    client.setCodeSigningRequirement(requirement)
    client.remoteObjectInterface = NSXPCInterface(with: SleepControl.self)
    client.resume()
    defer {
      client.invalidate()
      listener.invalidate()
    }
    let done = expectation(description: "signed connection")
    let peer = try XCTUnwrap(
      client.remoteObjectProxyWithErrorHandler { err in
        XCTFail(err.localizedDescription)
        done.fulfill()
      } as? SleepControl)
    peer.ready { ok in
      XCTAssertTrue(ok)
      done.fulfill()
    }
    withExtendedLifetime(endpoint) { wait(for: [done], timeout: 4) }
  }
}
