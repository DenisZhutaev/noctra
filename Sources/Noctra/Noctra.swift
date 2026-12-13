import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
@main enum Entry {
  @MainActor static func main() {
    if CommandLine.arguments.dropFirst().first == "--sleep-service" { exit(0) }
    guard geteuid() != 0 else { exit(1) }
    if CommandLine.arguments.dropFirst().first == "--service-status" {
      guard let req = ownRequirement() else {
        print("No code identity")
        exit(2)
      }
      var checked: SecRequirement?
      guard SecRequirementCreateWithString(req as CFString, [], &checked) == errSecSuccess else {
        exit(3)
      }
      let status = SMAppService.daemon(plistName: serviceName + ".plist").status
      print("Identity OK, service:", status.rawValue)
      exit(0)
    }
    if CommandLine.arguments.dropFirst().first == "--health" {
      Task {
        let c = SleepClient()
        guard await c?.probe() == true else {
          print("Guard unavailable")
          exit(2)
        }
        print("Guard OK")
        let ok = await c?.ready() == true
        c?.close()
        print("Ready:", ok)
        exit(ok ? 0 : 1)
      }
      dispatchMain()
    }
    Noctra.main()
  }
}
struct Noctra: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @StateObject private var session = Session(
    store: CommandLine.arguments.contains("--panel-check") && Bundle.main.bundleIdentifier == nil
      ? UserDefaults(suiteName: "local.noctra.testpanel")! : .standard)
  init() {
    let args = CommandLine.arguments
    #if DEBUG
      if args.contains("--screens") {
        renderScreens()
        exit(0)
      }
    #endif
  }
  @StateObject private var tray = Tray()
  var body: some Scene {
    Window("Noctra", id: "home") { Home(s: session, tray: tray) }.windowResizability(.contentSize)
      .windowStyle(.hiddenTitleBar)
  }
}
struct Home: View {
  @ObservedObject var s: Session
  let tray: Tray
  @Environment(\.openWindow) var open
  var body: some View {
    Dashboard(s: s).onAppear {
      tray.install(s) {
        open(id: "home")
        NSApp.activate(ignoringOtherApps: true)
      }
      s.homeVisible = true
      s.onLaunch()
      Bat.installDockIcon()
      #if canImport(Sparkle)
        Updates.shared.session = s
        _ = Updates.shared.controller
      #endif
      #if DEBUG
        if CommandLine.arguments.contains("--panel-check") {
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            checkPanel(tray, s)
            exit(0)
          }
        }
      #endif
    }.onDisappear { s.homeVisible = false }
  }
}
