import AppKit
import Combine
import IOKit.ps
import OSLog
import ServiceManagement

@MainActor final class Session: ObservableObject {
  @Published var mode: Mode = .timer
  @Published var untilMinute = 480
  @Published var job: Job?
  @Published var scheduled = false {
    didSet {
      reschedule()
      store.set(scheduled, forKey: "scheduled")
    }
  }
  @Published var fromMinute = 1380 {
    didSet {
      reschedule()
      store.set(fromMinute, forKey: "from")
    }
  }
  @Published var toMinute = 420 { didSet { store.set(toMinute, forKey: "to") } }
  @Published var warning = 0 {
    didSet {
      store.set(warning, forKey: "warn")
      warned = false
    }
  }
  @Published var showTemp = false {
    didSet {
      reschedule()
      store.set(showTemp, forKey: "showTemp")
    }
  }
  @Published var countdown = 0
  @Published var quick = false { didSet { store.set(quick, forKey: "quick") } }
  @Published var economy = false { didSet { store.set(economy, forKey: "economy") } }
  var panelVisible = false { didSet { reschedule() } }
  var homeVisible = false { didSet { reschedule() } }
  private var powerSource: CFRunLoopSource?
  private var observations = [NSObjectProtocol]()
  private var scheduleTimer: Timer?
  @Published var compactMenu = false { didSet { store.set(compactMenu, forKey: "compactMenu") } }
  @Published var shortcuts = false { didSet { store.set(shortcuts, forKey: "shortcuts") } }
  @Published var externalCount = 0
  @Published var reports = [Report]()
  @Published var exportError: String?
  @Published var showReport = false
  var current: Report?
  var warned = false
  var startedScheduleAllowed = false
  var cutoff: Date?
  var chosenMinutes: Int { mode == .timer ? minutes : 0 }
  var jobValid: Bool { mode != .task || job?.alive == true }
  @Published var info = false
  @Published var page = 0
  var clockText: String { String(format: "%02d:%02d:%02d", left / 3600, left / 60 % 60, left % 60) }
  var unlimited: Bool { mode == .task || (mode == .timer && minutes == 0) }
  var showsClock: Bool { busy && !ending && active && !unlimited }
  private let logger = Logger(subsystem: "local.noctra.preview", category: "session")
  private var polling = false
  private var generation = UUID()
  var menuTitle: String {
    if needsRecovery { return tr("Проверь настройки сна") }
    if !busy && (health.blocked || connectionFailed) { return tr("Запуск недоступен") }
    if !busy { return result == nil ? tr("Таймер выключен") : tr("Сеанс завершён") }
    if ending { return tr("Возвращаю настройки сна") }
    return active
      ? (unlimited ? tr("Без таймера · прошло") : tr("До конца сеанса"))
      : tr("Подготовка к запуску")
  }
  func select(_ duration: Int) {
    guard !busy && !needsRecovery && LidGuard.durations.contains(duration) else { return }
    showReport = false
    mode = .timer
    minutes = duration
    store.set(minutes, forKey: "minutes")
    result = nil
  }
  let store: UserDefaults
  @Published var minutes: Int
  @Published var onBattery: Bool { didSet { store.set(onBattery, forKey: "battery") } }
  @Published var limit: Int { didSet { store.set(limit, forKey: "limit") } }
  @Published var autoLock: Bool { didSet { store.set(autoLock, forKey: "autoLock") } }
  @Published var alerts: Bool { didSet { store.set(alerts, forKey: "alerts") } }
  @Published var hideDock: Bool { didSet { store.set(hideDock, forKey: "dock") } }
  @Published var login = false
  @Published var notice: String?
  @Published var readings = Readings()
  @Published var elapsed = 0
  @Published var conflict = false
  @Published var lockFallback = false
  private var started: Date?
  private var nextSample = Date.distantPast
  private var sampling = false
  @Published var serviceState: SMAppService.Status = .notRegistered
  @Published var serviceError: String?
  @Published var configuring = false
  var serviceReady: Bool { serviceState == .enabled }
  var approvalNeeded: Bool { serviceState == .requiresApproval }
  func syncService() {
    guard Bundle.main.bundleIdentifier == "local.noctra.preview" else { return }
    let current = SMAppService.daemon(plistName: serviceName + ".plist").status
    if current != serviceState {
      health = .unknown
      checkedAt = nil
      connectionFailed = false
      serviceState = current
      serviceError = nil
      if serviceReady && startedUI && !configuring && !busy && !store.bool(forKey: "unfinished") {
        verifyUpgrade()
      }
    }
  }
  @Published var health = Health.unknown
  @Published var checkedAt: Date?
  @Published var possibleConflict = false
  @Published var connectionFailed = false
  func verifyUpgrade() {
    guard serviceReady, !needsRecovery else { return }
    checkService()
  }
  func configureService(remove: Bool = false, repair: Bool = false) {
    guard !busy && !needsRecovery && !configuring else { return }
    serviceError = nil
    health = .unknown
    checkedAt = nil
    connectionFailed = false
    if approvalNeeded && !remove {
      SMAppService.openSystemSettingsLoginItems()
      return
    }
    configuring = true
    Task {
      let error = await Task.detached { () -> String? in
        let daemon = SMAppService.daemon(plistName: serviceName + ".plist")
        do {
          if repair && daemon.status == .enabled {
            guard readFlag() == "0" else { return tr("Сон уже отключён") }
            // The registration status can lag behind the completion callback.
            var removalError: Error?
            do { try await daemon.unregister() } catch { removalError = error }
            for _ in 0..<8 {
              if Health.mayRegister(daemon.status) { break }
              try await Task.sleep(nanoseconds: 250_000_000)
            }
            guard Health.mayRegister(daemon.status) else {
              if let removalError { throw removalError }
              return tr("Служба не отвечает")
            }
          }
          if remove {
            try await daemon.unregister()
          } else {
            guard readFlag() == "0" else { return tr("Сон уже отключён") }
            do { try daemon.register() } catch {
              guard repair else { throw error }
              try await Task.sleep(nanoseconds: 900_000_000)
              guard Health.mayRegister(daemon.status), readFlag() == "0" else { throw error }
              try daemon.register()
            }
            let legacy = SMAppService.daemon(plistName: "local.noctra.sleep.plist")
            if legacy.status == .enabled {
              do { try await legacy.unregister() } catch {
                try await Task.sleep(nanoseconds: 750_000_000)
                if legacy.status == .enabled { return tr("Не удалось отключить прежнюю службу.") }
              }
            }
          }
          return nil
        } catch { return error.localizedDescription }
      }.value
      syncService()
      configuring = false
      if let error, !serviceReady || remove || repair {
        connectionFailed = serviceReady
        serviceError = error
        record(tr("Служба: ") + error)
      } else if serviceReady && !remove {
        if let error { record(error) }
        result = nil
        checkService()
      } else if approvalNeeded && !remove {
        SMAppService.openSystemSettingsLoginItems()
      }
    }
  }
  private var startedUI = false
  private var requestedLock = false
  var elapsedText: String {
    String(format: "%02d:%02d:%02d", elapsed / 3600, elapsed / 60 % 60, elapsed % 60)
  }
  var lockEnabled: Bool { autoLock && LockScreen.function != nil }
  func updateDisplays() {
    externalCount =
      NSScreen.screens.filter { screen in
        guard
          let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        else { return false }
        return CGDisplayIsBuiltin(n.uint32Value) == 0
      }.count
  }
  func refresh() {
    guard !sampling else { return }
    sampling = true
    syncService()
    nextSample = Date().addingTimeInterval(active && economy && warning == 0 ? 15 : 5)
    inspectApps()
    Task {
      let metrics = await Task.detached(priority: .utility) { Readings.read() }.value
      readings = metrics
      if active {
        current?.sample(metrics.cpu)
        watchHeat()
        if let current, let data = try? JSONEncoder().encode(current) {
          store.set(data, forKey: "draft")
        }
      }
      sampling = false
    }
  }
  func onLaunch() {
    guard !startedUI else { return }
    startedUI = true
    homeVisible = true
    startedScheduleAllowed = Bundle.main.bundleIdentifier == "local.noctra.preview"
    if let data = store.data(forKey: "draft"),
      let r = try? JSONDecoder().decode(Report.self, from: data)
    {
      current = r
      current?.gaps += 1
      elapsed = r.duration
      finishReport(tr("Сеанс прерван"))
      showReport = true
    }
    observeChanges()
    updateDisplays()
    syncService()
    refresh()
    if Bundle.main.bundleIdentifier == "local.noctra.preview" {
      login = SMAppService.mainApp.status == .enabled
    }
    if hideDock { applyDock(true) }
    if !store.bool(forKey: "unfinished") && checkedAt == nil && !configuring {
      if Bundle.main.bundleURL.path == "/Applications/Noctra.app",
        serviceState == .notRegistered || serviceState == .notFound,
        !store.bool(forKey: "migrationAttempted"),
        SMAppService.daemon(plistName: "local.noctra.sleep.plist").status == .enabled
      {
        store.set(true, forKey: "migrationAttempted")
        configureService()
      } else {
        verifyUpgrade()
      }
    }
    if store.bool(forKey: "unfinished") {
      needsRecovery = true
      record(tr("Предыдущий сеанс прервался. Проверяю настройки сна."))
      scheduleRecovery()
    }
  }
  func clearHistory() {
    reports = []
    saveReports()
    showReport = false
    log = []
    store.removeObject(forKey: "history")
  }
  func canLock(_ id: UUID) -> Bool {
    id == generation && busy && !active && !ending && !requestedLock && !sawLock && lockEnabled
      && blocker == nil
  }
  private func permissionGranted(_ id: UUID) {
    guard canLock(id), !locked(), closed() == false else { return }
    requestedLock = true
    record(tr("Блокирую экран"))
    _ = LockScreen.function?()
    Task {
      try? await Task.sleep(nanoseconds: 3_000_000_000)
      if generation == id && busy && !ending && !sawLock {
        lockFallback = true
        record(tr("Заблокируй экран вручную"))
      }
    }
  }
  @Published var power = Power.read()
  @Published var log = [String]()
  @Published var status = tr("Сеанс не запущен")
  @Published var left = 0
  @Published var busy = false { didSet { reschedule() } }
  private var worker: SleepClient?
  private var timer: Timer?
  private var deadline: Date?
  @Published var active = false
  private var activity: NSObjectProtocol?
  private var stopReason: String?
  func startSelected() {
    syncService()
    guard !busy && serviceReady && !configuring && !needsRecovery else { return }
    power = Power.read()
    inspectApps()
    if let blocker {
      result = blocker
      return
    }
    begin()
    if !busy && result == nil { result = status }
  }
  @Published var ending = false
  @Published var result: String?
  @Published var needsRecovery = false
  var blocker: String? {
    guard let power else { return tr("Не удалось узнать заряд. Проверь подключение питания.") }
    if conflict { return tr("Заверши ClamDown перед запуском Noctra.") }
    return power.stopReason(battery: onBattery, limit: limit)
  }
  static func summary(_ count: Int, interrupted: Bool) -> String {
    if interrupted {
      return tr("Наблюдение прервалось. Не удалось подтвердить, что Mac продолжал работать.")
    }
    if count == 0 { return tr("Noctra не зафиксировала работу с закрытой крышкой. ") }
    return tr("Noctra работала с закрытой крышкой. Замеров с закрытой крышкой — ") + String(count)
      + "."
  }
  private var interrupted = false
  private var last: Date?
  private var samples = 0
  private var sawLock = false
  private var token: NSObjectProtocol?
  init(store: UserDefaults = .standard) {
    self.store = store
    let prefs = Preferences(store: store)
    minutes = prefs.duration
    onBattery = store.bool(forKey: "battery")
    limit = prefs.limit
    autoLock = prefs.autoLock
    alerts = store.bool(forKey: "alerts")
    hideDock = store.bool(forKey: "dock")
    log = prefs.events
    scheduled = store.bool(forKey: "scheduled")
    fromMinute = store.object(forKey: "from") as? Int ?? 1380
    toMinute = store.object(forKey: "to") as? Int ?? 420
    warning = store.integer(forKey: "warn")
    compactMenu = store.object(forKey: "compactMenu") as? Bool ?? true
    quick = store.bool(forKey: "quick")
    economy = store.bool(forKey: "economy")
    showTemp = store.bool(forKey: "showTemp")
    shortcuts = store.bool(forKey: "shortcuts")
    if let data = store.data(forKey: "reports") {
      reports = (try? JSONDecoder().decode([Report].self, from: data)) ?? []
    }
    token = NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.worker?.close()
      }
    }
  }
  private func observeChanges() {
    powerSource = IOPSNotificationCreateRunLoopSource(
      { context in
        guard let context else { return }
        MainActor.assumeIsolated {
          let session = Unmanaged<Session>.fromOpaque(context).takeUnretainedValue()
          session.power = Power.read()
          if session.busy, let reason = session.blocker { session.stop(reason) }
        }
      }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
    if let powerSource { CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .commonModes) }
    for name in [
      NSApplication.didChangeScreenParametersNotification,
      NSApplication.didBecomeActiveNotification, NSWindow.didChangeOcclusionStateNotification,
      NSNotification.Name.NSSystemClockDidChange, NSNotification.Name.NSSystemTimeZoneDidChange,
    ] {
      observations.append(
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] note in
          MainActor.assumeIsolated {
            guard let self else { return }
            if name == NSWindow.didChangeOcclusionStateNotification {
              guard let window = note.object as? NSWindow, window.title == "Noctra" else { return }
              self.homeVisible = window.occlusionState.contains(.visible)
            }
            self.power = Power.read()
            self.syncService()
            self.updateDisplays()
            self.reschedule()
            if self.homeVisible || self.panelVisible || self.showTemp { self.refresh() }
          }
        })
    }
    reschedule()
  }
  deinit {
    if let powerSource { CFRunLoopSourceInvalidate(powerSource) }
    for observer in observations { NotificationCenter.default.removeObserver(observer) }
    timer?.invalidate()
    scheduleTimer?.invalidate()
  }
  private func reschedule() {
    guard startedUI else { return }
    timer?.invalidate()
    scheduleTimer?.invalidate()
    if scheduled, startedScheduleAllowed, let date = Daily.time(fromMinute, after: Date()) {
      let next = Timer(fire: date, interval: 0, repeats: false) { [weak self] _ in
        MainActor.assumeIsolated {
          self?.power = Power.read()
          self?.checkSchedule(Date())
          self?.reschedule()
        }
      }
      scheduleTimer = next
      RunLoop.main.add(next, forMode: .common)
    }
    guard busy || showTemp || homeVisible || panelVisible || powerSource == nil else { return }
    let timer = Timer(timeInterval: busy ? 1 : 5, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        if self.busy {
          self.tick()
        } else {
          if self.powerSource == nil || self.homeVisible || self.panelVisible {
            self.power = Power.read()
          }
          if self.showTemp || self.homeVisible || self.panelVisible { self.refresh() }
        }
      }
    }
    timer.tolerance = busy ? 0.1 : 1
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }
  func record(_ text: String) {
    logger.notice("\(text,privacy:.private)")
    let text = String(text.prefix(384))
    status = text
    log.insert(Date().formatted(date: .numeric, time: .standard) + "   " + text, at: 0)
    log = Array(log.prefix(100))
    store.set(log, forKey: "history")
  }
  private func begin() {
    guard !busy && !needsRecovery && LidGuard.durations.contains(minutes) else { return }
    guard jobValid else {
      result = tr("Процесс уже завершён")
      return
    }
    cutoff = nil
    if mode == .until || mode == .schedule {
      cutoff = Daily.time(mode == .schedule ? toMinute : untilMinute, after: Date())
      guard cutoff != nil else { return }
    }
    showReport = false
    warned = false
    requestedLock = false
    lockFallback = false
    started = nil
    elapsed = 0
    stopReason = nil
    result = nil
    interrupted = false
    guard let p = Power.read() else { return record(tr("Нет данных питания")) }
    if let why = p.stopReason(battery: onBattery, limit: limit) { return record(why) }
    ending = false
    last = nil
    samples = 0
    sawLock = false
    generation = UUID()
    let id = generation
    busy = true
    deadline = Date().addingTimeInterval(60)
    record(tr("Проверяю настройки сна"))
    Task {
      let flag = await sleepFlag()
      guard id == generation && busy && !ending else { return }
      guard closed() == false, flag == "0" else {
        busy = false
        if mode == .schedule { mode = .timer }
        if flag != "0" { applyHealth(Health.classify(flag, ready: false)) }
        result =
          flag == "0"
          ? tr("Открой крышку и выключи другие программы управления сном.") : health.label
        record(result!)
        return
      }
      launch(id)
    }
  }
  private func launch(_ id: UUID) {
    guard let client = SleepClient() else {
      health = .offline
      connectionFailed = true
      busy = false
      if mode == .schedule { mode = .timer }
      result = tr("Не удалось проверить подпись Noctra.")
      return
    }
    worker = client
    record(tr("Подключаюсь к службе сна"))
    Task {
      var client = client
      var available = await client.ready()
      if !available, id == generation, busy, !ending {
        client.close()
        try? await Task.sleep(nanoseconds: 450_000_000)
        guard id == generation, busy, !ending else { return }
        let flag = await sleepFlag()
        guard id == generation, busy, !ending else { return }
        if flag != "0" {
          applyHealth(Health.classify(flag, ready: false))
          stop(health.label)
          return
        }
        if let retry = SleepClient() {
          worker = retry
          client = retry
          available = await retry.ready()
        }
      }
      guard id == generation && busy && !ending else { return }
      guard jobValid else {
        stop(tr("Процесс завершён"))
        return
      }
      guard cutoff.map({ $0 > Date() }) ?? true else {
        stop(tr("Время истекло"))
        return
      }
      applyHealth(available ? .ready : .offline)
      guard available else {
        connectionFailed = true
        stop(tr("Нет связи со службой. Подключи её заново."))
        return
      }
      connectionFailed = false
      guard blocker == nil && closed() == false else {
        stop(tr("Служба недоступна или сон уже отключён. Проверь раздел «Служба»"))
        return
      }
      activity = ProcessInfo.processInfo.beginActivity(
        options: [.userInitiatedAllowingIdleSystemSleep], reason: "Noctra sleep session")
      deadline = Date().addingTimeInterval(60)
      if lockEnabled {
        let countdownStart = ProcessInfo.processInfo.systemUptime
        for step in (1...3).reversed() {
          countdown = step
          try? await Task.sleep(nanoseconds: 1_000_000_000)
          guard generation == id, busy, !ending else { return }
        }
        let ready = await client.ready()
        guard generation == id, busy, !ending else { return }
        countdown = 0
        power = Power.read()
        inspectApps()
        guard ready else {
          applyHealth(.offline)
          connectionFailed = true
          return stop(tr("Нет связи со службой. Подключи её заново."))
        }
        guard ProcessInfo.processInfo.systemUptime - countdownStart < 9, canLock(id), jobValid,
          !locked(), closed() == false,
          cutoff.map({ $0 > Date() }) ?? true
        else {
          return stop(blocker ?? tr("Запуск отменён"))
        }
      }
      connected = true
      record(lockEnabled ? tr("Служба готова") : tr("Нажми Control + Command + Q"))
      permissionGranted(id)
    }
  }
  @Published var connected = false
  private func completed(_ ok: Bool, flag: String) {
    if let activity {
      ProcessInfo.processInfo.endActivity(activity)
      self.activity = nil
    }
    worker?.close()
    countdown = 0
    connected = false
    worker = nil
    busy = false
    active = false
    left = 0
    ending = false
    polling = false
    needsRecovery = flag != "0" && flag != "pending"
    if flag != "pending" {
      health = .unknown
      checkedAt = nil
    }
    if current != nil {
      if interrupted { current?.gaps += 1 }
      finishReport(stopReason ?? tr("Сеанс завершён"))
      showReport = true
    }
    if mode == .schedule || mode == .task {
      mode = .timer
      job = nil
    }
    if needsRecovery {
      scheduleRecovery()
      result = tr(
        "Не удалось подтвердить возврат сна. Проверь настройки перед тем, как убрать Mac.")
      record(result!)
      alert(result!)
      return
    }
    store.removeObject(forKey: "unfinished")
    let reason =
      stopReason ?? (ok ? tr("Сеанс завершён") : tr("Сеанс прерван"))
    result = flag == "pending" ? reason : reason + tr(". Сон снова разрешён.")
    if samples > 0 || interrupted {
      log.insert(Self.summary(samples, interrupted: interrupted), at: 0)
    }
    if started != nil {
      record(tr("Длительность сеанса ") + elapsedText)
      alert(result!)
    }
    record(result!)
  }
  private func scheduleRecovery() {
    let run = generation
    Task {
      for seconds in [1, 2, 4, 8, 15] {
        try? await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
        guard run == generation, needsRecovery else { return }
        recheck()
      }
    }
  }
  func recheck() {
    let run = generation
    guard needsRecovery else { return }
    Task {
      if await sleepFlag() == "0" && needsRecovery && generation == run {
        store.removeObject(forKey: "unfinished")
        needsRecovery = false
        result = tr("Системный сон разрешён.")
        verifyUpgrade()
        record(result!)
      }
    }
  }
  func stop(_ why: String) {
    guard busy && !ending else { return }
    active = false
    left = 0
    ending = true
    stopReason = why
    generation = UUID()
    guard let worker, sawLock else {
      completed(false, flag: "pending")
      return
    }
    if why == tr("Перерыв в наблюдении") { interrupted = true }
    record(why + tr(". Возвращаю настройки сна…"))
    Task {
      let ok = await worker.end()
      worker.close()
      var flag = await sleepFlag()
      if flag != "0" {
        for _ in 0..<6 {
          try? await Task.sleep(nanoseconds: 1_000_000_000)
          flag = await sleepFlag()
          if flag == "0" { break }
        }
      }
      completed(ok, flag: flag)
    }
  }
  func tick() {
    if startedUI && Date() >= nextSample { refresh() }
    power = Power.read()
    if startedScheduleAllowed { checkSchedule(Date()) }
    guard busy && !ending else { return }
    if let last, Date().timeIntervalSince(last) > 4 { return stop(tr("Перерыв в наблюдении")) }
    if startedUI && !serviceReady { return stop(tr("Служба не подключена")) }
    if !jobValid { return stop(tr("Процесс завершён")) }
    if let cutoff, Date() >= cutoff { return stop(tr("Время истекло")) }
    if conflict { return stop(tr("Запущен ClamDown")) }
    guard let p = power else { return stop(tr("Нет данных питания")) }
    if let why = p.stopReason(battery: onBattery, limit: limit) { return stop(why) }
    let now = Date()
    if let started { elapsed = max(0, Int(now.timeIntervalSince(started))) }
    if let deadline {
      left = max(0, Int(ceil(deadline.timeIntervalSince(now))))
      if left == 0 { return stop(tr("Время истекло")) }
    }
    guard connected, let worker else { return }
    let interval = last.map { now.timeIntervalSince($0) } ?? 0
    last = now
    guard let shut = closed() else { return stop(tr("Нет данных крышки")) }
    guard locked() else {
      if sawLock || shut { stop(sawLock ? tr("Экран разблокирован") : tr("Экран не заблокирован")) }
      return
    }
    if !sawLock {
      store.set(true, forKey: "unfinished")
      record(tr("Экран заблокирован"))
    }
    sawLock = true
    if !polling {
      polling = true
      let id = generation
      Task {
        let ok = await worker.pulse(minutes: chosenMinutes, limit: onBattery ? limit : 100)
        guard generation == id && busy && !ending else { return }
        polling = false
        guard ok else {
          applyHealth(.offline)
          stop(tr("Служба не подтвердила сеанс"))
          return
        }
        guard locked() else {
          stop(tr("Экран разблокирован"))
          return
        }
        if !active {
          active = true
          started = Date()
          current = Report(initial: power?.percent)
          current?.sample(readings.cpu)
          if let current, let data = try? JSONEncoder().encode(current) {
            store.set(data, forKey: "draft")
          }
          deadline = cutoff ?? (unlimited ? nil : Date().addingTimeInterval(Double(minutes * 60)))
          left = max(0, Int(ceil(deadline?.timeIntervalSinceNow ?? 0)))
          record(
            unlimited ? tr("Запущен сеанс без таймера") : tr("Сеанс запущен. Можно закрыть крышку"))
          NSSound(named: "Glass")?.play()
        }
      }
    }
    if active {
      current?.duration = elapsed
      if shut {
        samples += 1
        current?.closedSeconds += max(0, Int(interval.rounded()))
      }
    }
  }
}
