import SwiftUI

#if canImport(Sparkle)
  import Sparkle
  @MainActor final class Updates: NSObject, SPUUpdaterDelegate {
    static let shared = Updates()
    weak var session: Session?
    lazy var controller = SPUStandardUpdaterController(
      startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
      if session?.busy != false || session?.needsRecovery != false {
        throw CocoaError(.userCancelled)
      }
    }
  }
#endif
struct UpdateView: View {
  @ObservedObject var s: Session
  var body: some View {
    #if canImport(Sparkle)
      Button(tr("Проверить обновления")) { Updates.shared.controller.checkForUpdates(nil) }
        .disabled(s.busy || s.needsRecovery)
    #else
      Text(tr("Обновления GitHub недоступны в локальной сборке")).font(.caption).foregroundStyle(
        .secondary)
    #endif
  }
}
