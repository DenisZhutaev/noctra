import Combine
import SwiftUI

private final class MenuPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

@MainActor final class Tray: NSObject, ObservableObject {
  nonisolated static let size = NSSize(width: 368, height: 536)
  static let small = NSSize(width: 368, height: 420)
  private weak var session: Session?
  var compact = false
  var subs = Set<AnyCancellable>()
  fileprivate var item: NSStatusItem?
  private var monitors = [Any]()
  private var changes: AnyCancellable?
  private(set) var panel: NSPanel?
  func install(_ s: Session, open: @escaping () -> Void) {
    guard item == nil else { return }
    session = s
    s.$countdown.sink { [weak self] value in
      guard value == 3, let self, self.panel?.isVisible == false,
        self.session?.homeVisible == false || !NSApp.isActive || self.session?.info == true
      else { return }
      self.toggle()
    }.store(in: &subs)
    let status = NSStatusBar.system.statusItem(withLength: 30)
    item = status
    guard let button = status.button else { return }
    button.target = self
    button.action = #selector(press)
    button.sendAction(on: [.leftMouseDown, .rightMouseDown])
    button.setAccessibilityLabel("Noctra")
    button.imagePosition = .imageOnly
    changes = s.$active.combineLatest(s.$needsRecovery).removeDuplicates { a, b in
      a.0 == b.0 && a.1 == b.1
    }.sink { [weak button] active, recovery in
      if recovery {
        button?.image = NSImage(
          systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Noctra")
      } else {
        button?.image = Bat.template(active)
      }
      button?.toolTip =
        recovery
        ? tr("Noctra · Проверь настройки сна") : active ? tr("Noctra · Сеанс активен") : "Noctra"
    }
    Shortcuts.shared.action = { [weak self, weak s] id in
      if id == 1 {
        self?.toggle()
      } else {
        self?.hide()
        open()
        s?.page = 1
        s?.info = true
      }
    }
    s.$shortcuts.removeDuplicates().sink { [weak s] enabled in
      if !Shortcuts.shared.configure(enabled) {
        DispatchQueue.main.async {
          s?.shortcuts = false
          s?.notice = tr("Сочетание клавиш занято")
        }
      }
    }.store(in: &subs)
    s.$compactMenu.sink { [weak self] in self?.compact = $0 }.store(in: &subs)
    s.$showTemp.combineLatest(s.$readings).sink { [weak button, weak status] show, r in
      status?.length = show ? 78 : 30
      button?.imagePosition = show ? .imageLeading : .imageOnly
      button?.title = show ? ((r.cpu.map(String.init) ?? "—") + "°") : ""
      button?.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    }.store(in: &subs)
    let frame = NSRect(origin: .zero, size: Self.size)
    let window = MenuPanel(
      contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    panel = window
    window.isReleasedWhenClosed = false
    window.animationBehavior = .none
    window.level = .popUpMenu
    window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    window.isOpaque = false
    window.backgroundColor = .clear
    window.alphaValue = 1
    window.hasShadow = true
    window.hidesOnDeactivate = false
    window.isMovable = false
    let host = NSHostingView(
      rootView: Bar(s: s) { [weak self] in
        self?.hide()
        open()
      })
    host.sizingOptions = []
    host.frame = frame
    window.contentView = host
    window.setContentSize(Self.size)
    window.contentMinSize = Self.small
    window.contentMaxSize = Self.size
  }
  static func origin(anchor: NSRect, screen: NSRect, size: NSSize = Tray.size) -> NSPoint {
    let available = anchor.intersects(screen) && anchor.midY > screen.midY
    let x = available ? anchor.midX - size.width / 2 : screen.maxX - size.width - 12
    let top = available ? anchor.minY - 4 : screen.maxY - 42
    return NSPoint(
      x: round(max(screen.minX + 6, min(x, screen.maxX - size.width - 6))),
      y: round(max(screen.minY + 6, min(top - size.height, screen.maxY - size.height - 4))))
  }
  // The menu bar can deliver the same press through a system window
  // before the status button action. Only that action owns icon clicks.
  fileprivate func outsidePress(at point: NSPoint) {
    guard let panel, panel.isVisible else { return }
    if panel.frame.contains(point) { return }
    if let button = item?.button, let window = button.window,
      window.frame.contains(point)
    {
      return
    }
    hide()
  }
  private func screenPoint(_ event: NSEvent) -> NSPoint {
    event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
  }
  @objc func press() {
    if NSApp.currentEvent?.type == .rightMouseDown, let s = session, s.quick, !s.busy {
      if panel?.isVisible == false { toggle() }
      if !s.connectionFailed { s.startSelected() }
    } else {
      toggle()
    }
  }
  @objc func toggle() {
    guard let window = panel, let button = item?.button, let bar = button.window,
      let screen = bar.screen ?? NSScreen.main
    else { return }
    if window.isVisible {
      hide()
      return
    }
    hide()
    session?.panelVisible = true
    session?.power = Power.read()
    session?.syncService()
    session?.refresh()
    let anchor = bar.convertToScreen(button.convert(button.bounds, to: nil))
    let size = compact ? Self.small : Self.size
    let point = Self.origin(anchor: anchor, screen: screen.frame, size: size)
    window.setFrame(NSRect(origin: point, size: size), display: true, animate: false)
    window.makeKeyAndOrderFront(nil)
    let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    if let monitor = NSEvent.addGlobalMonitorForEvents(
      matching: clicks,
      handler: { [weak self] event in
        guard let self else { return }
        self.outsidePress(at: self.screenPoint(event))
      })
    {
      monitors.append(monitor)
    }
    if let monitor = NSEvent.addLocalMonitorForEvents(
      matching: [clicks, .keyDown],
      handler: { [weak self] event in
        if event.type == .keyDown {
          if event.keyCode == 53 {
            self?.hide()
            return nil
          }
        } else if event.window !== self?.panel && event.window !== self?.item?.button?.window {
          if let self { self.outsidePress(at: self.screenPoint(event)) }
        }
        return event
      })
    {
      monitors.append(monitor)
    }
  }
  func hide() {
    monitors.forEach { NSEvent.removeMonitor($0) }
    monitors.removeAll()
    panel?.orderOut(nil)
    session?.panelVisible = false
  }
}
#if DEBUG
  @MainActor func checkPanel(_ tray: Tray, _ s: Session) {
    setbuf(stdout, nil)
    func flush() { RunLoop.main.run(until: Date().addingTimeInterval(0.13)) }
    flush()
    guard let panel = tray.panel else { fatalError() }
    s.compactMenu = false
    s.showTemp = false
    // Wait for macOS to replace the temporary offscreen status item frame.
    for _ in 0..<12 {
      if let frame = tray.item?.button?.window?.frame,
        NSScreen.screens.contains(where: { $0.frame.intersects(frame) })
      {
        break
      }
      flush()
    }
    guard let dockView = NSApp.dockTile.contentView as? NSImageView,
      let dockImage = dockView.image, let data = dockImage.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: data),
      bitmap.colorAt(x: bitmap.pixelsWide / 6, y: bitmap.pixelsHigh / 6)?.alphaComponent == 0,
      bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0 > 0.9
    else { exit(9) }
    print("Transparent Dock artwork OK")
    var reference: NSRect?
    for i in 0..<8 {
      if i == 4 {
        s.compactMenu = true
        s.showTemp = true
        reference = nil
        flush()
      }
      tray.item?.button?.performClick(nil)
      flush()
      print(
        "Window", panel.isVisible, panel.isOpaque, panel.alphaValue, "anchor",
        tray.item?.button?.window?.frame as Any)
      guard panel.isVisible && !panel.isOpaque && panel.hasShadow && panel.alphaValue == 1 else {
        exit(2)
      }
      if reference == nil { reference = panel.frame }
      let initial = panel.frame
      s.busy = i % 2 == 0
      s.active = s.busy
      s.left = 2400
      s.power = Power(ac: i != 1, percent: 73, thermal: .nominal)
      flush()
      print("Cycle", i, initial, panel.frame, "opaque", panel.isOpaque)
      guard NSScreen.screens.contains(where: { $0.frame.contains(panel.frame) }),
        reference == initial && initial == panel.frame
          && panel.frame.size == (i >= 4 ? Tray.small : Tray.size)
      else {
        exit(3)
      }
      guard let anchor = tray.item?.button?.window?.frame else { exit(5) }
      tray.outsidePress(at: NSPoint(x: anchor.midX, y: anchor.midY))
      guard panel.isVisible else { exit(6) }
      tray.item?.button?.performClick(nil)
      flush()
      if panel.isVisible { exit(4) }
      tray.toggle()
      let reopened = panel.frame
      tray.outsidePress(at: NSPoint(x: reopened.midX, y: reopened.midY))
      guard panel.isVisible else { exit(7) }
      tray.outsidePress(at: NSPoint(x: reopened.midX, y: reopened.minY - 10))
      guard !panel.isVisible else { exit(8) }
      print("Icon + outside click OK", i)
    }
  }
#endif
