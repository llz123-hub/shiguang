import Foundation
import Combine

/// 全部待办的数据仓库，存在本机 UserDefaults 里（不上传）
final class Store: ObservableObject {

    @Published var todos: [Todo] = []

    private let storageKey = "shiguang.todos.v1"

    init() {
        load()
    }

    var defaultLead: Int {
        if UserDefaults.standard.object(forKey: "defaultLead") == nil { return 5 }
        return UserDefaults.standard.integer(forKey: "defaultLead")
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let list = try? JSONDecoder().decode([Todo].self, from: data) else {
            return
        }
        todos = list
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(todos) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    /// 新建或修改后保存，并重排提醒
    func save(_ todo: Todo) {
        if let index = todos.firstIndex(where: { $0.id == todo.id }) {
            todos[index] = todo
        } else {
            todos.append(todo)
        }
        persist()
        Notifier.shared.reschedule(todo)
    }

    /// 删除一条
    func delete(_ todo: Todo) {
        todos.removeAll { $0.id == todo.id }
        persist()
        Notifier.shared.cancel(todo)
    }

    /// 勾选 / 取消勾选。重复任务不置为已完成，而是滚到下一次。
    func toggleDone(_ todo: Todo) {
        guard var t = todos.first(where: { $0.id == todo.id }) else { return }
        if t.done {
            t.done = false
            replace(t)
            Notifier.shared.reschedule(t)
            return
        }
        if t.repeatRule != .none, let due = t.due,
           let next = Repeats.nextOccurrence(after: due, rule: t.repeatRule) {
            t.due = next
            replace(t)
            Notifier.shared.reschedule(t)
        } else {
            t.done = true
            replace(t)
            Notifier.shared.cancel(t)
        }
    }

    private func replace(_ todo: Todo) {
        if let index = todos.firstIndex(where: { $0.id == todo.id }) {
            todos[index] = todo
        }
        persist()
    }

    /// 重新排一遍全部提醒（打开 App 时调用，防止系统清掉）
    func rescheduleAll() {
        Notifier.shared.rescheduleAll(todos)
    }
}
