import AppKit
import Carbon

@MainActor final class Shortcuts {
  static let shared = Shortcuts()
  private var keys = [EventHotKeyRef]()
  private var handler: EventHandlerRef?
  var action: ((UInt32) -> Void)?
  func configure(_ enabled: Bool) -> Bool {
    for key in keys { UnregisterEventHotKey(key) }
    keys = []
    guard enabled else { return true }
    if handler == nil {
      var event = EventTypeSpec(
        eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
      let result = InstallEventHandler(
        GetApplicationEventTarget(),
        { _, event, _ in
          var key = EventHotKeyID()
          guard
            GetEventParameter(
              event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
              nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
            key.signature == 0x4e43_5452
          else { return OSStatus(eventNotHandledErr) }
          let id = key.id
          DispatchQueue.main.async { Shortcuts.shared.action?(id) }
          return noErr
        }, 1, &event, nil, &handler)
      guard result == noErr else { return false }
    }
    for (i, key) in [kVK_ANSI_N, kVK_ANSI_J].enumerated() {
      var ref: EventHotKeyRef?
      guard
        RegisterEventHotKey(
          UInt32(key), UInt32(controlKey | optionKey),
          EventHotKeyID(signature: 0x4e43_5452, id: UInt32(i + 1)), GetApplicationEventTarget(), 0,
          &ref) == noErr, let ref
      else {
        _ = configure(false)
        return false
      }
      keys.append(ref)
    }
    return true
  }
}
