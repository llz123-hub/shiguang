import SwiftUI
import UIKit

struct EditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    private let original: Todo?

    @State private var title: String
    @State private var note: String
    @State private var hasDate: Bool
    @State private var dateOnly: Date
    @State private var hasTime: Bool
    @State private var timeOnly: Date
    @State private var repeatRule: RepeatRule
    @State private var tag: String
    @State private var important: Bool
    @State private var leads: Set<Int>

    private let leadPresets = [0, 5, 15, 30, 60, 120]
    private let tagNames = ["工作", "学习", "生活", "其他"]

    init(original: Todo?) {
        self.original = original
        let t = original ?? Todo(title: "")
        let fallback = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        let due = t.due ?? fallback
        _title = State(initialValue: t.title)
        _note = State(initialValue: t.note)
        _hasDate = State(initialValue: t.due != nil)
        _hasTime = State(initialValue: t.due != nil && !t.allDay)
        _dateOnly = State(initialValue: due)
        _timeOnly = State(initialValue: due)
        _repeatRule = State(initialValue: t.repeatRule)
        _tag = State(initialValue: t.tag)
        _important = State(initialValue: t.important)
        _leads = State(initialValue: Set(t.leads.isEmpty ? [0] : t.leads))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("要做什么") {
                    TextField("标题（必填）", text: $title)
                    TextField("备注（可选）", text: $note)
                }

                Section("时间") {
                    Toggle("设置日期", isOn: $hasDate)
                    if hasDate {
                        DatePicker("日期", selection: $dateOnly, displayedComponents: .date)
                        Toggle("设置具体时刻", isOn: $hasTime)
                        if hasTime {
                            DatePicker("时刻", selection: $timeOnly, displayedComponents: .hourAndMinute)
                        } else {
                            Text("全天任务：当天 9:00 提醒一次。")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                if hasDate && hasTime {
                    Section("提前提醒（可多选）") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(leadPresets, id: \.self) { lead in
                                    leadChip(lead)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("其他") {
                    Picker("重复", selection: $repeatRule) {
                        ForEach(RepeatRule.allCases) { r in
                            Text(r.title).tag(r)
                        }
                    }
                    Picker("分类", selection: $tag) {
                        ForEach(tagNames, id: \.self) { n in
                            Text(n).tag(n)
                        }
                    }
                    Toggle("标为重要", isOn: $important)
                }

                if original != nil {
                    Section {
                        Button(role: .destructive) {
                            if let o = original { store.delete(o) }
                            dismiss()
                        } label: {
                            Text("删除这条待办")
                        }
                    }
                }
            }
            .navigationTitle(original == nil ? "新建待办" : "编辑待办")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                }
            }
            .onAppear {
                if original == nil {
                    let d = store.defaultLead
                    if d > 0 { leads.insert(d) }
                }
            }
        }
    }

    private func leadChip(_ lead: Int) -> some View {
        let on = leads.contains(lead)
        return Button {
            if on {
                leads.remove(lead)
                if leads.isEmpty { leads.insert(0) }
            } else {
                leads.insert(lead)
            }
        } label: {
            Text(Fmt.leadText(lead))
                .font(.system(size: 13, weight: on ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(on ? Color.accentColor : Color(.secondarySystemFill))
                .foregroundColor(on ? Color.white : Color.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func save() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return }
        var t = original ?? Todo(title: name)
        t.title = name
        t.note = note
        t.repeatRule = repeatRule
        t.tag = tag
        t.important = important
        t.leads = leads.isEmpty ? [0] : Array(leads).sorted()
        if hasDate {
            let cal = Calendar.current
            var comps = cal.dateComponents([.year, .month, .day], from: dateOnly)
            if hasTime {
                let tc = cal.dateComponents([.hour, .minute], from: timeOnly)
                comps.hour = tc.hour
                comps.minute = tc.minute
            } else {
                comps.hour = 9
                comps.minute = 0
            }
            comps.second = 0
            t.due = cal.date(from: comps)
            t.allDay = !hasTime
        } else {
            t.due = nil
            t.allDay = false
        }
        store.save(t)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
