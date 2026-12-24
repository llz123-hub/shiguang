import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject var store: Store
    @ObservedObject var notifier = Notifier.shared

    @State private var filter = "all"
    @State private var quickText = ""
    @State private var editingTodo: Todo? = nil
    @State private var showNew = false
    @State private var showSettings = false
    @State private var toast: String? = nil

    private struct FilterItem: Identifiable {
        let id: String
        let name: String
    }

    private let filters: [FilterItem] = [
        FilterItem(id: "all", name: "全部"),
        FilterItem(id: "today", name: "今天"),
        FilterItem(id: "week", name: "最近 7 天"),
        FilterItem(id: "important", name: "重要"),
        FilterItem(id: "done", name: "已完成")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                quickBar
                filterBar
                listArea
            }
            .padding(.top, 4)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("拾光记事")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(item: $editingTodo) { todo in
                EditView(original: todo).environmentObject(store)
            }
            .sheet(isPresented: $showNew) {
                EditView(original: nil).environmentObject(store)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView().environmentObject(store)
            }
            .onAppear {
                notifier.refreshStatus()
                store.rescheduleAll()
            }
        }
    }

    // MARK: - 快捷输入条

    private var quickBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "mic.fill")
                .foregroundColor(.white)
            TextField("说/写一句：明天下午三点开会", text: $quickText)
                .textFieldStyle(.plain)
                .submitLabel(.done)
                .onSubmit { applyQuick() }
            Button("添加") { applyQuick() }
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.25))
                .foregroundColor(.white)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            LinearGradient(colors: [Color(red: 0.36, green: 0.36, blue: 0.95),
                                    Color(red: 0.55, green: 0.32, blue: 0.92)],
                           startPoint: .leading, endPoint: .trailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 14)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters) { item in
                    Button {
                        filter = item.id
                    } label: {
                        Text(item.name)
                            .font(.system(size: 13, weight: filter == item.id ? .semibold : .regular))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(filter == item.id ? Color.accentColor : Color(.secondarySystemGroupedBackground))
                            .foregroundColor(filter == item.id ? .white : .primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 列表

    private var listArea: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if let msg = toast {
                    Text(msg)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding(.top, 2)
                }
                if filtered.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text("这里还没有待办\n点上方横条，说/写一句就能加一条")
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 80)
                } else {
                    ForEach(filtered) { todo in
                        TaskRow(todo: todo,
                                onToggle: { store.toggleDone(todo) },
                                onTap: { editingTodo = todo },
                                onDelete: { store.delete(todo) })
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 90)
        }
        .overlay(alignment: .bottomTrailing) {
            Button { showNew = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 56, height: 56)
                    .background(
                        LinearGradient(colors: [Color(red: 0.36, green: 0.36, blue: 0.95),
                                                Color(red: 0.55, green: 0.32, blue: 0.92)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 3)
            }
            .padding(.trailing, 20)
            .padding(.bottom, 24)
        }
    }

    private var filtered: [Todo] {
        let cal = Calendar.current
        let now = Date()
        let weekLater = now.addingTimeInterval(7 * 24 * 3600)
        func byDue(_ a: Todo, _ b: Todo) -> Bool {
            (a.due ?? Date.distantFuture) < (b.due ?? Date.distantFuture)
        }
        switch filter {
        case "today":
            return store.todos.filter { t in
                guard !t.done, let d = t.due else { return false }
                return cal.isDateInToday(d) || d < now
            }.sorted(by: byDue)
        case "week":
            return store.todos.filter { t in
                guard !t.done, let d = t.due else { return false }
                return d < weekLater
            }.sorted(by: byDue)
        case "important":
            return store.todos.filter { $0.important && !$0.done }.sorted(by: byDue)
        case "done":
            return store.todos.filter { $0.done }
        default:
            return store.todos.filter { !$0.done }.sorted(by: byDue)
        }
    }

    // MARK: - 快捷输入

    private func applyQuick() {
        let text = quickText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }
        guard let p = QuickParse.parse(text) else {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation { toast = "没听懂要做什么，换一句试试（例：明天下午三点开会）" }
            return
        }
        var todo = Todo(title: p.title)
        todo.due = p.due
        todo.allDay = p.allDay
        todo.tag = p.tag
        let d = store.defaultLead
        todo.leads = d > 0 ? [0, d] : [0]
        store.save(todo)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        quickText = ""
        withAnimation { toast = "已添加：「\(p.title)」 · " + Fmt.dueText(todo) }
    }
}

// MARK: - 单条待办卡片

private struct TaskRow: View {
    let todo: Todo
    let onToggle: () -> Void
    let onTap: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: todo.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(todo.done ? .green : .secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if todo.important {
                        Image(systemName: "star.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.orange)
                    }
                    Text(todo.title)
                        .font(.system(size: 16, weight: .semibold))
                        .strikethrough(todo.done)
                        .foregroundColor(todo.done ? Color.secondary : Color.primary)
                }
                Text(metaText)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                if !todo.note.isEmpty {
                    Text(todo.note)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var metaText: String {
        var parts: [String] = [Fmt.dueText(todo), todo.tag]
        if todo.repeatRule != .none { parts.append(todo.repeatRule.title) }
        if let d = todo.due, !todo.done, !todo.allDay, d > Date() {
            let mins = Int(d.timeIntervalSince(Date()) / 60)
            if mins < 60 {
                parts.append("\(mins) 分钟后")
            } else if mins < 60 * 24 {
                parts.append("\(mins / 60) 小时后")
            }
        }
        return parts.joined(separator: " · ")
    }
}
