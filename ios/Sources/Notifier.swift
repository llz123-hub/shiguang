import Foundation
import Combine
import UserNotifications

/// 本地通知：到点弹横幅 + 响系统提示音，全部由系统按时间触发，App 没开也有效。
final class Notifier: NSObject, ObservableObject, UNUserNotificationCenterDelegate {

    static let shared = Notifier()

    /// 是否已经拿到通知权限
    @Published var authorized: Bool = false

    private let center = UNUserNotificationCenter.current()
    private let prefix = "shiguang-"

    override init() {
        super.init()
        center.delegate = self
    }

    /// 查询当前授权状态
    func refreshStatus() {
        center.getNotificationSettings { [weak self] settings in
            let ok = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            DispatchQueue.main.async {
                self?.authorized = ok
            }
        }
    }

    /// 请求授权（第一次会弹系统弹窗）
    func requestAuthorization(_ completion: ((Bool) -> Void)? = nil) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.authorized = granted
                completion?(granted)
            }
        }
    }

    private func identifiers(for todo: Todo) -> [String] {
        return todo.leads.map { "\(prefix)\(todo.id)-\($0)" }
    }

    /// 取消一条待办的所有待发提醒
    func cancel(_ todo: Todo) {
        let ids = identifiers(for: todo)
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// 给一条待办重排全部提醒（每个提前量一条通知）
    func reschedule(_ todo: Todo) {
        cancel(todo)
        guard !todo.done, let due = todo.due else { return }
        let now = Date()
        let leads = todo.leads.isEmpty ? [0] : todo.leads
        for lead in leads {
            let fire = due.addingTimeInterval(TimeInterval(-lead * 60))
            if fire <= now { continue }
            let comps = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

            let content = UNMutableNotificationContent()
            content.title = todo.title
            if lead > 0 {
                content.subtitle = "提前 \(lead) 分钟提醒"
            }
            if todo.note.isEmpty {
                content.body = todo.allDay ? "全天待办，记得今天处理" : "到点了，记得处理这条待办"
            } else {
                content.body = todo.note
            }
            content.sound = .default

            let req = UNNotificationRequest(identifier: "\(prefix)\(todo.id)-\(lead)",
                                            content: content,
                                            trigger: trigger)
            center.add(req, withCompletionHandler: nil)
        }
    }

    /// 重新排一遍全部未完成的待办
    func rescheduleAll(_ todos: [Todo]) {
        center.removeAllPendingNotificationRequests()
        for t in todos where !t.done {
            reschedule(t)
        }
    }

    /// 试一下：几秒后发一条测试通知
    func scheduleTest(after seconds: TimeInterval = 5) {
        let content = UNMutableNotificationContent()
        content.title = "这是一条测试提醒"
        content.body = "能看到这条通知、听到提示音，就说明提醒功能正常。"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let req = UNNotificationRequest(identifier: "\(prefix)demo", content: content, trigger: trigger)
        center.add(req, withCompletionHandler: nil)
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// App 正开着的时候也照样显示横幅 + 响铃
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
