import SwiftUI

private let translations: [String: String] = [
  "Не удалось отключить прежнюю службу.": "Unable to unregister the old service.",
  "Выход": "Quit",
  "Другие режимы": "More modes",
  "Сначала Noctra заблокирует экран. Разблокировка завершит сеанс.":
    "Noctra locks your screen first. Unlocking ends the session.",
  "Выбери длительность": "Choose a duration",
  "Сеанс не запущен. Экран останется разблокированным.":
    "Session did not start. The screen will stay unlocked.",
  "Служба не отвечает": "Service unavailable",
  "Служба нужна для работы Mac с закрытой крышкой.":
    "Enable the service to keep your Mac awake with the lid closed.",
  "Дождись сигнала": "Wait for the tone",
  "Закрой крышку после сигнала": "Close the lid after the tone",
  "Можно закрыть крышку": "You can close the lid",
  "Оставь крышку открытой. Открой Noctra для восстановления.":
    "Keep the lid open. Open Noctra to restore sleep.",
  "Готово к запуску": "Ready to start",
  "Запуск недоступен": "Unavailable",
  "Нет связи": "Offline",
  "Нужна настройка": "Setup required",
  "Подготовка": "Preparing",
  "Сеанс идёт": "Running",
  "Завершение": "Stopping",
  "Запуск отменён": "Start cancelled",
  " с": " s",
  "Блокировка через ": "Locking in ",
  "Замеры каждые 15 секунд без температурных оповещений":
    "Sample every 15 seconds when temperature alerts are off",
  "Экономия энергии": "Energy saving",
  "Запуск правой кнопкой мыши": "Right-click to start",
  "Датчики в меню": "Show sensors in menu",
  "Нет связи со службой. Подключи её заново.": "Service unavailable. Reconnect it.",
  "Переподключить службу": "Reconnect service",
  "Сон уже отключён": "Sleep is already disabled",
  "Проверяю службу…": "Checking service…",
  "Сочетание клавиш занято": "Shortcut already in use",
  "Обновления GitHub недоступны в локальной сборке":
    "GitHub updates unavailable in this local build",
  "Проверить обновления": "Check for updates",
  "Открыть Noctra": "Open Noctra",
  "Настройки": "Settings",
  "Защита": "Protection",
  "Журнал событий": "Event log",
  "Выйти из Noctra": "Quit Noctra",
  "30 минут": "30 minutes",
  "1 час": "1 hour",
  "2 часа": "2 hours",
  "8 часов": "8 hours",
  "От сети": "AC power",
  "Батарея": "Battery",
  "Не удалось вернуть настройки сна": "Could not restore sleep settings",
  "Оставь Mac открытым. Если до запуска сон был разрешён, выполни в Терминале команду ниже.":
    "Keep the lid open. If sleep was allowed before starting, run the command below in Terminal.",
  "Обновить статус": "Refresh status",
  "Разреши службу Noctra": "Allow Noctra to run",
  "Запуск в один клик": "One-click start",
  "Открой «Объекты входа и расширения» и разреши Noctra работать в фоне. Затем вернись сюда.":
    "Go to Login Items & Extensions, allow Noctra to run in the background, then come back.",
  "Один раз разреши Noctra управлять сном Mac. После настройки экран будет блокироваться без повторного запроса пароля администратора.":
    "Allow Noctra to manage sleep on this Mac once. You can then lock your screen without entering an admin password each time.",
  "Служба действует на этом Mac. Отключить её можно в разделе «Служба».":
    "You can disconnect this Mac in Service.",
  "Настройка…": "Setting up…",
  "Открыть настройки macOS": "Open System Settings",
  "Подключить службу": "Connect service",
  "Дождись завершения сеанса.": "Wait for the session to finish.",
  "Подключаюсь к службе сна…": "Connecting to sleep service…",
  "Noctra блокирует экран. Дождись сигнала и закрой крышку.":
    "Noctra is locking the screen. Close the lid after the chime.",
  "Нажми Control + Command + Q и дождись сигнала.":
    "Press Control + Command + Q and wait for the chime.",
  "Если сигнала нет, оставь крышку открытой.": "Keep the lid open if you hear no chime.",
  "Сеанс завершится при разблокировке экрана.": "Unlocking the screen ends the session.",
  "Разблокировка завершит сеанс.": "Unlocking ends the session.",
  "Завершить сеанс": "End session",
  "Отменить запуск": "Cancel start",
  "Остановлено вручную": "Stopped manually",
  "Работа с закрытой крышкой": "Keep working with the lid closed",
  "Длительность": "Duration",
  "Режимы…": "Modes…",
  "30 мин": "30 min",
  " ч": " h",
  "Без таймера": "No timer",
  " мин": " min",
  "До ": "Until ",
  "Вернуть таймер": "Use timer",
  "Процесс уже завершён": "Process has ended",
  "При запуске экран заблокируется автоматически. Закрой крышку после сигнала.":
    "Starting locks your screen automatically. Close the lid after the chime.",
  "Нажми Control + Command + Q и закрой крышку после сигнала.":
    "Press Control + Command + Q and close the lid after the chime.",
  "Включи звук. Оставь Mac на столе. Разблокировка завершит сеанс.":
    "Turn sound on. Leave your Mac on a desk. Unlocking ends the session.",
  "Включить без таймера": "Start without timer",
  "Включить на ": "Start for ",
  "Ежедневно ": "Daily ",
  "Журнал": "History",
  "Нагрев в норме": "Normal temperature",
  "Умеренный нагрев": "Warm",
  "Сильный нагрев": "High temperature",
  "Критический нагрев": "Critical temperature",
  "Режимы": "Modes",
  "Служба": "Service",
  "Автоматически блокировать экран": "Lock screen automatically",
  "Noctra заблокирует экран после нажатия «Включить».":
    "Noctra locks the screen when you click Start.",
  "Для запуска нажми Control + Command + Q.": "Press Control + Command + Q to start.",
  "Открывать при входе в macOS": "Open at login",
  "Скрывать значок в Dock": "Hide Dock icon",
  "Уведомлять о завершении и нагреве": "Notify about session end and heat",
  "Температура CPU в строке меню": "Show CPU temperature in the menu bar",
  "Компактное меню без датчиков": "Compact menu without sensors",
  "Горячие клавиши   ⌃⌥N  меню   ·   ⌃⌥J  журнал": "Shortcuts   ⌃⌥N  menu   ·   ⌃⌥J  history",
  "Служба разрешена": "Service enabled",
  "Ожидает разрешения": "Waiting for approval",
  "Служба не подключена": "Service disconnected",
  "Служба временно отключает сон после блокировки экрана. Если связь с Noctra пропадёт, служба вернёт настройку сна.":
    "The service temporarily prevents sleep after screen lock. If the connection drops, it restores sleep.",
  "При переустановке приложения или отзыве разрешения macOS может запросить его повторно.":
    "macOS may request permission again after reinstallation or revocation.",
  "Проверить связь": "Check connection",
  "Подключить": "Connect",
  "Отключить службу": "Disconnect service",
  "Профиль": "Profile",
  "Только от сети": "AC only",
  "Экономный": "Save battery",
  "Долгая работа": "Extended",
  "Разрешить работу от батареи": "Allow battery power",
  "Завершить сеанс при заряде": "Stop at battery level",
  "При отключении питания Mac продолжит работу до выбранного порога.":
    "After unplugging, the session continues down to your chosen limit.",
  "При отключении зарядки сеанс завершится.": "Unplugging ends the session.",
  "Noctra разрешит сон при разблокировке экрана, сильном нагреве по данным macOS или потере связи с приложением.":
    "Noctra allows sleep when you unlock, macOS reports serious heat, or the connection drops.",
  "Предупреждать при нагреве CPU": "CPU temperature warning",
  "Выкл.": "Off",
  "Предупреждения пишутся в журнал. Для баннеров включи уведомления.":
    "Warnings appear in the log. Enable notifications for banners.",
  "Внешних экранов подключено — ": "External displays connected — ",
  "Вентиляторами управляет macOS. Показания CPU и GPU приблизительные.":
    "macOS controls the fans. CPU and GPU readings are approximate.",
  "Готово": "Done",
  "Время истекло. Сон снова разрешён.": "Time is up. Sleep is allowed again.",
  "После подтверждения нажми Control + Command + Q": "Press Control + Command + Q after approval",
  "Разовый сеанс": "One-time session",
  "До": "Until",
  "Выбрать время": "Set time",
  "Если время уже прошло, сеанс завершится завтра. Запуск с главного экрана.":
    "Past times refer to tomorrow. Start from the home screen.",
  "До завершения процесса": "Until process exits",
  "Обновить": "Refresh",
  "Выбери команду Codex exec, Claude Code или Cursor в режиме -p, тесты pytest, Playwright или сборку xcodebuild, Gradle. Для других команд укажи PID.":
    "Choose Codex exec, Claude Code or Cursor with -p, pytest, Playwright, xcodebuild or Gradle. Enter a PID for other commands.",
  "Подходящих команд нет": "No matching commands",
  "Поиск…": "Searching…",
  "Выбрать процесс": "Select process",
  "Ежедневно блокировать экран и запускать сеанс": "Lock screen and start a session daily",
  "С": "From",
  "Нужны открытая крышка, разблокированный экран и запущенная Noctra. Пропущенный запуск не повторяется.":
    "Requires an open lid, an unlocked screen and Noctra running. Missed starts are skipped.",
  "Сеансы": "Sessions",
  "События": "Events",
  "Экспорт событий": "Export events",
  "Очистить": "Clear",
  "Удалить все записи?": "Delete all records?",
  "Удалить": "Delete",
  "Здесь появятся последние 50 сеансов.": "Your last 50 sessions will appear here.",
  "Всего ": "Total ",
  " · Крышка закрыта ≈ ": " · Lid closed ≈ ",
  "Заряд ": "Battery ",
  "Наблюдение прерывалось": "Monitoring interrupted",
  "CPU · мин / сред / макс   ": "CPU · min / avg / max   ",
  "мин": "min",
  "Включить до ": "Start until ",
  "По расписанию": "Scheduled",
  "Максимум среди доступных датчиков каждой группы. Обновление каждые 5 секунд.":
    "Highest available reading in each group. Updates every 5 seconds.",
  "Вентиляторы": "Fans",
  " об/мин": " rpm",
  "Проверь настройки сна": "Check sleep settings",
  "Таймер выключен": "Timer off",
  "Сеанс завершён": "Session ended",
  "Возвращаю настройки сна": "Restoring sleep settings",
  "Без таймера · прошло": "No timer · elapsed",
  "До конца сеанса": "Time remaining",
  "Подготовка к запуску": "Preparing to start",
  "Служба: ": "Service: ",
  "Сеанс прерван": "Session interrupted",
  "Предыдущий сеанс прервался. Проверяю настройки сна.":
    "Previous session interrupted. Checking sleep settings.",
  "Блокирую экран": "Locking screen",
  "Заблокируй экран вручную": "Lock screen manually",
  "Сеанс не запущен": "No session",
  "Не удалось узнать заряд. Проверь подключение питания.":
    "Cannot read battery level. Check the power connection.",
  "Заверши ClamDown перед запуском Noctra.": "Quit ClamDown before starting Noctra.",
  "Наблюдение прервалось. Не удалось подтвердить, что Mac продолжал работать.":
    "Monitoring interrupted. Could not confirm that your Mac stayed awake.",
  "Noctra не зафиксировала работу с закрытой крышкой. ": "No closed-lid activity recorded. ",
  "Noctra работала с закрытой крышкой. Замеров с закрытой крышкой — ": "Closed-lid samples — ",
  "Нет данных питания": "No power data",
  "Проверяю настройки сна": "Checking sleep settings",
  "Открой крышку и выключи другие программы управления сном.":
    "Open the lid and quit other sleep utilities.",
  "Не удалось проверить подпись Noctra.": "Could not verify the Noctra signature.",
  "Подключаюсь к службе сна": "Connecting to the sleep service",
  "Служба недоступна или сон уже отключён. Проверь раздел «Служба»":
    "Service unavailable or sleep already disabled. Check Service.",
  "Служба готова": "Service ready",
  "Нажми Control + Command + Q": "Press Control + Command + Q",
  "Не удалось подтвердить возврат сна. Проверь настройки перед тем, как убрать Mac.":
    "Cannot confirm sleep restoration. Check settings before packing your Mac.",
  ". Сон снова разрешён.": ". Sleep is allowed again.",
  "Длительность сеанса ": "Session length ",
  "Системный сон разрешён.": "System sleep is allowed.",
  "Перерыв в наблюдении": "Gap in monitoring",
  ". Возвращаю настройки сна…": ". Restoring sleep settings…",
  "Процесс завершён": "Process exited",
  "Время истекло": "Time is up",
  "Запущен ClamDown": "ClamDown running",
  "Нет данных крышки": "Lid status unavailable",
  "Экран разблокирован": "Screen unlocked",
  "Экран не заблокирован": "Screen not locked",
  "Экран заблокирован": "Screen locked",
  "Служба не подтвердила сеанс": "Service did not confirm the session",
  "Запущен сеанс без таймера": "Session started without timer",
  "Сеанс запущен. Можно закрыть крышку": "Session started. You can close the lid",
  "Служба отвечает. Сон разрешён.": "Service responding. Sleep allowed.",
  "Нет ответа или сон уже отключён.": "No reply or sleep already disabled.",
  "Запуск по расписанию пропущен": "Scheduled start skipped",
  "Нужно питание от сети": "AC power required",
  "Подключи зарядку или разреши работу от батареи в настройках.":
    "Connect power or allow battery use in Settings.",
  "Заряд не выше ": "Battery at or below ",
  "%. Подключи зарядку.": "%. Connect power.",
  "Разреши запуск Noctra в настройках macOS → Основные → Объекты входа.":
    "Allow Noctra in System Settings → General → Login Items.",
  "Не удалось изменить автозапуск. Проверь объекты входа в macOS.":
    "Could not change login settings. Check Login Items.",
  "Разреши уведомления Noctra в настройках macOS.":
    "Enable Noctra notifications in System Settings.",
  "Noctra · Проверь настройки сна": "Noctra · Check sleep settings",
  "Noctra · Сеанс активен": "Noctra · Session active",
]
func tr(_ key: String) -> String {
  UserDefaults.standard.bool(forKey: "english") ? translations[key] ?? key : key
}
struct LanguagePicker: View {
  @AppStorage("english") var english = false
  var body: some View {
    Picker("Язык / Language", selection: $english) {
      Text("Русский").tag(false)
      Text("English").tag(true)
    }.pickerStyle(.segmented)
  }
}
